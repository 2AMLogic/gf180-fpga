# Source this file; it defines report_path_rewrite(), the single path rewrite
# behind the record writers (flow/smoke/run-smoke.sh, flow/tile/run-synth.sh,
# layout/run-par.sh, layout/run-lvs.sh). A record is committed evidence: it
# carries repo-relative paths and a symbolic $PDK_ROOT only, never a
# host-absolute path.
#
# The PDK root is recognised first. The default install target is inside the
# checkout (flow/.pdk-root, flow/pdk-root.sh), so stripping the checkout prefix
# first also strips the head of a checkout-local PDK path, and the $PDK_ROOT
# substitution can no longer match: the record then carries a checkout-relative
# flow/.pdk-root/... path where an external PDK carries $PDK_ROOT/... (issue
# #205). Order, the prefix another one contains first:
#
#   1. <pdk_root>  -> $PDK_ROOT
#   2. <scratch>/  -> removed, where a scratch directory is given
#   3. <repo>/     -> removed
#
# klt 0.10 resolves symlinks, so under a ciel store $PDK_ROOT/<variant> comes
# back as $PDK_ROOT/ciel/<family>/versions/<revision>/<variant>. That tail is
# specific to how the PDK was installed, so it is folded back onto
# $PDK_ROOT/<variant>, the path every install has (#376).
#
# The scratch prefix precedes the checkout prefix for the same reason: a
# scratch directory under the checkout would otherwise lose its head first.
#
# klt already makes a checkout-local PDK deck's path repo-relative. Write
# that deck.path with a null path and external scope, as for an external
# install. The deck name and content hash identify it (#208, operator ruling
# of 2026-12-02).
#
# No local here=... below: this file is sourced, and each writer keeps its own.
# shellcheck shell=bash

# Match a directory as klt encodes it inside a JSON string. Quote both ERE
# metacharacters and the delimiter of the sed substitutions below.
_report_path_pattern() {
  jq -nr --arg path "$1" '$path | tojson[1:-1]' | sed 's/[][\\.^$*+?(){}|#]/\\&/g'
}

# json.loads visits nested objects bottom-up, including decks in corner lists.
_report_normalize_decks() {
  python3 -I -c '
import json
import os
import sys

pdk = sys.argv[1]
changed = False

def normalize(record):
    global changed
    deck = record.get("deck")
    path = deck.get("path") if isinstance(deck, dict) else None
    if isinstance(path, dict) and path.get("scope") == "repo":
        value = path.get("path")
        if isinstance(value, str) and (value == pdk or value.startswith(pdk + "/")):
            deck["path"] = {"path": None, "scope": "external"}
            changed = True
    return record

raw = sys.stdin.buffer.read()
# Escapes can hide the literal directory name in JSON.
if os.fsencode(pdk) in raw or b"\\" in raw:
    try:
        doc = json.loads(raw, object_hook=normalize)
    except (json.JSONDecodeError, UnicodeDecodeError):
        pass
    else:
        if changed:
            raw = (json.dumps(doc, indent=2) + "\n").encode()
sys.stdout.buffer.write(raw)
' "$1"
}

# report_path_rewrite <repo> <pdk_root> [<scratch>] -- [<file>...]
#   <repo>      the checkout toplevel, as `git rev-parse --show-toplevel` prints it
#   <pdk_root>  the resolved $PDK_ROOT, canonicalised (`cd "$PDK_ROOT" && pwd`)
#   <scratch>   the per-run directory klt ran in, where there is one
#   Rewrites <file>s in place; with no <file>, filters stdin to stdout.
#   Returns 2 and rewrites nothing when <repo> or <pdk_root> is empty: an empty
#   pattern would prefix every line of the record with $PDK_ROOT.
report_path_rewrite() (
  local repo="${1:-}" pdk_root="${2:-}" scratch_dir=""
  if [[ -z "$repo" || -z "$pdk_root" ]]; then
    echo "report_path_rewrite: <repo> and <pdk_root> are required" >&2
    return 2
  fi
  shift 2
  if [[ $# -gt 0 && "$1" != -- ]]; then scratch_dir="$1"; shift; fi
  if [[ $# -gt 0 ]]; then
    if [[ "$1" != -- ]]; then
      echo "report_path_rewrite: expected -- before <file>s, got '$1'" >&2
      return 2
    fi
    shift
  fi
  local start='(^|["[:space:]])' pdk_pattern repo_pattern scratch_pattern
  pdk_pattern="$(_report_path_pattern "$pdk_root")" || return
  repo_pattern="$(_report_path_pattern "$repo")" || return
  local expr=( -e "s#$start${pdk_pattern%/}/#\\1\$PDK_ROOT/#g"
               -e "s#$start$pdk_pattern(\"|$)#\\1\$PDK_ROOT\\2#g"
               -e 's#(\$PDK_ROOT)/ciel/[^/"]+/versions/[0-9a-f]{40}/#\1/#g' )
  if [[ -n "$scratch_dir" ]]; then
    scratch_pattern="$(_report_path_pattern "$scratch_dir")" || return
    expr+=( -e "s#$start${scratch_pattern%/}/#\\1#g" )
  fi
  expr+=( -e "s#$start${repo_pattern%/}/#\\1#g" )
  local repo_dir="${repo%/}" pdk_dir="${pdk_root%/}"
  if [[ "$pdk_dir" != "$repo_dir/"* ]]; then
    if [[ $# -eq 0 ]]; then sed -E "${expr[@]}"; else sed -Ei "${expr[@]}" -- "$@"; fi
    return
  fi

  set -o pipefail
  local pdk_rel="${pdk_dir#"$repo_dir/"}"
  if [[ $# -eq 0 ]]; then
    sed -E "${expr[@]}" | _report_normalize_decks "$pdk_rel"
    return
  fi

  local file tmp=''
  trap '[[ -z "$tmp" ]] || rm -f -- "$tmp"' EXIT
  for file in "$@"; do
    tmp="$(mktemp -- "$(dirname -- "$file")/.report-paths.XXXXXX")" || return 1
    sed -E "${expr[@]}" < "$file" | _report_normalize_decks "$pdk_rel" > "$tmp" || return 1
    chmod --reference="$file" -- "$tmp" && mv -fT -- "$tmp" "$file" || return 1
    tmp=''
  done
)
