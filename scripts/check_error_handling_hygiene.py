#!/usr/bin/env python3
"""Fail CI when truly empty catch blocks (including `catch (_) {}`) appear in lib/.

Dart's `empty_catches` lint ignores wildcard `catch (_) {}` blocks. Comment-only
catch blocks documenting intentional headless/fallback behavior remain allowed.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
LIB_DIR = REPO_ROOT / "lib"

EMPTY_CATCH_RE = re.compile(
    r"\bcatch\s*\([^)]*\)\s*\{\s*\}",
    re.MULTILINE,
)


def scan_source(path_label: str, source: str) -> list[str]:
    offenders: list[str] = []
    for match in EMPTY_CATCH_RE.finditer(source):
        line = source.count("\n", 0, match.start()) + 1
        snippet = " ".join(match.group(0).split())
        offenders.append(f"{path_label}:{line}: {snippet}")
    return offenders


def main() -> int:
    if not LIB_DIR.is_dir():
        print(f"ERROR: missing directory {LIB_DIR}", file=sys.stderr)
        return 1

    offenders: list[str] = []
    files_scanned = 0
    for dart_file in sorted(LIB_DIR.rglob("*.dart")):
        files_scanned += 1
        rel = dart_file.relative_to(REPO_ROOT).as_posix()
        offenders.extend(scan_source(rel, dart_file.read_text(encoding="utf-8")))

    if offenders:
        print(
            f"Found {len(offenders)} empty catch block(s) under lib/:",
            file=sys.stderr,
        )
        for item in offenders:
            print(f"  - {item}", file=sys.stderr)
        return 1

    print(f"Error handling hygiene OK ({files_scanned} files under lib/, 0 empty catches).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
