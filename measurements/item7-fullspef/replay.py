"""Run the item 7 replay on this directory's fully annotated SDF (issue #351).

The cases, controls and verdicts are ../item7/replay.py, unchanged; only the
directory it reads the STA request and report from differs.
"""

import importlib.util
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location(
    "item7_replay", HERE.parent / "item7" / "replay.py"
)
item7 = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(item7)
item7.HERE = HERE


if __name__ == "__main__":
    executable, output, sdf_name = sys.argv[1:]
    out = Path(output)
    rc = item7.main(executable, out, out / "work" / sdf_name)
    # run.json also names the layout and parasitics behind the SDF.
    record = json.loads((out / "run.json").read_text())
    request = json.loads((HERE / "sta.request.json").read_text())
    for key in ("def", "spef"):
        record[key + "_sha256"] = item7.digest((HERE / request[key]).resolve())
    item7.write_json(out / "run.json", record)
    sys.exit(rc)
