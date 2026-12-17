#!/usr/bin/env python3
"""Purge an ephemeral Terraform plan bundle and all its S3 versions/delete markers."""

import argparse
import json
import subprocess
import sys
from typing import Any


def collect_version_ids(data: dict[str, Any], target_key: str) -> list[str]:
    """Return all non-null S3 VersionIds for exact target_key across Versions and DeleteMarkers."""
    version_ids: list[str] = []
    for section in ("Versions", "DeleteMarkers"):
        for entry in data.get(section) or []:
            if not isinstance(entry, dict) or entry.get("Key") != target_key:
                continue
            vid = entry.get("VersionId")
            if isinstance(vid, str) and vid and vid != "null":
                version_ids.append(vid)
    return version_ids


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Purge an S3 object and all its versions/delete markers."
    )
    parser.add_argument("--bucket", required=True, help="Target S3 bucket name")
    parser.add_argument("--key", required=True, help="Exact S3 object key to purge")
    parser.add_argument(
        "--versions-json-stdin",
        action="store_true",
        help="Read list-object-versions JSON payload from stdin (for unit tests)",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print planned version deletions as JSON without invoking aws CLI",
    )
    args = parser.parse_args()

    if args.versions_json_stdin:
        raw_json = sys.stdin.read()
    else:
        subprocess.run(
            [
                "aws",
                "s3api",
                "delete-object",
                "--bucket",
                args.bucket,
                "--key",
                args.key,
            ],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        listed = subprocess.run(
            [
                "aws",
                "s3api",
                "list-object-versions",
                "--bucket",
                args.bucket,
                "--prefix",
                args.key,
                "--output",
                "json",
            ],
            check=True,
            capture_output=True,
            text=True,
        )
        raw_json = listed.stdout

    payload = json.loads(raw_json) if raw_json.strip() else {}
    version_ids = collect_version_ids(payload, args.key)

    if args.dry_run:
        print(
            json.dumps(
                {
                    "bucket": args.bucket,
                    "key": args.key,
                    "deleted_version_ids": version_ids,
                }
            )
        )
        return 0

    for vid in version_ids:
        subprocess.run(
            [
                "aws",
                "s3api",
                "delete-object",
                "--bucket",
                args.bucket,
                "--key",
                args.key,
                "--version-id",
                vid,
            ],
            check=True,
            stdout=subprocess.DEVNULL,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
