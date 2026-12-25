#!/usr/bin/env python3
"""Assemble the 2x2 demonstration fabric (spec row 7) from the routed tile.

Four placements of the one routed tile cell `logic_tile_routed`, orientation
R0, abutting on the tile pitch, under a new top cell `fabric_2x2`.  No
geometry is added: every seam connection is the abutment of the tile's own
edge pin pads.  After writing, the stream is reopened and every drawn layer
is scanned across each of the four internal seams for geometry that spans
the seam line; the 32 intended track pairs must each be one such conductor
on a conducting layer and nothing else conducting may cross.  The result is
a JSON record.

The fabric is written at the tile's database unit; a tile that is not on the
unit the PDK's deck requires (`stream_dbu_um` in flow/pdk.json, issue #358)
is refused.

usage (run with the pinned klt interpreter so `pya` is importable, see
layout/assemble-fabric.sh):
  assemble-fabric.py ROOT TILE.gds OUT.gds RECORD.json
  assemble-fabric.py --check ROOT TILE.gds OUT.gds RECORD.json SCRATCH.gds

--check rebuilds the stream into SCRATCH.gds, compares its SHA-256 with
OUT.gds, re-derives the record from the committed OUT.gds and compares it
byte for byte with RECORD.json.  A match also requires passing connectivity.
"""
import hashlib
import json
import os
import subprocess
import sys
import tempfile

import pya

TILE_CELL = "logic_tile_routed"
FABRIC_CELL = "fabric_2x2"
PLACEMENTS = [(0, 0), (1, 0), (0, 1), (1, 1)]
SEAMS = [("ew_y0", "x", (0, 0), (1, 0)), ("ew_y1", "x", (0, 1), (1, 1)),
         ("ns_x0", "y", (0, 0), (0, 1)), ("ns_x1", "y", (1, 0), (1, 1))]
STRIP_UM = 0.6
EPS = 5
EDGE_TOL_UM = 1.0
DEVICE_LAYERS = [(21, 0), (22, 0), (31, 0), (32, 0)]
SUPPLY_LAYERS = ("81/0", "46/0", "34/0")


def sha256(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def tile_name(xy):
    return f"tile_x{xy[0]}_y{xy[1]}"


def um(bb, dbu):
    return [round(v * dbu, 4) for v in (bb.left, bb.bottom, bb.right, bb.top)]


def probe(pt):
    return pya.Region(pya.Box(pt.x - EPS, pt.y - EPS, pt.x + EPS, pt.y + EPS))


def stream_dbu(root):
    return json.load(open(os.path.join(root, "flow/pdk.json")))["stream_dbu_um"]


def build(root, tile_gds, out_gds):
    lay = pya.Layout()
    lay.read(tile_gds)
    tops = [c.name for c in lay.top_cells()]
    if tops != [TILE_CELL]:
        sys.exit(f"ERROR: {tile_gds}: expected one top cell {TILE_CELL}, found {tops}")
    # The fabric inherits the tile's database unit, so the tile must already
    # sit on the unit the PDK's deck requires (issue #358).
    if abs(lay.dbu - stream_dbu(root)) > 1e-12:
        sys.exit(f"ERROR: {tile_gds}: dbu {lay.dbu} um, not the PDK stream unit {stream_dbu(root)} um (#358)")
    cell = lay.top_cell()
    bb = cell.bbox()
    if (bb.left, bb.bottom) != (0, 0):
        sys.exit(f"ERROR: {tile_gds}: tile cell origin is ({bb.left}, {bb.bottom}), not (0, 0)")
    fab = lay.create_cell(FABRIC_CELL)
    for xy in PLACEMENTS:
        fab.insert(pya.CellInstArray(cell.cell_index(), pya.Trans(xy[0] * bb.width(), xy[1] * bb.height())))
    opts = pya.SaveLayoutOptions()
    opts.format = "GDS2"
    opts.gds2_write_timestamps = False
    os.makedirs(os.path.dirname(out_gds) or ".", exist_ok=True)
    lay.write(out_gds, opts)


def expected_pairs(axis, a, b):
    out = []
    for t in range(4):
        if axis == "x":
            out += [(f"{a}.e_out[{t}]", f"{b}.w_in[{t}]"), (f"{a}.e_in[{t}]", f"{b}.w_out[{t}]")]
        else:
            out += [(f"{a}.n_out[{t}]", f"{b}.s_in[{t}]"), (f"{a}.n_in[{t}]", f"{b}.s_out[{t}]")]
    return out


def scan_seam(lay, top, dbu, axis, c, o, span, pins):
    delta = round(STRIP_UM / dbu)
    if axis == "x":
        lo, hi = o, o + span
        strip = pya.Region(pya.Box(c - delta, lo, c + delta, hi))
        side_a = pya.Region(pya.Box(c - delta, lo, c, hi))
        side_b = pya.Region(pya.Box(c, lo, c + delta, hi))
    else:
        lo, hi = o, o + span
        strip = pya.Region(pya.Box(lo, c - delta, hi, c + delta))
        side_a = pya.Region(pya.Box(lo, c - delta, hi, c))
        side_b = pya.Region(pya.Box(lo, c, hi, c + delta))
    cross, pads_by_layer = [], {}
    for li in lay.layer_indexes():
        info = lay.get_info(li)
        if info.datatype == 10:
            continue
        r = pya.Region(top.begin_shapes_rec(li))
        if r.bbox() is None:
            continue
        polys = list((r & strip).merged().each())
        pads_by_layer[info.layer] = (polys, (r & side_a).merged(), (r & side_b).merged())
        for p in polys:
            reg = pya.Region(p)
            if (reg & side_a).area() == 0 or (reg & side_b).area() == 0:
                continue
            names = [f"{tile}.{name}" for tile in pins for (name, pt, key) in pins[tile]
                     if key == f"{info.layer}/10" and not reg.interacting(probe(pt)).is_empty()]
            cross.append({"layer": f"{info.layer}/{info.datatype}", "bbox_um": um(p.bbox(), dbu), "pins": names})
    return cross, pads_by_layer


def unconnected_pads(pads_by_layer, dbu, axis, c, pins, connected, radius):
    out, gaps = {}, []
    for tile in pins:
        for (name, pt, key) in pins[tile]:
            layer = int(key.split("/")[0])
            if layer not in pads_by_layer:
                continue
            polys, reg_a, reg_b = pads_by_layer[layer]
            for p in polys:
                reg = pya.Region(p)
                if reg.interacting(probe(pt)).is_empty():
                    continue
                bb = p.bbox()
                if axis == "x":
                    on_a = bb.right <= c
                    reaches = bb.right >= c if on_a else bb.left <= c
                else:
                    on_a = bb.top <= c
                    reaches = bb.top >= c if on_a else bb.bottom <= c
                if not reaches or f"{tile}.{name}" in connected:
                    continue
                near = reg.separation_check(reg_b if on_a else reg_a, radius, False)
                gaps.append(min(ep.distance() for ep in near.each()) * dbu if near.count() else None)
                out.setdefault(tile, []).append(name)
                break
    gaps = [g for g in gaps if g is not None]
    return out, (None if not gaps else round(min(gaps), 4))


def inspect(fabric_gds, conducting):
    lay = pya.Layout()
    lay.read(fabric_gds)
    tops = [c.name for c in lay.top_cells()]
    if tops != [FABRIC_CELL]:
        sys.exit(f"ERROR: {fabric_gds}: expected one top cell {FABRIC_CELL}, found {tops}")
    top = lay.top_cell()
    dbu = lay.dbu
    insts = {}
    for inst in top.each_inst():
        tr = inst.trans
        if tr.is_mirror() or tr.rot != 0 or lay.cell(inst.cell_index).name != TILE_CELL:
            sys.exit(f"ERROR: instance of {lay.cell(inst.cell_index).name} at ({tr.disp.x}, {tr.disp.y}) is not a plain {TILE_CELL} placement")
        insts[(tr.disp.x, tr.disp.y)] = inst
    cell = lay.cell(next(iter(insts.values())).cell_index)
    bb = cell.bbox()
    w, h = bb.width(), bb.height()
    tiles = []
    for xy in PLACEMENTS:
        disp = (xy[0] * w, xy[1] * h)
        if disp not in insts:
            sys.exit(f"ERROR: no {TILE_CELL} instance at {disp}")
        tiles.append({"name": tile_name(xy), "cell": TILE_CELL, "origin_um": [round(disp[0] * dbu, 4), round(disp[1] * dbu, 4)],
                      "orientation": "R0", "bbox_um": um(pya.Box(disp[0] + bb.left, disp[1] + bb.bottom, disp[0] + bb.right, disp[1] + bb.top), dbu)})
    texts, present = [], set()
    for li in lay.layer_indexes():
        info = lay.get_info(li)
        for s in cell.shapes(li).each():
            if s.is_text():
                texts.append((s.text_string, s.text_trans.disp, f"{info.layer}/{info.datatype}"))
        if pya.Region(top.begin_shapes_rec(li)).count():
            present.add((info.layer, info.datatype))
    inst_by_tile = {tile_name(xy): insts[(xy[0] * w, xy[1] * h)] for xy in PLACEMENTS}
    pins = {tile: [(n, inst.trans * pya.Point(p.x, p.y), k) for (n, p, k) in texts] for tile, inst in inst_by_tile.items()}
    seams = {}
    for name, axis, a, b in SEAMS:
        na, nb = tile_name(a), tile_name(b)
        c, o, span = (w, a[1] * h, h) if axis == "x" else (h, a[0] * w, w)
        seam_pins = {k: pins[k] for k in (na, nb)}
        cross, pads_by_layer = scan_seam(lay, top, dbu, axis, c, o, span, seam_pins)
        cross = [dict(x, conducting=tuple(map(int, x["layer"].split("/"))) in conducting) for x in cross]
        wanted = expected_pairs(axis, na, nb)
        pairs, connected = [], set()
        for pa, pb in wanted:
            holders = [x for x in cross if x["conducting"] and pa in x["pins"] and pb in x["pins"]]
            exact = [x for x in holders if sorted(x["pins"]) == sorted([pa, pb])]
            if exact:
                connected.update((pa, pb))
            pairs.append({"a": pa, "b": pb, "layer": exact[0]["layer"] if exact else None,
                          "bbox_um": exact[0]["bbox_um"] if exact else None,
                          "status": "connected" if exact else "shorted" if holders else "open"})
        wanted_sets = {tuple(sorted(p)) for p in wanted}
        unexpected = [x for x in cross if x["conducting"] and tuple(sorted(x["pins"])) not in wanted_sets]
        dangling, min_gap = unconnected_pads(pads_by_layer, dbu, axis, c, seam_pins, connected, round(2 * STRIP_UM / dbu))
        n_ok = sum(p["status"] == "connected" for p in pairs)
        seams[name] = {"axis": axis, "coordinate_um": round(c * dbu, 4), "tiles": [na, nb], "pad_layer": pairs[0]["layer"],
                       "pairs": pairs, "connected": n_ok, "unexpected_conductors": unexpected,
                       "non_conducting_crossings": sorted({x["layer"] for x in cross if not x["conducting"]}),
                       "unconnected_pads_at_seam": dangling,
                       "min_gap_to_neighbour_um": min_gap, "gap_search_radius_um": 2 * STRIP_UM,
                       "status": "pass" if n_ok == len(wanted) and not unexpected else "fail"}
    return {"top_cell": FABRIC_CELL, "dbu_um": dbu, "bbox_um": um(top.bbox(), dbu), "tiles": tiles}, seams, present, pins, (w, h)


def boundary(pins, w, h, dbu):
    out = {}
    tol = round(EDGE_TOL_UM / dbu)
    for tile, lst in pins.items():
        _, xs, ys = tile.split("_")
        x, y = int(xs[1:]), int(ys[1:])
        outer = {"tile_x0_y0": ("south", "west"), "tile_x1_y0": ("south", "east"),
                 "tile_x0_y1": ("north", "west"), "tile_x1_y1": ("north", "east")}[tile]
        edges = {}
        for (name, pt, key) in lst:
            lx, ly = pt.x - x * w, pt.y - y * h
            edge = "west" if lx < tol else "east" if lx > w - tol else "south" if ly < tol else "north" if ly > h - tol else None
            if edge not in outer:
                continue
            kind = "cfg" if name.startswith("cfg") else "clk" if name == "clk" else "in" if "_in" in name else "out"
            edges.setdefault(edge, {"in": [], "out": [], "cfg": [], "clk": []})[kind].append(name)
        for e in edges.values():
            for kind in e:
                e[kind].sort(key=lambda n: (len(n), n))
        out[tile] = edges
    return out


def assembly_record(root, tile_rel, out_rel, fabric_gds):
    tile_gds = os.path.join(root, tile_rel)
    erc = json.load(open(os.path.join(root, "layout/records/erc-supply-spec.json")))
    conducting = {(int(s["layer"].split("/")[0]), int(s["layer"].split("/")[1])) for s in erc["stackup"] + erc["vias"]} | set(DEVICE_LAYERS)
    fabric, seams, present, pins, (w, h) = inspect(fabric_gds, conducting)
    pdk = json.load(open(os.path.join(root, "flow/pdk.json")))
    par = json.load(open(os.path.join(root, "layout/par.json")))
    fabric.update(path=out_rel, sha256=sha256(fabric_gds))
    tile_blob = subprocess.check_output(
        ["git", "-C", root, "hash-object", "--no-filters", "--", tile_gds], text=True
    ).strip()
    record = {
        "schema": "gf180-fpga.fabric_assembly/1",
        "generated_by": "layout/assemble-fabric.sh",
        "tile": {"path": tile_rel, "top_cell": TILE_CELL, "sha256": sha256(tile_gds),
                 "git_blob": tile_blob,
                 "size_um": [round(w * fabric["dbu_um"], 4), round(h * fabric["dbu_um"], 4)]},
        "pdk_pin": {"klt_spec": pdk["klt_spec"], "klayout_spec": pdk["klayout_spec"],
                    "open_pdks_revision": pdk["open_pdks_revision"], "variant": pdk["smoke_variant"],
                    "cell_library": par["pdk"]["cell_library"], "corner": par["pdk"]["corner"]},
        "fabric": fabric,
        "tools": {"klayout": pya.__version__},
        "layers": {"conducting_scanned": sorted(f"{l}/{d}" for l, d in conducting & present),
                   "other_layers_in_stream": sorted(f"{l}/{d}" for l, d in present - conducting - {(l, 10) for l in range(256)}),
                   "label_layers": sorted(f"{l}/{d}" for l, d in present if d == 10)},
        "connectivity": {
            "method": "reopened stream; each drawn layer clipped to a +-%.1f um strip about the seam line and merged; a polygon with area on both sides of the seam is a cross-seam conductor, identified by the tile pin labels it covers" % STRIP_UM,
            "expected_pairs": sum(len(s["pairs"]) for s in seams.values()),
            "connected": sum(s["connected"] for s in seams.values()),
            "unexpected_conductors": sum(len(s["unexpected_conductors"]) for s in seams.values()),
            "supply_layers_crossing": sorted({x["layer"] for s in seams.values() for x in s["unexpected_conductors"] if x["layer"] in SUPPLY_LAYERS}),
            "supply_labels": sorted({n for lst in pins.values() for (n, _, _) in lst if n in ("VDD", "VSS")}),
            "seams": seams,
        },
        "boundary": boundary(pins, w, h, fabric["dbu_um"]),
    }
    record["connectivity"]["status"] = "pass" if all(s["status"] == "pass" for s in seams.values()) else "fail"
    return record


def verified_record_bytes(root, tile_rel, out_rel, fabric_gds, *, verbose):
    record = assembly_record(root, tile_rel, out_rel, fabric_gds)
    c = record["connectivity"]
    summary = (f"{out_rel}: sha256 {record['fabric']['sha256']}; "
               f"{c['connected']}/{c['expected_pairs']} seam pairs connected, "
               f"{c['unexpected_conductors']} unexpected conductors; {c['status']}")
    if c["status"] != "pass":
        sys.exit(summary)
    if verbose:
        print(summary)
    return (json.dumps(record, indent=2) + "\n").encode()


def main(argv):
    check = argv[1] == "--check"
    root, tile_rel, out_rel, rec_rel = argv[2:6] if check else argv[1:5]
    tile_gds, out_gds, rec_json = (os.path.join(root, p) for p in (tile_rel, out_rel, rec_rel))
    if check:
        rebuilt = os.path.join(root, argv[6])
        build(root, tile_gds, rebuilt)
        data = verified_record_bytes(root, tile_rel, out_rel, out_gds, verbose=False)
        same_stream = sha256(rebuilt) == sha256(out_gds)
        with open(rec_json, "rb") as f:
            same_record = f.read() == data
        if same_stream and same_record:
            print("match")
            return 0
        print(f"mismatch: stream {'same' if same_stream else 'differs'}, record {'same' if same_record else 'differs'}")
        return 1

    out_dir = os.path.dirname(out_gds)
    os.makedirs(out_dir, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out_dir) as stage:
        rebuilt = os.path.join(stage, "fabric.gds")
        staged_record = os.path.join(stage, "record.json")
        build(root, tile_gds, rebuilt)
        data = verified_record_bytes(root, tile_rel, out_rel, rebuilt, verbose=True)
        with open(staged_record, "wb") as f:
            f.write(data)
        os.replace(rebuilt, out_gds)
        os.replace(staged_record, rec_json)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
