#!/usr/bin/env bash
# Move a GDSII stream onto the PDK's stream database unit, exactly (issue #358).
#
#   layout/rescale.sh SRC.gds DST.gds RECORD.json   # rescale, prove it, replace DST, write the record
#   layout/rescale.sh --check DST.gds RECORD.json   # re-derive DST from the retained source, compare bytes
#
# klt place-and-route writes its merged GDS at 0.0005 um (klayout-tools#11211)
# while the PDK's own deck requires 0.001 um and marks the whole die otherwise
# (its DBU rule, issue #353). `klt rescale`, from the scoped klt_rescale_spec
# pin because no PyPI release carries it, divides every stored database-unit
# value of SRC by one whole factor and refuses, writing nothing, any value that
# would round. layout/rescale.py --verify then proves the result on the pinned
# PyPI klt's engine, independently of the klt that did it: every stored value
# of the copy times the factor equals SRC's, and the flattened streams XOR to
# nothing. DST is replaced only after both hold.
#
# RECORD.json binds SRC to DST by SHA-256. When SRC is the stream DST's path
# held at HEAD before this run, the record names that commit and --check
# re-derives DST from it and compares bytes; a source no commit retains (the
# place-and-route output of a fresh run) is checked by hash and dbu only.
# Run from anywhere. Paths are recorded as given: pass repo-relative paths.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(git -C "$here" rev-parse --show-toplevel)"
source "$root/flow/klt.sh" || exit 2
kbin="$(klt_bin_dir)" || exit 1
dbu="$(jq -er .stream_dbu_um "$root/flow/pdk.json")" || exit 2
work="$root/layout/.klt/rescale"

sha256() { sha256sum -- "$1" | cut -d' ' -f1; }

if [[ "${1:-}" == "--check" ]]; then
  dst="$2" rec="$3"
  rc=0
  fail() { echo "rescale: $*" >&2; rc=1; }
  [[ "$(sha256 "$dst")" == "$(jq -r .target.sha256 "$rec")" ]] || fail "$dst is not the stream $rec binds"
  got="$(klt cells "$dst" --format json | jq -r .dbu_um)"
  jq -e -n --argjson got "$got" --argjson dbu "$dbu" --argjson rec "$(jq -c .target.dbu_um "$rec")" \
    '$got == $dbu and $got == $rec' > /dev/null || fail "$dst reads dbu $got um; the PDK stream unit is $dbu um"
  commit="$(jq -r '.source.git.commit // empty' "$rec")"
  if [[ -z "$commit" ]]; then
    echo "rescale: $dst matches $rec by hash and dbu; the source stream of that run is not retained, so the step is not re-derived"
  else
    path="$(jq -r '.source.git.path' "$rec")"
    rm -rf "$work"
    mkdir -p "$work"
    git -C "$root" show "$commit:$path" > "$work/source.gds" 2>/dev/null \
      || fail "source blob $commit:$path is not in this clone (a shallow one has no history)"
    if [[ $rc -eq 0 ]]; then
      [[ "$(sha256 "$work/source.gds")" == "$(jq -r .source.sha256 "$rec")" ]] || fail "$commit:$path is not the source stream $rec names"
      klt_rescale "$work/source.gds" --dbu "$dbu" -o "$work/rederived.gds" --format json > /dev/null \
        || fail "klt rescale refused the retained source $commit:$path"
      [[ -f "$work/rederived.gds" && "$(sha256 "$work/rederived.gds")" == "$(sha256 "$dst")" ]] \
        || fail "$dst is not the rescale of the retained source $commit:$path"
      "$kbin/python" -I "$root/layout/rescale.py" --verify "$work/source.gds" "$dst" > "$work/proof.json" \
        || fail "$dst is not the same layout in micrometres as $commit:$path"
    fi
    [[ $rc -eq 0 ]] && echo "rescale: match ($dst re-derived from $commit:$path and byte-compared; same layout in micrometres)"
  fi
  exit $rc
fi

src="$1" dst="$2" rec="$3"
rm -rf "$work"
mkdir -p "$work"
stage="$work/$(basename "$dst")"
klt_rescale "$src" --dbu "$dbu" -o "$stage" --format json > "$work/klt-rescale.json" || exit $?
"$kbin/python" -I "$root/layout/rescale.py" --verify "$src" "$stage" > "$work/proof.json" || {
  echo "rescale: $stage is not the same layout in micrometres as $src; $dst not replaced" >&2
  exit 1
}

# The source is retained iff it is the stream dst's path held at HEAD.
retain=null
dst_rel="$(python3 -I -c 'import os,sys; print(os.path.relpath(os.path.realpath(sys.argv[1]), sys.argv[2]).replace(os.sep, "/"))' "$dst" "$root")"
head_blob="$(git -C "$root" rev-parse --verify --quiet "HEAD:$dst_rel")"
if [[ "$dst_rel" != ..* && -n "$head_blob" && "$head_blob" == "$(git -C "$root" hash-object --no-filters -- "$src")" ]]; then
  retain="$(jq -cn --arg commit "$(git -C "$root" rev-parse HEAD)" --arg path "$dst_rel" '{commit: $commit, path: $path}')"
fi

# A retained source is named by where git holds it, not by this run's scratch path.
[[ "$retain" != null ]] && src="$dst_rel"
jq -n --slurpfile k "$work/klt-rescale.json" --slurpfile p "$work/proof.json" \
  --arg src "$src" --arg dst "$dst" \
  --arg src_sha "$(sha256 "$src")" --arg dst_sha "$(sha256 "$stage")" \
  --arg blob "$(git -C "$root" hash-object --no-filters -- "$stage")" \
  --arg klt "$(klt_rescale_version)" --arg klt_spec "$KLT_RESCALE_SPEC" --arg klayout_spec "$KLAYOUT_SPEC" \
  --argjson retain "$retain" '
  {schema: "gf180-fpga.rescale/1",
   generated_by: "layout/rescale.sh",
   tool: {klt_version: $klt, klt_spec: $klt_spec, klayout_spec: $klayout_spec},
   source: {path: $src, dbu_um: $k[0].source_dbu_um, sha256: $src_sha, git: $retain},
   target: {path: $dst, dbu_um: $k[0].target_dbu_um, sha256: $dst_sha, git_blob: $blob},
   factor: $k[0].factor,
   cell_count: $k[0].cell_count,
   equivalence: ($p[0] | .finer.path = $src | .coarser.path = $dst)}' > "$work/record.json" || exit 1
mv -f "$stage" "$dst" || exit 1
cp "$work/record.json" "$rec" || exit 1
jq -r '"rescale: \(.source.path) (\(.source.dbu_um) um) -> \(.target.path) (\(.target.dbu_um) um), factor \(.factor): \(.equivalence.status)"' "$rec"
