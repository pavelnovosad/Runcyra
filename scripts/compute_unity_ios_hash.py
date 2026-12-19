#!/usr/bin/env python3
"""Compute a deterministic SHA-256 fingerprint over Unity iOS build inputs."""

import hashlib
import pathlib
import sys

ROOT_DIR = pathlib.Path(__file__).resolve().parent.parent
UNITY_DIR = ROOT_DIR / "unity"
INPUT_SUBDIRS = ("Assets", "Packages", "ProjectSettings")
IGNORED_NAMES = {".DS_Store"}


def compute_unity_ios_hash(unity_dir: pathlib.Path = UNITY_DIR) -> str:
    digest = hashlib.sha256()
    file_count = 0
    for subdir in INPUT_SUBDIRS:
        base = unity_dir / subdir
        if not base.is_dir():
            continue
        files = sorted(
            (p for p in base.rglob("*") if p.is_file() and p.name not in IGNORED_NAMES),
            key=lambda p: p.relative_to(unity_dir).as_posix(),
        )
        for path in files:
            rel = path.relative_to(unity_dir).as_posix()
            digest.update(rel.encode("utf-8"))
            digest.update(b"\0")
            with path.open("rb") as fh:
                for chunk in iter(lambda: fh.read(65536), b""):
                    digest.update(chunk)
            digest.update(b"\0")
            file_count += 1
    if file_count == 0:
        raise RuntimeError(f"No Unity input files found under {unity_dir}")
    return digest.hexdigest()


def main() -> int:
    print(compute_unity_ios_hash())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
