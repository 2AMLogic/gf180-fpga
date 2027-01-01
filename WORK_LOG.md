# Work Log

Chronological record of merged PRs and closed issues (maintained by the Guide role; newest first).

## Archives

- [2026-11](work_log/WORK_LOG_2026-11.md)
- [2026-10](work_log/WORK_LOG_2026-10.md)

## Entries

### 2027-01-01

- **PR #405**: chore(loom): resync installed Loom to v0.20.217

### 2026-12-31

- **PR #401**: measurements: SDF-annotated Step B benches on the 9t-388-launch2 tile at ss_125C_1v62
- **PR #399**: verification: use the stamped tile in the Step A latency control
- **PR #398**: Add physical checks for the 9t-388-launch2 route that closed 20 ns
- **Issue #400** (closed): Run the SDF-annotated bitstream benches on the 9t-388-launch2 tile at ss_125C_1v62
- **Issue #391** (closed): Use the stamped tile directly in the Step A latency control
- **Issue #397** (closed): Run DRC, LVS, tap-distance and supply ERC on the 9t-388-launch2 route that closed 20 ns

### 2026-12-29

- **PR #394**: Test the 2x2 fabric of three-stage tiles against a cycle-accurate model
- **PR #392**: Verify the physical layout of the 9-track Step B tile
- **PR #393**: Close 9-track Step B timing at 20 ns with stronger LUT launch flops
- **PR #390**: chore(loom): resync installed Loom to v0.20.203
- **PR #385**: Drop the scoped klt_rescale_spec pin; run klt rescale from klt_spec
- **PR #384**: chore(loom): resync installed Loom to v0.20.200
- **PR #383**: Measure 9-track hold repair and the three-stage LUT tile at 20 ns
- **PR #381**: chore(loom): resync installed Loom to v0.20.199
- **Issue #386** (closed): Test the 2x2 fabric built from the three-stage tile against a cycle-accurate model
- **Issue #387** (closed): Run DRC, LVS and supply checks on the routed 9-track three-stage tile
- **Issue #388** (closed): Close the last two slow corners of the 9-track three-stage tile at 20 ns
- **Issue #364** (closed): Drop the scoped klt_rescale_spec pin once klt_spec names a PyPI release that carries klt rescale
- **Issue #380** (closed): Evaluate ADR-0007 9-track Step A hold repair without dly* delay cells at klt 0.10.14 and test the Step B 3-stage LUT4 split

### 2026-12-28

- **PR #379**: measure: setup-margin sweep on the Step A output stage (#377)
- **PR #378**: Move the klt pin to 0.10.14 and regenerate the committed records
- **PR #375**: chore(loom): resync installed Loom to v0.20.196
- **PR #374**: Step A output-stage repair attempts and timing gate (issue #373)
- **Issue #377** (closed): Retry closing the output stage of the two-stage tile with the newer klt setup-repair controls
- **Issue #376** (closed): Move the klt pin from 0.9.2 to 0.10.14 and regenerate the committed records
- **Issue #373** (closed): Close the output stage of the two-stage tile, then try the pipeline step inside the LUT

### 2026-12-26

- **PR #370**: chore(loom): resync installed Loom to v0.20.187
- **PR #368**: fix(layout): retain a re-run's source from the record and history, not HEAD alone
- **PR #369**: chore(loom): resync installed Loom to v0.20.186
- **Issue #362** (closed): Retire the pre-tile bring-up smoke in flow/smoke (runner and its 473-line stub test); keep its records
- **Issue #354** (closed): Retire the one-off flow/pdk-check fleet harness (built for #62, last recorded run 2026-12-07); keep its records
- **Issue #366** (closed): layout/rescale.sh: a re-run after #358 rewrites records/rescale.json without source.git, and --check then skips the re-derivation from history

### 2026-12-25

- **PR #367**: Re-record the place-and-route response at the klt 0.9.2 pin
- **PR #365**: Move the routed tile and fabric streams onto the PDK's 0.001 um database unit
- **PR #361**: chore(loom): resync installed Loom to v0.20.184
- **Issue #363** (closed): Regenerate layout/records/step0-par.json at the pinned klt 0.9.2: a 0.9.2 re-run reproduces every place-and-route artifact byte for byte
- **Issue #358** (closed): Routed tile and fabric streams use 0.0005 um dbu; PDK-native DRC requires 0.001 um
- **PR #359**: Run the PDK-native DRC deck on the routed tile and 2x2 fabric
- **PR #356**: Run LVS and supply ERC on the assembled 2x2 fabric (#352)
- **PR #357**: Re-emit routed-tile SDF from fully annotated parasitics and re-run the 17 timed benches
- **Issue #353** (closed): Run the PDK-native DRC deck on the routed tile and the 2x2 fabric
- **Issue #352** (closed): Run LVS and supply ERC on the assembled 2x2 fabric against rtl/fabric_2x2.v
- **Issue #351** (closed): Re-emit the routed-tile SDF from fully annotated parasitics and re-run the 17 timed bitstream benches
- **Issue #339** (closed): flow records do not carry the resolved librelane the run used

### 2026-12-24

- **PR #349**: feat(stepa): build and time the ADR-0007 Step A two-stage tile
- **PR #348**: fix(measurements): extract SPEF with --def-pins so all 369 nets annotate
- **PR #345**: chore(loom): resync installed Loom to v0.20.176
- **Issue #346** (closed): Build and time the two-stage pipelined tile from ADR-0007 Step A
- **Issue #347** (closed): Find why 36 slice nets lose their extracted parasitics in the timing run

### 2026-12-23

- **PR #343**: docs(layout): cite the item 2 envelope instead of a klt pin
- **Issue #341** (closed): layout/README.md misstates item 2's klt pin as 0.9.0 (the envelope records 0.9.2)
- **PR #337**: test(lvs): regenerate the LVS record under pinned klt 0.9.2
- **PR #340**: feat: record the resolved librelane and pin in flow records
- **PR #338**: fix: pin FABulous's librelane in the blinky and generator wrappers
- **Issue #290** (closed): layout/records/lvs.json is stale under the pinned klt 0.9.2 (layout/run-lvs.sh --check exits 3)
- **Issue #336** (closed): CI: blinky job fails — FABulous 2.2.0 breaks against unpinned librelane 3.1.0 (ModuleNotFoundError: librelane.steps.common_variables)
- **PR #334**: refactor: drop unused pdk_root_resolve; README commands use pdk_init
- **Issue #333** (closed): Remove pdk_root_resolve from flow/pdk-root.sh: no script calls it since #262, and pdk_init covers its two remaining README uses

### 2026-12-22

- **PR #332**: docs: apply the extract-record convention with klt's slim flag
- **Issue #330** (closed): Extract-record convention: apply it with klt's own `--report-parasitics slim` (in 0.10.0, absent at the 0.9.2 pin) and retire the README's hand-written shape and post-filter alternative
- **Issue #328** (closed): No CI job runs the cost-per-LUT4 drift gate or its regression test
- **PR #329**: test: run cost-per-LUT4 and timing summary checks in CI
- **Issue #143** (closed): Publish a cost-per-LUT estimate for the fabric
- **PR #148**: Add generated cost-per-LUT4 estimate for the routed gf180mcu tile
- **PR #327**: chore(loom): resync installed Loom to v0.20.165
- **PR #324**: chore(loom): resync installed Loom to v0.20.164

### 2026-12-21

- **Issue #162** (closed): Item 7 probe: emit per-corner SDFs from the routed tile with klt sta and run tb_logic_tile_routed SDF-annotated through klt functional-verification

- **Issue #197** (closed): Re-run flow/tile/run-fabulous.sh with the corrected input guard and commit the fresh record

### 2026-12-18

- **Issue #320** (closed): Make the item 5 timing summary read-only and PDK-free
- **PR #321**: fix: read the item 5 timing summary in place, without the PDK
- **Issue #315** (closed): Capture FABulous failure output without rerunning the generator
- **PR #319**: fix: capture FABulous generator output in the tile wrapper

### 2026-12-17

- **PR #317**: Bump Repo Skills 0.26.1 -> 0.29.20
- **PR #314**: chore(loom): resync installed Loom to v0.20.144

### 2026-12-15

- **PR #313**: refactor(verification): share one verifier for the CI result checks
- **Issue #312** (closed): Share CI result validation for the item-9 and fabric benches

### 2026-12-13

- **PR #308**: chore(loom): resync installed Loom to v0.20.125

### 2026-12-08

- **PR #307**: chore(loom): resync installed Loom to v0.20.112

### 2026-12-07

- **PR #306**: chore(loom): resync installed Loom to v0.20.108
- **Issue #293** (closed): Remove layout/abut-check.py and its run-par.sh step: two committed records already hold the abutment claim, and the klt scoping gap its pin rename works around is closed upstream
- **PR #304**: refactor: retire the standalone abutment check and its callers
- **Issue #298** (closed): Use the klt report to select the synthesized tile netlist
- **PR #300**: fix: select the tile netlist from the klt response path, not mtime
- **Issue #291** (closed): Remove package.json and the item-10 check that reads it: nothing runs its pnpm aliases and check:ci is not CI
- **PR #303**: docs: correct the pnpm check:ci description in verification/README.md
- **Issue #297** (closed): Trim ROADMAP.md to direction: its status table and Now/Next/Blocked lists hand-mirror the graded signoff record and the generated WORK_PLAN, nothing maintains them, and 9 of the 10 issues they list as open are closed
- **PR #302**: docs: keep the FPGA roadmap focused on sequencing
- **PR #299**: chore(loom): resync installed Loom to v0.20.103
- **Issue #289** (closed): Retire the cocotb half of verification/runner.py: its only test is a placeholder-adder smoke test and every bench runs in --vvp mode
- **PR #301**: refactor(verification): retire the cocotb runner mode
- **Issue #62** (closed): Run PDK-dependent checks after klt single-sourcing (PR #61)
- **PR #292**: test(flow): record the batch-fleet run of the PDK-dependent checks
- **Issue #286** (closed): Decouple the anatomy replay regression test from the parent template’s 20 ns period
- **Issue #253** (closed): Fold signoff-write-test.yml into signoff.yml
- **Issue #193** (closed): Replay the committed anatomy request and stage only its SPEF
- **PR #296**: chore(loom): resync installed Loom to v0.20.101
- **PR #287**: chore: fold the signoff write-mode test into the signoff CI job

### 2026-12-06

- **PR #288**: test: derive the anatomy replay fixture period from the committed request
- **PR #284**: fix: replay the committed anatomy request, staging only its SPEF

### 2026-12-05

- **PR #281**: chore(loom): resync installed Loom to v0.20.92
- **Issue #93** (closed): Decide whether par.json should pin the tapcell master (library.tapcell.master) rather than inherit klt's per-library default
- **PR #111**: docs(spec): keep the tapcell master tool-owned, record ADR-0003
- **PR #278**: chore(loom): resync installed Loom to v0.20.87

### 2026-12-03

- **PR #271**: chore(loom): resync installed Loom to v0.20.82
- **PR #269**: chore(loom): resync installed Loom to v0.20.78
- **Issue #262** (closed): Consolidate six open-coded PDK setup/verify/canonicalize preambles into flow/pdk-root.sh
- **PR #265**: fix: share verified physical PDK roots across flow consumers
- **Issue #250** (closed): Consolidate per-directory .klt/ ignore rules into root .gitignore
- **PR #264**: chore: ignore klt scratch directories across the repository
- **Issue #260** (closed): layout/drc/tile.drc.json drifts on the deck hash at the pinned klt 0.9.2, and no CI step runs klt drc --check
- **PR #263**: ci: check layout DRC reports against the pinned deck
- **Issue #53** (closed): Spec row 8 target: klt drc report on the assembled 2x2 fabric GDS (split from #23)
- **PR #261**: feat(drc): record fabric 2x2 klt drc report, clean on curated deck
- **Issue #254** (closed): Assemble the 2×2 GF180 demonstration fabric and publish its layout
- **PR #258**: feat(layout): assemble the 2x2 demonstration fabric from the routed tile
- **Issue #252** (closed): Report-path checks fail with a symlinked TMPDIR
- **PR #257**: fix: use physical PDK paths in the smoke writer and the replay fixture
- **Issue #248** (closed): Reuse the shared path rewrite in item 5 timing replay reports
- **PR #251**: fix: normalize item 5 replay reports with the shared path writer

### 2026-12-02

- **Issue #29** (closed): T1 item 8 (characterization report): tile Fmax, area and power across the 15 corners against every spec row
- **PR #249**: docs: characterize the routed tile across 15 timing corners
- **Issue #28** (closed): T1 item 7 (post-layout verification): SDF-annotated gate-level re-run of the bitstream-level tests on the routed tile
- **PR #244**: test: record post-route bitstream failures at the slow GF180 corner
- **Issue #185** (closed): PR #148 is missing from label-filtered listings and the generated work plan
- **Issue #208** (closed): Records for a checkout-local PDK still carry a repo-relative deck path (klt scope repo)
- **PR #245**: fix: normalize checkout-local PDK deck provenance
- **Issue #241** (closed): Remove dangling worktree:return script from package.json
- **PR #242**: chore: remove the retired worktree:return package script
- **Issue #90** (closed): Complete the item 5 file table in measurements/README.md
- **PR #243**: docs: index item 5 setup paths and functional verification records
- **Issue #27** (closed): T1 item 5 (corner verification): klt sta on the routed tile at all 15 mcu7t5v0 corners plus klt functional-verification of the stamped bitstream-level tests
- **PR #240**: docs(spec): propose pipelined tile change for 20 ns timing, ADR-0007
- **PR #63**: feat(measurements): run six plusarg-free stamped benches through klt functional-verification
- **Issue #235** (closed): Remove dead analog-template sim/ rules and duplicate sim_build/ from .gitignore
- **PR #237**: chore: drop dead analog rules and duplicate sim_build/ in .gitignore

### 2026-12-01

- **PR #228**: chore: resync installed Loom surfaces (gated docs-only fast path)
- **Issue #227** (closed): chore: resync installed Loom surfaces (docs-only fast-path siblings missing, judge/champion role copies behind host defaults)

### 2026-11-30

- **PR #215**: chore: resync installed Loom surfaces

### 2026-11-29

- **PR #222**: fix(flow): forward [VAR=val ...] in test-pdk-root.sh helpers, retire open-coded env blocks
- **Issue #221** (closed): Forward [VAR=val ...] in flow/test-pdk-root.sh helpers and retire five open-coded env blocks
- **PR #218**: ci: fold report-paths and smoke-runner workflows into flow-scripts
- **Issue #217** (closed): Fold report-paths.yml and smoke-runner.yml into verification.yml's flow-scripts job

### 2026-11-28

- **PR #220**: fix(flow): route the LVS record writer through report_path_rewrite
- **Issue #219** (closed): Retire inline $PDK_ROOT sed rewrite in layout/run-lvs.sh in favor of flow/report-paths.sh

### 2026-11-26

- **PR #213**: fix(verification): reject bench tables that expand to no runs
- **Issue #211** (closed): Reject empty bench tables and corpus indexes in the item-9 runner
- **Issue #209** (closed): run-smoke.sh exits 0 and leaves empty records when klt place-and-route fails
- **PR #210**: fix(flow): propagate smoke stage failures without truncating records
- **Issue #205** (closed): Share the report path rewrite so checkout-local PDKs record $PDK_ROOT
- **PR #206**: fix(flow): share the record path rewrite, $PDK_ROOT matched first
- **Issue #201** (closed): Pin PYTHONHASHSEED in flow/tile/run-fabulous.sh so the generator record is byte-reproducible
- **PR #204**: fix(flow): pin PYTHONHASHSEED for the FABulous generator run
- **PR #202**: chore(flow): record the FABulous generator run under the fixed guard
- **PR #198**: fix(flow): compare each vendored FABulous input directly before writing the generator record
- **Issue #196** (closed): Compare vendored FABulous inputs directly before recording generator success
- **Issue #102** (closed): Decide on bumping klt_spec 0.9.0 -> 0.9.2: it unblocks the #4986 crosscheck envelope and the #5006 Verilog-bench evidence
- **PR #195**: chore(flow): bump klt pin to klayout-tools 0.9.2 and regenerate the signoff record

### 2026-11-24

- **PR #189**: chore: gitignore daemon-written .loom/account-ranking.* state
- **Issue #188** (closed): chore: gitignore daemon-written .loom/account-ranking.* state
- **PR #187**: ci: remove unused Verilator install and probe from Icarus verification path
- **Issue #177** (closed): Remove unused Verilator install from the verification CI job and runner.py version probe
- **Issue #86** (closed): Remove the superseded cocotb wiring path: runner.py --dut/--broken/--module/--toplevel and the stale verification/README.md section
- **PR #174**: refactor(verification): drop the superseded cocotb wiring path
- **Issue #161** (closed): Item 5: bounded timing iteration for the two failing ss 1.62 V corners (synthesis is unconstrained and place-and-route targets tt_025C_5v00)
- **PR #167**: measurements: item5-timing-iteration — worst-path anatomy and six bounded variants at 20 ns; none closes 15/15
- **Issue #183** (closed): Give the remaining verification.yml jobs a timeout-minutes
- **PR #184**: ci: add timeout-minutes to remaining verification.yml jobs
- **Issue #180** (closed): Pin the signoff-write-test runner image and give the job a timeout
- **PR #182**: ci: pin signoff-write-test to ubuntu-24.04 and add job timeout
- **Issue #92** (closed): Restore PDK-free CI coverage for signoff write mode
- **PR #179**: test: run signoff write-mode sandbox test in a PDK-free workflow

### 2026-11-23

- **PR #176**: signoff: stop vendoring the design-evidence tier ladder (ADR-0006)
- **Issue #89** (closed): Stop vendoring design-evidence-tiers.md: the pinned klt bundles the ladder, and the two pins have drifted (0.8.0 vs 0.9.0)
- **PR #172**: guard(item9): fail loudly on a missing workflow and net the scan's fail-closed arms
- **Issue #170** (closed): Item-9 guard: two new ERROR sites are unnetted and the header's site count is stale

### 2026-11-22

- **PR #169**: guard(item9): reject workflow-local Icarus pins and copied setup recipes
- **Issue #158** (closed): Make the Item-9 guard reject workflow-local Icarus pins and copied setup steps

### 2026-11-21

- **PR #155**: ci: share one pinned Icarus build between verification and signoff
- **Issue #154** (closed): Share the pinned Icarus build between verification and signoff
- **PR #164**: measurements: item5-24um — 15-corner STA re-measured on the committed 24 um stream (item 5 unmet)
- **Issue #160** (closed): Item 5: re-measure 15-corner STA (LEF-only and SPEF) on the committed 24 um-pitch tile; the records on main are bound to the superseded stream (measurement carve-out from #27)

### 2026-11-20

- **PR #153**: feat: one-command blinky demo from the stamped sky130-fpga flow
- **Issue #144** (closed): A timed blinky from a clean checkout with the open flow

### 2026-11-19

- **PR #146**: docs(spec): defer the standalone gf180mcu configuration, record ADR-0004
- **Issue #145** (closed): Spec question: a small standalone-FPGA configuration

### 2026-11-18

- **PR #141**: ci: add merge_group trigger to signoff and verification workflows
- **Issue #140** (closed): Merge queue: add the merge_group trigger to the required-check workflow(s)

### 2026-11-17

- **PR #137**: chore(loom): resync installed Loom to v0.19.1306

### 2026-11-16

- **Issue #105** (closed): Operator: confirm `signoff` is a required status check on main (carried over from #88)

### 2026-11-15

- **PR #131**: layout: stop re-running the lvs-vs-synth compare; keep the record as frozen evidence
- **PR #129**: docs: classify parasitics non-scalars outside the summary-scalars parenthetical
- **PR #127**: test(item9): net the inventory guard's remaining assertions (cases k-r)
- **Issue #126** (closed): Extend the item-9 inventory-guard net to the pre-#107 assertions it does not cover
- **Issue #125** (closed): Extract-record convention: `parasitics.model` is listed among "summary scalars" but is a nested prose object
- **Issue #106** (closed): Remove lvs-vs-synth.json: a known-mismatch LVS record that nothing cites and an extra klt lvs compare
- **Issue #109** (closed): The item-9 inventory guard's perturbation matrix lives only in PR transcripts, not in a committed regression test
- **Issue #84** (closed): measurements/item5 records are bound to the superseded 40 um GDS, and nothing says so
- **Issue #117** (closed): Extract-record convention: two imprecise labels in the keep/drop lists (paths, and hub_net's why-safe reason)
- **Issue #114** (closed): Local vs sibling ADR numbers collide: spec/porting-plan.md and spec/target-spec.md cite "ADR-0002/0003" meaning sky130-fpga's, while spec/decisions/0002 and 0003 are this repo's
- **PR #122**: test(verification): net the item-9 inventory guard with a committed perturbation-matrix regression script
- **PR #124**: docs: qualify parasitics scalars and restate hub_net's drop reason in extract-record convention
- **PR #119**: docs(spec): state the ADR citation convention and qualify sibling citations
- **PR #95**: docs(measurements): disclose that the item 5 STA records pin the pre-#83 stream
- **Issue #103** (closed): Delete the unverifiable cocotb pin from the attested item9-inventory.json and re-attest (after #100)
- **Issue #118** (closed): Remove the inert hi parameter of sig() in layout/make-request.py
- **PR #121**: fix: drop inert hi parameter of sig() in make-request.py
- **PR #116**: docs(measurements): ratify extract-record shape convention for records with a SPEF beside them
- **PR #115**: fix(signoff): drop unverifiable cocotb tools pin from attested item9 inventory
- **PR #113**: docs: supersede flow/README "retirable with no bump" conclusion for the abut-check pin rename
- **Issue #110** (closed): flow/README.md:308-311 still says the abut-check rename is "retirable with no bump at all" — measurement says it is not retirable at all
- **Issue #96** (closed): Stop committing parasitics.nets in extract records: 94% of the repo's largest file duplicates the SPEF beside it
- **PR #108**: docs: correct recorded reason for abut-check pin rename (scoping, not naming)
- **PR #107**: guard(verification): assert the item-9 inventory's copies against their owning files
- **Issue #101** (closed): Retire the abut-check pin-rename workaround: klt interface-check --pair is already in the pinned 0.9.0
- **Issue #100** (closed): item9-inventory.json hand-copies the bench set, cold-start argv and three pins; inventory.py --check verifies none of them

### 2026-11-14

- **PR #104**: ci: drop duplicate item-9 attestation step from verification workflow
- **PR #99**: docs(flow): record which closed klayout-tools fixes ship in klt 0.9.0 and 0.9.2
- **Issue #98** (closed): layout/README.md:229 abbreviates the pre-#83 GDS hash with a wrong tail (d582d634a -> b582d634a)
- **Issue #88** (closed): Remove the duplicate item-9 attestation step from verification.yml: signoff.yml already runs the identical klt check
- **Issue #82** (closed): Probe which closed klayout-tools fixes are present in the pinned klt 0.9.0 and in the latest release
- **PR #85**: fix(flow): resolve $PDK_ROOT in one helper, adopting an already-pinned ciel store
- **PR #87**: docs(item5): add setup-paths.md and its generator, read from the committed STA reports
- **PR #94**: refactor(layout): drop the inert FILLTIE argument, state tapcell master provenance
- **PR #80**: docs: roadmap as of 2026-11-13
- **PR #83**: fix(layout): tapcell pitch 40 -> 24 um clears 46 MV tap-distance violations
- **Issue #79** (closed): flow/setup-pdk.sh: adopt an already-populated ciel PDK store instead of forcing a fresh download
- **Issue #23** (closed): T1 item 3 (DRC clean): klt drc report on the routed gf180mcuD tile with deck coverage disclosed
- **Issue #81** (closed): Record the per-corner worst setup path from the committed item 5 STA reports
- **Issue #91** (closed): Remove the inert FILLTIE parameter of layout/make-request.py (and correct the README claim it backs)
- **Issue #97** (closed): flow/ scripts default PDK_ROOT to flow/.pdk-root, so agents conclude the PDK is absent when it is in the ciel store
- **Issue #55** (closed): DRC: 46 MV tap-distance violations on routed tile (tapcell pitch 40 um)

### 2026-11-12

- **PR #75**: Bump Repo Skills 0.25.10 -> 0.26.1

### 2026-11-07

- **PR #72**: Bump Repo Skills 0.25.1 -> 0.25.10

### 2026-11-06

- **PR #70**: fix: fail fast in run-signoff write mode when the PDK is absent
- **PR #68**: fix: carry over item 2 claim in run-signoff write mode and correct README status
- **Issue #69** (closed): run-signoff.sh write mode: item 1 attestation needs the PDK (flow/tile/run-synth.sh --check)
- **Issue #67** (closed): Let run-signoff.sh write on hosts without the PDK, then correct the stale README status
- **PR #61**: refactor(flow): single-source the klayout-tools pin in flow/pdk.json
- **Issue #58** (closed): Single-source the klayout-tools pin: three places hardcode 0.9.0, three scripts use unpinned host klt

### 2026-11-05

- **PR #60**: feat(measurements): record item 5 STA at 15 corners; setup fails at two ss corners
- **PR #57**: feat(signoff): supply ERC of the routed tile, cited as T1 item 11
- **PR #56**: feat(drc): commit tile DRC report (46 MV tap-distance violations, item 3 unmet)
- **PR #54**: feat(signoff): gate-level LVS of the routed tile, cited as T1 item 4
- **PR #52**: feat(signoff): attest T1 item 2 from routed GDS, bump klt pin to 0.9.0
- **Issue #30** (closed): T1 item 11 (power delivery): klt erc supply spec for the routed tile, PDN evidence and power_connectivity match
- **Issue #24** (closed): T1 item 4 (LVS clean): klt lvs of the routed tile against its gate-level netlist with power_connectivity graded
- **Issue #22** (closed): T1 item 2 (layout): routed logic_tile_routed GDS on gf180mcuD via the routing-closure ladder, with 2x2 abutment check

### 2026-11-02

- **PR #49**: feat: route logic_tile_routed on gf180mcu 7-track with committed records and stream
- **PR #48**: feat: cite T1 item 1 attestation in manifest and signoff record
- **Issue #21** (closed): T1 item 1 (design sources): synthesized gf180mcu_fd_sc_mcu7t5v0 gate-level netlist of logic_tile_routed with item-1 attestation

