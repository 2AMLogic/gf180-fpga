"""The committed item7-stepb-20ns record, its timing check and its inputs (issue #407).

    python3 -I -m unittest discover -s measurements/item7-stepb-20ns

Standard library only: no PDK, klt or simulator. The #400 pieces this replay
reuses are tested in ../item7-stepb/test_evidence.py.
"""

import copy
import importlib.util
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("item7_stepb_20ns_replay", HERE / "replay.py")
replay = importlib.util.module_from_spec(spec)
spec.loader.exec_module(replay)
base = replay.base

GOOD = """\
TIMING: edges n=9 gap=20.000..20.000
TIMING: data n=9 after=0.100..0.100 before=19.900..19.900
TIMING: enable n=9 after=0.100..0.100 before=19.900..19.900
TIMING: reset n=9 after=0.100..0.100 before=19.900..19.900
TIMING: unused n=9 after=0.100..0.100 before=19.900..19.900
TIMING: cfg n=9 after=0.100..0.100 before=19.900..19.900
TIMING: flush n=9 after=0.100..0.100 before=19.900..19.900
TIMING: sample n=9 after=19.900..19.900 before=0.100..0.100"""


class TimingTest(unittest.TestCase):
    def test_requested_timing_passes(self):
        replay.measured_timing(GOOD.splitlines(), True)

    def test_other_timing_is_a_replay_error(self):
        for old, new in (
            ("gap=20.000..20.000", "gap=10.000..20.000"),
            ("gap=20.000..20.000", "gap=20.000..22.000"),
            ("enable n=9 after=0.100..0.100 before=19.900..19.900",
             "enable n=9 after=0.100..19.000 before=1.000..19.900"),
            ("TIMING: reset n=9 after=0.100..0.100 before=19.900..19.900\n", ""),
            ("sample n=9 after=19.900..19.900", "sample n=9 after=18.900..19.900"),
            ("cfg n=9", "cfg n=0"),
            ("TIMING: flush", "TIMING: data"),
            ("TIMING: flush n=9", "TIMING: flush"),
        ):
            with self.subTest(new=new):
                self.assertIn(old, GOOD)
                with self.assertRaises(base.ReplayError):
                    replay.measured_timing(GOOD.replace(old, new, 1).splitlines(), True)
        with self.assertRaises(base.ReplayError):
            replay.measured_timing([], True)


class InputTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for listing in ("measurements/item7-stepb/inputs.sha256", replay.LISTING):
            names = [s.split()[1] for s in (ROOT / listing).read_text().splitlines()]
            for name in [listing, *names]:
                (self.root / name).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / name, self.root / name)

    def test_committed_inputs_verify(self):
        replay.verify(self.root)
        base_spec = importlib.util.spec_from_file_location("item7_stepb", base.__file__)
        original = importlib.util.module_from_spec(base_spec)
        base_spec.loader.exec_module(original)
        original.verify(self.root)      # #400's own check, unpatched

    def test_modified_bench_settings_or_shared_input(self):
        for name in (replay.REQUEST["bench"], "measurements/item7-stepb-20ns/request.json",
                     base.gate.NETLIST):
            with self.subTest(name):
                path = self.root / name
                saved = path.read_bytes()
                path.write_bytes(saved + b"\n")
                with self.assertRaisesRegex(base.ReplayError, "modified"):
                    replay.verify(self.root)
                path.write_bytes(saved)


class RecordTest(unittest.TestCase):
    def setUp(self):
        self.record = json.loads((HERE / "run.json").read_text())

    def test_every_case_once_with_the_table_s_arguments(self):
        table = ROOT / replay.REQUEST["table"]
        cases = base.runner._expand_runs(json.loads(table.read_text()), table)
        runs = json.loads((ROOT / base.RECORD).read_text())["runs"]
        self.assertEqual([c["id"] for c in self.record["cases"]], [r["id"] for r in runs])
        self.assertEqual(len(runs), 21)
        for row, case in zip(self.record["cases"], cases, strict=True):
            self.assertEqual((row["id"], row["plusargs"]), (case["id"], case["plusargs"]))
            self.assertEqual(row["negative_control"]["substitutions"], case["negative_control"])

    def test_request_and_bench_are_the_pinned_ones(self):
        self.assertEqual(self.record["request"], replay.REQUEST)
        bench = (ROOT / replay.REQUEST["bench"]).read_bytes()
        self.assertEqual(self.record["bench_sha256"], base.sha256(bench))

    def test_legs_and_timed_reports(self):
        self.assertEqual(len(list((HERE / "reports").iterdir())), 21)
        for case in self.record["cases"]:
            with self.subTest(case["id"]):
                self.assertEqual(case["control"]["result"], "pass")
                self.assertEqual(case["negative_control"]["result"], "fail")
                self.assertRegex(case["negative_control"]["bench_verdict"], base.BEHAVIORAL)
                timed = case["timed"]
                self.assertNotEqual(timed["result"], "pass")    # annotation is partial
                report = json.loads((HERE / timed["report"]).read_text())
                env = report["environment"]
                self.assertEqual(env["plusargs"],
                                 case["plusargs"] + replay.REQUEST["timing_plusargs"])
                self.assertIs(env["sdf"]["annotated"], True)
                self.assertEqual(env["sdf"]["file"]["sha256"], self.record["sdf_sha256"])
                self.assertEqual({k: v["count"] for k, v in env["sdf"]["dropped"].items()},
                                 timed["annotation"]["dropped"])
                for leg in ("control", "timed", "negative_control"):
                    self.assertEqual(case[leg]["timing"]["edges"]["gap"], [20.0, 20.0])

    def test_localization_matches_the_record_and_the_graded_constraints(self):
        found = json.loads((HERE / "localization.json").read_text())
        timed = {c["id"]: c["timed"] for c in self.record["cases"]}
        for case, trace in found["simulated"].items():
            self.assertEqual(trace["baseline"], timed[case]["baseline"])
        graded = json.loads((ROOT / replay.REQUEST["sta_request"]).read_text())
        request = json.loads((HERE / "sta-propagated.request.json").read_text())
        self.assertIs(request["constraints"].pop("propagated_clock"), True)
        del graded["sdf"]
        self.assertEqual(request, graded)
        report = json.loads((HERE / "sta-propagated.report.json").read_text())
        worst = min(found["sta"]["propagated"]["all_outputs"].values())
        self.assertAlmostEqual(report["corners"][0]["worst_slack_ns"], worst, places=3)

    def test_compare_names_changed_verdicts_timing_and_bench(self):
        self.assertEqual(base.differences(self.record, copy.deepcopy(self.record)), [])
        first = self.record["cases"][0]["id"]
        other = copy.deepcopy(self.record)
        other["cases"][0]["timed"]["timing"]["data"]["n"] += 1
        self.assertEqual(base.differences(self.record, other), [first])
        other = copy.deepcopy(self.record)
        other["bench_sha256"] = "sha256:0"
        self.assertEqual(base.differences(self.record, other), ["bench_sha256"])
        del other["cases"][0]
        with self.assertRaisesRegex(base.ReplayError, "IDs"):
            base.differences(self.record, other)


if __name__ == "__main__":
    unittest.main()
