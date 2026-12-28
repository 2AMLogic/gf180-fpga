#!/usr/bin/env python3
"""Rewrite klt 0.9.2's hierarchical bus-bit net names in a SPEF to the DEF spelling.

usage: rewrite-spef-names.py IN.spef OUT.spef

`klt extract --def-net-names --def-pins --def-net-connections` names a net of
a hierarchical instance with the instance path escaped as the DEF escapes it
(g_slice backslash-bracket 0 backslash-bracket), the separator escaped
(backslash-dot) and every bracket of the net's own name escaped. OpenSTA's
SPEF reader resolves the scalar names written that way but not the bus-bit
ones (STA-1650 "net ... not found"), so the three-stage tile's
slice-internal nets -- the mid-level register's, all bus bits -- were
reported annotated while their parasitics were dropped (issue #373; the
scalar case is issue #347).

The rewrite puts every name of the form `<escaped instance path><escaped
dot><rest>` into the spelling the DEF's NETS section uses for the same net
-- `<escaped instance path>.<rest>` with the brackets of `<rest>` plain --
wherever it appears (*D_NET, *CONN, *CAP, *RES). Top-level names (the
ports, lut_in, cfg) carry no escaped dot and are left alone. Textual and
total: the output is a function of the input alone; the result is checked by
measurements/check_spef_annotation.py on the STA report that reads it.
"""
import re
import sys
from pathlib import Path

src, dst = Path(sys.argv[1]), Path(sys.argv[2])
text = src.read_text()

ESC = chr(92)
instance = r"[A-Za-z0-9_]+(?:" + re.escape(ESC + "[") + r"[0-9]+" + re.escape(ESC + "]") + r")?"
pattern = re.compile(
    "(" + instance + ")" + re.escape(ESC + ".") + r"([A-Za-z0-9_/]+)((?:" + re.escape(ESC + "[") + r"[0-9]+" + re.escape(ESC + "]") + r")*)"
)
count = 0


def fix(m):
    global count
    count += 1
    return f"{m.group(1)}.{m.group(2)}{m.group(3).replace(ESC, '')}"


out = pattern.sub(fix, text)
dst.write_text(out)
print(f"{dst}: {count} hierarchical name references rewritten to the DEF spelling")
