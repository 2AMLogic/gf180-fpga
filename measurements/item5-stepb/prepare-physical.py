"""Derive the substrate assertions and the VDD-cut control from the replayed GDS."""

import json
from pathlib import Path
import sys

from klayout import db

REPO = Path(__file__).resolve().parents[2]
STEP = Path("measurements/item5-stepb")
TOP = "logic_tile_routed_3stage"


def write_supply_spec(layout, top, run):
    # Each well bar has small steps at some cell boundaries. Take the
    # full-width rectangles between n-well bounding boxes, then verify
    # each rectangle lies entirely inside a drawn LVPWELL strip.
    nwell = db.Region(top.begin_shapes_rec(layout.layer(21, 0))).merged()
    pwell = db.Region(top.begin_shapes_rec(layout.layer(204, 0))).merged()
    bars = db.Region()
    for polygon in nwell.each():
        bars.insert(polygon.bbox())
    strips = db.Region(pwell.bbox()) - bars
    if (strips.count() != pwell.count() or strips.is_empty()
            or not (strips - pwell).is_empty()):
        raise ValueError("cannot identify one substrate rectangle per LVPWELL strip")

    boxes = []
    for polygon in sorted(strips.each(), key=lambda p: p.bbox().bottom):
        if not polygon.is_box():
            raise ValueError("substrate strip is not rectangular")
        box = polygon.bbox().to_dtype(layout.dbu)
        boxes.append([round(v, 3) for v in (box.left, box.bottom, box.right, box.top)])

    template = REPO / "layout/records/erc-supply-spec.json"
    spec = json.loads(template.read_text())
    substrate = next(tie for tie in spec["ties"] if tie["name"] == "substrate_tie")
    substrate["well_boxes"] = boxes
    (STEP / f"requests/erc-{run}.spec.json").write_text(json.dumps(spec, indent=2) + "\n")


def cut_vdd(layout, top, streams):
    # SPECIALNETS VDD in the routed DEF feeds the first VDD followpin
    # from Metal4 at three crossings. Open just the Via1 cuts in those
    # stacks, leaving both landing pads, all cell pins and labels intact.
    via = layout.cell("VIA_via1_2_8960_1800_2_5_1040_1040")
    cuts = layout.layer(35, 0)
    targets_dbu = {(33040, 10080), (77840, 10080), (122640, 10080)}
    if via is None or via.shapes(cuts).size() != 10:
        raise ValueError("expected the routed 2 by 5 Via1 array")
    via_at = {(inst.trans.disp.x, inst.trans.disp.y): inst for inst in top.each_inst()
              if inst.cell_index == via.cell_index()}
    if not targets_dbu.issubset(via_at):
        raise ValueError("missing Via1 array on the first VDD rail")
    opened = layout.create_cell("VIA1_VDD_OPEN")
    opened.copy_shapes(via)
    opened.shapes(cuts).clear()
    for position in targets_dbu:
        via_at[position].cell_index = opened.cell_index()

    options = db.SaveLayoutOptions()
    options.gds2_write_timestamps = False
    layout.write(str(streams / "cut-vdd.gds"), options)


if __name__ == "__main__":
    run = sys.argv[1]
    streams = STEP / "work" / run
    layout = db.Layout()
    layout.read(str(streams / f"{TOP}.gds"))
    top = layout.top_cell()
    if top.name != TOP or layout.dbu != 0.001:
        raise ValueError(f"expected {TOP} at 0.001 µm/DBU")
    write_supply_spec(layout, top, run)
    cut_vdd(layout, top, streams)
