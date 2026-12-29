# layout/ — routed tile (T1 item 2, issue #22; DRC item 3, issue #23) and 2×2 fabric (row 7, issue #254; fabric DRC, issue #53; fabric LVS and ERC, issue #352; stream database unit, issue #358)

`logic_tile_routed` placed and routed with `klt place-and-route` (OpenROAD) on
`gf180mcu_fd_sc_mcu7t5v0`, variant `gf180mcuD`, corner `tt_025C_5v00`, input
`flow/tile/netlist/logic_tile_routed_synth.v` (193 cells, 6809.51 µm²).

```bash
flow/setup-pdk.sh        # once
layout/run-par.sh        # regenerate par.json, run klt, rewrite records + stream
layout/run-par.sh --check  # klt place-and-route --check -> match, then layout/rescale.sh --check
```

Run from the repo root inside `run-par.sh`: OpenROAD only mounts the
invocation directory, so the request cannot sit above the netlist.
Single local run; not a grid.

## Current pin: klt 0.10.14, KLayout 0.30.14 (issue #376, 2026-12-28)

The place-and-route, LVS, DRC, ERC and attestation records were regenerated at
this pin. Sections below that are dated, or that name an earlier klt, describe
the runs of that date. The tile GDS, DEF, as-built netlist, `par.json` and the
fabric GDS are byte-identical to the previous ones.

What differs from the klt 0.9.2 / KLayout 0.30.12 records (baseline `bb277f3`):

| Record | Change |
|---|---|
| `records/step0-par.json` | `status` `ok` → **`ok_partial`**: klt now reports that OpenROAD skips `LEF58_EOLENCLOSURE` on `Via1`–`Via4` (`lef_rule_coverage`). **T1 item 11 goes `met` → `unmet` (`check_failed`)**, because the grader requires `ok` for this citation. `gds_dbu_um` 0.0005 → 0.001. STA figures moved slightly on the identical layout (worst setup slack 3.083 → 3.125 ns, worst hold 0.644 → 0.644 ns, still 0 violations); they are tool figures, not a timing claim |
| `drc/*.drc.json` | still `clean`, 0 violations. Deck `c3f2cce4…` → `0cfbff58…`; rules checked 72 → 84, skipped 54 → 63, listed as unmodeled 210 → 730. The report now lists `approximated_rules`, including that the MV tap-distance rules select whole polygons and under-report, so 0 findings there does not establish the DRM's every-point form (`klt tap-distance` figures below are the measurement) |
| `records/lvs.json`, `records/fabric-lvs/*.lvs.json` | verdicts and mismatch counts by severity and category unchanged. `body_verification.status` `verified` → `unchecked`: no MOS device exists in a cell-abstracted compare, so bodies were never checked |
| `records/fabric-lvs/extract.spice`, `*.request.json` | anonymous net numbers and the `$n` suffixes of same-named per-tile nets (`cfg[84]`, `cfg[121]`, `cfg[147]`) are assigned differently; the requests' pin anchors follow |
| `records/erc.json`, `records/fabric-erc.json` | still `clean`, 0 findings |
| `drc-native/*.drc.json` | same findings and counts. The deck runs in the host's standalone KLayout `0.30.12`, which klt 0.10.14 was not tested against, so these three carry `klayout_version_mismatch: true` |
| item 9 attestation | 10 → 17 checks (a `dependency_binding` check per testbench); verdict unchanged |

`records/rescale.json` was regenerated at this pin on 2026-12-29 (#364), from
the retained 0.0005 µm source: only its `tool` block and `equivalence.engine`
changed, and the committed stream did not.

Kept at an earlier pin: `records/abutment.json` (frozen, klt 0.9.0) and `records/lvs-vs-synth.json`
(frozen, #106). Append-only records under `measurements/` were not touched.

## Files

| File | Content |
|---|---|
| `make-request.py` | emits `par.json` for a given core size (pin windows included) |
| `par.json` | the request: explicit floorplan, `power.pdn: true`, preset `gf180mcu_7t_6M`, tapcell pitch 24 µm (`power.tapcell.distance_um`; the master is **not** pinned here — see below), `library.route_layers` Metal2–Metal4, `io` Metal3/Metal2 |
| `records/step0-par.json` | the `klt place-and-route` response (ladder step 0), regenerated at the `klt_spec` pin on 2026-12-25 (#363); its `pin_abutment` is the pin-alignment abutment evidence |
| `records/abutment.json` | frozen record (2026-11-14, klt 0.9.0) of the renamed-copy `klt interface-check` on two seams; no longer regenerated (see below) |
| `logic_tile_routed.gds` / `.def` | routed stream (dbu 0.001 µm since #358, see below) and DEF consumed by items 3, 4, 11 |
| `rescale.sh` / `rescale.py` | the last step of `run-par.sh`: moves the routed stream onto the PDK's 0.001 µm unit exactly and proves it (#358); `--check` re-derives the committed stream from the source retained in git |
| `records/rescale.json` | binds the 0.0005 µm place-and-route stream to the committed 0.001 µm stream by SHA-256, with the equivalence proof |
| `logic_tile_routed_routed.v` | as-built gate-level netlist (for LVS) |
| `fabric_2x2.gds` | the 2×2 demonstration fabric: four placements of `logic_tile_routed` under top cell `fabric_2x2` (see below) |
| `assemble-fabric.sh` / `assemble-fabric.py` | regenerates the fabric stream and its record from the tile; `--check` rebuilds and compares |
| `records/fabric-2x2.json` | the fabric record: tile revision and hash, PDK pin, placements, output hash and the seam connectivity scan |
| `drc/tile.drc.json` | `klt drc` report on `logic_tile_routed.gds` (T1 item 3; **clean** on the curated deck, see below) |
| `drc/fabric.drc.json` | `klt drc` report on `fabric_2x2.gds`, top cell `fabric_2x2` (spec row 8 fabric DRC, #53; **clean** on the curated deck, see below) |
| `drc-native/tile.drc.json` / `fabric.drc.json` | PDK-native deck reports on the two streams (#353; **not clean**, see below) |
| `drc-native/m1-negative.gds` / `.drc.json` | negative control for the native deck and its report (#353) |
| `make-fabric-reference.py` | derives the fabric LVS references, their requests and the fabric ERC spec from `rtl/fabric_2x2.v`, the tile netlist, the tile ERC spec and the fabric record |
| `run-fabric-lvs.sh` / `records/fabric-lvs/` | fabric LVS: extracted netlist, references, requests and reports (**`mismatch` against the RTL as written**; `match` with the clock split per tile, see below) |
| `run-fabric-erc.sh` / `records/fabric-erc.json` | supply ERC on `fabric_2x2.gds` with four islands per supply (`records/fabric-erc-supply-spec.json`; **clean**, see below) |

`par.json` pins the tapcell *pitch* and nothing else about the tap cells: the
only key `klt.place_and_route.request/1` accepts under `power.tapcell` is
`distance_um`. The tapcell **master** is chosen by klt from its built-in
per-cell-library table, keyed on `pdk.cell_library` — for
`gf180mcu_fd_sc_mcu7t5v0` that is `gf180mcu_fd_sc_mcu7t5v0__filltie` (with
endcap `gf180mcu_fd_sc_mcu7t5v0__endcap`), the effective value klt reports back
as `power.tapcell_master` in `records/step0-par.json`. `flow/README.md`
tabulates the same per-library value for the two smoke libraries. So the master
this tile is built with is attested by the response, not held by the request.
klt 0.9.0 would let the request pin it (`library.tapcell.master`, which takes
precedence over the built-in table); this repo deliberately does not. The
master stays tool-owned under the exact `klt_spec` pin and the pitch stays the
one measured key — the decision and its rationale are ADR-0003
(`spec/decisions/0003-tapcell-master-not-pinned.md`).

## Result: ladder step 0 closes, tap-distance clean (2026-11-14, klt 0.9.0; response regenerated at klt 0.9.2 on 2026-12-25, #363)

Re-run of the same floorplan with the tapcell pitch brought under the MV
tap-distance limit (issue #55). **The floorplan is unchanged** — same die, same
core, same 190 × 27 site grid, same pin windows — so this is the step-0 result
re-measured with denser well ties, not a smaller tile. Ladder steps 1–3 are
still **not taken** and step 4 was never in play; the tile cell set is unchanged.

| | | prior (40 µm) |
|---|---|---|
| Stage reached | `route`, status `ok` | `route`, `ok` |
| Die / core area | 13368.8 µm² (117.60 × 113.68) / 11261.4 µm² (106.40 × 105.84) | *unchanged* |
| Utilization (post-route) | 64.33 % | 63.20 % |
| Aspect (die) | 1.03 : 1 (inside 1:2–2:1) | 1.03 : 1 |
| Global-route overflow | 0 (H 0, V 0); 367 routed nets, 0 unrouted | 0; 367, 0 |
| Detailed-route DRC | 0 (per iteration 206 → 88 → 107 → 1 → 0) | 0 (205 → 115 → 95 → 0) |
| Antenna violations | 0 | 0 |
| Global-route layer usage | Metal1 0 %, Metal2 44.4 %, Metal3 35.3 %, Metal4 3.2 % | 44.6 / 33.8 / 3.8 %, Metal5 0 % |
| PDN | `power.placed.status` `complete`; **58 tapcells**, 54 endcaps | 29 tapcells, 54 endcaps |
| Wirelength | 18.1 mm (route-stage estimate) | 17.8 mm |
| Worst-case Comp-to-tap distance | **11.67 µm** (nwell) / 11.55 µm (psub), limit 15 µm | 19.75 / 19.66 µm |

Area did not change and was not made to change: `floorplan.method` is
`explicit`, so the die and core are inputs, not results. The cost of the denser
ties is paid in **utilization** (63.20 % → 64.33 %) and wirelength (+1.3 %), not
in µm². Per spec row 4 no µm² ceiling is ratified; 11261 µm² core remains the
figure of record. Congestion stayed low (peak layer 44.4 %, Metal4 nearly
unused), so the extra 29 tie cells did not make the switch matrix the limit.
This is still one seed (`seed: 1`) at one floorplan, not a utilization sweep.

**The committed response is the klt 0.9.2 one (2026-12-25, #363).** The table
above is the 2026-11-14 result; `records/step0-par.json` is now the response
of a fresh `layout/run-par.sh` at the `flow/pdk.json` pin, run on the engine
the klt 0.9.0 response records (OpenROAD `26Q3-1510-g6cb3f2b704`). Against
that response (`layout/records/step0-par.json` at `e143192`) the new one
differs in no figure. Outside `engine_logs` only three `provenance` fields
moved (`klt_version`, `klt_git_commit`, `klt_reinstall_spec`), and 0.9.2 adds
`overflow_regions` (`null`, with its entry in `null_reasons`) under
`congestion.global_route` at the top level and in `stages[3]`. Every timing,
area, wirelength, violation and status field has the same value in both. The
run left the GDS, the DEF, the as-built netlist and `par.json` unchanged (see
"Stream database unit" below).

### Tapcell pitch and MV tap distance

`power.tapcell.distance_um` is **24 µm** (`layout/run-par.sh`, passed through
`make-request.py`). It is not the DRM limit and must not be read as one:
OpenROAD's `tapcell -distance` is the *staggered tap-column spacing*, and the
worst-case Comp-to-tap distance it yields comes out at **about half** of it. The
relationship was measured, not assumed, with `klt tap-distance` on the routed
stream:

| `distance_um` | measured worst-case Comp→tap | vs 15 µm limit | `comp.tap_distance.*.mv.1` |
|---|---|---|---|
| 40 (prior) | 19.75 µm (nwell), 19.66 µm (psub) | **over** | 46 violations |
| 24 (now) | 11.67 µm (nwell), 11.55 µm (psub) | 22 % under | 0 |

So 24 µm was chosen as "roughly twice under the limit", for margin on a
relationship that is approximate (tap columns quantize to the site grid, and the
rule is Euclidean and 2-D, measured to taps in neighbouring rows too). One
re-run was needed, not a search: 40 µm was measured first, the ~D/2 relation
read off it, and 24 µm hit 11.67 µm against a predicted ~11.9 µm.

Reproducing the two measurements above (they are diagnostics, not committed
evidence — the committed verdict is `drc/tile.drc.json`):

```bash
source flow/klt.sh
klt tap-distance layout/logic_tile_routed.gds --max-distance-um 15 \
  --subject '22/0 & 31/0 & 21/0' --taps '22/0 & 32/0 & 21/0' --island '21/0'  # nwell, DF.13
klt tap-distance layout/logic_tile_routed.gds --max-distance-um 15 \
  --subject '22/0 & 32/0 - 21/0' --taps '22/0 & 31/0 - 21/0'                  # psub, DF.14
```

### Layer budget (spec row 3: signals on Metal2–Metal4)

**The budget is now enforced by the request, not evidenced after the fact.**
`par.json` carries `library.route_layers` `Metal2`–`Metal4`, and the response
echoes `applied.signal_layers: "Metal2-Metal4"`. The routed DEF has signal wire
segments on Metal1 (842, in-cell pin access stubs), Metal2 (2910), Metal3 (1130),
Metal4 (126) and **none on Metal5**; Metal5 appears only in the PDN
(`SPECIALNETS`).

This replaced an after-the-fact check, and the change was not cosmetic. klt
could not cap the signal layers when the 2026-11-02 run was made — it always
opened the library's whole Metal2–Metal5 range (2AMLogic/klayout-tools#4802) —
so that run's compliance was luck, not construction. **The first 24 µm run
proved it: with the range uncapped, the denser ties pushed one 7.84 µm segment
of net `w_in[1]` onto Metal5**, which is spec row 3's *fallback* (ladder step 2),
not its target. #4802 has since landed in klt 0.9.0, so capping the router holds
ladder step 0 by construction instead. Taking the cap cost nothing: the tile
still routes with 0 overflow, 0 unrouted nets and 0 detailed-route DRC.

Reproducibility: `run-par.sh --check` returns `match`. Stream SHA-256
`ef7d3a2ba8718cb1f962f9182203aecdf88326e562921d1c62f103d89949dab8`
(`logic_tile_routed.gds`; the 0.0005 µm stream of this run, `ecf5be0a…`,
was moved onto the PDK's 0.001 µm unit by #358 with no shape moved — see
"Stream database unit" below). `--check` verifies the request inputs (netlist,
liberty) against the record and re-derives the committed stream from that
retained source byte for byte; it does not re-run the flow. Full runs have
been byte-compared against the committed artifacts on 2026-12-25: see "Stream
database unit" below.

`--check` does not take klt's full mode, `klt place-and-route --check
--rerun`, which re-runs the flow and diffs the verdict-bearing fields against
the committed response (#363). At the pin it cannot return `match` against a
record as this repo commits it: run on 2026-12-25 against the committed
response it reported `drifted` (exit 3) on five fields, all of them paths —
`def_path`, `gds_path`, `verilog_path`, `power.placed.def_path` and
`layer_map.path` — because it compares path strings and the committed record
carries the portable spelling `report_path_rewrite` writes. With that rewrite
applied to the re-run's response, nothing differed outside `engine_logs`. klt
compares those fields by file name from the release that carries
klayout-tools#5863 on (in the source at 0.10.10, not at 0.9.2; `--rerun` has
not been re-tried at the 0.10.14 pin). The full mode
also needs OpenROAD as well as the PDK, takes about as long as a run (94 s that
day), and overwrites `.klt/place-and-route/`; `manifests/run-signoff.sh` calls
`--check` for its item 2 gate, and the `signoff` CI job, which has neither
OpenROAD nor the PDK, runs only the rescale check. A fresh
`layout/run-par.sh` whose artifacts are compared by hash is the full re-run
check.

STA in the response (15 liberty corners, post-route, 20 ns clock) shows 0
setup/hold violations, worst setup slack 3.08 ns (was 3.28 ns). That is a tool
figure, not the timing claim: spec row 5 needs parasitics from a pre-registered
run (separate item).

**Engine pin.** The 2026-11-14 run was klt `0.9.0` with KLayout pinned to
`0.30.12` (`klayout_spec` in `flow/pdk.json`); the committed response is klt
`0.9.2` on that same KLayout pin (#363). The pin was added here: `flow/klt.sh`
pinned klt but not its engine, so uvx resolved a freshly released KLayout
`0.30.13` and the first re-run of this tile carried
`provenance.klayout_version_mismatch: true` — klt's own warning that report
counts may differ from the pairing it was tested against. Every record committed
in this repo was made on `0.30.12`; the pin keeps it that way. The merged GDS
was byte-identical under both engine versions, so nothing here rests on the
difference.

## Superseded: first closing run (2026-11-02, tapcell 40 µm, klt 0.8.1.dev1073+gbe5754378ff3)

Kept as history (recorded evidence is append-only). **The stream and records
this section describes are no longer the committed ones**: its 40 µm tapcell
pitch is what issue #55 fixed, and its `d71889f0…` GDS is replaced by the
`ecf5be0a…` stream above, which #358 in turn moved onto the 0.001 µm unit as
the `ef7d3a2b…` stream (same geometry). Its DRC result is kept in the DRC
section below.

The tile routed on the target library and stack with no ladder step needed, so
steps 1–3 (lower utilization, Metal5 for signals, 9-track library) were **not
taken** and step 4 was never in play. The tile cell set is unchanged.

| | |
|---|---|
| Stage reached | `route`, status `ok` |
| Die / core area | 13368.8 µm² (117.60 × 113.68) / 11261.4 µm² (106.40 × 105.84) |
| Utilization (post-route) | 63.20 % |
| Aspect (die) | 1.03 : 1 (inside 1:2–2:1) |
| Global-route overflow | 0 (H 0, V 0); 367 routed nets, 0 unrouted |
| Detailed-route DRC | 0 (violations per iteration 205 → 115 → 95 → 0) |
| Antenna violations | 0 |
| Global-route layer usage | Metal1 0 %, Metal2 44.6 %, Metal3 33.8 %, Metal4 3.8 %, Metal5 0 % |
| PDN | `power.placed.status` `complete`; 29 tapcells, 54 endcaps |
| Wirelength | 17.8 mm (route-stage estimate) |

Layer budget (spec row 3: signals on Metal2–Metal4). `klt` cannot cap the
signal layers: it always opens Metal2–Metal5 (gap filed as
2AMLogic/klayout-tools#4802). The budget is therefore evidenced after the
fact: global-route Metal5 demand is 0, and the routed DEF has signal wire
segments on Metal1 (842, in-cell pin access stubs), Metal2 (2745), Metal3
(1016), Metal4 (100) and none on Metal5; Metal5 appears only in the PDN
(`SPECIALNETS`). So the closing run is also within the Metal2–Metal4 budget.

Congestion is low (peak layer 44.6 %, Metal4 almost unused), which says the
switch matrix is not the limit on this stack at this size. That is one seed
(`seed: 1`) at one floorplan, not a utilization sweep: the 63 % is the
floorplan chosen here, not the densest the tile closes at. Per spec row 4 no
µm² ceiling is ratified; 11261 µm² core is the figure of record for this
first closing tile.

Reproducibility, as recorded at the time: `run-par.sh --check` returned
`match` against stream SHA-256
`d71889f054b5087bd607cfc69a02e23e60b7c6601f6be586c91ca02b582d634a`
(`logic_tile_routed.gds`). That stream is no longer committed, so this
particular `--check` claim is historical and does not re-run today; the live one
is in the current section above. `--check` verifies the request inputs (netlist, liberty) against the record; it does not re-run the flow, and no second full run was byte-compared.

STA in the response (15 liberty corners, post-route, 20 ns clock) shows 0
setup/hold violations. That is a tool figure, not the timing claim: spec row 5
needs parasitics from a pre-registered run (separate item).

## Pins and the 2×2 abutment check

`n_out[i]`/`s_in[i]`, `n_in[i]`/`s_out[i]`, `e_out[i]`/`w_in[i]`,
`e_in[i]`/`w_out[i]` are ordered groups in the same 4-slot window on opposite
edges. The 158 `cfg` bits and `clk` sit in bands whose mirror on the opposite
edge holds no pin of the same kind in the same window (cfg low band on N/E,
high band on S/W; clk in the gap between signal windows). `cfg` and `clk` are
per-tile and are not mated pins: a cfg/clk pin may face a different cfg pad of
a neighbour across the seam. That is not a spec requirement here. At fabric
level the seam scan in `records/fabric-2x2.json` finds each such pad on its own
side of the seam (no unexpected conductor crosses), and the fabric DRC (#53)
reports no spacing violation between them.

The abutment evidence for spec row 4 is two records:

- `pin_abutment` in `records/step0-par.json`: `klt place-and-route` reports
  all four mated groups aligned — 16 pairs at `delta_um` 0.0, tolerance
  0.01 µm. The signoff manifest cites the response for item 11
  (`manifests/gf180-fpga.json`) and CI byte-compares the rendered signoff
  record (`manifests/run-signoff.sh --check`); `layout/run-par.sh --check`
  verifies the response's request inputs and the rescale where the PDK is
  installed, and does not re-run the flow.
- The seam scan in `records/fabric-2x2.json`: connectivity on the written
  2×2 stream at all four seams, 32 of 32 pairs connected and 0 unexpected
  conductors (fabric section below). CI replays it with a negative control
  (`layout/assemble-fabric.sh --check`, `layout/test-assemble-fabric.py`).

`records/abutment.json` is a third record of the same fact, and it is
frozen. `abut-check.py`, a step after place-and-route in `run-par.sh`, wrote
it on 2026-11-14 (`432f919`, klt 0.9.0): `klt interface-check` with a tile
and a renamed copy placed one pitch over — seam N/S `0,113.68`, regex
`n_(in|out)\[\d\]`; seam E/W `117.6,0`, regex `e_(in|out)\[\d\]`; both at
`tolerance_um` 0.0 with 8/8 pins ok, 0 misaligned, 0 no_partner. On
2026-12-07 #293 removed the script and that step (operator ruling of
2026-12-06): one fact was held by three records, this was the one no CI job
replayed, and its pin rename existed only for a scoping gap that klt 0.10.0
closes (`--pins-a`/`--pins-b`, klayout-tools#5778) at a release this repo
does not pin (`flow/pdk.json`). The record stays as committed because the
item 8 report cites it (`measurements/characterization.md`, `[seams]`). It
holds only `tile_gds`, `tile_w_um`, `tile_h_um` and `seams` — no stream
hash and no klt version — so it describes the 2026-11-14 tile and says
nothing about a later stream or pin.

How the frozen record was made, kept for reading it: `abut-check.py` renamed
the facing pins of the neighbour copy first. Why a rename and not `klt
interface-check --pair`, measured 2026-11-15 at klt 0.9.0 (base `56a179e`;
klayout-tools#5778): `--pair` is present at the pin and pairs the mated
groups correctly, but a one-seam check is not expressible with it — the pair
target must also match `--pins`, `--pins` is a single regex applied to both
blocks, and an in-scope label that matches no `--pair` rule falls back to
same-name pairing. A tile checked against a copy of itself (A and B the same
stream) therefore cannot keep the check scoped to one seam:

- The two N/S rules alone (`--pins '[ns]_(in|out)\[\d\]' --pair
  'n_out\[(\d+)\]=s_in[\1]' --pair 'n_in\[(\d+)\]=s_out[\1]'`, place
  `0,113.68`) exit 1: `--pair maps both 's_in[0]' and 'n_out[0]' to
  's_in[0]'` — B's own near-edge label falls back to same-name pairing and
  collides with the rule's target.
- Adding the reverse rules removes the fallback but pulls the opposite edge,
  a full tile pitch away, into scope: exit 3, `status=fail`, `pin_count` 16,
  8 ok, 8 misaligned.

The two checks covered the N/S and E/W seams of a 2×2; the corner relation
follows from the same tile. The script's last revision is `git show
07f213f:layout/abut-check.py`.

## 2×2 demonstration fabric (T1 row 7, issue #254)

`layout/fabric_2x2.gds` is the demonstration fabric of spec row 7: the one
routed tile, placed four times at orientation R0 on the tile pitch under a new
top cell `fabric_2x2`. No geometry is added — every seam connection is the
abutment of the tile's own edge pin pads — and nothing in
`logic_tile_routed.gds` is changed. `assemble-fabric.sh` rebuilds it from the
committed tile on the pinned klt interpreter (KLayout 0.30.12,
`flow/pdk.json`); it needs no PDK.

```bash
layout/assemble-fabric.sh          # rewrite layout/fabric_2x2.gds and layout/records/fabric-2x2.json
layout/assemble-fabric.sh --check  # rebuild into layout/.klt/assemble/, compare stream and record
```

`--check` returned `match` on 2026-12-03 and again on 2026-12-25, after the
tile had been rescaled (#358): the rebuilt stream is byte-identical
to the committed one, and the record re-derived from the committed stream is
byte-identical to the committed record. Both generation and replay require all
32 seam pairs to pass with zero unexpected conductors. Generation checks the
candidate before replacing the published stream and record.

### What was assembled

| | |
|---|---|
| Input tile | `layout/logic_tile_routed.gds`, top cell `logic_tile_routed`, 117.60 × 113.68 µm, dbu 0.001 µm, SHA-256 `ef7d3a2ba8718cb1f962f9182203aecdf88326e562921d1c62f103d89949dab8` |
| Tile revision | git blob `9707c77ec290650398009ac2335122e7d91fac83`, written by #358 as the exact rescale of blob `34cfb56e5fe74ef83b360e4cc100e073b5920735`; the geometry was last written by `432f9196ba5205fcfe0ef69d14957ecbf1c2b929` (the 24 µm tapcell re-run). Replay computes the blob ID from the input bytes, including in a shallow checkout |
| PDK pin | open_pdks `f6eeac7dad085ffcc829ccfd721f7b4ce39edcf7`, variant `gf180mcuD`, library `gf180mcu_fd_sc_mcu7t5v0` at `tt_025C_5v00` (`flow/pdk.json`, `layout/par.json`); klt pin `klayout-tools==0.9.2`, KLayout `0.30.12` (at that run; current pin above) |
| Fabric stream | `layout/fabric_2x2.gds`, top cell `fabric_2x2`, dbu 0.001 µm, 235.20 × 227.36 µm, SHA-256 `0a655ac04cd02db0341862dd26661e600e44946fb0405891d4820295e8450d96` |
| Record | `layout/records/fabric-2x2.json` |

| Placement | Cell | Origin (µm) | Orientation | Bbox (µm) |
|---|---|---|---|---|
| `tile_x0_y0` | `logic_tile_routed` | (0, 0) | R0 | (0, 0) – (117.6, 113.68) |
| `tile_x1_y0` | `logic_tile_routed` | (117.6, 0) | R0 | (117.6, 0) – (235.2, 113.68) |
| `tile_x0_y1` | `logic_tile_routed` | (0, 113.68) | R0 | (0, 113.68) – (117.6, 227.36) |
| `tile_x1_y1` | `logic_tile_routed` | (117.6, 113.68) | R0 | (117.6, 113.68) – (235.2, 227.36) |

The stream is reopened after writing and the record is derived from those
bytes: one top cell, four instances, each `logic_tile_routed` at the origins
above with rot 0 and no mirror.

### Seam connectivity: 32 of 32 intended pairs, nothing else crosses

The two `klt interface-check` runs in `records/abutment.json` measure pin
alignment on one N/S and one E/W seam of a tile against a renamed copy. The
fabric record measures **connectivity** on the written stream at all four
internal seams. Method: for every drawn layer, clip the flattened fabric to a
±0.6 µm strip about the seam line and merge; a polygon with area on both sides
of the seam is a cross-seam conductor, identified by the tile pin labels it
covers.

| Seam | Line | Tiles | Pad layer | Pairs connected | Unexpected conductors |
|---|---|---|---|---|---|
| `ew_y0` | x = 117.6 µm | `tile_x0_y0` · `tile_x1_y0` | Metal3 (42/0) | 8 / 8 | 0 |
| `ew_y1` | x = 117.6 µm | `tile_x0_y1` · `tile_x1_y1` | Metal3 (42/0) | 8 / 8 | 0 |
| `ns_x0` | y = 113.68 µm | `tile_x0_y0` · `tile_x0_y1` | Metal2 (36/0) | 8 / 8 | 0 |
| `ns_x1` | y = 113.68 µm | `tile_x1_y0` · `tile_x1_y1` | Metal2 (36/0) | 8 / 8 | 0 |

Each seam joins eight signal pairs, four tracks in each direction at the same
track index: on an E/W seam the left tile's `e_out[t]` meets the right tile's
`w_in[t]` and its `e_in[t]` the right tile's `w_out[t]`; on an N/S seam the
lower tile's `n_out[t]` meets the upper tile's `s_in[t]` and its `n_in[t]` the
upper tile's `s_out[t]`. Every one of the 32 pairs is a single conductor that
holds exactly those two pads and no other pin, which rules out opens and
crossed track indices alike — a crossed index would merge `e_out[0]` with
`w_in[1]`, and no such conductor exists. No conductor on any other layer spans
a seam: not the other metals, the vias, poly or diffusion. The only other
cross-seam geometry is the per-tile die outline on 0/0, a non-conducting marker
layer, which abuts as the tile boundaries meet. The layers scanned as
conducting are the stackup of `records/erc-supply-spec.json` plus nwell, Comp
and the two plus layers; the per-pair list with bounding boxes is in the record.

### Boundary tracks, configuration, clock and supplies

- **Boundary tracks.** The fabric's 32 input and 32 output tracks are the
  perimeter edges of the corner tiles — south and west for `tile_x0_y0`,
  south and east for `tile_x1_y0`, north and west for `tile_x0_y1`, north and
  east for `tile_x1_y1` — four of each per edge. They stay the tiles' own pin
  shapes and labels; the assembly promotes none of them to a `fabric_2x2`
  top-level port.
- **Configuration and clock.** `cfg` and `clk` are per-tile pins and are not
  mated across seams. The tile places its cfg bands so that the two edges
  facing a seam carry them in disjoint windows: on an N/S seam the lower
  tile's north band `cfg[0..41]` (label x 5.0–51.0 µm) faces the upper tile's
  south band `cfg[42..79]` (x 71.1–112.6 µm); on an E/W seam the left tile's
  east band `cfg[80..121]` (y 3.9–49.8 µm) faces the right tile's west band
  `cfg[122..157]` (y 68.9–108.1 µm). `clk` sits on each tile's south edge
  (x 60.9–61.18 µm), in the lower tile's gap between `n_out[3]` and
  `n_in[0]` on each N/S seam. The seam-facing cfg pads on all four seams
  and the upper clock pads on the two N/S seams reach the seam line.
  The scan finds each of these pads on its own side of the seam. The closest
  approach to geometry on the neighbour's matching layer, within ±1.2 µm of
  the seam, is 0.37 µm on the N/S seams and 0.464 µm on the E/W seams.
  The upper tile's `clk` pad is 0.84 µm from the lower tile's `n_in[0]` pad.
- **Clock and configuration access.** The clocks of `tile_x0_y0` and
  `tile_x1_y0` are exposed on the fabric's south perimeter. The clocks of
  `tile_x0_y1` and `tile_x1_y1` are enclosed at the N/S seams. Each tile also
  has two cfg bands facing neighbours, leaving only part of its 158-bit port
  on the perimeter. The GDS has no routed common clock or fabric-level
  configuration distribution. The RTL bench drives one shared clock and
  four independent configuration buses.
- **Supplies.** Each tile's PDN — the Metal5 (81/0) VDD/VSS stripes at
  y = 93.52 and 48.72 µm, the Metal4 (46/0) straps and the Metal1 rails —
  spans x 5.6–112.0 µm and stops short of the tile boundary on every side. No
  supply shape spans a seam (`supply_layers_crossing` is empty in the
  record), so the fabric holds four separate VDD islands and four separate
  VSS islands, labelled `VDD`/`VSS` once each per tile on 81/10, with no
  top-level supply connection.

### Fabric DRC (spec row 8, issue #53): clean on the curated deck

`drc/fabric.drc.json` is `klt drc --deck gf180mcu --engine curated --pdk gf180mcuD`
on the committed bytes of `layout/fabric_2x2.gds`, top cell `fabric_2x2`, at
the PDK pin of `flow/pdk.json` (open_pdks `f6eeac7`): klt `0.9.2`, KLayout
`0.30.12`, `klayout_version_mismatch: false`. No waivers, no `--rules`, no
`--allow-deck-errors` or `--allow-missing-host-tools`. From the repo root on a
host with the pinned PDK:

```bash
layout/assemble-fabric.sh --check            # must print match first
source flow/pdk-root.sh && pdk_init
source flow/klt.sh
klt drc layout/fabric_2x2.gds --top fabric_2x2 --engine curated \
  --deck gf180mcu --pdk gf180mcuD --pdk-root "$PDK_ROOT" --format json \
  > layout/drc/fabric.drc.json
klt drc --check layout/drc/fabric.drc.json    # status: match
```

| | fabric, `drc/fabric.drc.json` | tile, `drc/tile.drc.json` |
|---|---|---|
| status | **`clean`, 0 violations** | `clean`, 0 violations |
| rules checked / skipped / unmodeled | 72 / 54 / 210 | 72 / 54 / 210 |
| input hash | `sha256:0a655ac0...8450d96` = `sha256sum layout/fabric_2x2.gds` = `fabric.sha256` in `records/fabric-2x2.json` | `sha256:ef7d3a2b...949dab8` |
| deck hash | `sha256:c3f2cce49000857a3a71cb65203aabf0eb27cd0ee6b1c60e29792355c455c4b1` | same deck |
| klt | 0.9.2 | 0.9.2 |
| `klt drc --check` at the pinned klt | `match` | `match` |

`klt drc --check` is the cheap mode: it re-hashes the input and the deck and
compares both with the report. A second run of the command reproduces the
committed report byte for byte.

**What the run covers.** The curated engine checks every rule against the whole
top cell flattened (`Cell.begin_shapes_rec`), so the four tile instances and
the geometry between them are checked as one layout: the 32 abutting pin pairs
and the seam-facing cfg/clk clearances quoted above are inside the 72 rules,
and none fires. That this is not vacuous was checked, not assumed (diagnostics,
not committed evidence): two tiles placed at the E/W pitch are clean, and the
same two pulled 0.14 µm apart give 8 × `metal3.space.1`, one per pin pair,
every marker inside the 0.14 µm gap (x 117.60–117.74 µm) and attributed to the
top cell rather than to either instance.

The active tile and fabric reports use the same released `gf180mcu` deck.
Its hash moved from `cf44de63…` in klt 0.9.0 and 0.9.1 to `c3f2cce4…` in
0.9.2 (#102) when two MIM capacitor device-extraction entries changed
(`top_plate_requires_interacting`, 2AMLogic/klayout-tools#3440). A diagnostic
fabric run under 0.9.0 also returned `clean` and differed from the committed
fabric report only in `provenance`.

Coverage, verbatim from the report and identical to the tile report's:

- `layers_in_stream_without_rules`: `0/0, 21/10, 34/10, 36/10, 42/10, 63/63, 81/10, 204/10`
- `rules_skipped` (54, none of them waivers; rules the curated deck marks
  inapplicable to this stream): `bjt.separation.comp.1`, `cap_mk.ongrid.1`,
  `comp.separation.guard_ring_mk.1`, `comp.tap_distance.nwell.lv.1`,
  `comp.tap_distance.psub.lv.1`, `diode_mk.ongrid.1`, `dnwell.ongrid.1`,
  `drc_bjt.ongrid.1`, `efuse_mk.*` (3), `esd.*` (7), `fusetop.ongrid.1`,
  `ldmos_xtor.enclosing.mvpsd.1`, `metal{1..5,top}.separation.guard_ring_mk.1`,
  `metaltop.{ongrid,space,width}.1`, `mim.*` (3), `mim_l_mk.ongrid.1`,
  `mvpsd.*` (1), `mvsd.*` (3), `nwell/poly2.separation.guard_ring_mk.1`,
  `pad.*` (2), `plfuse.*` (6), `poly2.enclosing.sab.1`, `res_mk.ongrid.1`,
  `resistor.ongrid.1`, `sab.*` (4). The report contains the full list.
- `deck_scope`: `10.4.2 MIM Option B`, `10.7 DRC_BJT Mark Layer`, `7.12 Contact`,
  `7.13 Metaln`, `7.14 Vian`, `7.15 MetalTop`, `7.4 Nwell`, `7.5 Comp`,
  `7.7 Poly2`, `7.8 Nplus`, `7.9 Pplus`, `9.1 Bond Pad`, `EF`, `ESD`, `GR`,
  `MDN`, `MDP`, `OFFGRID`, `SB`

**Read "clean" as deck-scoped, exactly as for the tile.** It means none of the
72 rules the curated deck models fires on the flattened fabric. It is not the
foundry deck: the 210 `unmodeled_rules`, the 54 skipped rules and the 8
rule-free drawn layers above are unchecked by this run; the PDK-native result
is in "PDK-native DRC" below, and it is not clean. The spec row 8 target also
needs LVS on the assembled fabric; see "Fabric LVS" below for why it is not
claimed. Fabric timing is not claimed.

The signoff CI job runs `klt drc --check` on every `layout/drc/*.drc.json`.
Full replay (`klt drc --check --rerun`) also reproduces the fabric verdict,
but klt 0.9.2 exits 3 on `provenance.pdk` (`fresh: null`) because replay
omits `--pdk`/`--pdk-root` (2AMLogic/klayout-tools#6986, fixed after 0.9.2).

### Fabric LVS (spec row 8, issue #352)

**Against the fabric as `rtl/fabric_2x2.v` describes it, LVS is `mismatch`.**
The RTL drives all four tiles from one `clk`; the layout has no routed common
clock, so it holds four separate clock nets. With one `clk` port per tile in
the reference, and nothing else changed, the compare is `match` with 0 errors.
**The spec row 8 target is not claimed**: whether a compare that leaves out the
common clock can satisfy it is a spec question, not decided here.

```bash
layout/run-fabric-lvs.sh          # regenerate records/fabric-lvs/ (needs yosys and the pinned PDK)
layout/run-fabric-lvs.sh --check  # regenerate the references and requests, compare, and klt --check the reports
```

| Case (`records/fabric-lvs/<case>.*`) | Reference | Result |
|---|---|---|
| `rtl` | as `rtl/fabric_2x2.v`, `clk` shared | **`mismatch`**, 17 errors: `net.split` on three `CLK` and all eight supply nets, and six `topology` entries on the clock buffers |
| `splitclk` | one `clk` port per tile | **`match`**, 0 errors |
| `nc-swap` | `splitclk`, with the sinks of `e_out[0]` and `e_out[1]` exchanged on the `tile_x0_y0` / `tile_x1_y0` seam | `mismatch`, 2 errors (negative control) |
| `nc-open` | `splitclk`, with `e_out[0] → w_in[0]` on that seam removed | `mismatch`, 10 errors (negative control) |

The supply `net.split` errors in `rtl` and `nc-open` appear only in a compare
that has already failed; `splitclk` has none. The controls use the request
options of `splitclk`, anchors included. They are run against `splitclk`
because a control against the `rtl` case, which already mismatches, would show
nothing.

**Binding.** `extract.json` (`klt extract`, `klt extract --check`) records the
SHA-256 of `layout/fabric_2x2.gds` (`0a655ac0…`) and of the netlist it wrote,
`extract.spice` (`8905f0fc…`, byte-identical before and after the stream was
rescaled to 0.001 µm, #358). Each `*.lvs.json` records the hash of
`extract.spice` and of its reference. The `--check` mode verifies each link,
and regenerates each reference and request from its sources, so a stale file
fails. `klt lvs --check` reporting `match` means the inputs are unchanged, not
that the compare matched: the script also asserts each verdict in the table.

**References.** Each is the as-built tile netlist
(`logic_tile_routed_routed.v`), verbatim, plus a generated `fabric_2x2` module
with four instances. Yosys elaborates `rtl/fabric_2x2.v` with the tile as a
black box and the connections are read from its output; none is written by
hand. As for the tile, cells are pin-only black boxes on both sides.

**Pairing layout pins with reference pins.** The layout's labels are the tile's
own, so four nets are called `cfg[0]` (`cfg[0]`, `cfg[0]$1`, … in SPICE).
Name anchoring cannot separate them, and by topology alone the compare does not
converge on this four-fold symmetric design (`mismatch`). Each request
therefore lists `hints.same_nets` pairs for the reference's top-level ports:
the label's text says which tile pin it is, and its position says which tile,
from the tile size in `records/fabric-2x2.json`. These include every `cfg` bit
and boundary track (and each `clk` when split), so **which `cfg` port belongs
to which tile position is established**: the pairing comes from geometry and
the compare must confirm it (`must_match`). In `rtl` the one shared `clk` is
on four layout nets and is left unhinted. **No seam net or internal net is
hinted**; the seam connections are established by the compare.

Because only the written SPICE spells the four nets apart, the layout side is
pre-extracted (`layout.netlist`) rather than extracted inline as for the tile
(2AMLogic/klayout-tools#11197).

**What it does not verify.** The pin pairing relies on the tile's labels being
on the right shapes, as the tile compare does. It does not verify a common
clock (there is none), a configuration distribution (there is none), anything
inside the library cells, or timing.

**Enclosed `cfg` and `clk` pins** (the cfg bands facing a seam, and the clocks
of the upper tiles) are compared as ordinary top-level pins of their own nets.
A match says each reaches the right cell pins, not that anything outside the
fabric can reach it.

**Supplies and `power_connectivity`.** The gate-level reference carries no
supplies, and the compare's `status` does not cover them. The check was left on
and every report carries **`power_connectivity.status: mismatch`**, two
`power.inconsistent_pin_net` findings: `VDD` and `VSS` each reach four nets.
That is the four PDN islands of the stream, and expected for it. It also means
this report does not confirm that each tile's cells reach that tile's rail:
the check groups by pin name across the whole fabric and cannot express one
net per tile. Supply evidence for the fabric is the four-island ERC below. (An
inline-extraction request reports `match` here, because all four nets are
called `VDD`; that is a false pass, 2AMLogic/klayout-tools#11196.)

### Fabric supply ERC (issue #352)

`layout/run-fabric-erc.sh` runs `klt erc` (klt `0.9.2`, `--deck gf180mcu
--findings-only --compact`) on `fabric_2x2.gds`; `--check` regenerates the
spec, re-hashes the inputs and requires `clean`. The spec is the tile's (`erc-supply-spec.json`)
with `"islands": 4` on `VDD` and `VSS` and the substrate boxes repeated at the
four tile origins.

| | |
|---|---|
| Result | `erc_status: clean`, 0 findings |
| Supplies | `VDD` and `VSS`, each 4 declared islands, 4 matched |
| N-well tie | `nwell_tie`, derived from drawn layers, checked |
| Substrate tie | `substrate_tie`, **asserted** by 56 `well_boxes` (the tile's 14, four times), checked by well assertion only |

The same spec with `"islands": 1` returns `violations`
(`erc.unconnected_net`), so the island count is being checked (a diagnostic,
not committed).

Coverage disclosures, as for the tile:

- `layers_in_stream_without_declaration`: `21/10, 63/63, 204/10` with the
  curated `gf180mcu` deck named, as for the tile since #358; the run says
  nothing about them.
- `well_assertion_coverage`: `uncovered_tap_area_um2: 4909.14` of
  `drawn_tap_area_um2: 7971.23` (`uncovered_tap_fraction: 0.616`, the tile's
  fraction). As for the tile, why that area is uncovered was not measured.
- `erc.supply_short.substrate` is evaluated (`--deck gf180mcu`, as for the
  tile) with no finding. Not an IR-drop or EM result.

The four islands are not connected to each other. `clean` means each island
set is as declared and tied, not that the fabric has a power distribution
network.

### Bitstream evidence on the assembly

The row-7 bitstream checks ran at **RTL level** on `rtl/fabric_2x2.v`, an RTL
model of the physical abutment of four `logic_tile_routed` tiles. The stamped
wrapper names the eastward crossing `E1BEG → W1END`, westward `W1BEG → E1END`,
northward `N1BEG → S1END` and southward `S1BEG → N1END`. In the stamped
FABulous `rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv`, each BEG drives the
same-direction END on its neighbour. A mapped assembly bitstream would need
a corresponding translation of the receiving endpoints.
Configurations are composed per tile from the stamped single-tile bit layout
(`verification/common/bitstream/logic4_configmem.map`) and the matrix select
codes of the stamped switch matrix; they are not produced by nextpnr or
FABulous `bit_gen`. The committed results are
`verification/fabric/records/bitstream-2x2.result.json` (runner verdict) and
`bitstream-2x2.paths.txt` (configuration, route, expectation and check count
per route); replay with `verification/fabric/run.sh`.

| Route | Seam crossings | Observed |
|---|---|---|
| `ew` | both E/W seams, both directions: LUT-to-LUT forward, track-forwarding reverse | 32 / 32 vectors |
| `ns` | both N/S seams, both directions | 32 / 32 |
| `l1`–`l4` | two seams each, through three tiles, turning in the middle tile | 32 / 32 each |
| `u` | three seams through all four tiles | 32 / 32 |
| `reg_src` | a registered BEL output crosses a seam into a neighbour LUT; enable and reset from the source tile's boundary | 32 / 32 cycles |
| `reg_en` | the neighbour's track carries the clock enable across the seam for the receiving tile's FF | 32 / 32 |

All four tracks of a route carry distinct random patterns and every boundary
output off the route must stay 0, so a crossed index, an open seam or a stray
select fails the check: 288 checks, 0 failures. The negative control — the
same fabric with tracks 0 and 1 crossed at one seam — fails on its first
vector. What this does **not** cover: a FABulous-generated bitstream for a
2×2 LOGIC4 fabric (the stamped fabric description is a 3×3 cross with one
LOGIC4 tile and the stamped harness has no inter-tile routing, so no
nextpnr-mapped, `bit_gen`-produced assembly stream exists); the frame-interface
model of `tb_logic_tile_bitstream.v`; gate-level or SDF-annotated simulation
of the assembly. Row 7's "bitstream-level tests on the assembly" is therefore
covered only at RTL with hand-composed configuration, and the mapped-bitstream
path stays unverified.

### Timing

The tile this fabric is built from **misses 20 ns setup**: at `ss_125C_1v62`
and `ss_n40C_1v62`, worst setup slack is −25.41 / −24.08 ns (LEF-only) and
−31.74 / −30.72 ns (fully annotated SPEF), 20 endpoints each, and with SPEF
`tt_025C_1v80` also fails (−0.56 ns)
([tile characterization](../measurements/characterization.md)). Those are tile
measurements. No timing has been measured on the assembled fabric: the
inter-tile connections, the seam abutments and the four separate PDN islands
are not characterised, and fabric timing requires its own evidence. ADR-0007
proposes a tile change and remains a separate decision; nothing here relaxes
the limits.

## Stream database unit (issue #358): both streams at 0.001 µm

The PDK's own deck requires a database unit of 0.001 µm and marks the whole
die at any other unit (its `DBU` rule, found by #353). `klt place-and-route`
writes its merged GDS at 0.0005 µm (2AMLogic/klayout-tools#11211) and its
`output_dbu_um` accepts only a refinement, so until #358 both committed
streams sat at 0.0005 µm. They now sit at 0.001 µm, and **no shape moved**:
every stored database-unit value of each stream was even, so the coarser unit
is an exact halving with nothing rounded.

`layout/rescale.sh` is the last step of `layout/run-par.sh`. It runs `klt
rescale`, from the `klt_spec` pin like every other verb, which divides
every stored value by one whole factor and refuses, writing nothing, any
value or path outline that would round. It then proves the copy with
`layout/rescale.py --verify`, a comparison of its own on the pinned klt
environment's KLayout engine that does not rely on the verb: every stored value of the copy times the factor must
equal the source's, in every cell, with cell names, text strings and instance
transforms unchanged, and the flattened streams must XOR to nothing once the
copy is refined back onto the source unit. The stream under `layout/` is
replaced only after both hold. `records/rescale.json` binds source and target
by SHA-256 and carries the proof.

| | tile, `logic_tile_routed.gds` | fabric, `fabric_2x2.gds` |
|---|---|---|
| dbu | 0.0005 → **0.001 µm** | 0.0005 → **0.001 µm** |
| SHA-256 | `ecf5be0a…1eea2f56b662` → `ef7d3a2ba8718cb1f962f9182203aecdf88326e562921d1c62f103d89949dab8` | `d18debd9…6b03e81` → `0a655ac04cd02db0341862dd26661e600e44946fb0405891d4820295e8450d96` |
| stored database-unit values compared (copy × 2 against the 0.0005 µm stream) | 54 305, 0 differing | 54 313, 0 differing |
| shapes (box / path / polygon / text), instances | 1 251 / 2 700 / 177 / 431, 2 931 | same shapes, 2 935 instances |
| flattened layers XORed | 26: 0 polygons, 0 µm² | 26: 0 polygons, 0 µm² |
| per-layer drawn area, 0.0005 µm vs 0.001 µm stream | identical | identical |

The tile row is `records/rescale.json`. The fabric row is the same proof run
once, on 2026-12-25, against the old fabric (`git show 5771205d…:layout/fabric_2x2.gds`
piped to `layout/rescale.py --verify` beside the committed stream), and it is
backed by construction: the fabric was **not** rescaled on its own.
`layout/assemble-fabric.sh` rebuilt it from the rescaled tile, and the result
is byte-identical to `klt rescale` applied to the old fabric directly (both
`0a655ac0…`), so tile and fabric moved onto the new unit by the same factor.
The assembled fabric's extracted netlist `records/fabric-lvs/extract.spice` is
byte-identical to the one extracted from the 0.0005 µm stream (`8905f0fc…`),
and its four LVS reports did not change.

Re-run on the new bytes on 2026-12-25, with these results: curated DRC
(`clean`, 0 violations on both streams; the reports differ from their
predecessors only in the input hash and `dbu_um`), tile LVS (`match`), tile
and fabric ERC (`clean`; both now name the curated deck so the substrate path
between supplies is evaluated, which the pinned grader requires of item 11 —
see "Supply ERC"), fabric LVS (the same four verdicts), PDK-native DRC (7 findings
on each stream, `DBU` gone, densities unchanged), the item 2 attestation and
the signoff record. Deliberately **not** re-run: the timing and extraction
measurements under `measurements/` (append-only, and bound to the DEF, which
did not change) and `records/lvs-vs-synth.json` (frozen, issue #106).
`records/step0-par.json`, also left alone here, was regenerated afterwards in
#363 (below). The reports left as recorded that name the 0.0005 µm tile
`ecf5be0a…` still describe that stream, which is the same layout in
micrometres.

```bash
layout/rescale.sh --check layout/logic_tile_routed.gds layout/records/rescale.json
```

re-derives the committed tile from the 0.0005 µm stream retained in git
history (the commit is in the record), byte-compares the two and repeats the
proof. On 2026-12-25 a second full `layout/run-par.sh` was also run, as a
diagnostic (not committed evidence), on a worker host with klt 0.9.2 at the
pin and OpenROAD `26Q3-1510-g6cb3f2b704`, the engine the committed response
records: it reproduced the place-and-route stream `ecf5be0a…`, the DEF, the
as-built netlist and, through this step, the committed 0.001 µm stream
`ef7d3a2b…`, each byte for byte. Its response matched `records/step0-par.json`
in every figure and differed only in what a klt 0.9.0 → 0.9.2 record picks
up: the klt version, the `overflow_regions` field 0.9.2 adds, and the per-run
engine-log ids and script hashes. The response it was compared with is the klt
0.9.0 one, kept at `e143192`.

**Response regenerated at the pin (2026-12-25, #363).** A further full
`layout/run-par.sh`, on a worker host with klt 0.9.2 at the pin and OpenROAD
`26Q3-1510-g6cb3f2b704`, reproduced every artifact byte for byte: the
place-and-route stream `ecf5be0a…`, the DEF `0b8fa71b…`, the as-built netlist
`0e6d3f57…` and, through this step, the committed 0.001 µm stream
`ef7d3a2b…`; `par.json` did not change either. Its response, with the path
rewrite the script applies, is the committed `records/step0-par.json`; the
fields in which it differs from the klt 0.9.0 one are listed under "Result"
above. The one other file a fresh run rewrites is `records/rescale.json`:
`layout/rescale.sh` retains a run's source only while HEAD still holds that
stream at `layout/logic_tile_routed.gds`, and since #358 HEAD holds the 0.001
µm target instead. The rewritten record loses `source.git`, and `--check` on
it could no longer re-derive the tile from history. The committed record
therefore stays the one #358 wrote: its target hash is `ef7d3a2b…`, which this
run reproduced.

**Retention rule (2026-12-25, #366).** `layout/rescale.sh` records HEAD when it
holds the caller's input stream at the target's path. On a re-run, it reuses
the recorded commit if the source hash and path match and the commit is a
reachable ancestor holding those bytes. Otherwise it searches the visible
history of the path, including merged side branches. If that search finds no
match, a shallow clone can keep a matching record whose commit or ancestry
is missing from the clone. A source with no retained commit has `source.git`
set to `null`. The rescale step was then re-run on
`5771205d…:layout/logic_tile_routed.gds` (`ecf5be0a…`) as `run-par.sh` runs it:
it wrote `records/rescale.json` byte-identical to the committed one, and
`--check` on it re-derived the tile from `5771205d…` and matched.

**Single pin (2026-12-29, #364).** Until then `klt rescale` came from a
second, scoped git pin (klt 0.10.11), because no PyPI release carried the verb.
At `klt_spec` 0.10.14 (KLayout 0.30.14), re-running the step on
`5771205d…:layout/logic_tile_routed.gds` reproduced the committed tile
`ef7d3a2b…` byte for byte, and `klt rescale` on
`5771205d…:layout/fabric_2x2.gds` reproduced the committed fabric `0a655ac0…`,
with the fabric proof again 54 313 values compared, 0 differing.

`layout/run-par.sh --check` runs `klt place-and-route --check` and then this
rescale check, and the `signoff` CI job runs the rescale check with a full
checkout; `layout/test-rescale.py` there is the regression net (an off-grid
stream is refused with nothing written, a copy that differs from its source
fails the proof, and a re-run after the landing keeps the commit that retains
the source). The fabric follows from `layout/assemble-fabric.sh --check`.
`records/step0-par.json` still records `gds_dbu_um: 0.0005`: that is the
stream place-and-route wrote, the source of the rescale, not the one
committed.

## Item 2 attestation

`layout/records/item2-attest.json` is `klt signoff --attest 2` over
`logic_tile_routed.gds` (stream hash pinned, generator `layout/run-par.sh`,
regenerated hash taken after `run-par.sh --check` returned `match`). It is
cited from `manifests/gf180-fpga.json`; `manifests/run-signoff.sh --check`
reports item 2 `met`. The klt that produced the envelope is the one the
envelope records, `provenance.klt_version`; that version is deliberately not
restated here, because a pin bump rewrites the envelope and not the prose
beside it.

Where the claim is checked: the `signoff` CI job re-attests from the committed
stream only (it has no PDK checkout or OpenROAD), so it proves the envelope
still binds to the committed GDS. The regeneration claim (that `run-par.sh`
reproduces that stream) is verified by `layout/run-par.sh --check` on a host
with `flow/setup-pdk.sh` done, and is gated when the record is rewritten by
`manifests/run-signoff.sh`. CI does not re-prove it; no separate CI job does
yet.

## DRC (T1 item 3, issue #23): clean on the curated deck

On 2026-12-03, klt 0.9.2 regenerated `drc/tile.drc.json` from the committed
`logic_tile_routed.gds` with the curated `gf180mcu` deck (`c3f2cce4…`),
KLayout 0.30.12 and the pinned gf180mcuD PDK (open_pdks `f6eeac7`), and again
on 2026-12-25 from the 0.001 µm stream (#358): same verdict, and the report
differs from its predecessor only in `dbu_um` and the input hash.
The tile is **clean, with zero violations**. At the repository pin,
`klt drc --check layout/drc/tile.drc.json` returns `match` for both the
input and the deck. Only the report's provenance changed from the
[archived klt 0.9.0 tile report](https://github.com/2AMLogic/gf180-fpga/blob/1ac27b96586c72f9657cca4554ec592ba51a4005/layout/drc/tile.drc.json).

With `flow/klt.sh` sourced and the PDK root verified as in the fabric run above,
reproduce the tile report from the repository root with

```bash
klt drc layout/logic_tile_routed.gds --top logic_tile_routed --engine curated \
  --deck gf180mcu --pdk gf180mcuD --pdk-root "$PDK_ROOT" --format json
```

Both November runs used the same klt 0.9.0 deck to measure the effect of tapcell pitch.

| | 2026-11-14 (24 µm pitch) | 2026-11-05 (40 µm pitch) |
|---|---|---|
| status | **`clean`, 0 violations** | `violations`, 46 |
| rules | none | `comp.tap_distance.{nwell,psub}.mv.1`, 23 each |
| input hash | `sha256:ef7d3a2b...949dab8` (equals the committed GDS) | `sha256:d71889f0...b582d634a` |
| deck hash | `sha256:cf44de63f0a5b01c1d09c4d58e0535e990aa4b070bcaae17fd3a94a67a1d97e1` | *same deck* |
| rules checked / skipped / unmodeled | 72 / 54 / 210 | *identical* |

Reducing the pitch from 40 to 24 µm cleared all 46 MV tap-distance violations
with identical rule coverage. Both runs used the full curated rule selection
without waivers. See “Tapcell pitch and MV tap distance” above.

T1 item 3 grades **`met`** in `manifests/gf180-fpga.signoff.json`, citing
the active tile report. Scope of that verdict is the curated
deck only — the PDK-native deck does not return clean (see "PDK-native DRC"
below).

Coverage, verbatim from the report:

- `layers_in_stream_without_rules`: `0/0, 21/10, 34/10, 36/10, 42/10, 63/63, 81/10, 204/10`
- `rules_skipped` (54, none of them waivers; rules the curated deck marks
  inapplicable to this stream): `bjt.separation.comp.1`, `cap_mk.ongrid.1`,
  `comp.separation.guard_ring_mk.1`, `comp.tap_distance.nwell.lv.1`,
  `comp.tap_distance.psub.lv.1`, `diode_mk.ongrid.1`, `dnwell.ongrid.1`,
  `drc_bjt.ongrid.1`, `efuse_mk.*` (3), `esd.*` (7), `fusetop.ongrid.1`,
  `ldmos_xtor.enclosing.mvpsd.1`, `metal{1..5,top}.separation.guard_ring_mk.1`,
  `metaltop.{ongrid,space,width}.1`, `mim.*` (3), `mim_l_mk.ongrid.1`,
  `mvpsd/mvsd.*` (4), `nwell/poly2.*guard_ring_mk.1`, `pad.*` (2),
  `plfuse.*` (6), `poly2.enclosing.sab.1`, `res_mk.ongrid.1`,
  `resistor.ongrid.1`, `sab.*` (4). The report contains the full list.
- `deck_scope`: `10.4.2 MIM Option B`, `10.7 DRC_BJT Mark Layer`, `7.12 Contact`,
  `7.13 Metaln`, `7.14 Vian`, `7.15 MetalTop`, `7.4 Nwell`, `7.5 Comp`,
  `7.7 Poly2`, `7.8 Nplus`, `7.9 Pplus`, `9.1 Bond Pad`, `EF`, `ESD`, `GR`,
  `MDN`, `MDP`, `OFFGRID`, `SB`

The curated deck lists 210 `unmodeled_rules`; it is not the full PDK deck.

**Read "clean" as deck-scoped.** `klt signoff` grades item 3 on
`status: "clean"` alone, and this deck lists 210 `unmodeled_rules` plus the 54
skipped and 8 rule-free drawn layers quoted above — it is not the full PDK deck.
A clean curated-deck verdict is evidence that nothing in those **72** rules
fires, and not evidence that the tile passes the foundry deck. The PDK's own
deck is reported separately in "PDK-native DRC" below.

**Reading the fix.** Both rules were the MV (15 µm) tap-distance rules, selected
because the 5V library carries Dualgate (55/0), and they were evaluated on the
placed design rather than on standalone cells — a real finding, as #23 judged.
The fix was denser well ties, **not** a floorplan or area change: the die and
core are byte-identical inputs (`floorplan.method: explicit`) and the tile cell
set is unchanged, so no spec decision was needed or taken. The fabric-level
check is #53.

## PDK-native DRC (issue #353): 7 findings on each stream

Run on 2026-12-25 with the PDK's own
`libs.tech/klayout/tech/drc/gf180mcu.drc` (open_pdks `f6eeac7`), through klt
`0.9.2` and a standalone KLayout `0.30.12` (the deck needs 0.30.9 or newer):
first on the 0.0005 µm streams, then again the same day on the 0.001 µm
streams of #358. Neither stream is clean: each report has `status:
"violations"` with 7 findings, one marker per rule, each covering the whole
die. The first run had 8 per stream; the eighth was `DBU`, gone since #358.
No finding is waived.

| | tile, `drc-native/tile.drc.json` | fabric, `drc-native/fabric.drc.json` |
|---|---|---|
| input hash | `sha256:ef7d3a2b...949dab8` | `sha256:0a655ac0...8450d96` |
| deck hash | `sha256:e7c7d259...4bc65d8` | same |
| deck include tree (6 files) | `sha256:8af3b487...0fbc4` | same |
| deck options | `variant=gf180mcuD`, `threads=2` | same |

`variant=gf180mcuD` selects the deck's defaults: 5 metal layers, 11K top metal,
MIM option B, all rule decks, `run_mode=deep`. The reports list 771 declared
rule categories in `coverage.rule_categories`. klt records
`coverage.known: false` for a native deck: it cannot measure which rules
evaluated geometry, so a category without a marker is "no marker", not proof
that the rule was exercised.

### Findings

| rule ID | tile count | fabric count | group | measured, both streams | reason |
|---|---|---|---|---|---|
| `DCF.1b` | 1 | 1 | expected at tile level | COMP 14.91 % (rule: >= 25 %) | global density; needs chip-level dummy COMP fill |
| `M1.4` | 1 | 1 | expected at tile level | Metal1 27.50 % (rule: > 30 %) | whole-die coverage; chip-level dummy metal fill |
| `M2.4` | 1 | 1 | expected at tile level | Metal2 18.01 % | same |
| `M3.4` | 1 | 1 | expected at tile level | Metal3 17.68 % | same |
| `M4.4` | 1 | 1 | expected at tile level | Metal4 18.00 % | same |
| `M5.4` | 1 | 1 | expected at tile level | Metal5 7.13 % | same |
| `MT.3` | 1 | 1 | expected at tile level | top metal (Metal5 on this stack) 7.13 % | same |
| `DBU` | 0 (was 1) | 0 (was 1) | tool behaviour | database unit 0.001 µm (rule: 0.001); the 0.0005 µm streams failed it | not a shape defect, but a real property of the streams; closed by #358 (2AMLogic/klayout-tools#11211 tracks why `klt place-and-route` writes 0.0005 µm) |

**Real tile geometry: none.** No width, spacing, enclosure, off-grid or
antenna category has a marker on either stream. The densities are the area of
drawn plus dummy shapes over the top cell's bounding box, measured with the
`klayout` Python module; they are diagnostics, not part of the reports. The
streams carry no dummy fill. The densities are the same on the 0.0005 µm and
the 0.001 µm streams; the only finding the rescale removed is `DBU`.

### Negative control

`drc-native/m1-negative.gds` is one 0.10 × 5 µm Metal1 (34/0) box in top cell
`m1_negative`, database unit 0.001 µm. `drc-native/m1-negative.drc.json` has
`M1.1` in `rule_counts` (it also has the density rules that fire on a
near-empty stream). Both stream runs also passed it as `--negative-control`, so
each report's `negative_control` block records that the same deck and options
flagged `M1.1` (`status: "passed"`).

### Reproducing

From the repo root, with `flow/klt.sh` sourced and the PDK root set by
`pdk_init` as in the fabric run above (the commands exit 3, violations):

```bash
N=layout/drc-native
run=(--engine klayout --pdk gf180mcuD --pdk-root "$PDK_ROOT" \
     --deck-var threads=2 --format json)
ctl=(--negative-control $N/m1-negative.gds --negative-control-categories M1.1)
klt drc $N/m1-negative.gds "${run[@]}" -o $N/m1-negative.drc.json
klt drc layout/logic_tile_routed.gds "${run[@]}" "${ctl[@]}" -o $N/tile.drc.json
klt drc layout/fabric_2x2.gds "${run[@]}" "${ctl[@]}" -o $N/fabric.drc.json
for r in $N/*.drc.json; do klt drc --check "$r"; done   # status: match
```

No `--top` is passed because each stream has one top cell and the control's
differs from the tile's. Each run took under a minute on a worker host.

These reports sit outside `layout/drc/` on purpose: the `signoff` CI job checks
every report there and has no PDK, and a native report names its deck by the
producing host's absolute path (`/home/ubuntu/.ciel/...`). So CI does not check
them, and `klt drc --check` matches only where the PDK is at that path.

## LVS (T1 item 4, issue #24)

`layout/run-lvs.sh` runs `klt lvs` (engine `klayout`, `reference.form:
gate-level-verilog`, library `gf180mcu_fd_sc_mcu7t5v0`) on the routed stream
extracted with `--abstract-cells 'gf180mcu_fd_sc_mcu7t5v0__*' --def-net-names`,
so every standard cell is a pin-only black box on both sides. This is a
cell-level connectivity compare: it checks that the routed wiring connects the
cell pins as the netlist says. It does not compare transistors inside the
library cells. The request is `records/lvs-request.json`, read on stdin from
the repo root so the repo-relative paths are the ones `--check` re-hashes.
`layout/run-lvs.sh --check` returns `match` for `records/lvs.json`.

| Report | Reference | Result |
|---|---|---|
| `records/lvs.json` | `layout/logic_tile_routed_routed.v` (as-built netlist of the same place-and-route run) | `status: match`, 0 errors; `power_connectivity.status: match` (16 masters, 654 instances, no findings) |
| `records/lvs-vs-synth.json` | `flow/tile/netlist/logic_tile_routed_synth.v` (pre-place-and-route synthesis netlist, #21) | `status: mismatch`, 6 circuit-level errors plus 191 `hints.rejected` (pin anchoring on a top that does not pair) |

`records/lvs-vs-synth.json` (with its `records/lvs-vs-synth-request.json`) is
**frozen evidence** (issue #106): it documents why the synthesis netlist is not
the reference and is committed as recorded. `run-lvs.sh` no longer regenerates
it and `--check` no longer re-hashes it — only `records/lvs.json` is re-run or
re-checked. It names the 0.0005 µm tile `ecf5be0a…` and was not re-run on the
0.001 µm stream (#358).

**The cited reference is the as-built netlist, not the #21 synthesis netlist.**
The synthesis netlist is not a valid LVS reference for the routed layout: it is
hierarchical (`LUT4_SLICE`, `LOGIC_TILE_SWITCH_MATRIX`) and uses `BUF_2`/`BUF_8`,
while the placed-and-routed design carries `buf_4` that place-and-route
inserted, so the cell sets differ before any wire is compared. Deciding that the
synthesis netlist and the as-built netlist are logically equivalent is a
different check (equivalence, not LVS) and is not claimed here. What item 4
therefore establishes is layout == as-built netlist from the same run.

Warnings listed with the claim (all `severity: warning`, none an error): three
`topology` notes that the `nfet`/`pfet`/`bjt` device classes have no
counterpart because no devices are extracted (cells are abstracted);
`topology.power_only_pruned`, 8 layout circuits removed before comparing
(`endcap`, `filltie`, `fill_1/2/4/8/16/32`) because every pin of them is
power/ground and the gate-level Verilog never carries them; and
`topology.top_level_pins_anchored`, 191 top-level pins matched by name.

Power scope: `power_connectivity` checks that each cell's declared power/ground
pins reach the same net on all 654 instances. It is not a rail or PDN
continuity check; the PDN result is the place-and-route response above.

The report was made with the PDK at `$PDK_ROOT` (open_pdks `f6eeac7`, pinned in
`flow/pdk.json`) and klt `0.9.2`. `--check` re-hashes the stream, the reference
and the extraction deck; it does not re-run the compare.

## Supply ERC and power delivery (T1 item 11, issue #30)

**Item 11 is `unmet` at klt 0.10.14 (#376).** The ERC and LVS evidence below is
unchanged in verdict. The third citation, `records/step0-par.json`, reports
`ok_partial` because OpenROAD does not enforce the tech LEF's via end-of-line
enclosure, and the grader accepts only `ok`. Nothing here waives that.

`layout/run-erc.sh` runs `klt erc` (klt `0.9.2`, `--deck gf180mcu
--findings-only --compact`; re-run on the 0.001 µm stream for #358) on
`logic_tile_routed.gds` with `records/erc-supply-spec.json`. Item 11 cites
three artifacts together: `records/erc.json`, `records/lvs.json` (item 4,
`power_connectivity.status: match`) and `records/step0-par.json`
(`power.pdn: true`, tapcell `gf180mcu_fd_sc_mcu7t5v0__filltie`).
`layout/run-erc.sh --check` re-hashes the stream and the spec against the report.

| | |
|---|---|
| Result | `erc_status: clean`, 0 findings (no `erc.unconnected_net`, `erc.supply_short`, `erc.missing_tie`) |
| Supplies | `VDD` and `VSS`, each `kind: supply`, 1 declared island, 1 matched |
| Stackup | poly, Metal1–Metal5 with Contact and Via1–Via4; the P&R strap layers (Metal1, Metal4, Metal5) are all inside it |
| N-well tie | `nwell_tie`: well `21/0`, tap = `22/0` (Comp) ∩ `32/0` (Nplus), to `VDD`; derived from drawn layers, checked |
| Substrate tie | `substrate_tie`: **asserted**, see below; tap = Comp ∩ Pplus − Nwell, to `VSS` |

**The substrate tie rests on an asserted region.** gf180mcu draws no p-well or
substrate marker, so the substrate side is declared with `well_layer: null` and
`well_boxes`. The 14 boxes are the strips of the standard-cell placement
extent (x 5.17–112.43, y 3.49–110.19 µm) between the 14 merged n-well bars
(read from the stream's `21/0`); every strip must independently hold a tap
reaching `VSS`, and does. They are listed in `ties_checked_by_well_assertion`
in the item 11 citation. The die margin (outside the cell extent) carries no
cells, hence no tap, and is not asserted; a first run with full-width boxes
reported `erc.missing_tie` on the empty top margin strip, which is why the
boxes stop at the cell extent. Boxes follow this tile's floorplan and must be
regenerated if it changes.

They did **not** need regenerating for the 24 µm re-run, and that was checked
rather than assumed: the floorplan is unchanged, and the new stream still draws
exactly 14 merged `21/0` bars with the same bounding box (x 5.17–112.43,
y 5.68–110.19 µm), so the committed `well_boxes` still describe this layout.
`run-erc.sh` was re-run against them and reports 0 `erc.missing_tie`.

**Coverage disclosures** (both values are in `records/erc.json`,
`erc_coverage`; item 11 requires the claimant to state them):

- *Layers in the stream without a declaration.* `layers_in_stream_without_declaration`
  is non-empty: `21/10, 63/63, 204/10`. `provenance.deck` names the curated
  `gf180mcu` deck (`c3f2cce4…`, the DRC deck), whose device declarations
  account for `0/0`, `55/0`, `112/1` and `204/0`; the deckless run before #358
  listed those four as well. This run says nothing about the three layers;
  item 11 does not rest on them. This README has not re-derived what each of
  them draws.
- *Well-assertion coverage of `substrate_tie`.* Zero `erc.missing_tie` covers
  only what the 14 asserted boxes cover. `well_assertion_coverage` reports
  `uncovered_tap_area_um2: 1227.28` of `drawn_tap_area_um2: 1992.81`
  (`uncovered_tap_fraction: 0.616`) for tap layer `22/0`: about 62% of the drawn
  Comp area lies outside the asserted substrate region. (Both areas grew with
  the 24 µm tapcell pitch — 29 more `filltie` cells draw more Comp — while the
  fraction barely moved.) The likely explanation
  is that most of it is Comp inside n-wells (PMOS active), which a substrate
  tie region correctly excludes. **That explanation was not measured or
  re-derived here**; only the fraction is evidence.

What this does and does not show: supply nets are single conductor islands on
Metal1–Metal5 through Via1–Via4 and every n-well and substrate strip is tied to
its rail, and VDD and VSS do not meet through the substrate:
`--deck gf180mcu` names the PDK family, so `erc.supply_short.substrate` is
evaluated (`erc_coverage.checked`) and has no finding. The deck's isolation
layer is deep n-well (12/0), which the tile does not draw, so every tie shares
one p-substrate body and the check joins them through it. Without a deck klt
0.9.2 discloses this question as `erc.supply_short: inapplicable`,
`substrate_isolation_undecidable`, and `klt signoff` grades item 11 `unmet`
for it; the report committed before #358 was made by klt 0.9.0 with the
retired wording `substrate_continuity_not_modelled`, which the grader let pass.
Neither mode is an IR-drop or EM result.

## Open

- LVS (#24) consumes `logic_tile_routed.gds`; DRC result above (#23).
- Tap distance (#55): **closed** — 46 → 0 violations at a 24 µm tapcell pitch,
  see the result and DRC sections above.
- PDK-native DRC (#353): run, **not clean** — 7 density rules for chip-level
  fill. See "PDK-native DRC" above.
- Stream database unit (#358): **closed** — both committed streams sit at the
  PDK's 0.001 µm unit and the native deck no longer reports `DBU`. See "Stream
  database unit" above.
- Fabric DRC (#53): **done** — `clean` on the curated deck
  (`drc/fabric.drc.json`, see the fabric section).
- Fabric LVS (#352): **run; `mismatch` against the RTL** because the layout
  routes no common clock, `match` with the clock split per tile. Supply ERC is
  `clean` with four islands per supply. The spec row 8 target is not claimed.
- Fabric timing: unrun.
- Fabric-level configuration, clock and supply distribution: the seams enclose
  the cfg/clk pads and each tile's PDN is an island (see the fabric section).
- A FABulous-generated bitstream for a 2×2 LOGIC4 fabric, so the assembly can
  be exercised through the mapping flow rather than hand-composed configuration.
