#!/usr/bin/env python3
"""Audit, classify, quarantine, and guard Unity C# runtime script reachability.

Supports:
  --classify  Print JSON/summary of reachable, zero_ref, enricher_only, and editor_kept scripts.
  --apply     Remove unrun enrichers + zero_ref/enricher_only scripts and git-mv editor_kept into
              unity/Assets/Scripts/Experimental/ preserving .cs.meta GUIDs.
  --check     CI guard verifying .asmdef boundaries, .meta pairing, and 0 unreachable runtime scripts.
"""

from __future__ import annotations

import argparse
from collections import defaultdict, deque
import json
from pathlib import Path
import re
import subprocess
import sys

REPO_ROOT = Path(__file__).resolve().parent.parent
ASSETS_DIR = REPO_ROOT / "unity" / "Assets"
SCRIPTS_DIR = ASSETS_DIR / "Scripts"
EXPERIMENTAL_DIR = SCRIPTS_DIR / "Experimental"
EDITOR_DIR = ASSETS_DIR / "Editor"
TESTS_DIR = ASSETS_DIR / "Tests"

ENRICHER_NAMES = (
    "StadiumFullAestheticEnricher.cs",
    "CampusStoreVisualEnricher.cs",
)

REQUIRED_ASMDEFS = (
    ASSETS_DIR / "FlutterUnityIntegration" / "FlutterUnityIntegration.asmdef",
    ASSETS_DIR / "FlutterUnityIntegration" / "Editor" / "FlutterUnityIntegration.Editor.asmdef",
    SCRIPTS_DIR / "RunCyra.Runtime.asmdef",
    EXPERIMENTAL_DIR / "RunCyra.Experimental.Editor.asmdef",
    EDITOR_DIR / "RunCyra.Editor.asmdef",
)

GUID_RE = re.compile(r"guid:\s*([0-9a-f]{32})")
TYPE_DECL_RE = re.compile(r"\b(?:class|struct|interface|enum|record)\s+([^\W\d]\w*)")
IDENT_RE = re.compile(r"\b[^\W\d]\w*\b")
BLOCK_COMMENT_RE = re.compile(r"/\*.*?\*/", re.S)
LINE_COMMENT_RE = re.compile(r"//.*")


def _strip_comments(text: str) -> str:
    return LINE_COMMENT_RE.sub("", BLOCK_COMMENT_RE.sub("", text))


def _is_under(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
        return True
    except ValueError:
        return False


def _collect_cs_files(directory: Path) -> list[Path]:
    if not directory.exists():
        return []
    return sorted(directory.rglob("*.cs"))


def _build_graph() -> dict[str, object]:
    guid_to_cs: dict[str, Path] = {}
    for meta in ASSETS_DIR.rglob("*.cs.meta"):
        cs_path = meta.with_suffix("")
        if not cs_path.exists():
            continue
        match = GUID_RE.search(meta.read_text(encoding="utf-8", errors="ignore"))
        if match:
            guid_to_cs[match.group(1)] = cs_path

    asset_entry_cs: set[Path] = set()
    for ext in ("*.unity", "*.prefab", "*.asset"):
        for asset_file in ASSETS_DIR.rglob(ext):
            content = asset_file.read_text(encoding="utf-8", errors="ignore")
            for guid in GUID_RE.findall(content):
                target = guid_to_cs.get(guid)
                if target is not None:
                    asset_entry_cs.add(target)

    all_scripts = _collect_cs_files(SCRIPTS_DIR)
    runtime_scripts = [p for p in all_scripts if not _is_under(p, EXPERIMENTAL_DIR)]
    experimental_scripts = [p for p in all_scripts if _is_under(p, EXPERIMENTAL_DIR)]
    editor_scripts = _collect_cs_files(EDITOR_DIR)
    test_scripts = _collect_cs_files(TESTS_DIR)

    type_to_files: dict[str, set[Path]] = defaultdict(set)
    file_text: dict[Path, str] = {}
    file_words: dict[Path, set[str]] = {}

    for cs_path in runtime_scripts + experimental_scripts + editor_scripts + test_scripts:
        cleaned = _strip_comments(cs_path.read_text(encoding="utf-8", errors="ignore"))
        file_text[cs_path] = cleaned
        file_words[cs_path] = set(IDENT_RE.findall(cleaned))
        for type_name in TYPE_DECL_RE.findall(cleaned):
            type_to_files[type_name].add(cs_path)

    runtime_set = set(runtime_scripts)
    entry_points: set[Path] = set()
    for cs_path in runtime_scripts:
        if (
            cs_path in asset_entry_cs
            or "RuntimeInitializeOnLoadMethod" in file_text[cs_path]
            or cs_path.name == "FlutterUnityBridge.cs"
        ):
            entry_points.add(cs_path)

    reachable: set[Path] = set(entry_points)
    queue = deque(entry_points)
    while queue:
        cur = queue.popleft()
        for word in file_words[cur]:
            for target in type_to_files.get(word, ()):
                if target in runtime_set and target not in reachable:
                    reachable.add(target)
                    queue.append(target)

    unreachable = sorted(runtime_set - reachable)

    enricher_paths = {p for p in editor_scripts if p.name in ENRICHER_NAMES}
    other_editor_paths = (set(editor_scripts) | set(test_scripts)) - enricher_paths

    def _closure(seeds: set[Path]) -> set[Path]:
        seen: set[Path] = set()
        dq: deque[Path] = deque()
        for seed in seeds:
            for word in file_words.get(seed, ()):
                for target in type_to_files.get(word, ()):
                    if target in runtime_set and target not in reachable and target not in seen:
                        seen.add(target)
                        dq.append(target)
        while dq:
            cur = dq.popleft()
            for word in file_words[cur]:
                for target in type_to_files.get(word, ()):
                    if target in runtime_set and target not in reachable and target not in seen:
                        seen.add(target)
                        dq.append(target)
        return seen

    from_enrichers = _closure(enricher_paths)
    from_other_editors = _closure(other_editor_paths)

    zero_ref = sorted(set(unreachable) - from_enrichers - from_other_editors)
    enricher_only = sorted(from_enrichers - from_other_editors)
    editor_kept = sorted(from_other_editors)

    return {
        "runtime_scripts": runtime_scripts,
        "experimental_scripts": experimental_scripts,
        "editor_scripts": editor_scripts,
        "enricher_paths": sorted(enricher_paths),
        "entry_points": sorted(entry_points),
        "reachable": sorted(reachable),
        "unreachable": unreachable,
        "zero_ref": zero_ref,
        "enricher_only": enricher_only,
        "editor_kept": editor_kept,
    }


def _rel(paths: list[Path]) -> list[str]:
    return [str(p.relative_to(REPO_ROOT)) for p in paths]


def cmd_classify() -> int:
    graph = _build_graph()
    summary = {
        "runtime_scripts": len(graph["runtime_scripts"]),
        "experimental_scripts": len(graph["experimental_scripts"]),
        "entry_points": len(graph["entry_points"]),
        "reachable": len(graph["reachable"]),
        "unreachable": len(graph["unreachable"]),
        "zero_ref": len(graph["zero_ref"]),
        "enricher_only": len(graph["enricher_only"]),
        "editor_kept": len(graph["editor_kept"]),
        "enricher_editors": _rel(graph["enricher_paths"]),
    }
    print(json.dumps(summary, indent=2))
    return 0


def cmd_apply() -> int:
    graph = _build_graph()

    # 1. Delete unrun Editor enrichers + dead runtime scripts (zero_ref + enricher_only) and metas
    to_delete: list[Path] = []
    for path in list(graph["enricher_paths"]) + list(graph["zero_ref"]) + list(graph["enricher_only"]):
        to_delete.append(path)
        meta = Path(f"{path}.meta")
        if meta.exists():
            to_delete.append(meta)

    if to_delete:
        rel_delete = [str(p.relative_to(REPO_ROOT)) for p in to_delete]
        for i in range(0, len(rel_delete), 100):
            subprocess.run(
                ["git", "rm", "-q", "--", *rel_delete[i : i + 100]],
                cwd=REPO_ROOT,
                check=True,
            )

    # 2. Quarantine editor_kept scripts (+ paired .meta) into unity/Assets/Scripts/Experimental/
    moved = 0
    for src in graph["editor_kept"]:
        rel_from_scripts = src.relative_to(SCRIPTS_DIR)
        dst = EXPERIMENTAL_DIR / rel_from_scripts
        dst.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(
            ["git", "mv", str(src.relative_to(REPO_ROOT)), str(dst.relative_to(REPO_ROOT))],
            cwd=REPO_ROOT,
            check=True,
        )
        src_meta = Path(f"{src}.meta")
        if src_meta.exists():
            dst_meta = Path(f"{dst}.meta")
            subprocess.run(
                [
                    "git",
                    "mv",
                    str(src_meta.relative_to(REPO_ROOT)),
                    str(dst_meta.relative_to(REPO_ROOT)),
                ],
                cwd=REPO_ROOT,
                check=True,
            )
        moved += 1

    # 3. Clean up empty subdirectories under unity/Assets/Scripts (and stray empty dir metas if any)
    for root_dir in sorted(SCRIPTS_DIR.rglob("*"), key=lambda p: len(p.parts), reverse=True):
        if root_dir.is_dir() and root_dir != EXPERIMENTAL_DIR:
            if not any(root_dir.iterdir()):
                root_dir.rmdir()
                dir_meta = Path(f"{root_dir}.meta")
                if dir_meta.exists():
                    subprocess.run(
                        ["git", "rm", "-q", "-f", "--", str(dir_meta.relative_to(REPO_ROOT))],
                        cwd=REPO_ROOT,
                        check=False,
                    )

    print(
        f"Applied cleanup: removed {len(to_delete)} files, moved {moved} editor_kept scripts into "
        "unity/Assets/Scripts/Experimental/."
    )
    return 0


def cmd_check() -> int:
    errors: list[str] = []

    # 1. Verify .asmdef files & metas
    loaded_asmdefs: dict[str, dict[str, object]] = {}
    for asmdef_path in REQUIRED_ASMDEFS:
        rel_str = str(asmdef_path.relative_to(REPO_ROOT))
        if not asmdef_path.exists():
            errors.append(f"Missing required asmdef: {rel_str}")
            continue
        meta_path = Path(f"{asmdef_path}.meta")
        if not meta_path.exists():
            errors.append(f"Missing meta for asmdef: {rel_str}.meta")
        try:
            loaded_asmdefs[asmdef_path.name] = json.loads(asmdef_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            errors.append(f"Invalid JSON in {rel_str}: {exc}")

    runtime_asm = loaded_asmdefs.get("RunCyra.Runtime.asmdef")
    if runtime_asm is not None:
        refs = runtime_asm.get("references") or []
        for forbidden in ("RunCyra.Experimental.Editor", "RunCyra.Editor"):
            if forbidden in refs:
                errors.append(f"RunCyra.Runtime.asmdef must not reference {forbidden}")
        platforms = runtime_asm.get("includePlatforms") or []
        if "Editor" in platforms:
            errors.append("RunCyra.Runtime.asmdef must not restrict includePlatforms to Editor")

    for editor_asm_name in ("RunCyra.Experimental.Editor.asmdef", "RunCyra.Editor.asmdef"):
        editor_asm = loaded_asmdefs.get(editor_asm_name)
        if editor_asm is not None and editor_asm.get("includePlatforms") != ["Editor"]:
            errors.append(f"{editor_asm_name} must set includePlatforms to ['Editor']")

    # 2. Verify deleted enrichers stay deleted
    for enricher_name in ENRICHER_NAMES:
        for suffix in ("", ".meta"):
            p = EDITOR_DIR / f"{enricher_name}{suffix}"
            if p.exists():
                errors.append(f"Dead enricher must be removed: {p.relative_to(REPO_ROOT)}")

    # 3. Verify .cs <-> .cs.meta pairing under Scripts and Editor
    for root in (SCRIPTS_DIR, EDITOR_DIR):
        for cs in root.rglob("*.cs"):
            if not Path(f"{cs}.meta").exists():
                errors.append(f"Missing .meta for script: {cs.relative_to(REPO_ROOT)}")
        for meta in root.rglob("*.cs.meta"):
            if not meta.with_suffix("").exists():
                errors.append(f"Orphaned script meta: {meta.relative_to(REPO_ROOT)}")

    # 4. Verify 0 unreachable runtime scripts outside Experimental/
    graph = _build_graph()
    unreachable = graph["unreachable"]
    if unreachable:
        sample = ", ".join(_rel(unreachable[:10]))
        errors.append(
            f"Found {len(unreachable)} unreachable runtime scripts outside "
            f"unity/Assets/Scripts/Experimental/: {sample}"
        )

    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    print(
        f"UNITY SCRIPT AUDIT OK: {len(graph['reachable'])} reachable runtime scripts in "
        f"RunCyra.Runtime, {len(graph['experimental_scripts'])} quarantined in "
        "RunCyra.Experimental.Editor, 0 unreachable runtime scripts."
    )
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--classify", action="store_true", help="Print reachability counts as JSON.")
    group.add_argument("--apply", action="store_true", help="Apply deletion and quarantine moves.")
    group.add_argument("--check", action="store_true", help="Enforce CI invariants.")
    args = parser.parse_args()

    if args.classify:
        return cmd_classify()
    if args.apply:
        return cmd_apply()
    return cmd_check()


if __name__ == "__main__":
    raise SystemExit(main())
