# flow/pdk-check/ — the PDK-dependent checks on the batch fleet

One harness, `run-fleet.sh`, runs every check in this repository that needs
the PDK, OpenROAD or yosys, and records what happened: each command's real
exit status, the smoke stage codes, the tool versions, the PDK provenance and
what the run rewrote in the checkout. It exists because PR #61 single-sourced
the klayout-tools pin (`klt_spec` in `flow/pdk.json`, through `flow/klt.sh`)
and the checks that exercise it could not be run where that PR was built
(issue #62). The operator's ruling of 2026-12-06: they run as a `repo-script`
job on the batch fleet's heavy image, never on a dispatch worker.

## What runs

| Step | Command | Kind |
| --- | --- | --- |
| `pdk`, `pdk-verify` | `flow/setup-pdk.sh`, then `--verify` | setup |
| `run-par` | `layout/run-par.sh --check` | required |
| `run-lvs` | `layout/run-lvs.sh --check` | required |
| `run-synth-check` | `flow/tile/run-synth.sh --check` | informational |
| `smoke` | `flow/smoke/run-smoke.sh` | required (its four stage codes are read too) |
| `synth` | `flow/tile/run-synth.sh` | required |
| `python3-tk-install` | `apt-get install python3-tk`, only when `import tkinter` fails | setup |
| `fabulous` | `flow/tile/run-fabulous.sh` (the script has no `--check` mode) | required |

Until #293 retired the standalone abutment check (2026-12-07) the harness
also ran `abutment-step`, the step after place-and-route in
`layout/run-par.sh`, as a required check. The three records committed below
predate that and still carry the step and its `abutment.json`.

A failed check does not stop the rest. A failed `run-lvs` gets one diagnostic,
`run-lvs-recheck`, which re-checks the record under the klt version it was
made with. A failed `fabulous` run gets none: `run-fabulous.sh` runs the
generator once and, when it fails, prints the generator's own exit status and
the last 60 lines of its output, which `logs/fabulous.txt` keeps. Until #315
retired it, the harness also ran `fabulous-diagnostic`, a second generator
attempt made to recover that output, outside the wrapper's vendored-input
guard; `rs-20261207T004245Z-ba01605b` predates the change and still carries
the row and its log. The job exits non-zero when a required check failed, a
setup step failed, or a check was skipped. `test-run-fleet.sh` covers the
harness against stubs (CI `flow-scripts` job): no PDK, no network, no root.

## How the job gets its tools

- **PDK**: `flow/setup-pdk.sh`, this repository's installer, into a run-local
  root outside the checkout, exported as `PDK_ROOT` so every consumer verifies
  it. The heavy image bakes no PDK (`ami-08688417b66e0c74d` predates the
  working set), and the root `flow/pdk-root.sh` demands carries all four
  gf180mcu variants. ciel 2.6.1 downloads the pinned open_pdks revision in
  about ten seconds.
- **klt**: never the image's. `flow/klt.sh` resolves `klt_spec` (0.9.2) with
  `klayout_spec` (0.30.12) through `uvx`.
- **uv and ciel**: `requirements-fleet.txt`, installed by the repo-script
  runner into the job venv. The heavy image ships neither, and `flow/klt.sh`
  and `run-fabulous.sh` both call `uvx`.
- **tkinter**: FABulous 2.2.0 imports it at module load and the heavy image
  ships none, so the harness installs `python3-tk` on the throwaway instance
  and records that it did (2AMLogic/2am#9363 asks for it to be baked).

## Submitting

Start from a clean checkout at the commit to test. The harness exits 2 before
running any checks if Git finds staged, unstaged, or untracked changes outside
`flow/pdk-check/records/`. It prints the paths so you can identify which files
would otherwise be attributed to the run.

```bash
submit=<checkout of 2AMLogic/2am>/infra/aws/repo-script-submit.py
commit="$(git rev-parse HEAD)"
group="rs-$(date -u +%Y%m%dT%H%M%SZ)-${commit:0:8}"
python3 "$submit" --source-dir "$PWD" --commit "$commit" \
  --repo 2AMLogic/gf180-fpga --issue 62 \
  --script flow/pdk-check/run-fleet.sh \
  --requirements flow/pdk-check/requirements-fleet.txt \
  --output "flow/pdk-check/records/$group" --group "$group" \
  --image-profile heavy --timeout 1800 --wait-for-capacity 600 --no-wait \
  --out "/tmp/pdk-check/$group"
python3 "$submit" --collect "$group" --out "/tmp/pdk-check/$group"
```

`--group` is passed explicitly because the harness derives its records
directory from the job id and the declared `--output` has to name the same
directory. Use a fresh group for each attempt. If its records directory
already exists, the harness exits 2 before running any checks.
`--wait-for-capacity 600` is required on a fleet worker; the
shared Spot vCPU budget kept two submits of the run below from launching
(224 of 224 vCPU in use) before the third launched, and a submit that does
not launch costs nothing. The harness also
runs unchanged on any host that has the tools, writing its records next to
the committed ones.

## Records

Each `records/<group>/` is one job, flattened from what `--collect` returns:
the declared output (`results.json`, `image.json`, `logs/`, `regenerated/` —
copies of every file the run rewrote — `tree-status.txt`, `tree.patch`; the
records committed here also carry `abutment.json`, from the retired
`abutment-step`), then the envelope `run.json`, `status.json`, `group.json` and
the harness log as `harness-log.txt` (`*.log` is git-ignored). For the run of
record, `job.json` and `spec.json` are what the submitter staged. The runner
itself is not copied; `run.json` carries its sha256.

| Job | Harness commit | Records |
| --- | --- | --- |
| `rs-20261207T012645Z-a8e5e578` | `a8e5e578` (this PR) | run of record |
| `rs-20261207T004245Z-ba01605b` | `ba01605b`, never pushed | first pass with the LVS recheck and the FABulous diagnostic; #290 cites its logs |
| `rs-20261207T003647Z-5e126dbb` | `5e126dbb`, never pushed | first pass |

The two first passes ran a predecessor of this harness from commits that
were never pushed; their records are as collected from the job bucket and
are kept because #290 cites them. A fourth job, `rs-20261207T012029Z-ea81042f`
(harness `ea81042`), gave the same verdict as the run of record and is not
committed; it differs only in the whitespace of recorded commands and in
copying two records the run had left alone.

## Result (2026-12-07, `main` @ `5f0d851`)

Run of record `rs-20261207T012645Z-a8e5e578-s00`: heavy image
`ami-08688417b66e0c74d` (`eda-batch-runner-heavy-20261111-82dfbbbf638f`,
pin digest `82dfbbbf…`) on an m7i.4xlarge Spot instance in us-east-1d, 93 s
of script time. The job commit is `5f0d851` plus the two commits that add
this directory and its CI step; nothing under test differs from `main`.

| Check | Exit | Result |
| --- | --- | --- |
| `layout/run-par.sh --check` | 0 | `status: match`; input and deck hashes hold under klt 0.9.2 |
| `layout/run-lvs.sh --check` | **3** | `status: drifted`: `provenance.deck.content_hash` and `klt_version` (0.9.0 recorded, 0.9.2 pinned); layout and reference hashes hold. Under klt 0.9.0 the same record reads `match` (`logs/run-lvs-recheck.txt`) |
| `flow/smoke/run-smoke.sh` | 0 | `mcu7t5v0` and `mcu9t5v0`: `synthesize exit=0`, `place-and-route exit=0` for both; provenance scan clean |
| `flow/tile/run-synth.sh` | 0 | provenance scan clean |
| `flow/tile/run-synth.sh --check` | 3 | informational: the committed netlist is "stale" because its `Generated by Yosys` banner names 0.67+post and the image runs 0.68; every other byte is identical (`tree.patch`) |
| `flow/tile/run-fabulous.sh` | 0 | after `python3-tk` was installed in-job; no vendored file changed; provenance scan clean |
| abutment step | 0 | both seams `pass`; `klt` and python from `klt_bin_dir()` (`klt 0.9.2`) while the image's `klt` on `PATH` is 0.9.0; the record is byte-identical to `layout/records/abutment.json` |

Tools: klt 0.9.2 with KLayout 0.30.12 (both the pin), yosys 0.68+
(a5af9d690), OpenROAD `26Q4-1310-g98c6045c72`, ciel 2.6.1, open_pdks
`f6eeac7…`, FABulous 2.2.0, Python 3.12.3.

**One of the five checks fails on `main`, and it is not PR #61's doing.**
`layout/records/lvs.json` was recorded with klt 0.9.0 and #102 moved the pin
to 0.9.2 without regenerating it, so the documented check exits 3 on any host
at the pin. That is #290, which regenerates the record. The single-sourced pin
itself is exercised where it matters: every check ran klt 0.9.2 read from
`flow/pdk.json`, and the abutment step used that environment's python and
`klt` rather than the image's.

Two things the run shows about the fleet image, both recorded rather than
worked around silently: it ships no `python3-tk` (2AMLogic/2am#9363), and its
yosys banner makes `run-synth.sh --check` report a stale netlist whose body
is unchanged.

## Spend

Four paid launches, all m7i.4xlarge Spot; harness `elapsed_seconds` times the
AZ's spot price at 2026-12-07T00:00Z (`ec2 describe-spot-price-history`).

| Job | AZ | Seconds | $/h | Cost |
| --- | --- | --- | --- | --- |
| `rs-20261207T003647Z-5e126dbb-s00` | us-east-1d | 116 | 0.3472 | $0.0112 |
| `rs-20261207T004245Z-ba01605b-s00` | us-east-1b | 114 | 0.3422 | $0.0108 |
| `rs-20261207T012029Z-ea81042f-s00` | us-east-1d | 137 | 0.3472 | $0.0132 |
| `rs-20261207T012645Z-a8e5e578-s00` | us-east-1d | 115 | 0.3472 | $0.0111 |

482 instance-seconds, about **$0.05** in total.
