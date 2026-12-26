"""Exercise the exact rescale step (issue #358) with on-grid and off-grid streams.

An on-grid 0.0005 um stream is moved onto the PDK unit by layout/rescale.sh
and proven to be the same layout in micrometres; a stream with one off-grid
vertex, and one whose path outline falls between the coarser grid lines, are
refused with nothing written; a copy that does not match its source fails the
proof, and --check rejects a stream that is not the one the record binds.

In a throwaway repository (issue #366), a re-run must identify the caller's
source and retain a reachable commit holding it at the target path. --check
then re-derives and byte-compares the target. Cases include subdirectory
inputs, missing or stale records, and sources on merged side branches. A
shallow clone prefers a visible copy and can preserve the recorded commit
when its history is too short to verify it.

Run on the pinned klt interpreter (flow/klt.sh), as .github/workflows/signoff.yml does.
"""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import pya

WIDTH_OK, WIDTH_OFF_GRID = 4, 2
DST = "layout/dst.gds"
GIT = ["git", "-c", "init.defaultBranch=main", "-c", "user.name=rescale test",
       "-c", "user.email=rescale@example.invalid", "-c", "commit.gpgsign=false"]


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


def rescale(root, *args, cwd=None):
    return subprocess.run([str(root / "layout/rescale.sh"), *map(str, args)], cwd=cwd, capture_output=True, text=True)


def git(cwd, *args):
    return subprocess.run([*GIT, *args], cwd=cwd, check=True, capture_output=True, text=True).stdout.strip()


def rederived(repo, dst, rec):
    checked = rescale(repo, "--check", dst, rec)
    assert checked.returncode == 0 and "re-derived from" in checked.stdout and "byte-compared" in checked.stdout, checked


def landed(root, tmp, source):
    """The rescale step, copied into a throwaway repo with its target landed over its source.

    Returns the repo, its target path, its record path and the commit that holds the source.
    """
    repo = Path(tmp) / "repo"
    for rel in ("flow/klt.sh", "flow/pdk.json", "layout/rescale.sh", "layout/rescale.py"):
        (repo / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(root / rel, repo / rel)
    git(repo, "init", "-q")
    git(repo, "add", "-A")
    git(repo, "commit", "-q", "-m", "the rescale step")
    shutil.copy(source, repo / DST)
    git(repo, "add", "-A")
    git(repo, "commit", "-q", "-m", "the source stream")
    holds = git(repo, "rev-parse", "HEAD")
    dst, rec = repo / DST, repo / "layout/rec.json"
    first = rescale(repo, source, dst, rec)
    assert first.returncode == 0, first
    git(repo, "add", DST, "layout/rec.json")
    git(repo, "commit", "-q", "-m", "the target, and the record that binds it")
    return repo, dst, rec, holds


def check_relative_inputs(repo, src, other, holds):
    clone = repo.parent / "relative-input"
    git(repo, "clone", "-q", str(repo), str(clone))
    layout = clone / "layout"
    rec = layout / "rec.json"

    shutil.copy(src, layout / "input.gds")
    retained = rescale(clone, "input.gds", "dst.gds", "rec.json", cwd=layout)
    assert retained.returncode == 0, retained
    assert json.loads(rec.read_bytes())["source"]["git"] == {"commit": holds, "path": DST}, rec.read_text()
    rederived(clone, clone / DST, rec)

    shutil.copy(src, clone / "input.gds")
    shutil.copy(other, layout / "input.gds")
    changed = rescale(clone, "input.gds", "dst.gds", "rec.json", cwd=layout)
    assert changed.returncode == 0, changed
    source = json.loads(rec.read_bytes())["source"]
    assert source["sha256"] == hashlib.sha256(other.read_bytes()).hexdigest() and source["git"] is None, source
    print("Relative inputs use the caller's directory, including when the repo root holds a different stream")


def check_shallow_history(repo, src, holds):
    # Land the source independently on release, then import main's target and record.
    git(repo, "switch", "-q", "-c", "release-copy", f"{holds}^")
    shutil.copy(src, repo / DST)
    git(repo, "add", DST)
    git(repo, "commit", "-q", "-m", "release copy of the source")
    release_source = git(repo, "rev-parse", "HEAD")
    git(repo, "checkout", "main", "--", DST, "layout/rec.json")
    git(repo, "commit", "-q", "-m", "import the target and record from main")
    shallow = repo.parent / "shallow-release"
    git(repo, "clone", "-q", "--branch", "release-copy", "--depth", "2", repo.as_uri(), str(shallow))
    git(repo, "switch", "-q", "main")

    dst, rec = shallow / DST, shallow / "layout/rec.json"
    assert json.loads(rec.read_bytes())["source"]["git"] == {"commit": holds, "path": DST}
    assert git(shallow, "rev-parse", "HEAD^") == release_source
    assert subprocess.run([*GIT, "cat-file", "-e", holds], cwd=shallow, capture_output=True).returncode != 0
    rerun = rescale(shallow, src, dst, rec)
    assert rerun.returncode == 0, rerun
    assert json.loads(rec.read_bytes())["source"]["git"] == {"commit": release_source, "path": DST}, rec.read_text()
    rederived(shallow, dst, rec)
    print("A shallow release clone re-derives from its own parent when the recorded main commit is absent")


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

        repo, dst, rec, holds = landed(root, tmp, src)
        first = rec.read_bytes()
        record = json.loads(first)
        assert record["source"]["git"] == {"commit": holds, "path": DST}, record
        again = rescale(repo, src, dst, rec)
        assert again.returncode == 0 and rec.read_bytes() == first, (again, rec.read_text())
        checked = rescale(repo, "--check", dst, rec)
        assert checked.returncode == 0 and "match" in checked.stdout, checked
        print(f"A re-run after the landing keeps source.git ({holds[:7]}), writes the first record byte for byte; --check: {checked.stdout.strip()}")

        shallow = Path(tmp) / "shallow"
        git(tmp, "clone", "-q", "--depth", "1", repo.as_uri(), str(shallow))
        assert subprocess.run([*GIT, "cat-file", "-e", f"{holds}^{{commit}}"], cwd=shallow, capture_output=True).returncode != 0
        shallow_rec = shallow / "layout/rec.json"
        cloned = rescale(shallow, src, shallow / DST, shallow_rec)
        assert cloned.returncode == 0 and json.loads(shallow_rec.read_text())["source"]["git"] == record["source"]["git"], cloned
        print("A re-run in a shallow clone, which lacks that commit, keeps the record's source.git")

        check_relative_inputs(repo, src, grown, holds)
        check_shallow_history(repo, src, holds)

        for name, lost in (("lost", None), ("mislaid", {"commit": git(repo, "rev-parse", f"{holds}^"), "path": DST})):
            rec.write_text(json.dumps({**record, "source": {**record["source"], "git": lost}}))
            recovered = rescale(repo, src, dst, rec)
            assert recovered.returncode == 0 and json.loads(rec.read_text())["source"]["git"] == record["source"]["git"], (name, recovered)
        print("A record that lost or mislaid source.git has it recovered from the path's history")

        absent = {"commit": "0" * 40, "path": DST}
        rec.write_text(json.dumps({**record, "source": {**record["source"], "git": absent}}))
        repaired = rescale(repo, src, dst, rec)
        assert repaired.returncode == 0 and rec.read_bytes() == first, (repaired, rec.read_text())
        rederived(repo, dst, rec)
        print("A full clone replaces a recorded commit it does not hold with the reachable one")

        # A release branch carries the target and record, but not the commit that holds the source.
        git(repo, "checkout", "-q", "-b", "release", f"{holds}^")
        git(repo, "checkout", "-q", "main", "--", DST, "layout/rec.json")
        git(repo, "commit", "-q", "-m", "the target and record, without their history")
        single = Path(tmp) / "single"
        git(tmp, "clone", "-q", "--single-branch", "--branch", "release", repo.as_uri(), str(single))
        for name, clone in (("the object is present on another branch", repo), ("single-branch clone", single)):
            dst_there, rec_there = clone / DST, clone / "layout/rec.json"
            unreachable = rescale(clone, src, dst_there, rec_there)
            assert unreachable.returncode == 0, (name, unreachable)
            assert json.loads(rec_there.read_text())["source"]["git"] is None, (name, rec_there.read_text())
            assert rescale(clone, "--check", dst_there, rec_there).returncode == 0, name
        git(repo, "checkout", "-q", "-f", "main")
        print("A recorded commit that is not reachable from HEAD is dropped, with the object present or absent")

        # The source exists only on a side branch whose merge leaves the path as it was.
        git(repo, "checkout", "-q", "-b", "side")
        shutil.copy(grown, dst)
        git(repo, "commit", "-q", "-a", "-m", "a second source")
        second = git(repo, "rev-parse", "HEAD")
        git(repo, "checkout", "-q", "main", "--", DST)
        git(repo, "commit", "-q", "-m", "restore the target")
        git(repo, "checkout", "-q", "main")
        git(repo, "merge", "-q", "--no-ff", "-m", "merge the side branch", "side")
        merged = rescale(repo, grown, dst, rec)
        assert merged.returncode == 0, merged
        assert json.loads(rec.read_text())["source"]["git"] == {"commit": second, "path": DST}, rec.read_text()
        rederived(repo, dst, rec)
        print("A source held only on a merged side branch is found, and --check re-derives from it")

        draw(grown, odd_vertex=False, grown=True, path_width=8)
        other = rescale(repo, grown, dst, rec)
        assert other.returncode == 0 and json.loads(rec.read_text())["source"]["git"] is None, other
        print("A source no commit retains gets source.git null, whatever the record held for another stream")


if __name__ == "__main__":
    main()
