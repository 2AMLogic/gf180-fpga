#!/usr/bin/env python3
"""Generate the fabric LVS reference from rtl/fabric_2x2.v and the as-built tile.

The reference is the as-built tile netlist, verbatim, followed by a generated
`fabric_2x2` module that instantiates it four times.  Every connection of that
module comes from Yosys elaborating rtl/fabric_2x2.v with the tile as a black
box; no connection is written in this file.

The same elaborated connections also give the LVS request's pin anchors, so
they are generated here too, as is the fabric supply ERC spec (the tile spec
repeated per tile).

usage: make-fabric-reference.py ROOT [options]
  -o PATH          write the output here (default: stdout)
  --request EXTRACT_REPORT REFERENCE
                   write the `klt lvs` request instead of a reference: the
                   netlist the `klt extract` report names, against REFERENCE,
                   with `hints.same_nets` for the reference's ports
  --erc-spec       write the fabric supply ERC spec instead of a reference
  --split-clk      give each tile its own clock port `clk_x<x>_y<y>` in place
                   of the RTL's one shared `clk` (the layout has no routed
                   common clock).  No other connection changes.
  --mutate swap    negative control: exchange the sinks of e_out[0] and
                   e_out[1] across the tile_x0_y0 / tile_x1_y0 seam
  --mutate open    negative control: remove the e_out[0] -> w_in[0] connection
                   across that seam
  --check PATH     exit 1 unless PATH equals what would be generated

A layout net is anchored to a reference port by where its label sits (which
tile of records/fabric-2x2.json) and what it says (which tile pin).  Only
top-level ports of the reference are anchored, never a seam net, so the seam
wiring is left for the compare to establish.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile

RTL = "rtl/fabric_2x2.v"
TILE_NETLIST = "layout/logic_tile_routed_routed.v"
TILE = "logic_tile_routed"
TOP = "fabric_2x2"
FABRIC_RECORD = "layout/records/fabric-2x2.json"
TILE_ERC_SPEC = "layout/records/erc-supply-spec.json"
CELLS = "gf180mcu_fd_sc_mcu7t5v0"
INSTANCE = re.compile(r"g_x\[(\d+)\].*g_y\[(\d+)\].*u_tile$")


def tile_ports(netlist):
    """[(direction, msb or None, name)] of the tile module, in file order."""
    head = netlist[netlist.index(f"module {TILE} "):]
    head = head[:head.index("endmodule")]
    ports = re.findall(r"^ (input|output) (?:\[(\d+):0\] )?(\w+);$", head, re.M)
    if not ports:
        sys.exit(f"ERROR: no ports found for module {TILE} in {TILE_NETLIST}")
    return [(d, int(m) if m else None, n) for d, m, n in ports]


def declare(direction, msb, name):
    return f"{direction} {'' if msb is None else f'[{msb}:0] '}{name}"


def elaborate(root, ports):
    with tempfile.TemporaryDirectory() as tmp:
        stub = os.path.join(tmp, "stub.v")
        out = os.path.join(tmp, "fabric.json")
        with open(stub, "w") as f:
            f.write(f"(* blackbox *)\nmodule {TILE} ({', '.join(declare(*p) for p in ports)});\nendmodule\n")
        script = (f'read_verilog "{stub}"; read_verilog "{os.path.join(root, RTL)}"; '
                  f'hierarchy -check -top {TOP}; proc; opt; write_json "{out}"')
        subprocess.run(["yosys", "-q", "-p", script], check=True, stdout=sys.stderr)
        with open(out) as f:
            return json.load(f)["modules"][TOP]


def connections(root, ports):
    """Elaborated fabric: top ports and, per tile position, a net name per tile port bit."""
    mod = elaborate(root, ports)
    cells = {}
    for name, cell in mod["cells"].items():
        m = INSTANCE.search(name)
        if cell["type"] != TILE or not m:
            sys.exit(f"ERROR: {RTL} elaborates to a cell that is not a tile: {name} ({cell['type']})")
        cells[(int(m[2]), int(m[1]))] = cell["connections"]
    if sorted(cells) != [(0, 0), (0, 1), (1, 0), (1, 1)]:
        sys.exit(f"ERROR: expected four tiles of a 2x2, found {sorted(cells)}")

    top_ports = [(p["direction"], len(p["bits"]) - 1 if len(p["bits"]) > 1 else None, n)
                 for n, p in mod["ports"].items()]
    net_of = {}
    for direction, msb, name in top_ports:
        for i, bit in enumerate(mod["ports"][name]["bits"]):
            if not isinstance(bit, int) or bit in net_of:
                sys.exit(f"ERROR: port {name}[{i}] of {TOP} is tied to a constant or another port")
            net_of[bit] = name if msb is None else f"{name}[{i}]"

    wires = []
    tiles = {}
    for (y, x), conn in sorted(cells.items()):
        pins = tiles[(x, y)] = {}
        # outputs first, so a seam net is named after its driver
        for direction, msb, port in sorted(ports, key=lambda p: p[0] != "output"):
            for i, bit in enumerate(conn[port]):
                if not isinstance(bit, int):
                    sys.exit(f"ERROR: tile_x{x}_y{y}.{port}[{i}] is tied to constant {bit}")
                if bit not in net_of and direction == "output":
                    net_of[bit] = f"seam_x{x}_y{y}_{port}_{i}"
                    wires.append(net_of[bit])
                pins[(port, i)] = bit
    for pins in tiles.values():
        for key, bit in pins.items():
            if bit not in net_of:
                sys.exit(f"ERROR: tile input {key} has no driver")
            pins[key] = net_of[bit]
    return top_ports, wires, tiles


def split_clock(top_ports, tiles):
    if ("input", None, "clk") not in top_ports or any(t[("clk", 0)] != "clk" for t in tiles.values()):
        sys.exit("ERROR: --split-clk expects one scalar clk port shared by all four tiles")
    at = top_ports.index(("input", None, "clk"))
    names = []
    for (x, y), pins in sorted(tiles.items(), key=lambda t: (t[0][1], t[0][0])):
        pins[("clk", 0)] = f"clk_x{x}_y{y}"
        names.append(("input", None, f"clk_x{x}_y{y}"))
    top_ports[at:at + 1] = names


def mutate(kind, wires, tiles):
    west, east = tiles[(0, 0)], tiles[(1, 0)]
    a, b = west[("e_out", 0)], west[("e_out", 1)]
    if (east[("w_in", 0)], east[("w_in", 1)]) != (a, b):
        sys.exit("ERROR: the mutated seam is not wired as expected")
    if kind == "swap":
        east[("w_in", 0)], east[("w_in", 1)] = b, a
    else:
        east[("w_in", 0)] = "open_w_in_0"
        wires.append("open_w_in_0")


def render(netlist, ports, top_ports, wires, tiles, args):
    note = "clk split per tile" if args.split_clk else "clk shared, as in the RTL"
    if args.mutate:
        note += f"; NEGATIVE CONTROL: {args.mutate}"
    out = [f"// Generated by layout/make-fabric-reference.py ({note}). Do not edit.",
           f"// Tile module: {TILE_NETLIST}, verbatim. Connections: {RTL}.",
           netlist.rstrip("\n"), "",
           f"module {TOP} ({', '.join(n for _, _, n in top_ports)});"]
    out += [f" {declare(*p)};" for p in top_ports]
    out += [f" wire {w};" for w in wires]
    for (x, y), pins in sorted(tiles.items(), key=lambda t: (t[0][1], t[0][0])):
        conns = []
        for _, msb, port in ports:
            if msb is None:
                conns.append(f".{port}({pins[(port, 0)]})")
            else:
                conns.append(f".{port}({{{', '.join(pins[(port, i)] for i in range(msb, -1, -1))}}})")
        out.append(f" {TILE} tile_x{x}_y{y} (" + ",\n    ".join(conns) + ");")
    out += ["endmodule", ""]
    return "\n".join(out)


def load(root, path):
    with open(os.path.join(root, path)) as f:
        return json.load(f)


def subckt_pins(netlist_path):
    with open(netlist_path) as f:
        text = f.read().replace("\n+", "")
    line = next(l for l in text.splitlines() if l.startswith(f".SUBCKT {TOP} "))
    return line.split()[2:]


def lvs_request(root, extract_report, reference, top_ports, tiles):
    record = load(root, FABRIC_RECORD)
    width, height = record["tile"]["size_um"]
    extract = load(root, extract_report)
    netlist = extract["netlist_path"]["path"]  # {path, scope} since klt 0.10
    pins = subckt_pins(os.path.join(root, netlist))
    refports = []
    for _, msb, name in top_ports:
        refports += [name] if msb is None else [f"{name}[{i}]" for i in range(msb + 1)]
    claims = {port: set() for port in refports}
    for net in extract["nets"]:
        if not net["pin"]:
            continue
        for label in net["label_positions_um"]:
            m = re.match(r"(\w+)(?:\[(\d+)\])?$", label["text"])
            tile = (int(label["x_um"] // width), int(label["y_um"] // height))
            port = m and tiles[tile].get((m[1], int(m[2] or 0)))
            if port in claims:
                claims[port].add(net["pin_index"])
    missing = [p for p, c in claims.items() if not c]
    # One reference port on several layout nets has no pairing to assert: the
    # RTL's shared clk on four unconnected clock nets.  The compare sees it.
    shared = [p for p, c in claims.items() if len(c) > 1]
    if missing or shared not in ([], ["clk"]):
        sys.exit(f"ERROR: ports without a layout net: {missing}; on several: {shared}")
    hints = [[pins[next(iter(c))], p] for p, c in claims.items() if len(c) == 1]
    if len({h[0] for h in hints}) != len(hints):
        sys.exit("ERROR: one layout net is anchored to two reference ports")
    return {
        "layout": {"netlist": netlist, "top": TOP, "deck": "gf180mcu"},
        "reference": {"netlist": reference, "top": TOP, "form": "gate-level-verilog",
                      "library": CELLS, "pdk": "gf180mcuD", "deck": "gf180mcu"},
        "hints": {"same_nets": sorted(hints, key=lambda h: h[1])},
        "options": {"flatten_reference": [f"{CELLS}__*"]},
    }


def erc_spec(root):
    spec = load(root, TILE_ERC_SPEC)
    origins = [t["origin_um"] for t in load(root, FABRIC_RECORD)["fabric"]["tiles"]]
    for net in spec["nets"]:
        net["islands"] = len(origins)
    for tie in spec["ties"]:
        if "well_boxes" in tie:
            tie["well_boxes"] = [[round(x0 + dx, 4), round(y0 + dy, 4), round(x1 + dx, 4), round(y1 + dy, 4)]
                                 for dx, dy in origins for x0, y0, x1, y1 in tie["well_boxes"]]
    return spec


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("root")
    ap.add_argument("-o", "--output")
    ap.add_argument("--split-clk", action="store_true")
    ap.add_argument("--mutate", choices=["swap", "open"])
    ap.add_argument("--request", nargs=2, metavar=("EXTRACT_REPORT", "REFERENCE"))
    ap.add_argument("--erc-spec", action="store_true")
    ap.add_argument("--check")
    args = ap.parse_args()
    if args.erc_spec:
        return emit(json.dumps(erc_spec(args.root), indent=2) + "\n", args)
    with open(os.path.join(args.root, TILE_NETLIST)) as f:
        netlist = f.read()
    ports = tile_ports(netlist)
    top_ports, wires, tiles = connections(args.root, ports)
    if args.split_clk:
        split_clock(top_ports, tiles)
    if args.mutate:
        mutate(args.mutate, wires, tiles)
    if args.request:
        request = lvs_request(args.root, *args.request, top_ports, tiles)
        return emit(json.dumps(request, indent=1) + "\n", args)
    return emit(render(netlist, ports, top_ports, wires, tiles, args), args)


def emit(text, args):
    if args.check:
        with open(args.check) as f:
            if f.read() != text:
                print(f"stale: {args.check} differs from what its inputs generate now", file=sys.stderr)
                return 1
        print(f"current: {args.check}")
    elif args.output:
        with open(args.output, "w") as f:
            f.write(text)
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
