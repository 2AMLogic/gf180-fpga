# verification

`common/` holds stamped copies of the bitstream-level testbenches and committed
bitstream fixtures from `sky130-fpga`, listed with commit and sha256 in
`../reuse.lock.json`. Do not edit them.

Icarus Verilog testbench harness with two modes: cocotb (`smoke/` and its
negative control) and plain Verilog (`--vvp`), which runs the stamped
self-checking benches in `common/` (see "Stamped benches" below). Shape follows `2AMLogic/gf180-tmds-tx` `verification/tmds_encoder/`.

## Cold start (fresh clone)

```sh
python3 -m venv .venv && . .venv/bin/activate
pip install -r verification/requirements.txt
python3 verification/runner.py verification/smoke   # smoke + negative control
verification/lint_rtl.sh                            # RTL lint
```

`pnpm check:ci` (Loom's build gate) runs both of these; `pnpm test` / `pnpm lint` run
each half. It needs the same prerequisites and the venv above on `PATH`.

Prerequisites on `PATH`: Icarus Verilog (`iverilog`), Verilator (lint only).
The runner exits 0 only if the good DUT passes **and** the negative control
fails. A missing simulator is an error (exit 2), never a pass.

## Stamped benches (T1 item 9)

```sh
python3 -I verification/runner.py --vvp verification/item9/benches.json
python3 -I verification/item9/inventory.py --check
```

No cocotb needed, only `iverilog`/`vvp`. `item9/benches.json` is the single
table of benches, DUT sources and plusargs; the runner, CI and
`item9/INVENTORY.md` all read it. A run passes only if `vvp` exits 0, prints a
`PASS:` line and no line starting `FAIL`/`ERROR`; a bench that ends without a
verdict counts as a failure. Entries with a `negative_control` are re-run
against a deliberately broken DUT kept in `item9/negative_control/` (outside
`common/`) and must fail at simulation: a control that fails to compile
counts as a failure of the run, not as caught. A table with no entries, or
with an entry whose `cases_from` index holds no cases, is an error (exit 2)
before any simulation: a verdict over zero runs is never reported as a pass
(`verification/test-runner-cli.sh` covers both). Results (per run, plus excluded benches with reasons)
go to `item9/sim_build/result.json`.

Benches whose inputs are not in the stamp are listed as `not runnable: input
missing` rather than run with hand-written inputs; see `item9/INVENTORY.md`.
The item-9 attestation (`signoff/item9-inventory.json` ->
`signoff/item9-testbenches.json`) is regenerated with
`klt signoff --attest 9 --inventory verification/signoff/item9-inventory.json -o verification/signoff/item9-testbenches.json`
and `--check`ed in CI.

## Pinned toolchain

| Tool | Version | Where pinned |
|---|---|---|
| cocotb | 2.0.1 | `requirements.txt` |
| Icarus Verilog | 13.0 | CI builds this version (`.github/actions/setup-icarus/action.yml`, shared by both CI jobs); host-verified |
| Verilator | 5.050 (lint) | host-verified; installed only by the `rtl-lint` CI job for `lint_rtl.sh` |

cocotb 2.0.1 was run against Icarus 13.0 and Python 3.12.3 and works with
this harness. Every run writes `<test_dir>/sim_build/result.json` with
per-test pass/fail for each leg, the seed (`--seed N` reproduces it), the
cocotb/Icarus/Python versions that actually ran, and the commit.

## Test directory convention

```
<test_dir>/test_NAME.py                    cocotb module
<test_dir>/NAME.v                          good DUT (toplevel NAME)
<test_dir>/negative_control/NAME_broken.v  broken DUT, same toplevel
```

`smoke/` is the reference instance. The negative control must be a DUT that
the tests are *expected to fail on*; never fix it.

Vendored benches are wired through the `--vvp` table; see `item9/benches.json` and `common/README.md`.

## Fabric assembly bench (spec row 7, issue #254)

```sh
verification/fabric/run.sh        # bench + negative control, refreshes fabric/records/
python3 -I verification/runner.py --vvp verification/fabric/benches.json
```

`fabric/tb_fabric_2x2_bitstream.v` exercises the 2×2 demonstration fabric at
RTL using four `logic_tile_routed` tiles wired as their pads abut in the GDS.
In the stamped wrapper, facing edges connect, for example, `E1BEG → W1END`.
FABulous `LOGIC4.csv` names the receiving endpoint `E1END` and uses the
same-direction END for each of the four directions. The bench exercises the
physical endpoint map in `rtl/fabric_2x2.v` using a per-tile
158-bit configuration composed from the stamped single-tile bit layout
(`common/bitstream/logic4_configmem.map`) and the stamped matrix select codes.
It drives known patterns from fabric boundary inputs across every internal seam
to boundary outputs — both directions on all four seams, two-seam corner
routes, a three-seam route through all four tiles, and two registered routes
(a registered BEL output crossing a seam; a clock enable crossing a seam) —
and requires every boundary output off a route to stay 0. The bench prints one
`CFG:`/`PATH:` pair per route (the four tile configurations in hex, the route,
its expectation) and a final `PASS:`/`FAIL:` verdict.

`fabric/benches.json` is its `--vvp` table. Its negative control swaps
`rtl/fabric_2x2.v` for `fabric/negative_control/fabric_2x2_broken.v`, the same
fabric with tracks 0 and 1 crossed at one seam; that run must FAIL at
simulation (it fails on its first vector). `fabric/records/` holds the
committed evidence: `bitstream-2x2.result.json` (runner verdict, tools, the
`HEAD` the replay ran on) and `bitstream-2x2.paths.txt` (the transcript).
CI runs the table in `verification.yml`. No cocotb, no PDK, no FABulous: the
assembly configurations are hand-composed, not nextpnr-mapped (see
`layout/README.md`, "Bitstream evidence on the assembly", for what that
leaves unverified).

## RTL lint

`lint_rtl.sh [dir]` runs `verilator --lint-only -Wall` over every `.v`/`.sv`
under `rtl/` (or `dir`), except the vendored stamped copies in `rtl/common/`
(ADR-0002: not lint-gated; they are guarded by `spec/check_reuse_lock.py`, run in CI by the `reuse-lock` job of
`verification.yml` with a negative control that perturbs a copy). A
repo-owned module that instantiates a stamped tile module (`rtl/fabric_2x2.v`)
resolves it from `rtl/common/rtl` as a Verilator library directory (`-y`), for
resolution only: the library files are not lint inputs.
It passes vacuously, with a printed note, while there is no other HDL, so it gates
the first RTL PR authored here.
