#!/usr/bin/env python3
"""Emit a `klt place-and-route` request for the ADR-0007 Step A or B tile.

usage: make-par-request.py OUT.json NETLIST_REL LIB NCOLS NROWS [TAP_DISTANCE_UM] [KEY=VALUE ...]

LIB is `7t` (gf180mcu_fd_sc_mcu7t5v0, site GF018hv5v_mcu_sc7, 0.56 x 3.92 um)
or `9t` (gf180mcu_fd_sc_mcu9t5v0, site GF018hv5v_green_sc9, 0.56 x 5.04 um).
KEY=VALUE overrides (issue #373, the Step A repair attempt; every one is a
P&R-flow knob, none changes the graded constraint set):
  SEED=n              placement / routing seed (default 1)
  PERIOD_NS=x         clock period of the P&R request only, the target
                      `repair_timing` sizes against (default 20); the graded
                      `klt sta` requests stay at the pre-registered 20 ns
  PLACEMENT_DENSITY=x `global_placement -density` target (klt default 0.6)
  INTERCONNECT_CORNER=min|nom|max
                      tech-LEF parasitic corner of the in-flow estimates the
                      repair sizes against (klt default nom)
  MAX_FANOUT=n         `set_max_fanout`, so repair_design builds a buffer tree
                      on the BEL outputs (fanout 16) instead of one buffer
  ROUTE_CRITICAL_PERCENT=n
                      `global_route -critical_nets_percentage`: the share of
                      worst-slack nets the global router treats as critical
                      while resolving congestion (klt default 0)
  CTS_BUFFER=<cell>    the clock-tree buffer (`library.cts_buffer`; the
                      library's built-in is buf_4) -- the clock-pin slew it
                      leaves at a flip-flop sets that flop's clock-to-Q
  SETUP_MARGIN_NS=x   `constraints.setup_margin_ns` (issue #377; klt >= 0.10):
                      the setup slack `repair_timing` must leave at place and
                      post-CTS repair; omitted from the request when not given
  DONT_USE=pattern    library cell pattern excluded during repair (issue #380)
  TOP=name            use the three-stage HDL top for Step B
The core is NCOLS sites wide and NROWS rows high, offset by one tapcell-sized
margin (5.6 x row-height um) on each side; the die adds the same margin.

The request is the `v5` shape of measurements/item5-timing-iteration (the
`v5` flow fix ADR-0007 Step A names): P&R at ss_125C_1v62 with
`input_delay_ns: 0` and `output_delay_ns: 0`, so `repair_timing` sees the
output and internal register paths, at the pre-registered 20 ns period.

Pin placement follows layout/make-request.py (the committed tile's generator,
which is not modified): facing tracks share a window so tiles abut, the cfg
bits and clk sit in the outer bands of the edges. Windows are fractions of
the edge length, so they scale with the core.
"""
import json
import sys

out, netlist, lib = sys.argv[1:4]
ncols, nrows = int(sys.argv[4]), int(sys.argv[5])
tap_distance = float(sys.argv[6]) if len(sys.argv) > 6 and "=" not in sys.argv[6] else 24.0
if tap_distance.is_integer():
    tap_distance = int(tap_distance)

over = {}
for kv in sys.argv[6:]:
    if "=" in kv:
        k, v = kv.split("=", 1)
        if k not in ("SEED", "PERIOD_NS", "PLACEMENT_DENSITY", "INTERCONNECT_CORNER", "MAX_FANOUT",
                         "ROUTE_CRITICAL_PERCENT", "CTS_BUFFER", "SETUP_MARGIN_NS", "DONT_USE", "TOP"):
            sys.exit(f"make-par-request.py: unknown override {kv}")
        over[k] = int(v) if k == "SEED" else v if k in ("INTERCONNECT_CORNER", "CTS_BUFFER", "DONT_USE", "TOP") else float(v)

libs = {
    "7t": ("gf180mcu_fd_sc_mcu7t5v0", "GF018hv5v_mcu_sc7", 3.92, "gf180mcu_7t_6M"),
    "9t": ("gf180mcu_fd_sc_mcu9t5v0", "GF018hv5v_green_sc9", 5.04, "gf180mcu_9t_6M"),
}
cell_lib, site, sh, preset = libs[lib]
sw = 0.56
mx, my = 5.6, sh
core = [mx, my, round(mx + ncols * sw, 4), round(my + nrows * sh, 4)]
die = [0, 0, round(core[2] + mx, 4), round(core[3] + my, 4)]
W, H = die[2], die[3]


def win(total, frac_lo, frac_hi):
    return [round(total * frac_lo, 2), round(total * frac_hi, 2)]


def bus(name, lo, hi):
    return [f"{name}[{i}]" for i in range(lo, hi + 1)]


PITCH = 1.12  # pin-slot pitch (2 x 0.56 um tracks), slots sit at (k + 0.5) * PITCH


def sig(pins, edge, length, lo):
    # Window exactly 4 slots wide, starting at `lo`, centred on the slot
    # lattice, so the ordered group lands on the same 4 slots on both edges.
    k = round(length * lo / PITCH - 0.5)
    x0 = (k + 0.5) * PITCH - 0.3
    return {"pins": pins, "edge": edge, "range_um": [round(x0, 2), round(x0 + 3 * PITCH + 0.6, 2)], "ordered": True}


cons = [
    sig(bus("n_out", 0, 3), "north", W, .45),
    sig(bus("s_in", 0, 3), "south", W, .45),
    sig(bus("n_in", 0, 3), "north", W, .53),
    sig(bus("s_out", 0, 3), "south", W, .53),
    sig(bus("e_out", 0, 3), "east", H, .45),
    sig(bus("w_in", 0, 3), "west", H, .45),
    sig(bus("e_in", 0, 3), "east", H, .53),
    sig(bus("w_out", 0, 3), "west", H, .53),
    # cfg 42 + 38 + 42 + 36: low band on N/E, high band on S/W.
    {"pins": bus("cfg", 0, 41), "edge": "north", "range_um": win(W, .02, .44)},
    {"pins": bus("cfg", 42, 79), "edge": "south", "range_um": win(W, .60, .98)},
    {"pins": bus("cfg", 80, 121), "edge": "east", "range_um": win(H, .02, .44)},
    {"pins": bus("cfg", 122, 157), "edge": "west", "range_um": win(H, .60, .98)},
    {"pins": ["clk"], "edge": "south", "range_um": win(W, .512, .528)},
]

req = {
    "schema": "klt.place_and_route.request/1",
    "engine": "openroad",
    "netlist": netlist,
    "hdl_toplevel": over.get("TOP", "logic_tile_routed_2stage"),
    "pdk": {"cell_library": cell_lib, "corner": "ss_125C_1v62"},
    "floorplan": {
        "method": "explicit",
        "die_area_um": die,
        "core_area_um": core,
        "site": site,
    },
    "io": {"layer_h": "Metal3", "layer_v": "Metal2", "pin_constraints": cons},
    # Spec row 3 (target): switch-matrix signals on Metal2-Metal4 only.
    "library": {"route_layers": {"low": "Metal2", "high": "Metal4"}},
    "power": {
        "preset": preset,
        "power_net": "VDD",
        "ground_net": "VSS",
        "tapcell": {"distance_um": tap_distance},
    },
    "constraints": {
        "clock_port": "clk",
        "clock_period_ns": over.get("PERIOD_NS", 20.0),
        "input_delay_ns": 0,
        "output_delay_ns": 0,
    },
    "seed": over.get("SEED", 1),
    "target_stage": "route",
}
if "PLACEMENT_DENSITY" in over:
    req["placement_density"] = over["PLACEMENT_DENSITY"]
if "INTERCONNECT_CORNER" in over:
    req["pdk"]["interconnect_corner"] = over["INTERCONNECT_CORNER"]
if "SETUP_MARGIN_NS" in over:
    req["constraints"]["setup_margin_ns"] = over["SETUP_MARGIN_NS"]
if "MAX_FANOUT" in over:
    req["constraints"]["max_fanout"] = over["MAX_FANOUT"]
if "ROUTE_CRITICAL_PERCENT" in over:
    req["route_critical_nets_percentage"] = int(over["ROUTE_CRITICAL_PERCENT"])
if "CTS_BUFFER" in over:
    req["library"]["cts_buffer"] = f"{cell_lib}__{over['CTS_BUFFER']}"
if "DONT_USE" in over:
    req["library"]["dont_use"] = [over["DONT_USE"]]
with open(out, "w") as f:
    json.dump(req, f, indent=2)
    f.write("\n")
print(
    f"{out}: die {W} x {H} ({W * H:.1f} um2), core {core[2]-core[0]:.2f} x {core[3]-core[1]:.2f} "
    f"({(core[2]-core[0])*(core[3]-core[1]):.1f} um2), {lib}, tapcell distance {tap_distance} um, "
    f"seed {req['seed']}, repair period {req['constraints']['clock_period_ns']} ns"
    + (f", placement density {over['PLACEMENT_DENSITY']}" if "PLACEMENT_DENSITY" in over else "")
    + (f", interconnect corner {over['INTERCONNECT_CORNER']}" if "INTERCONNECT_CORNER" in over else "")
    + (f", max fanout {over['MAX_FANOUT']:g}" if "MAX_FANOUT" in over else "")
    + (f", route critical nets {over['ROUTE_CRITICAL_PERCENT']:g} %" if "ROUTE_CRITICAL_PERCENT" in over else "")
    + (f", CTS buffer {over['CTS_BUFFER']}" if "CTS_BUFFER" in over else "")
    + (f", setup margin {over['SETUP_MARGIN_NS']:g} ns" if "SETUP_MARGIN_NS" in over else "")
)
