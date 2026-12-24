# T1 item 5 — full SPEF annotation on the 24 µm stream (issue #347)

The committed timing run with extracted parasitics annotated 333 of the
tile's 369 nets and printed 1,037 reader warnings. Cause: this repo's
extract invocations passed `--def-net-names --def-net-connections` without
`--def-pins`. With that one flag, at the pinned klt `0.9.2`, the re-extracted
SPEF annotates **369 of 369 nets with 0 reader warnings, 0 unannotated and 0
partially unannotated drivers** at all 15 corners. Nothing under
`item5-24um/` is replaced: those records stay as recorded, and this
directory is the re-run.

Every slack below is OpenSTA on `gf180mcu_fd_sc_mcu7t5v0` at the
pre-registered constraints (20 ns on `clk`, I/O delays 0, ideal clock, no
exclusion), read from committed reports. The constraint set is not touched.

## Result

- **Item 5 is still not met, and one more corner fails.** Setup passes at
  **12 of 15** corners with full annotation, not 13: `tt_025C_1v80`, the
  committed record's tightest passing corner at `+2.11697 ns`, is
  **`-0.56155 ns`** (16 endpoints, TNS `-5.23137 ns`) once every net is
  annotated. `ss_125C_1v62` goes from `-25.9176` to **`-31.7431 ns`**
  (TNS `-468.886` → `-575.781 ns`, 20 endpoints) and `ss_n40C_1v62` from
  `-24.5025` to **`-30.7217 ns`** (TNS `-442.318` → `-555.923 ns`).
- **The committed partial-annotation numbers were optimistic at every
  corner**, by `0.5795` ns (`ff_n40C_5v50`) to `6.2192` ns (`ss_n40C_1v62`).
  That is the measured effect of the missing parasitics; it is no longer a
  bound to be estimated.
- Hold is unchanged: minimum `+0.03971 ns` (`ff_n40C_5v50`) in both runs,
  `+0.4179` / `+0.32408 ns` at the two slow corners.
- The worst path's endpoint moves from `w_out[3]` to `w_out[1]` at the
  three failing corners; the startpoint is `cfg[132]` at all 15 in both
  runs (`output_setup`).
- The non-`cfg` diagnostic (every `cfg[*]` input false-pathed, the three
  failing corners): `s_in[0]` → `w_out[1]` at `-31.17322` / `-29.14307` /
  `-0.31691 ns`, against the committed `-25.33971` / `-24.04738 ns`
  (`s_in[0]` → `w_out[3]`). Excluding configuration paths still does not
  close a corner.

## Root cause: one net, traced

`g_slice\[0\].u_slice/_00_` is the D-input net of the slice-0 flop
(`g_slice\[0\].u_slice/_16_` drives it, `g_slice\[0\].u_slice/_17_`
`dffq` receives it; `layout/logic_tile_routed.def` line 4430).

| Step | File | Spelling | Found by the next step? |
| --- | --- | --- | --- |
| Routed DEF | `layout/logic_tile_routed.def`, `NETS` | `g_slice\[0\].u_slice/_00_` | — |
| Routed netlist | `layout/logic_tile_routed_routed.v:22` | `\g_slice[0].u_slice/_00_ ` (escaped identifier) | yes — `klt sta` links the DEF and this netlist, so the net is `g_slice[0].u_slice/_00_` |
| Extraction, SPICE-safe name | `extract.report.json` `nets[]`, the written `.sp` | `g_slice[0]_u_slice/_00_` | by design: `.` is ngspice's hierarchy separator, so klt renames it for SPICE (its warning says so in every run, with or without the flag) |
| **Extraction, SPEF** — **the name changes here** | `item5-24um/logic_tile_routed.spef:13146` | `*D_NET g_slice\[0\]_u_slice\/_00_`, plus `*P g_slice\[0\]_u_slice\/_00_ B` in `*CONN` | **no** |
| Timing reader | `item5-24um/sta-spef.report.json` | `[WARNING STA-1650] ... net g_slice\[0\]_u_slice\/_00_ not found.` → `design_nets_missing_sample: "g_slice[0].u_slice/_00_"` | the whole `*D_NET` block is discarded |

The SPEF writer names a net by its **port** name when the net has been
promoted to a top-level port, and by its **DEF** name when it is kept
internal. Without `--def-pins`, klt declares every labelled net a port
(`*PORTS` has 369 entries against the DEF's 193 `PINS`), so the 36 nets
whose DEF name contains a `.` are written under their renamed port name.
With `--def-pins layout/logic_tile_routed.def` the declared set is the
DEF's own `PINS`, the 36 stay internal, and the same RC network is written
as `*D_NET g_slice\[0\]\.u_slice/_00_` with `*I g_slice\[0\]\.u_slice/_17_:D`
/ `*I g_slice\[0\]\.u_slice/_16_:ZN` connections and no `*P`. OpenSTA finds
that net.

The extracted parasitics do not change: all 369 `*D_NET` total
capacitances are identical between the two SPEFs once names are unescaped
(`lost-nets.json`, `same_total_cap_on_common_dnets`), and the pinned klt
`0.9.2` reproduces the committed klt `0.9.0` SPEF byte for byte apart from
`*VERSION` when run with the committed options. Only names and port
structure differ.

### Reproducer (committed GDS and DEF, pinned klt, about 25 s per extract)

```bash
source flow/klt.sh && source flow/pdk-root.sh && pdk_init
common=(layout/logic_tile_routed.gds --deck gf180mcu --pdk gf180mcuD --pdk-root "$PDK_ROOT"
        --parasitics --def-net-names --def-net-connections layout/logic_tile_routed.def --format json)
klt extract "${common[@]}" --spef /tmp/without.spef -o /tmp/without.sp > /tmp/without.json   # committed options
klt extract "${common[@]}" --def-pins layout/logic_tile_routed.def --spef /tmp/with.spef -o /tmp/with.sp > /tmp/with.json
names() { grep '^\*D_NET' "$1" | cut -d' ' -f2 | tr -d '\\' | sort; }
comm -3 <(names /tmp/without.spef) <(names /tmp/with.spef) | grep -c .                      # 72 = 36 + 36
grep -c ' B$' <(sed -n '/^\*PORTS/,/^\*D_NET/p' /tmp/without.spef)                        # 369
grep -c ' B$' <(sed -n '/^\*PORTS/,/^\*D_NET/p' /tmp/with.spef)                           # 193
```

With backslashes stripped, the two `*D_NET` name sets differ in exactly the
36 slice nets (`g_slice[i]_u_slice/x` against `g_slice[i].u_slice/x`), and
both extract reports carry the same `36 nets carried hierarchical names
containing '.' ... renamed with '_'` warning — the rename itself is not
the defect; writing that renamed spelling into the SPEF for a promoted net
is. (The two SPEFs also spell `/` differently in every name that has one,
`u_sm\/_066_` against `u_sm/_066_`; OpenSTA resolves both, and the check
strips backslashes before comparing.) klt's own
extract report warned about the omission all along, in the committed record
too: *"--def-net-connections without --def-pins/--pins: every labelled net
is written as a top-level port, so OpenSTA read_spef cannot attach the nets
(bare-name port hubs, STA-1656) ... Pass --def-pins <routed.def> (or --pins)
to declare only the real ports."*

## The 36 nets

For `i` = 0..3 and `x` in `_00_`..`_07_`, `ff_q`. The committed STA report's
`design_nets_missing_sample` lists only the first 20 (it is capped at 20);
the static check and `lost-nets.json` list all 36. Total capacitance is the
`*D_NET` header value, identical in both SPEFs; `*CAP` rows likewise.

| DEF (`layout/logic_tile_routed.def`) | netlist (`layout/logic_tile_routed_routed.v`) | committed SPEF (`item5-24um/`) | re-extracted SPEF (this directory) | total cap (fF) | `*CAP` rows |
| --- | --- | --- | --- | ---: | ---: |
| `g_slice\[0\].u_slice/_00_` | `\g_slice[0].u_slice/_00_` | `g_slice\[0\]_u_slice\/_00_` | `g_slice\[0\]\.u_slice/_00_` | `2.985314` | 9 |
| `g_slice\[0\].u_slice/_01_` | `\g_slice[0].u_slice/_01_` | `g_slice\[0\]_u_slice\/_01_` | `g_slice\[0\]\.u_slice/_01_` | `1.889234` | 7 |
| `g_slice\[0\].u_slice/_02_` | `\g_slice[0].u_slice/_02_` | `g_slice\[0\]_u_slice\/_02_` | `g_slice\[0\]\.u_slice/_02_` | `3.152394` | 7 |
| `g_slice\[0\].u_slice/_03_` | `\g_slice[0].u_slice/_03_` | `g_slice\[0\]_u_slice\/_03_` | `g_slice\[0\]\.u_slice/_03_` | `1.958891` | 7 |
| `g_slice\[0\].u_slice/_04_` | `\g_slice[0].u_slice/_04_` | `g_slice\[0\]_u_slice\/_04_` | `g_slice\[0\]\.u_slice/_04_` | `1.906726` | 4 |
| `g_slice\[0\].u_slice/_05_` | `\g_slice[0].u_slice/_05_` | `g_slice\[0\]_u_slice\/_05_` | `g_slice\[0\]\.u_slice/_05_` | `3.524954` | 9 |
| `g_slice\[0\].u_slice/_06_` | `\g_slice[0].u_slice/_06_` | `g_slice\[0\]_u_slice\/_06_` | `g_slice\[0\]\.u_slice/_06_` | `2.672348` | 3 |
| `g_slice\[0\].u_slice/_07_` | `\g_slice[0].u_slice/_07_` | `g_slice\[0\]_u_slice\/_07_` | `g_slice\[0\]\.u_slice/_07_` | `2.510196` | 6 |
| `g_slice\[0\].u_slice/ff_q` | `\g_slice[0].u_slice/ff_q` | `g_slice\[0\]_u_slice\/ff_q` | `g_slice\[0\]\.u_slice/ff_q` | `3.738995` | 7 |
| `g_slice\[1\].u_slice/_00_` | `\g_slice[1].u_slice/_00_` | `g_slice\[1\]_u_slice\/_00_` | `g_slice\[1\]\.u_slice/_00_` | `4.036687` | 13 |
| `g_slice\[1\].u_slice/_01_` | `\g_slice[1].u_slice/_01_` | `g_slice\[1\]_u_slice\/_01_` | `g_slice\[1\]\.u_slice/_01_` | `2.243859` | 6 |
| `g_slice\[1\].u_slice/_02_` | `\g_slice[1].u_slice/_02_` | `g_slice\[1\]_u_slice\/_02_` | `g_slice\[1\]\.u_slice/_02_` | `3.617089` | 10 |
| `g_slice\[1\].u_slice/_03_` | `\g_slice[1].u_slice/_03_` | `g_slice\[1\]_u_slice\/_03_` | `g_slice\[1\]\.u_slice/_03_` | `3.658868` | 5 |
| `g_slice\[1\].u_slice/_04_` | `\g_slice[1].u_slice/_04_` | `g_slice\[1\]_u_slice\/_04_` | `g_slice\[1\]\.u_slice/_04_` | `2.758488` | 10 |
| `g_slice\[1\].u_slice/_05_` | `\g_slice[1].u_slice/_05_` | `g_slice\[1\]_u_slice\/_05_` | `g_slice\[1\]\.u_slice/_05_` | `4.470829` | 15 |
| `g_slice\[1\].u_slice/_06_` | `\g_slice[1].u_slice/_06_` | `g_slice\[1\]_u_slice\/_06_` | `g_slice\[1\]\.u_slice/_06_` | `2.610279` | 4 |
| `g_slice\[1\].u_slice/_07_` | `\g_slice[1].u_slice/_07_` | `g_slice\[1\]_u_slice\/_07_` | `g_slice\[1\]\.u_slice/_07_` | `4.853496` | 14 |
| `g_slice\[1\].u_slice/ff_q` | `\g_slice[1].u_slice/ff_q` | `g_slice\[1\]_u_slice\/ff_q` | `g_slice\[1\]\.u_slice/ff_q` | `3.295541` | 13 |
| `g_slice\[2\].u_slice/_00_` | `\g_slice[2].u_slice/_00_` | `g_slice\[2\]_u_slice\/_00_` | `g_slice\[2\]\.u_slice/_00_` | `2.189687` | 2 |
| `g_slice\[2\].u_slice/_01_` | `\g_slice[2].u_slice/_01_` | `g_slice\[2\]_u_slice\/_01_` | `g_slice\[2\]\.u_slice/_01_` | `6.52992` | 23 |
| `g_slice\[2\].u_slice/_02_` | `\g_slice[2].u_slice/_02_` | `g_slice\[2\]_u_slice\/_02_` | `g_slice\[2\]\.u_slice/_02_` | `4.905112` | 32 |
| `g_slice\[2\].u_slice/_03_` | `\g_slice[2].u_slice/_03_` | `g_slice\[2\]_u_slice\/_03_` | `g_slice\[2\]\.u_slice/_03_` | `4.652827` | 20 |
| `g_slice\[2\].u_slice/_04_` | `\g_slice[2].u_slice/_04_` | `g_slice\[2\]_u_slice\/_04_` | `g_slice\[2\]\.u_slice/_04_` | `4.198716` | 23 |
| `g_slice\[2\].u_slice/_05_` | `\g_slice[2].u_slice/_05_` | `g_slice\[2\]_u_slice\/_05_` | `g_slice\[2\]\.u_slice/_05_` | `2.964564` | 5 |
| `g_slice\[2\].u_slice/_06_` | `\g_slice[2].u_slice/_06_` | `g_slice\[2\]_u_slice\/_06_` | `g_slice\[2\]\.u_slice/_06_` | `2.131751` | 4 |
| `g_slice\[2\].u_slice/_07_` | `\g_slice[2].u_slice/_07_` | `g_slice\[2\]_u_slice\/_07_` | `g_slice\[2\]\.u_slice/_07_` | `2.971052` | 4 |
| `g_slice\[2\].u_slice/ff_q` | `\g_slice[2].u_slice/ff_q` | `g_slice\[2\]_u_slice\/ff_q` | `g_slice\[2\]\.u_slice/ff_q` | `2.646274` | 5 |
| `g_slice\[3\].u_slice/_00_` | `\g_slice[3].u_slice/_00_` | `g_slice\[3\]_u_slice\/_00_` | `g_slice\[3\]\.u_slice/_00_` | `2.529756` | 3 |
| `g_slice\[3\].u_slice/_01_` | `\g_slice[3].u_slice/_01_` | `g_slice\[3\]_u_slice\/_01_` | `g_slice\[3\]\.u_slice/_01_` | `5.303672` | 20 |
| `g_slice\[3\].u_slice/_02_` | `\g_slice[3].u_slice/_02_` | `g_slice\[3\]_u_slice\/_02_` | `g_slice\[3\]\.u_slice/_02_` | `5.936937` | 20 |
| `g_slice\[3\].u_slice/_03_` | `\g_slice[3].u_slice/_03_` | `g_slice\[3\]_u_slice\/_03_` | `g_slice\[3\]\.u_slice/_03_` | `6.145229` | 35 |
| `g_slice\[3\].u_slice/_04_` | `\g_slice[3].u_slice/_04_` | `g_slice\[3\]_u_slice\/_04_` | `g_slice\[3\]\.u_slice/_04_` | `5.397963` | 30 |
| `g_slice\[3\].u_slice/_05_` | `\g_slice[3].u_slice/_05_` | `g_slice\[3\]_u_slice\/_05_` | `g_slice\[3\]\.u_slice/_05_` | `3.090964` | 4 |
| `g_slice\[3\].u_slice/_06_` | `\g_slice[3].u_slice/_06_` | `g_slice\[3\]_u_slice\/_06_` | `g_slice\[3\]\.u_slice/_06_` | `2.312161` | 3 |
| `g_slice\[3\].u_slice/_07_` | `\g_slice[3].u_slice/_07_` | `g_slice\[3\]_u_slice\/_07_` | `g_slice\[3\]\.u_slice/_07_` | `2.638179` | 1 |
| `g_slice\[3\].u_slice/ff_q` | `\g_slice[3].u_slice/ff_q` | `g_slice\[3\]_u_slice\/ff_q` | `g_slice\[3\]\.u_slice/ff_q` | `2.459932` | 1 |

## The 1,037 reader warnings, by cause

Read from the retained OpenROAD `stdout.log` of each corner's `read_spef`
(`reader-warnings.json`); identical at all 15 corners, and equal to the
report's own `reader_warning_count` of `1037`. OpenSTA stops printing a
message after 1,000 occurrences, so one group is a floor.

| Count | Code | Message | Cause |
| ---: | --- | --- | --- |
| **36** | `STA-1650` | `net g_slice\[i\]_u_slice\/x not found.` | The renamed `*D_NET` header: the design has no such net, so the whole block (its `*CAP` and `*RES`) is discarded. These are the 36 lost nets. |
| **1,000** (printed; the cap) | `STA-1656` | `pin <name> not found.` | `*CAP` rows of the 333 surviving nets that name another net **by its bare port name** — a promoted internal net, not a real port. The committed SPEF has **3,344** such rows naming **176** distinct internal nets; OpenSTA names 169 distinct ones before it stops (134 DEF-internal nets such as `bel_en[0]`, `clknet_0_clk`, `lut_in[12]`; 35 of the 36 renamed slice nets). Each is a coupling capacitor dropped. |
| **1** | `STA-1656` | `message limit (1000) reached. This message will no longer print.` | The notice that the row above stopped at 1,000. |
| 1,037 | | | total |

With `--def-pins` the SPEF has 193 `*PORTS` entries (the DEF's `PINS`),
every cross-net `*CAP` node is written as a net node (`lut_in\[0\]:1`,
`g_slice\[0\]\.u_slice/_05_:1`) instead of a bare port name, and the
re-run prints **0** reader warnings at all 15 corners.

### The 140 partially unannotated drivers

Recounted: **0** at every corner with full annotation
(`partially_unannotated_driver_count`). In the committed run OpenSTA listed
140 drivers whose nets were only partly annotated — the three clock-tree
buffers, the four `g_slice[i].u_slice/_13_/Z` outputs and 133 `u_sm` outputs
— and under them 234 pins that carried no parasitics although the
extraction had produced them: 176 switch-matrix inputs, 58 slice pins (the
four flop `CLK` pins among them) and two clock-buffer inputs. Every one of
those nets is an internal net the extract promoted to a top-level port, so
its block carries a `*P` entry for a port the design does not have and a
bare-name hub in its `*RES` legs; written as internal (`--def-pins`), the
same nets annotate at every pin. The check fails on any partially
unannotated driver: those pins' slack excludes parasitics that exist.

## The 15-corner rerun against the committed record

`comparison.json`. The **control** column is this engine re-running the
committed SPEF bytes (`item5-24um/logic_tile_routed.spef`, klt `0.9.0`):
it reproduces the committed report **bit for bit on `worst_slack_ns`, TNS
and hold slack at all 15 corners**, so the `full` column differs from
`committed` by the SPEF alone, not by the engine (`26Q4-1310-g98c6045c72`
committed, `26Q3-1510-g6cb3f2b704` here; the same agreement
`item5-timing-iteration` recorded for its `v0` control).

Worst setup slack in ns; TNS in ns where negative.

| corner | LEF-only (committed) | SPEF partial — committed | SPEF partial — control, this engine | SPEF full — this record | Δ full − committed (ns) | setup viol. (full) | worst endpoint (full) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `ff_125C_1v98` | `9.91683` | `9.7368` | `9.7368` | `7.93882` | `-1.79798` | 0 | `w_out[3]` |
| `ff_125C_3v60` | `14.8676` | `14.7609` | `14.7609` | `13.7266` | `-1.0343` | 0 | `w_out[3]` |
| `ff_125C_5v50` | `16.2839` | `16.1971` | `16.1971` | `15.3837` | `-0.8134` | 0 | `w_out[3]` |
| `ff_n40C_1v98` | `12.3017` | `12.1698` | `12.1698` | `10.7861` | `-1.3837` | 0 | `w_out[3]` |
| `ff_n40C_3v60` | `16.4404` | `16.3648` | `16.3648` | `15.6382` | `-0.7266` | 0 | `w_out[3]` |
| `ff_n40C_5v50` | `17.3784` | `17.3164` | `17.3164` | `16.7369` | `-0.5795` | 0 | `w_out[3]` |
| `ss_125C_1v62` | `-25.4122` | `-25.9176` / `-468.886` | `-25.9176` / `-468.886` | **`-31.7431`** / `-575.781` | `-5.8255` | 20 | `w_out[1]` |
| `ss_125C_3v00` | `6.86304` | `6.63312` | `6.63312` | `4.24999` | `-2.38313` | 0 | `w_out[3]` |
| `ss_125C_4v50` | `11.8391` | `11.6746` | `11.6746` | `10.0545` | `-1.6201` | 0 | `w_out[3]` |
| `ss_n40C_1v62` | `-24.0752` | `-24.5025` / `-442.318` | `-24.5025` / `-442.318` | **`-30.7217`** / `-555.923` | `-6.2192` | 20 | `w_out[1]` |
| `ss_n40C_3v00` | `10.6819` | `10.5126` | `10.5126` | `8.77906` | `-1.73354` | 0 | `w_out[3]` |
| `ss_n40C_4v50` | `14.3187` | `14.1953` | `14.1953` | `13.0159` | `-1.1794` | 0 | `w_out[3]` |
| `tt_025C_1v80` | `2.36114` | `2.11697` | `2.11697` | **`-0.56155`** / `-5.23137` | `-2.67852` | 16 | `w_out[1]` |
| `tt_025C_3v30` | `13.6586` | `13.5344` | `13.5344` | `12.2978` | `-1.2366` | 0 | `w_out[3]` |
| `tt_025C_5v00` | `15.7233` | `15.6274` | `15.6274` | `14.7202` | `-0.9072` | 0 | `w_out[3]` |

TNS is `0` at every passing corner in both runs. All 15 corners are
`timing_status: constrained` in both. Every path is `output_setup` from
`cfg[132]`.

## The check

`measurements/check_spef_annotation.py` fails when any net lacks parasitics:

- **Static half** (`--def`, `--spef`): every net the DEF's `NETS` and
  `SPECIALNETS` name must have a `*D_NET` block with at least one `*CAP` row,
  and `*PORTS` must equal the DEF's `PINS`. Missing nets are reported by
  their DEF name (the check strips backslashes, so both SPEF spellings of a
  net match the DEF's).
- **Report half** (`--report`, repeatable): every corner of a `klt sta`
  report must show `nets_annotated == nets_total == design_nets_total`, no
  unannotated, partially unannotated or floating driver, no `read_spef`
  reader warning and `annotation_complete: true`; the report must be bound to
  the DEF's sha256 and its `nets_total` must equal the DEF's net count.

Both halves are needed: the committed report samples only 20 of its 36 lost
nets, and a complete SPEF read by a report that read a different, partial
SPEF passes the static half and fails the report half (case (f) below).

`annotation-check.json` holds both verdicts on this stream: the committed
pair **fails** (36 nets without `*D_NET`, 176 `*PORTS` entries that are not
DEF pins, 4 failures at each of 15 corners), the re-extracted pair **passes**.

`measurements/test-check-spef-annotation.sh` is the negative control and
runs in CI's `flow-scripts` job. Hermetic (python3 and the committed records;
no PDK, no klt, no network); the checkout is byte-identical before and after.

| Case | Input | Required |
| --- | --- | --- |
| (a) | the `item5-24um-fullspef` pair | pass: `ok: all 369 DEF nets carry parasitics`, `--json` `passed: true`, 193 ports, 15 corners |
| (b) | **one `*D_NET` block removed** from that SPEF (`g_slice\[2\]\.u_slice/_05_`) | exit 1; `1 of 369 DEF nets have no *D_NET block ... g_slice[2].u_slice/_05_`; the neighbouring net is not named |
| (c) | one block's `*CAP` rows removed (`g_slice\[1\]\.u_slice/ff_q`) | exit 1; `1 DEF net(s) have a *D_NET block with no *CAP row ... g_slice[1].u_slice/ff_q` |
| (d) | a report doctored to 368/369 at one corner and one partially unannotated driver at another | exit 1; names `368 of 369 nets annotated`, `g_slice[2].u_slice/_05_`, `[ss_125C_3v00]`, `1 partially unannotated driver(s): clkbuf_0_clk/Z`, `[ff_125C_5v50]`, and no other corner |
| (e) | the committed `item5-24um` pair | exit 1; `36 of 369 DEF nets have no *D_NET block`, `176 of 369 *PORTS entries`, `[all 15 corners]: 333 of 369`, `36 unannotated`, `140 partially unannotated`, `1037 read_spef reader warning(s)`; `--json` `passed: false` |
| (f) | the complete SPEF with `sta-control-spef.report.json` (which read the partial SPEF) | exit 1; `0 static and 60 report failure(s)` |
| (g) | a report bound to another DEF | exit 1 on `provenance.input.content_hash` alone |
| (h) | a missing SPEF | exit 2 |

CI runs the check on this directory's own records, so a partial re-run
cannot replace them unnoticed; `run.sh` runs it before writing its
summaries and refuses a control that passes.

## Bindings — nothing replaced

- `measurements/item5-24um/` is byte-identical. `manifests/gf180-fpga.json`
  entry `"5"` pins `item5-24um/sta-lef-only.report.json` and
  `item5-24um/sta-spef.report.json`; `measurements/item7/inputs.sha256` pins
  `item5-24um/logic_tile_routed.spef` (`e97cc6db…46ba75`), the DEF and the
  routed netlist. `run.sh` asserts the committed SPEF's hash before it
  finishes. The manifest still grades item 5 from the partial-annotation
  reports; the grade (`unmet`) is unchanged by this record, which only makes
  it worse.
- This record: `extract.report.json` `provenance.input.content_hash` is the
  committed GDS (`ecf5be0a…2f56b662`), klt `0.9.2`
  (`046ba74652fc096bd97071fc3237f7159dd40183`), KLayout `0.30.12`;
  both STA reports pin the committed DEF (`0b8fa71b…529a388c`) and name their
  SPEF by repo path. `logic_tile_routed.spef` is
  `012e1c49b86fc2617109bdb5a72626111e1b6e428a1c0a32c328ca08914c18e9`.
- The LEF-only run is not re-run: no SPEF is read, and `item5-24um`'s
  control established the engine agrees on this design.

## What still carries the partial annotation

These committed records read a SPEF extracted without `--def-pins` and are
left as recorded:

- `measurements/item7/` — the SDF and the 17 timed bench verdicts come from
  an STA at `ss_125C_1v62` that annotated 333 of 369 nets and reported
  `-25.9176 ns`; fully annotated, that corner is `-31.7431 ns`. Item 7's
  timed failures are a lower bound on what the benches would see. Re-emitting
  the SDF from this directory's STA is the next step before any bench result
  is relied on; it is not done here.
- `measurements/item5-timing-iteration/reports/v6/sta-spef.report.json`
  (333 of 369 on `v6`'s own stream, extracted without the flag) and
  `reports/anatomy/sta-spef.report.json` (reads the committed
  `item5-24um` SPEF). The `-20.029 ns` SPEF figure for the best variant and
  the `45.92 ns` SPEF arrival in `findings.md` are likewise optimistic.
  `v6`'s stream is not committed, so it is not re-measured here.
- `spec/decisions/0007-…` §1 and its "Known limits" quote the 333-of-369
  numbers and call the cause a slice-hierarchy naming mismatch. Measured
  here: the cause is the omitted flag, the fix annotates all 369, and the
  typical corner `tt_025C_1v80` fails at `-0.56155 ns`. Acceptance item 2's
  requirement that the mismatch be "tracked/resolved or bounded" is met by
  this record and the check; revising the decision record's figures is left
  to its owner.

## Method

`run.sh` (this directory) at the pinned klt `0.9.2` via `flow/klt.sh`,
gf180mcuD at open_pdks `f6eeac7…` from the worker's ciel store, OpenROAD
`26Q3-1510-g6cb3f2b704`, on dispatch host `loom-crew-1` on 2026-12-24 —
about three minutes: one extract, three `klt sta` requests, the summaries
and the check. It runs unchanged on the batch fleet's heavy image
(`requirements-fleet.txt` beside it).

| File | What |
| --- | --- |
| `extract.report.json`, `logic_tile_routed.spef` | `klt extract --deck gf180mcu --parasitics --spef --def-net-names --def-net-connections --def-pins layout/logic_tile_routed.def`, full-shape record (the pin has no `--report-parasitics`) |
| `sta-control-spef.{request,report}.json` | `klt sta`, 15 corners, the committed `item5-24um` SPEF; request = the committed one with `spef` pointed at it |
| `sta-spef.{request,report}.json` | `klt sta`, 15 corners, the re-extracted SPEF; request = the committed one with `spef: "logic_tile_routed.spef"` |
| `sta-noncfg-spef.{request,report}.json` | diagnostic, not graded: the three failing corners with `false_path_from` over all 158 `cfg[*]` inputs |
| `lost-nets.json` | the 36 nets with every spelling, both capacitances and `*CONN` entries |
| `reader-warnings.json` | per corner, both runs: warnings by code and message shape from the retained OpenROAD log, the distinct names each code printed, and the static `*CAP` count that causes `STA-1656` |
| `comparison.json` | per corner, the four columns above with deltas, flips and the control's identity |
| `annotation-check.json` | `check_spef_annotation.py --json` on the committed pair and on this pair |
| `summarize.py` | derives the three summaries from the reports, SPEFs, DEF, netlist and logs; standard library only |
