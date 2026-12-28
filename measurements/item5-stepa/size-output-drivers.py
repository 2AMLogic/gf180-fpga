#!/usr/bin/env python3
"""Upsize the drivers of the switch matrix's 16 output cones (issue #373).

usage: size-output-drivers.py SYNTH.v OUT.v

Driver sizing, applied to the synthesized two-stage netlist before
place-and-route: inside module logic_tile_switch_matrix, the aoi21 that
drives a *1BEG* output port and the nor2 feeding its B input (the
mux4 branch of the 7:1 output mux, the one the BEL outputs LB_O / LC_O
travel) go from drive 1 to drive 2. Nothing else changes: the BEL output
register keeps dffq_1 (its clock-to-Q is the smaller of the two drives at
ss_125C_1v62 in the extracted runs), the mux4 keeps its drive (mux4_2 is
no faster than mux4_1 on the data input there) and the 16-load fanout
buffer is left to repair_design as in the baseline.

The rewrite is textual and total: every aoi21_1 / nor2_1 at those two
positions is replaced, so the result is a function of the netlist alone.
Fails (exit 1) when the netlist does not hold exactly 16 of each.
"""
import re
import sys
from pathlib import Path

src, dst = Path(sys.argv[1]), Path(sys.argv[2])
text = src.read_text()

m = re.search(r"^module logic_tile_switch_matrix\b(.*?)^endmodule", text, re.S | re.M)
if not m:
    sys.exit("size-output-drivers.py: no module logic_tile_switch_matrix")
body = m.group(1)

cell = re.compile(r"gf180mcu_fd_sc_mcu7t5v0__(\w+)\s+(\\\S+|\S+)\s*\((.*?)\);", re.S)


def cells(kind):
    return {c.group(2): c.group(3) for c in cell.finditer(body) if c.group(1) == kind}


def net_of(pins, name):
    pn = re.search(r"\.%s\s*\(\s*(\\\S+|\S+?)\s*\)" % name, pins)
    return pn.group(1) if pn else None


outputs = re.compile(r"^[ \t]*output (?:wire )?(\w+1BEG\d)", re.M)
begs = {b.rstrip("\\") for b in outputs.findall(body)}
aoi = cells("aoi21_1")
drivers = sorted(name for name, pins in aoi.items() if net_of(pins, "ZN").rstrip("\\") in begs)
if len(drivers) != 16:
    sys.exit(f"size-output-drivers.py: expected 16 aoi21_1 output drivers, found {len(drivers)}")
driver_nets = {net_of(aoi[name], "B") for name in drivers}
nor = cells("nor2_1")
feeders = sorted(name for name, pins in nor.items() if net_of(pins, "ZN") in driver_nets)
if len(feeders) != 16:
    sys.exit(f"size-output-drivers.py: expected 16 nor2_1 feeding them, found {len(feeders)}")

new_body = body
for name in drivers:
    new_body = re.sub(r"(gf180mcu_fd_sc_mcu7t5v0__aoi21_)1(\s+%s\s*\()" % re.escape(name), r"\g<1>2\2", new_body)
for name in feeders:
    new_body = re.sub(r"(gf180mcu_fd_sc_mcu7t5v0__nor2_)1(\s+%s\s*\()" % re.escape(name), r"\g<1>2\2", new_body)
assert new_body.count("aoi21_2") == 16 and new_body.count("nor2_2") == 16, (new_body.count("aoi21_2"), new_body.count("nor2_2"))
out = text[: m.start(1)] + new_body + text[m.end(1):]
dst.write_text(out)
print(f"{dst}: aoi21_1 -> aoi21_2 x{len(drivers)}, nor2_1 -> nor2_2 x{len(feeders)}")
