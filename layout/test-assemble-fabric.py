"""Exercise failed generation and replay with crossed GDS pin labels."""
import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

import pya


def main():
    script = Path(__file__).resolve().with_name("assemble-fabric.py")
    root = script.parent.parent
    with tempfile.TemporaryDirectory() as tmp:
        tile = Path(tmp) / "tile.gds"
        fabric = Path(tmp) / "fabric.gds"
        record = Path(tmp) / "record.json"
        rebuilt = Path(tmp) / "rebuilt.gds"

        layout = pya.Layout()
        layout.read(str(root / "layout/logic_tile_routed.gds"))
        swap = {"e_out[0]": "e_out[1]", "e_out[1]": "e_out[0]"}
        labels = []
        for shape in layout.top_cell().shapes(layout.layer(42, 10)).each():
            if shape.is_text() and shape.text_string in swap:
                labels.append(shape.text_string)
                shape.text_string = swap[shape.text_string]
        assert sorted(labels) == sorted(swap), labels
        layout.write(str(tile))

        args = [str(root), str(tile), str(fabric), str(record)]
        expected = "28/32 seam pairs connected, 4 unexpected conductors; fail"
        good_stream = (root / "layout/fabric_2x2.gds").read_bytes()
        good_record = (root / "layout/records/fabric-2x2.json").read_bytes()
        fabric.write_bytes(good_stream)
        record.write_bytes(good_record)
        generate = subprocess.run([sys.executable, "-I", script, *args], capture_output=True, text=True)
        assert generate.returncode == 1 and expected in generate.stderr, generate
        assert fabric.read_bytes() == good_stream
        assert record.read_bytes() == good_record

        # Recreate the matching, failed artifacts that the former writer could publish.
        assembly = runpy.run_path(str(script))
        assembly["build"](str(root), str(tile), str(fabric))
        failed = assembly["assembly_record"](str(root), str(tile), str(fabric), str(fabric))
        record.write_text(json.dumps(failed, indent=2) + "\n")
        check = subprocess.run(
            [sys.executable, "-I", script, "--check", *args, rebuilt], capture_output=True, text=True
        )
        assert rebuilt.read_bytes() == fabric.read_bytes()
        assert failed["connectivity"]["status"] == "fail"
        assert check.returncode == 1 and expected in check.stderr, check
        print(f"Crossed GDS labels rejected by generation and replay: {expected}")


if __name__ == "__main__":
    main()
