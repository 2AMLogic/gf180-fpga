# Block manifest and tier-verdict record

This block's T1 state is graded by `klt signoff --manifest`, not read by hand.

- `gf180-fpga.json` — the block manifest: `block: gf180-fpga`, `kind: digital`
  (an eFPGA tile, RTL to GDS), and one evidence citation per T1 item. Items 1,
  2, 9 and 10 (attested), item 4 (`layout/records/lvs.json`, a `klt lvs` report; see `layout/README.md`), item 11 (`layout/records/erc.json` + `lvs.json` + `step0-par.json`, a compound citation, `unmet` since #376 because the place-and-route report is `ok_partial`; see `layout/README.md`) and item 6 (`not_applicable`: `spec.json` plus
  `item6-na-statement.json`, no statistical row) are cited in the manifest.
  Item 7 cites the individual SDF bitstream reports. The run record includes
  the paired control verdicts. [Item 7 run record](../measurements/item7-fullspef/run.json)
  Each evidence PR adds its citation here and regenerates the record in the same diff.
- `supplemental_evidence` in `gf180-fpga.json` — citations the grader does not
  read: `klt signoff --manifest` grades `evidence` only, so an entry here is
  recorded, not graded, and does not change the record. It carries evidence
  for a spec row that no T1 item grades on its own. `spec_row_8_fabric_drc`
  cites `layout/drc/fabric.drc.json`, the `klt drc` report on the assembled
  2×2 fabric (spec row 8 target, #53), with the fabric stream's hash as
  `content_hash`. Item 3 stays graded on the routed tile alone
  (`layout/drc/tile.drc.json`). Verify the citation with
  `klt drc --check layout/drc/fabric.drc.json`. The signoff CI job runs
  this input and deck hash check on every committed DRC report without a PDK.
- The T1 checklist is no longer vendored here: it comes from the pinned klt
  alone (`klt_spec` in `flow/pdk.json`), whose wheel bundles the ladder as
  package data when `--tiers-doc` is omitted. The document is
  [`docs/design-evidence-tiers.md` in `2AMLogic/klayout-tools`](https://github.com/2AMLogic/klayout-tools/blob/v0.10.14/docs/design-evidence-tiers.md)
  at the tag the pin names (v0.10.14 today); the revision actually graded
  against is identified by `source_doc` / `source_doc_content_hash` in the
  record. Vendoring it was removed by operator ruling (2026-11-23); see
  ADR-0006.
- `gf180-fpga.signoff.json` — the verdict of record: the output of
  `klt signoff --manifest manifests/gf180-fpga.json --format json`.
- `run-signoff.sh` — regenerates the item 1, 2, 9 and 10 envelopes, the manifest's
  pins and the record; `--check` is what CI runs and fails on any drift.

Item 9 is attested the same way from `verification/signoff/item9-inventory.json`
into `verification/signoff/item9-testbenches.json` (log:
`verification/signoff/item9-evidence-log.md`).

Item 10 is attested by `klt signoff --attest 10` from
`verification/signoff/item10-inventory.json`; the envelope it produces is
`verification/signoff/item10-repo-hygiene.json`. The manifest pins the
inventory's hash, so editing a file the inventory lists (README, LICENSE, the
workflows) makes `--check` fail until the envelope is re-attested.

Item 2 is attested by `klt signoff --attest 2 --input layout/logic_tile_routed.gds`
into `layout/records/item2-attest.json`, with `layout/run-par.sh` as the
recorded generator. Writing (`run-signoff.sh`) passes the committed stream's hash as
the regenerated hash only after `layout/run-par.sh --check` returns `match`.
`run-signoff.sh --check` (the `signoff` CI job) does not re-run place-and-route,
since that job has no gf180mcu PDK or OpenROAD: it re-attests from the committed
stream and confirms the envelope still binds to it. The regeneration claim itself
is verified wherever the PDK is set up, with `layout/run-par.sh --check`.
That script ends in `layout/rescale.sh`, which moves the routed stream onto the
PDK's 0.001 µm database unit and binds source and target by hash
(`layout/records/rescale.json`, #358); its `--check` is part of
`run-par.sh --check`, and the `signoff` CI job runs it on its own.

Items 3, 4, 11 and the supplemental fabric DRC pin the streams' hashes in
`gf180-fpga.json` by hand: `run-signoff.sh` re-pins only the attested items,
so a changed stream leaves them `stale_evidence` in the record until the
manifest is edited and the record regenerated.

Write mode (`run-signoff.sh` with no flag) requires the pinned gf180mcu PDK on the
host: item 1's inventory declares a `local_only` check that re-runs
`flow/tile/run-synth.sh --check`. It runs `flow/setup-pdk.sh --verify` first and
exits 2 with a message naming the PDK, before modifying any envelope, manifest pin
or record. `--check` (CI) needs no PDK and is unchanged.

## klt pin

The pin is the PyPI release `klayout-tools==0.10.14` (`klt 0.10.14`, tag `v0.10.14`,
commit `06e558f07490`), run via `uvx --from` the `klt_spec` in `flow/pdk.json` (see `flow/klt.sh`); `--attest`
(items 1, 2, 9, 10) ships in it. The committed record embeds the producing build, so regenerate
with exactly that pin, and move the pin only together with a regenerated record.
