#!/usr/bin/env python3
"""Verify every Dart file under lib/ is statically reachable from lib/main.dart."""

from __future__ import annotations

from collections import deque
from pathlib import Path
import re
import sys

REPO_ROOT = Path(__file__).resolve().parent.parent
LIB_DIR = REPO_ROOT / "lib"
ENTRYPOINT = LIB_DIR / "main.dart"
PACKAGE_PREFIX = "package:athletics_app/"
DIRECTIVE_RE = re.compile(
    r"""^\s*(?:import|export|part(?:\s+of)?)\s+['"]([^'"]+)['"]([^;]*)""",
    re.MULTILINE,
)
CONDITIONAL_URI_RE = re.compile(r"""\bif\s*\([^)]*\)\s*['"]([^'"]+)['"]""")


def resolve_directive(source: Path, uri: str) -> Path | None:
    """Resolve a local import/export/part URI inside lib/ to a canonical Path."""
    if uri.startswith("dart:"):
        return None
    if uri.startswith(PACKAGE_PREFIX):
        candidate = LIB_DIR / uri.removeprefix(PACKAGE_PREFIX)
    elif uri.startswith("package:"):
        return None
    else:
        candidate = source.parent / uri

    try:
        resolved = candidate.resolve()
        resolved.relative_to(LIB_DIR.resolve())
    except (OSError, ValueError):
        return None

    return resolved if resolved.is_file() else None


def find_unreachable_files(
    *,
    allowlist: frozenset[str] = frozenset(),
) -> list[str]:
    """Return sorted lib/-relative paths not reachable via BFS from lib/main.dart."""
    all_files = {
        p.resolve() for p in LIB_DIR.rglob("*.dart") if p.is_file()
    }
    if not ENTRYPOINT.is_file():
        return ["lib/main.dart (missing entrypoint)"]

    visited: set[Path] = set()
    queue: deque[Path] = deque([ENTRYPOINT.resolve()])

    while queue:
        current = queue.popleft()
        if current in visited:
            continue
        visited.add(current)
        text = current.read_text(encoding="utf-8", errors="ignore")
        for match in DIRECTIVE_RE.finditer(text):
            uris = [match.group(1)] + CONDITIONAL_URI_RE.findall(match.group(2))
            for uri in uris:
                target = resolve_directive(current, uri)
                if target is not None and target not in visited:
                    queue.append(target)

    unreachable: list[str] = []
    for path in sorted(all_files - visited):
        rel = path.relative_to(REPO_ROOT.resolve()).as_posix()
        if rel not in allowlist:
            unreachable.append(rel)
    return unreachable


UNUSED_IGNORE_RE = re.compile(
    r"//\s*ignore(?:_for_file)?\s*:[^\n]*\b(unused_element|unused_field|unused_local_variable)\b"
)


def find_unused_ignores() -> list[str]:
    """Return lib/-relative file:line entries suppressing unused code diagnostics."""
    hits: list[str] = []
    for path in sorted(LIB_DIR.rglob("*.dart")):
        if not path.is_file():
            continue
        rel = path.relative_to(REPO_ROOT.resolve()).as_posix()
        for idx, line in enumerate(
            path.read_text(encoding="utf-8", errors="ignore").splitlines(),
            start=1,
        ):
            if UNUSED_IGNORE_RE.search(line):
                hits.append(f"{rel}:{idx}: {line.strip()}")
    return hits


def main() -> int:
    # PremiumFeatureGate is retained pending product confirmation of its surface.
    allowlist = frozenset({"lib/widgets/premium/premium_feature_gate.dart"})
    unreachable = find_unreachable_files(allowlist=allowlist)
    if unreachable:
        print(f"Found {len(unreachable)} unreachable Dart file(s) under lib/:")
        for rel in unreachable:
            print(f"  - {rel}")
        return 1
    unused_ignores = find_unused_ignores()
    if unused_ignores:
        print(
            f"Found {len(unused_ignores)} forbidden unused_* ignore "
            "directive(s) under lib/:"
        )
        for hit in unused_ignores:
            print(f"  - {hit}")
        return 1
    total = sum(1 for p in LIB_DIR.rglob("*.dart") if p.is_file())
    print(
        f"Dart reachability OK ({total} files under lib/, "
        f"{len(allowlist)} allowlisted, 0 unused_* ignores)."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
