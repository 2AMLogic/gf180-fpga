"""Exercise the exact rescale step (issue #358) with on-grid and off-grid streams.

An on-grid 0.0005 um stream is moved onto the PDK unit by layout/rescale.sh
and proven to be the same layout in micrometres; a stream with one off-grid
vertex, and one whose path outline falls between the coarser grid lines, are
refused with nothing written; a copy that does not match its source fails the
proof, and --check rejects a stream that is not the one the record binds.

Run on the pinned klt interpreter (flow/klt.sh), as .github/workflows/signoff.yml does.
"""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import pya

WIDTH_OK, WIDTH_OFF_GRID = 4, 2


def draw(path, *, odd_vertex=False, path_width=WIDTH_OK, grown=False):
    layout = pya.Layout()
    layout.dbu = 0.0005
    wire, label = layout.layer(34, 0), layout.layer(34, 10)
    top = layout.create_cell("TOP")
    sub = layout.create_cell("SUB")
    sub.shapes(wire).insert(pya.Box(0, 0, 2000 + (1 if odd_vertex else 0) + (2 if grown else 0), 400))
    sub.shapes(wire).insert(pya.Path([pya.Point(0, 1000), pya.Point(6000, 1000)], path_width))
    top.shapes(wire).insert(pya.Polygon([pya.Point(0, 0), pya.Point(4000, 0), pya.Point(4000, 2000),
                                        pya.Point(2000, 2000), pya.Point(2000, 4000), pya.Point(0, 4000)]))
    text = pya.Text("VDD", pya.Trans(pya.Point(100, 100)))
    text.size = 200
    top.shapes(label).insert(text)
    top.insert(pya.CellInstArray(sub.cell_index(), pya.Trans(pya.Point(8000, 0))))
    opts = pya.SaveLayoutOptions()
    opts.format = "GDS2"
    opts.gds2_write_timestamps = False
    layout.write(str(path), opts)


def rescale(root, *args):
    return subprocess.run([str(root / "layout/rescale.sh"), *map(str, args)], capture_output=True, text=True)


def main():
    script = Path(__file__).resolve()
    root = script.parent.parent
    verify = [sys.executable, "-I", str(script.with_name("rescale.py")), "--verify"]
    dbu = json.loads((root / "flow/pdk.json").read_text())["stream_dbu_um"]
    with tempfile.TemporaryDirectory() as tmp:
        src, dst, rec = Path(tmp) / "src.gds", Path(tmp) / "dst.gds", Path(tmp) / "rec.json"
        draw(src)
        for name, kwargs in (("one off-grid vertex", {"odd_vertex": True}),
                             ("a path outline between grid lines", {"path_width": WIDTH_OFF_GRID})):
            bad = Path(tmp) / "bad.gds"
            draw(bad, **kwargs)
            refused = rescale(root, bad, dst, rec)
            assert refused.returncode != 0 and not dst.exists(), (name, refused)
        print("Off-grid streams refused with nothing written: one off-grid vertex; a path outline between grid lines")

        ok = rescale(root, src, dst, rec)
        assert ok.returncode == 0 and "identical" in ok.stdout, ok
        record = json.loads(rec.read_text())
        assert record["source"]["git"] is None and record["factor"] == round(dbu / 0.0005), record
        moved = pya.Layout()
        moved.read(str(dst))
        assert moved.dbu == dbu, moved.dbu
        assert rescale(root, "--check", dst, rec).returncode == 0
        print(f"On-grid stream rescaled to {dbu} um and proven identical; --check accepts it: {ok.stdout.strip()}")

        grown = Path(tmp) / "grown.gds"
        draw(grown, grown=True)
        other = rescale(root, grown, Path(tmp) / "other.gds", Path(tmp) / "other.json")
        assert other.returncode == 0, other
        proof = subprocess.run([*verify, str(src), str(Path(tmp) / "other.gds")], capture_output=True, text=True)
        assert proof.returncode == 1 and "differ" in proof.stderr, proof
        print("A rescaled stream that differs from its source by one database unit fails the proof")

        tampered = rescale(root, "--check", Path(tmp) / "other.gds", rec)
        assert tampered.returncode == 1 and "is not the stream" in tampered.stderr, tampered
        print("--check rejects a stream that is not the one the record binds")


if __name__ == "__main__":
    main()
