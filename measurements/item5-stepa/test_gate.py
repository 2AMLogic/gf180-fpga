"""Regression cases for the ADR-0007 §2.2 decision on Step A records."""
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

import summarize


class StepBGateTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.run = "fixture"
        self.directory = self.base / "reports" / self.run
        (self.directory / "anatomy").mkdir(parents=True)
        self.source = summarize.HERE / "reports" / summarize.SELECTED
        # The selected LEF-only data has four failing LUT endpoints and no other
        # failures. Use that known qualifying shape for both modes of this fixture.
        for mode, filename in (("lef", "sta-lef-only.report.json"), ("spef", "sta-spef.report.json")):
            shutil.copyfile(self.source / "sta-lef-only.report.json", self.directory / filename)
            for corner in summarize.SETUP_CORNERS:
                shutil.copyfile(self.source / f"anatomy/stages-{corner}-lef.txt",
                                self.directory / f"anatomy/stages-{corner}-{mode}.txt")

    def assertRejected(self, diagnostic):
        met, reasons = summarize.gate(self.base, self.run)
        self.assertFalse(met)
        self.assertIn(diagnostic, " ".join(reasons))

    def test_isolated_lut_failure_qualifies(self):
        self.assertEqual(summarize.gate(self.base, self.run), (True, []))

    def test_both_reports_require_the_exact_corner_set(self):
        for filename in ("sta-lef-only.report.json", "sta-spef.report.json"):
            path = self.directory / filename
            original = path.read_text()
            for change in ("drop", "duplicate", "replace", "extra"):
                with self.subTest(report=filename, change=change):
                    report = json.loads(original)
                    corners = report["corners"]
                    if change == "drop":
                        corners.pop()
                    elif change == "duplicate":
                        corners[-1] = corners[0]
                    elif change == "replace":
                        corners[-1]["corner"] = "ungraded"
                    else:
                        corners.append(corners[0])
                    path.write_text(json.dumps(report))
                    self.assertRejected("15 distinct pre-registered corners")
            path.write_text(original)

    def test_hold_constraints_and_setup_counts_in_each_report(self):
        for filename in ("sta-lef-only.report.json", "sta-spef.report.json"):
            path = self.directory / filename
            original = path.read_text()
            for changes, reason in (
                ({"worst_hold_slack_ns": -0.5}, "hold -0.5000 ns"),
                ({"hold_violation_count": 1}, "violating endpoint"),
                ({"timing_status": "unconstrained"}, "incomplete timing constraints"),
                ({"constraint_completeness": {"status": "partial"}}, "incomplete timing constraints"),
                ({"worst_slack_ns": -0.1}, "setup slack and violation count inconsistent"),
            ):
                with self.subTest(report=filename, changes=changes):
                    report = json.loads(original)
                    report["corners"][0].update(changes)
                    path.write_text(json.dumps(report))
                    self.assertRejected(reason)
            path.write_text(original)

    def test_real_non_lut_failure_and_failed_stage_queries(self):
        corner = summarize.STEPB_GATE_CORNER
        path = self.directory / f"anatomy/stages-{corner}-spef.txt"
        original = (self.source / f"anatomy/{path.name}").read_text()
        shutil.copyfile(self.source / "sta-spef.report.json", self.directory / "sta-spef.report.json")
        path.write_text(original)
        self.assertRejected("`output` 3 violating endpoint(s)")
        start = original.index("--- output: endpoints with setup slack <= 0 ---\n")
        start = original.index("\n", start) + 1
        end = original.index("--- output: worst hold path ---", start)
        for listing, reason in (
            ("ERROR report_checks failed\n", "failed stage query"),
            ("No paths found.\n", "worst setup path disagrees"),
            ("", "incomplete endpoint listing"),
        ):
            with self.subTest(listing=listing):
                path.write_text(original[:start] + listing + original[end:])
                self.assertRejected(reason)

    def test_each_violating_endpoint_must_be_attributed(self):
        path = self.directory / "sta-spef.report.json"
        report = json.loads(path.read_text())
        corner = summarize.corners(report)[summarize.STEPB_GATE_CORNER]
        corner["setup_violation_count"] += 1
        path.write_text(json.dumps(report))
        self.assertRejected("account for 4 of 5")
        (self.directory / f"anatomy/stages-{summarize.STEPB_GATE_CORNER}-spef.txt").unlink()
        self.assertRejected("without a stage report")

    def test_overlapping_lut_and_cfg_endpoints_count_once(self):
        # Both path families terminate at the same four BEL D pins.
        path = self.directory / f"anatomy/stages-{summarize.STEPB_GATE_CORNER}-spef.txt"
        text = path.read_text()
        start, end = text.index("===KLT_STAGE_BEGIN lut==="), text.index("===KLT_STAGE_BEGIN lut-cfg===")
        cfg_end = text.index("===KLT_STAGE_BEGIN output===")
        path.write_text(text[:end] + text[start:end].replace("lut", "lut-cfg") + text[cfg_end:])
        self.assertEqual(summarize.gate(self.base, self.run), (True, []))

    def test_whole_tile_passing_spef_does_not_qualify(self):
        path = self.directory / "sta-spef.report.json"
        report = json.loads(path.read_text())
        for corner in summarize.SETUP_CORNERS:
            summarize.corners(report)[corner].update(worst_slack_ns=1.0, setup_violation_count=0)
            (self.directory / f"anatomy/stages-{corner}-spef.txt").unlink()
        path.write_text(json.dumps(report))
        self.assertRejected("no demonstrated SPEF LUT setup failure")


class SelectedTimingTest(unittest.TestCase):
    def test_stage_minimum_can_be_at_any_graded_corner(self):
        source = summarize.HERE / "reports" / summarize.SELECTED
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            for filename in ("sta-lef-only.report.json", "sta-spef.report.json"):
                shutil.copyfile(source / filename, directory / filename)
            anatomy = directory / "anatomy"
            anatomy.mkdir()
            for path in (source / "anatomy").glob("stages-*-spef.txt"):
                shutil.copyfile(path, anatomy / path.name)

            # Move only the cfg-to-LUT hold minimum to a typical corner.
            corner = "tt_025C_3v30"
            path = anatomy / f"stages-{corner}-spef.txt"
            prefix, marker, tail = path.read_text().partition("--- lut-cfg: worst hold path ---")
            hold, end, suffix = tail.partition("===KLT_STAGE_END lut-cfg===")
            hold, replacements = re.subn(r"\d+\.\d+ +slack \(MET\)", "0.000123   slack (MET)", hold)
            self.assertEqual(replacements, 1)
            path.write_text(prefix + marker + hold + end + suffix)
            row = next(line for line in summarize.selected_timing(directory) if line.startswith("| `lut-cfg`"))
            self.assertIn(f"| +0.000123 | `{corner}`", row)
            path.unlink()
            with self.assertRaises(FileNotFoundError):
                summarize.selected_timing(directory)
