#!/usr/bin/env python3
"""Enforces non-increasing ceilings on inline Color(0x...) literals outside
lib/theme/ and raw SharedPreferences.getInstance() calls in lib/services/.
"""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
COLOR_RE = re.compile(r"\bColor\(0x[0-9A-Fa-f]{8}\)")

# Ratchet-down ceilings (update downward only as migrations land).
MAX_INLINE_COLOR_OUTSIDE_THEME = 6605
MAX_SHARED_PREFS_IN_SERVICES = 131


def main() -> int:
    inline_colors = 0
    for path in (ROOT / "lib").rglob("*.dart"):
        if "lib/theme/" in path.as_posix():
            continue
        inline_colors += len(COLOR_RE.findall(path.read_text(encoding="utf-8")))

    shared_prefs = 0
    for path in (ROOT / "lib" / "services").rglob("*.dart"):
        shared_prefs += path.read_text(encoding="utf-8").count(
            "SharedPreferences.getInstance()"
        )

    errors: list[str] = []
    if inline_colors > MAX_INLINE_COLOR_OUTSIDE_THEME:
        errors.append(
            f"Inline Color(0x...) outside lib/theme/ increased: "
            f"{inline_colors} > {MAX_INLINE_COLOR_OUTSIDE_THEME}. "
            "Use AppTheme tokens instead."
        )
    if shared_prefs > MAX_SHARED_PREFS_IN_SERVICES:
        errors.append(
            f"SharedPreferences.getInstance() in lib/services/ increased: "
            f"{shared_prefs} > {MAX_SHARED_PREFS_IN_SERVICES}. "
            "Use JsonLocalStore<T> instead."
        )

    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    print(
        f"Color/persistence hygiene OK "
        f"(inline_colors={inline_colors}/{MAX_INLINE_COLOR_OUTSIDE_THEME}, "
        f"shared_prefs_services={shared_prefs}/{MAX_SHARED_PREFS_IN_SERVICES})."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
