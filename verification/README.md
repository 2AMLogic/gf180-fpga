# verification

`common/` holds stamped copies of the bitstream-level testbenches and committed
bitstream fixtures from `sky130-fpga`, listed with commit and sha256 in
`../reuse.lock.json`. Do not edit them.

Icarus Verilog testbench harness: `verification/runner.py --vvp TABLE` runs the
stamped self-checking plain-Verilog benches in `common/` (see "Stamped benches"
below), each with its negative control. Shape follows `2AMLogic/gf180-tmds-tx` `verification/tmds_encoder/`.

## Cold start (fresh clone)

```sh
python3 -I verification/runner.py --vvp verification/item9/benches.json   # stamped benches + negative controls
verification/lint_rtl.sh                                                   # RTL lint
```

`pnpm check:ci` (`package.json`) is a local shortcut: it runs `pnpm test`,
`pnpm lint` and `manifests/run-signoff.sh --check` in that order, where
`pnpm test` and `pnpm lint` are the two commands above. CI is the gate and
calls the checks directly, not these scripts. The signoff check needs `uvx`
for the pinned `klt` (no PDK), beyond the prerequisites below; see
[`../manifests/README.md`](../manifests/README.md).

Prerequisites on `PATH`: Icarus Verilog (`iverilog`, `vvp`), Verilator (lint
only). The runner exits 0 only if every bench passes **and** each negative
control fails at simulation. A missing simulator is an error (exit 2), never a
pass.

## Stamped benches (T1 item 9)

```sh
python3 -I verification/runner.py --vvp verification/item9/benches.json
python3 -I verification/item9/inventory.py --check
```

Needs only `iverilog`/`vvp`. `item9/benches.json` is the single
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
| Icarus Verilog | 13.0 | CI builds this version (`.github/actions/setup-icarus/action.yml`, shared by both CI jobs); host-verified |
| Verilator | 5.050 (lint) | host-verified; installed only by the `rtl-lint` CI job for `lint_rtl.sh` |

The runner uses only the Python standard library, so there is no Python
package to install. Every run writes `<table dir>/sim_build/result.json` with
per-run pass/fail for the good leg and each negative control, the
Icarus/Python versions that actually ran, and the commit.

`verification/check_result.py RESULT.json [--icarus VERSION]` re-reads that
report and judges it on its own, independently of the runner's exit status
(issue #35): `overall` is `pass`, at least one run and every good leg
passed, at least one negative control and every one expected to fail, failed,
recorded as caught and failed at simulation rather than at compile; with
`--icarus`, that is the version that ran. CI gates both tables on it (item 9
with the `ICARUS_VERSION` pin, the fabric benches without a pin), and
`verification/test-check-result.sh` is its regression net (no simulator).

## Bench table

`--vvp TABLE` takes one JSON table (`item9/benches.json`,
`fabric/benches.json`); every path is repo-relative.

```
iverilog_args                 passed to every iverilog compile
runs[].id, bench, sources     run name, the self-checking bench, its DUT sources
runs[].includes               include directories (-I)
runs[].plusargs               +key=value plusargs; a verification/ or rtl/ value
                              resolves against the repo root
runs[].cases_from             a '<case> <design>' index file, one run per line
runs[].negative_control       {DUT source: broken copy}; that run must FAIL
excluded[]                    stamped benches not run, each with its reason
```

`--timeout` bounds each vvp run (default 300 s) and `--result` relocates the
result JSON.

The negative control must be a DUT the bench is *expected to fail on*; never
fix it, and keep it outside `common/` so the stamp stays byte-identical. A
control that fails to compile is not a caught control.

Vendored benches are wired through the table; see `item9/benches.json` and `common/README.md`.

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
CI runs the table in `verification.yml`. No PDK, no FABulous: the
assembly configurations are hand-composed, not nextpnr-mapped (see
`layout/README.md`, "Bitstream evidence on the assembly", for what that
leaves unverified).

## Three-stage fabric bench (ADR-0007, issue #386)

```sh
verification/fabric_stepb/run.sh   # bench + negative controls, refreshes fabric_stepb/records/
python3 -I verification/runner.py --vvp verification/fabric_stepb/benches.json
```

`fabric_stepb/tb_fabric_2x2_3stage_bitstream.v` runs
`rtl/stepb/fabric_2x2_3stage.v`, four three-stage tiles on the seam map of
`rtl/fabric_2x2.v`. Each input vector differs from the previous one (the bench
checks this after applying each route's masks), and all 32 boundary outputs are
compared on every clock after a per-route warm-up (3 × the route's deepest BEL
count) with a model that counts 3 clocks per BEL and 0 for tracks and seams.
The routes cover every internal seam in both directions, a three-input function
spread over all four tiles with buffer BELs balancing its unequal paths, clock
enable and reset arriving across an E/W and a N/S seam, and a feedback loop
whose values recur 3 clocks later (three interleaved phases; the output can
still change on every clock). EN and SR are tied from boundary tracks.
`fabric_stepb/benches.json` carries two negative controls, a crossed seam track
and tile (1,1) alone replaced by the two-stage tile; both must fail at
simulation. CI runs the table in the `verification` job. No PDK. What this
means for a mapping tool is in `../rtl/stepb/MAPPING.md`.

## Two-stage tile bench (ADR-0007 Step A, issue #346)

```sh
verification/stepa/run.sh                                                  # bench + negative controls, refreshes stepa/records/
python3 -I verification/runner.py --vvp verification/stepa/benches.json
```

`stepa/tb_logic_tile_2stage_bitstream.v` is the stamped
`common/tb_logic_tile_bitstream.v` adapted to `rtl/stepa/logic_tile_routed_2stage.v`
and run on the stamped streams, config map and wiring manifests, which are
not edited. Its header lists every change against the stamped bench: the
latency (each vector is settled 2 clocks per BEL of the longest pad-to-pad
path, and the outputs are checked to still be the previous vector's after the
first clock), the control ties the mandatory register forces on BELs the
stamped mapping programs as combinational (EN held at 1, SR at 0 when no BEL
is registered: harness constants, printed per tie, with any re-targeted EN or
SR select reported in `CFG_TIED=`), a back-to-back enable check whose model is
cycle-accurate, and the `reg_sel` flip of the stamped mutation rule, dropped
and named because the bit has no effect on this tile. A BEL whose unused LUT
input is the loopback of its own output makes the two-register tile index its
truth table with an X indefinitely, so the harness settles once with the
loopbacks at 0 before any check and between perturbations.

`stepa/benches.json` is its table: the 15 corpus cases, `top_io` and
`top_reg`, and the four `regbel` cases a second time under the second control.
Every run's negative control is the stamped unpipelined composition under the
two-stage module name (`stepa/negative_control/unpipelined_as_2stage.v`, a port-only adapter around
`rtl/common/rtl/logic_tile_routed.v`); the
`regbel` runs repeat with the tile whose `bel_en` reaches the output register
one cycle early (`stepa/negative_control/logic_tile_routed_2stage_en_early.v`),
which the back-to-back check catches. All of them must fail at simulation.
`stepa/records/` holds the committed evidence (runner verdict and transcript);
CI runs the table in the `stepa-tile` job of `verification.yml`. No PDK.

`stepb/tb_logic_tile_bitstream_timed.v` is a copy of this bench whose clock
period, input launch and output sample times are plusargs, used by
`measurements/item7-stepb-20ns/`. `stepb/test_timed_bench.py` checks in CI that
its defaults reproduce this bench's transcript and port waveforms, and reads the
20 ns mode's edge, launch and sample times from a VCD.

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
