#!/usr/bin/env python3
"""Prove that two streams hold one layout in micrometres at two database units.

usage (run with the pinned klt interpreter so `pya` is importable, see
layout/run-par.sh):
  rescale.py --verify FINER.gds COARSER.gds

`klt rescale` divides every stored database-unit value by one whole factor
and refuses anything that would round. This is the independent check on its
output, made with the pinned PyPI klt (`klt_spec`, `flow/pdk.json`) rather
than the klt that did the rescale: the coarser stream's unit must be a whole
multiple of the finer one, and then

* every stored value of the coarser stream, multiplied by the factor, must
  equal the finer stream's: box corners, polygon hull and hole vertices, path
  points, width and end extensions, text anchors and sizes, instance
  displacements and array vectors, in every cell of the stream, with cell
  names, shape types, text strings and instance angles, mirrors and
  magnifications unchanged;
* each top cell, flattened layer by layer, must boolean-XOR to nothing
  against the finer stream once the coarser stream is refined onto the finer
  unit by the same whole factor (an exact operation: it only multiplies).

Prints a JSON proof and exits 0 when the two streams are the same layout in
micrometres, 1 otherwise. Reads only; writes nothing.
"""
import hashlib
from itertools import islice
import json
import sys

import pya

DBU_REL_TOL = 1e-9
AREA_REL_TOL = 1e-9


def sha256(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def integer_factor(coarse, fine):
    ratio = coarse / fine
    nearest = round(ratio)
    if nearest < 1 or abs(coarse - nearest * fine) > DBU_REL_TOL * max(coarse, nearest * fine):
        sys.exit(f"ERROR: dbu {coarse} is not a whole multiple of {fine}")
    return nearest


def rotate(pts):
    pts = list(pts)
    if not pts:
        return ()
    k = min(range(len(pts)), key=lambda i: (pts[i].x, pts[i].y))
    return tuple((p.x, p.y) for p in pts[k:] + pts[:k])


def shape_key(s, k):
    if s.is_box():
        b = s.box
        return ("box", (b.left, b.bottom, b.right, b.top))
    if s.is_polygon():
        p = s.polygon
        return ("polygon", rotate(p.each_point_hull()),
                tuple(sorted(rotate(p.each_point_hole(i)) for i in range(p.holes()))))
    if s.is_simple_polygon():
        return ("simple", rotate(s.simple_polygon.each_point_hull()))
    if s.is_path():
        p = s.path
        return ("path", rotate(p.each_point()), (p.width, p.bgn_ext, p.end_ext, bool(p.round)))
    if s.is_text():
        t = s.text_trans
        return ("text", (s.text_string, t.disp.x, t.disp.y, s.text_size, t.rot, bool(t.is_mirror())))
    sys.exit(f"ERROR: unsupported shape type {s.type()}")


def scaled(key, k):
    if key[0] == "box":
        return ("box", tuple(v * k for v in key[1]))
    if key[0] in ("polygon", "simple"):
        pts = tuple((x * k, y * k) for x, y in key[1])
        if key[0] == "simple":
            return (key[0], pts)
        return (key[0], pts, tuple(tuple((x * k, y * k) for x, y in h) for h in key[2]))
    if key[0] == "path":
        return (key[0], tuple((x * k, y * k) for x, y in key[1]), (key[2][0] * k, key[2][1] * k, key[2][2] * k, key[2][3]))
    return (key[0], (key[1][0], key[1][1] * k, key[1][2] * k, key[1][3] * k, key[1][4], key[1][5]))


def stored(lay, k):
    """Every stored database-unit value of the stream, multiplied by k."""
    out = {}
    for cell in lay.each_cell():
        shapes, insts, props = [], [], []
        for li in lay.layer_indexes():
            info = lay.get_info(li)
            for s in cell.shapes(li).each():
                shapes.append(((info.layer, info.datatype), scaled(shape_key(s, k), k)))
                if s.has_prop_id():
                    props.append(((info.layer, info.datatype), tuple(sorted((n, str(v)) for n, v in lay.properties(s.prop_id)))))
        for inst in cell.each_inst():
            ct = inst.cplx_trans
            vec = [ct.disp.x * k, ct.disp.y * k]
            if inst.is_regular_array():
                vec += [inst.na, inst.nb, inst.a.x * k, inst.a.y * k, inst.b.x * k, inst.b.y * k]
            insts.append((lay.cell(inst.cell_index).name, tuple(vec), round(ct.angle, 9), bool(ct.is_mirror()), round(ct.mag, 9)))
        out[cell.name] = {"shapes": sorted(shapes), "instances": sorted(insts), "properties": sorted(props)}
    return out


def count_values(node):
    if isinstance(node, bool):
        return 0
    if isinstance(node, int):
        return 1
    if isinstance(node, (tuple, list)):
        return sum(count_values(n) for n in node)
    return 0


def layer_map(lay):
    return {(lay.get_info(li).layer, lay.get_info(li).datatype): li for li in lay.layer_indexes()}


def only_in(left, right):
    """The first three entries of left that right lacks."""
    return list(islice((x for x in left if x not in right), 3))


def verify(finer_path, coarser_path):
    fine, coarse = pya.Layout(), pya.Layout()
    fine.read(finer_path)
    coarse.read(coarser_path)
    k = integer_factor(coarse.dbu, fine.dbu)
    tops = sorted(c.name for c in fine.top_cells())
    if tops != sorted(c.name for c in coarse.top_cells()):
        sys.exit(f"ERROR: top cells differ: {tops} vs {[c.name for c in coarse.top_cells()]}")
    a, b = stored(fine, 1), stored(coarse, k)
    if a != b:
        for name in sorted(set(a) | set(b)):
            for part in ("shapes", "instances", "properties"):
                if a.get(name, {}).get(part) != b.get(name, {}).get(part):
                    in_a, in_b = a.get(name, {}).get(part, []), b.get(name, {}).get(part, [])
                    only_a, only_b = only_in(in_a, in_b), only_in(in_b, in_a)
                    sys.exit(f"ERROR: {part} of cell '{name}' differ: only in finer {only_a}, only in coarser {only_b}")
        sys.exit("ERROR: streams differ")
    n_values = sum(count_values(v) for cell in a.values() for v in cell.values())
    kinds = {}
    for cell in a.values():
        for (_, key) in cell["shapes"]:
            kinds[key[0]] = kinds.get(key[0], 0) + 1

    # Boolean proof: refine the coarser stream onto the finer unit (exact, x k) and XOR.
    refined = pya.Layout()
    refined.read(coarser_path)
    refined.transform(pya.ICplxTrans(float(k)))
    fl, cl, rl = layer_map(fine), layer_map(coarse), layer_map(refined)
    if set(fl) != set(cl):
        sys.exit(f"ERROR: layers differ: {sorted(fl)} vs {sorted(cl)}")
    xor_area, xor_count, area_rel, layers = 0, 0, 0.0, 0
    for name in tops:
        ft, rt = fine.cell(name), refined.cell(name)
        for key in sorted(fl):
            r_fine = pya.Region(ft.begin_shapes_rec(fl[key]))
            r_ref = pya.Region(rt.begin_shapes_rec(rl[key]))
            x = r_fine ^ r_ref
            xor_area = max(xor_area, x.area())
            xor_count += x.count()
            af = r_fine.area() * fine.dbu ** 2
            ac = pya.Region(coarse.cell(name).begin_shapes_rec(cl[key])).area() * coarse.dbu ** 2
            area_rel = max(area_rel, abs(af - ac) / max(af, ac) if max(af, ac) else 0.0)
            layers += 1
    ok = xor_count == 0 and area_rel <= AREA_REL_TOL
    return {
        "status": "identical" if ok else "different",
        "finer": {"path": finer_path, "sha256": sha256(finer_path), "dbu_um": fine.dbu},
        "coarser": {"path": coarser_path, "sha256": sha256(coarser_path), "dbu_um": coarse.dbu},
        "factor": k,
        "top_cells": tops,
        "cell_count": fine.cells(),
        "stored_values_compared": n_values,
        "stored_values_differing": 0,
        "shapes": dict(sorted(kinds.items())),
        "instances": sum(len(c["instances"]) for c in a.values()),
        "shapes_with_properties": sum(len(c["properties"]) for c in a.values()),
        "flattened_layers_compared": layers,
        "xor_polygon_count": xor_count,
        "max_xor_area_um2": xor_area * fine.dbu ** 2,
        "max_layer_area_rel_diff": area_rel,
        "engine": {"klayout": pya.__version__},
    }


def main(argv):
    if len(argv) != 4 or argv[1] != "--verify":
        sys.exit(__doc__)
    proof = verify(argv[2], argv[3])
    print(json.dumps(proof, indent=2))
    return 0 if proof["status"] == "identical" else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
