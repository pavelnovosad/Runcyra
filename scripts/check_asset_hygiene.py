#!/usr/bin/env python3
"""Verify Flutter asset bundling hygiene and single canonical brand directory."""

from __future__ import annotations

from pathlib import Path
import re
import sys

REPO_ROOT = Path(__file__).resolve().parent.parent
PUBSPEC_PATH = REPO_ROOT / "pubspec.yaml"
ASSETS_DIR = REPO_ROOT / "assets"
LIB_DIR = REPO_ROOT / "lib"
DUPLICATE_BRAND_DIR = REPO_ROOT / "design-system" / "brand"
CANONICAL_LAUNCH_DIR = (
    REPO_ROOT / "design-system" / "runcyra-athletics" / "brand" / "launch-screens"
)
FORBIDDEN_BROAD_ENTRIES = frozenset({"assets/", "assets/models/", "assets/splash/"})
BUILD_TIME_EXEMPT = frozenset({"assets/icon.png"})


def parse_pubspec_assets(pubspec_text: str) -> list[str]:
    """Extract asset entries declared under flutter.assets in pubspec.yaml."""
    entries: list[str] = []
    in_assets = False
    assets_indent = -1
    for raw_line in pubspec_text.splitlines():
        stripped = raw_line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        indent = len(raw_line) - len(raw_line.lstrip(" "))
        if re.match(r"^assets\s*:\s*$", stripped):
            in_assets = True
            assets_indent = indent
            continue
        if in_assets:
            if indent <= assets_indent and not stripped.startswith("-"):
                break
            match = re.match(r"^-\s+(.+?)\s*$", stripped)
            if match:
                entry = match.group(1).split("#", 1)[0].strip().strip("\"'")
                if entry:
                    entries.append(entry)
            elif indent <= assets_indent:
                break
    return entries


def collect_dart_corpus() -> str:
    """Read all Dart files under lib/ into a single search corpus."""
    chunks: list[str] = []
    for dart_file in sorted(LIB_DIR.rglob("*.dart")):
        chunks.append(dart_file.read_text(encoding="utf-8", errors="ignore"))
    return "\n".join(chunks)


def check_pubspec_and_assets() -> list[str]:
    """Validate pubspec asset entries and unreferenced non-recipe assets."""
    errors: list[str] = []
    if not PUBSPEC_PATH.is_file():
        return ["Missing pubspec.yaml"]

    entries = parse_pubspec_assets(PUBSPEC_PATH.read_text(encoding="utf-8"))
    if not entries:
        errors.append("No flutter.assets entries found in pubspec.yaml")

    for entry in entries:
        if entry in FORBIDDEN_BROAD_ENTRIES:
            errors.append(f"Disallowed broad asset entry in pubspec.yaml: {entry}")
        target = REPO_ROOT / entry
        if entry.endswith("/"):
            if not target.is_dir():
                errors.append(f"Missing pubspec asset directory: {entry}")
        elif not target.is_file():
            errors.append(f"Missing pubspec asset file: {entry}")

    dart_corpus = collect_dart_corpus()
    for path in sorted(ASSETS_DIR.rglob("*")):
        if not path.is_file() or path.name == ".DS_Store":
            continue
        rel = path.relative_to(REPO_ROOT).as_posix()
        if rel in BUILD_TIME_EXEMPT:
            continue
        if rel.startswith("assets/recipes/") and path.suffix == ".webp":
            continue
        if rel not in dart_corpus:
            errors.append(f"Unreferenced asset in assets/: {rel}")
    return errors


def check_brand_directory() -> list[str]:
    """Ensure duplicate brand mirror is absent and dark launch SVGs are valid."""
    errors: list[str] = []
    if DUPLICATE_BRAND_DIR.exists():
        errors.append("Duplicate brand mirror still exists at design-system/brand/")

    for svg_name in ("launch_screen_android_dark.svg", "launch_screen_ios_dark.svg"):
        svg_path = CANONICAL_LAUNCH_DIR / svg_name
        if not svg_path.is_file():
            errors.append(f"Missing canonical dark launch SVG: {svg_path}")
            continue
        content = svg_path.read_text(encoding="utf-8", errors="ignore")
        if 'viewBox="0 0 768 1376"' not in content:
            errors.append(f"{svg_name} missing expected portrait viewBox 768x1376")
        if 'viewBox="0 0 512 512"' in content:
            errors.append(f"{svg_name} appears corrupted with 512x512 icon viewBox")
    return errors


def main() -> int:
    errors = check_pubspec_and_assets() + check_brand_directory()
    if errors:
        for err in errors:
            print(f"[check_asset_hygiene] ERROR: {err}", file=sys.stderr)
        return 1
    print("[check_asset_hygiene] OK: assets & single brand tree verified.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
