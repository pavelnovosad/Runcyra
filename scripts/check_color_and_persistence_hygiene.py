#!/usr/bin/env python3
"""Enforces non-increasing ceilings on inline Color(0x...) literals outside
lib/theme/ and raw SharedPreferences.getInstance() calls in lib/services/.
"""

from __future__ import annotations

import argparse
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
COLOR_RE = re.compile(r"\bColor\(0x[0-9A-Fa-f]{8}\)")

# Ratchet-down ceilings (update downward only as migrations land).
MAX_INLINE_COLOR_OUTSIDE_THEME = 6493
MAX_SHARED_PREFS_IN_SERVICES = 95
MAX_SP_JSON_SERVICES = 18
MAX_SEC_JSON_SERVICES = 15


def _check_base_ref_diff(base_ref: str) -> list[str]:
    errors: list[str] = []
    out = subprocess.check_output(
        ["git", "diff", "--name-status", f"{base_ref}...HEAD"],
        cwd=ROOT,
        text=True,
    )
    for line in out.splitlines():
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        status, rel_path = parts[0], parts[-1]
        if not rel_path.startswith("lib/") or not rel_path.endswith(".dart"):
            continue
        if rel_path.startswith("lib/theme/") or status.startswith("D"):
            continue
        cur_path = ROOT / rel_path
        if not cur_path.exists():
            continue
        cur_count = len(COLOR_RE.findall(cur_path.read_text(encoding="utf-8")))
        if status.startswith("A"):
            base_count = 0
        else:
            try:
                old_src = subprocess.check_output(
                    ["git", "show", f"{base_ref}:{rel_path}"],
                    cwd=ROOT,
                    text=True,
                    stderr=subprocess.DEVNULL,
                )
                base_count = len(COLOR_RE.findall(old_src))
            except subprocess.CalledProcessError:
                base_count = 0
        if cur_count > base_count:
            errors.append(
                f"{rel_path}: inline Color(0x...) increased "
                f"{base_count} -> {cur_count} vs {base_ref}. Use AppTheme tokens."
            )
    return errors


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-ref", default="", help="Optional git ref for diff ratchet")
    args = parser.parse_args()

    inline_colors = 0
    for path in (ROOT / "lib").rglob("*.dart"):
        if "lib/theme/" in path.as_posix():
            continue
        inline_colors += len(COLOR_RE.findall(path.read_text(encoding="utf-8")))

    shared_prefs = 0
    sp_json_services = 0
    sec_json_services = 0
    for path in (ROOT / "lib" / "services").rglob("*.dart"):
        text = path.read_text(encoding="utf-8")
        shared_prefs += text.count("SharedPreferences.getInstance()")
        if path.name in ("json_local_store.dart", "secure_storage_service.dart"):
            continue
        has_json = "jsonDecode(" in text or "jsonEncode(" in text
        if not has_json:
            continue
        if "SharedPreferences.getInstance()" in text:
            sp_json_services += 1
        if "SecureStorageService" in text and (
            "getStringMigrated(" in text
            or "getString(" in text
            or "getStringList(" in text
        ):
            sec_json_services += 1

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
    if sp_json_services > MAX_SP_JSON_SERVICES:
        errors.append(
            f"SharedPreferences JSON services increased: "
            f"{sp_json_services} > {MAX_SP_JSON_SERVICES}. "
            "Use JsonLocalStore<T> instead."
        )
    if sec_json_services > MAX_SEC_JSON_SERVICES:
        errors.append(
            f"SecureStorageService JSON wrapper services increased: "
            f"{sec_json_services} > {MAX_SEC_JSON_SERVICES}. "
            "Use JsonLocalStore<T>(secure: true) instead."
        )
    if args.base_ref:
        errors.extend(_check_base_ref_diff(args.base_ref))

    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    print(
        f"Color/persistence hygiene OK "
        f"(inline_colors={inline_colors}/{MAX_INLINE_COLOR_OUTSIDE_THEME}, "
        f"shared_prefs_services={shared_prefs}/{MAX_SHARED_PREFS_IN_SERVICES}, "
        f"sp_json_services={sp_json_services}/{MAX_SP_JSON_SERVICES}, "
        f"sec_json_services={sec_json_services}/{MAX_SEC_JSON_SERVICES})."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
