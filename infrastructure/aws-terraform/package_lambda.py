"""Build a deterministic Lambda deployment zip with Linux x86_64 dependencies."""

from __future__ import annotations

import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
LAMBDA_DIR = BASE_DIR / "lambda"
REQUIREMENTS_PATH = LAMBDA_DIR / "requirements.txt"
OUTPUT_ZIP = BASE_DIR / "lambda.zip"
REQUIRED_MEMBERS = ("lambda_function.py", "redis/__init__.py")


def _copy_lambda_sources(source_dir: Path, stage_dir: Path) -> None:
    """Copy Lambda handler code while keeping third-party staging clean."""
    for path in sorted(source_dir.rglob("*")):
        rel = path.relative_to(source_dir)
        if "__pycache__" in rel.parts or rel.suffix == ".pyc":
            continue
        if rel.as_posix() == "requirements.txt":
            continue
        dest = stage_dir / rel
        if path.is_dir():
            dest.mkdir(parents=True, exist_ok=True)
        elif path.is_file():
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, dest)


def _install_dependencies(requirements_path: Path, stage_dir: Path) -> None:
    """Install pinned Linux Python 3.12 wheels and fail closed on pip errors."""
    if not requirements_path.is_file():
        raise FileNotFoundError(
            f"Missing Lambda requirements file: {requirements_path}"
        )
    cmd = [
        sys.executable,
        "-m",
        "pip",
        "install",
        "--requirement",
        str(requirements_path),
        "--require-hashes",
        "--target",
        str(stage_dir),
        "--platform",
        "manylinux2014_x86_64",
        "--implementation",
        "cp",
        "--python-version",
        "3.12",
        "--only-binary=:all:",
        "--upgrade",
    ]
    subprocess.run(cmd, check=True)


def _write_deterministic_zip(stage_dir: Path, zip_path: Path) -> None:
    """Write a reproducible zip archive with fixed timestamps and permissions."""
    files = sorted(p for p in stage_dir.rglob("*") if p.is_file())
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as zf:
        for file_path in files:
            rel_posix = file_path.relative_to(stage_dir).as_posix()
            if "__pycache__" in rel_posix or rel_posix.endswith(".pyc"):
                continue
            info = zipfile.ZipInfo(rel_posix, date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            mode = 0o755 if file_path.stat().st_mode & 0o111 else 0o644
            info.external_attr = (mode & 0xFFFF) << 16
            zf.writestr(info, file_path.read_bytes())


def _verify_archive(zip_path: Path) -> None:
    """Verify the built zip contains both the handler and bundled redis package."""
    with zipfile.ZipFile(zip_path, "r") as zf:
        names = set(zf.namelist())
    missing = [member for member in REQUIRED_MEMBERS if member not in names]
    if missing:
        raise RuntimeError(
            f"Lambda package {zip_path} missing required entries: {missing}"
        )


def package() -> Path:
    """Stage Lambda code + pinned redis wheels and emit verified lambda.zip."""
    if not LAMBDA_DIR.is_dir():
        raise FileNotFoundError(f"Missing Lambda directory: {LAMBDA_DIR}")

    with tempfile.TemporaryDirectory(prefix="runcyra_lambda_") as tmp_dir:
        stage_dir = Path(tmp_dir) / "package"
        stage_dir.mkdir(parents=True, exist_ok=True)
        _copy_lambda_sources(LAMBDA_DIR, stage_dir)
        _install_dependencies(REQUIREMENTS_PATH, stage_dir)

        tmp_zip = Path(tmp_dir) / "lambda.zip"
        _write_deterministic_zip(stage_dir, tmp_zip)
        _verify_archive(tmp_zip)
        shutil.copy2(tmp_zip, OUTPUT_ZIP)

    print(f"Verified Lambda zip package created at {OUTPUT_ZIP}")
    return OUTPUT_ZIP


if __name__ == "__main__":
    package()
