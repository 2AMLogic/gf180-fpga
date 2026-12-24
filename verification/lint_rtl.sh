#!/usr/bin/env bash
# RTL lint entry point: verilator --lint-only -Wall over rtl/**/*.v and *.sv,
# excluding the vendored stamped copies under rtl/common/ (ADR-0002). A
# repo-owned module that instantiates a stamped tile module resolves it from
# rtl/common/rtl as a Verilator library directory (-y): resolution only, the
# library files are not lint inputs.
# Passes vacuously (with a note) while rtl/ holds no HDL, so it gates the
# first RTL PR. A missing verilator is an error, never a pass.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
rtl="${1:-$repo/rtl}"

mapfile -t files < <(find "$rtl" -path "$rtl/common" -prune -o -type f \( -name '*.v' -o -name '*.sv' \) -print | sort)
if [ "${#files[@]}" -eq 0 ]; then
    echo "lint_rtl: no lintable .v/.sv files under $rtl (rtl/common excluded); passing vacuously"
    exit 0
fi

if ! command -v verilator >/dev/null 2>&1; then
    echo "lint_rtl: ERROR: verilator not found on PATH" >&2
    exit 2
fi

echo "lint_rtl: $(verilator --version)"
echo "lint_rtl: linting ${#files[@]} file(s)"
# One invocation per file, so each repo-owned module is its own top (two
# modules in one invocation would be a MULTITOP warning). Siblings of the
# file resolve from its own directory by module name, the same way the
# stamped tile modules resolve from rtl/common/rtl.
for f in "${files[@]}"; do
  echo "lint_rtl: $f"
  verilator --lint-only -Wall -y "$rtl/common/rtl" -y "$(dirname "$f")" "$f"
done
echo "lint_rtl: clean"
