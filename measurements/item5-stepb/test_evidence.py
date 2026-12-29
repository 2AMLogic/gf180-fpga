"""Exercise the timing evidence check with mismatched replay inputs."""
import gzip
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


SOURCE = Path(__file__).resolve().parent.parent


class EvidenceTest(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.measurements = Path(scratch.name) / "measurements"
        flow = self.measurements.parent / "flow"
        flow.mkdir()
        shutil.copyfile(SOURCE.parent / "flow/pdk.json", flow / "pdk.json")
        for name in ("item5-stepa", "item5-stepb"):
            shutil.copytree(SOURCE / name, self.measurements / name)
        graded = self.measurements / "item5-24um"
        graded.mkdir()
        shutil.copyfile(SOURCE / "item5-24um/sta-lef-only.request.json",
                        graded / "sta-lef-only.request.json")
        shutil.copyfile(SOURCE / "check_spef_annotation.py",
                        self.measurements / "check_spef_annotation.py")
        (self.measurements.parent / "rtl").symlink_to(SOURCE.parent / "rtl")

    def assert_rejected(self, diagnostic):
        result = subprocess.run(
            [sys.executable, "-I", str(self.measurements / "item5-stepb/summarize.py"), "--check"],
            capture_output=True, text=True, check=False,
        )
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn(diagnostic, result.stderr)

    def test_swapped_extraction_reports(self):
        for step, first, second in (
            ("item5-stepa", "9t-380-control", "9t-380-nodly"),
            ("item5-stepb", "7t-212x30", "9t-228x28"),
        ):
            with self.subTest(step=step):
                reports = self.measurements / step / "reports"
                target = reports / first / "extract.report.json.gz"
                shutil.copyfile(reports / second / target.name, target)
                self.assert_rejected(f"{first}: extraction report SPEF digest differs")
                shutil.copyfile(SOURCE / step / "reports" / first / target.name, target)

    def test_repair_settings(self):
        request = self.measurements / "item5-stepb/requests/par-7t-212x30.request.json"
        original = request.read_text()
        for field, value in (
            ("seed", 1),
            ("clock_period_ns", 19.0),
            ("setup_margin_ns", None),
            ("hold_margin_ns", 0.25),
        ):
            with self.subTest(field=field):
                data = json.loads(original)
                if field == "seed":
                    data[field] = value
                elif value is None:
                    del data["constraints"][field]
                else:
                    data["constraints"][field] = value
                request.write_text(json.dumps(data))
                self.assert_rejected(f"7t-212x30: P&R request {field}")

    def test_full_extraction_report(self):
        report = self.measurements / "item5-stepb/reports/7t-212x30/extract.report.json.gz"
        with gzip.open(report, "rt") as stream:
            data = json.load(stream)
        data["parasitics"]["report_shape"] = "full"
        with gzip.open(report, "wt") as stream:
            json.dump(data, stream)
        self.assert_rejected("7t-212x30: extraction report must use the slim parasitics shape")

    def test_tns_at_passing_corner(self):
        report = self.measurements / "item5-stepb/reports/9t-228x28/sta-spef.report.json"
        data = json.loads(report.read_text())
        data["corners"][0]["total_negative_hold_slack_ns"] = -0.001
        report.write_text(json.dumps(data))
        self.assert_rejected("inconsistent hold TNS")

    def test_unrelated_launch_netlist_change(self):
        sized = self.measurements / "item5-stepb/work/9t/logic_tile_routed_3stage_launch2.v"
        sized.write_text(sized.read_text().replace(".D(lut_in[2])", ".D(lut_in[1])", 1))
        self.assert_rejected("launch sizing changed other cells or connectivity")

    def test_ungraded_trial(self):
        reqs = self.measurements / "item5-stepb/requests"
        shutil.copyfile(reqs / "par-9t-228x28.request.json", reqs / "par-9t-388-extra.request.json")
        self.assert_rejected("repair trial inventory differs")
