#!/usr/bin/env python3
"""Validate and write Flutter --dart-define-from-file JSON config for mobile release builds."""

import argparse
import json
import os
import sys
from pathlib import Path
from urllib.parse import urlparse

GOOGLE_TEST_AD_PREFIX = "ca-app-pub-3940256099942544/"
LOCAL_HOSTS = {"localhost", "127.0.0.1", "10.0.2.2", "0.0.0.0"}

SHARED_REQUIRED_HTTPS_URLS = (
    "API_BASE_URL",
    "AWS_ENDPOINT",
    "CRASH_REPORT_ENDPOINT",
)

SHARED_REQUIRED_NONEMPTY: tuple[str, ...] = ()

FORBIDDEN_CLIENT_SECRET_KEYS = frozenset(
    {
        "GEMINI_API_KEY",
        "MAPY_API_KEY",
        "STRAVA_CLIENT_SECRET",
        "GARMIN_CLIENT_SECRET",
        "HMAC_SECRET_KEY",
        "CRASH_REPORT_API_KEY",
    }
)

PLATFORM_REQUIRED = {
    "android": {
        "revenuecat": "REVENUECAT_GOOGLE_KEY",
        "admob": (
            "ADMOB_ANDROID_BANNER_UNIT",
            "ADMOB_ANDROID_INTERSTITIAL_UNIT",
            "ADMOB_ANDROID_AD_UNIT",
        ),
    },
    "ios": {
        "revenuecat": "REVENUECAT_APPLE_KEY",
        "admob": (
            "ADMOB_IOS_BANNER_UNIT",
            "ADMOB_IOS_INTERSTITIAL_UNIT",
            "ADMOB_IOS_AD_UNIT",
        ),
    },
}

OPTIONAL_PASSTHROUGH_KEYS = (
    "GOOGLE_WEB_CLIENT_ID",
    "GOOGLE_IOS_CLIENT_ID",
    "STRAVA_CLIENT_ID",
    "STRAVA_REDIRECT_URL",
    "GARMIN_CLIENT_ID",
    "SPKI_PIN_API_PRIMARY",
    "SPKI_PIN_API_BACKUP",
    "SPKI_PIN_AUTH_PRIMARY",
    "SPKI_PIN_AUTH_BACKUP",
    "SPKI_PIN_SYNC_PRIMARY",
    "SPKI_PIN_SYNC_BACKUP",
)


def _is_placeholder(value: str) -> bool:
    normalized = value.strip()
    lower = normalized.lower()
    return (
        not normalized
        or "placeholder" in lower
        or "your_revenuecat" in lower
        or "redacted" in lower
    )


def _is_valid_release_https_url(value: str) -> bool:
    if _is_placeholder(value):
        return False
    parsed = urlparse(value.strip())
    host = (parsed.hostname or "").lower()
    return (
        parsed.scheme.lower() == "https"
        and bool(host)
        and host not in LOCAL_HOSTS
    )


def build_dart_defines(platform: str, env: dict[str, str] | None = None) -> dict[str, str]:
    """Validate required release configuration and return the dart-define dictionary."""
    if platform not in PLATFORM_REQUIRED:
        raise ValueError(f"Unsupported platform {platform!r}; expected android or ios")

    source = os.environ if env is None else env
    errors: list[str] = []
    defines: dict[str, str] = {}

    for key in SHARED_REQUIRED_HTTPS_URLS:
        val = str(source.get(key, "")).strip()
        if not _is_valid_release_https_url(val):
            errors.append(f"{key} must be a valid non-local HTTPS URL")
        else:
            defines[key] = val

    for key in SHARED_REQUIRED_NONEMPTY:
        val = str(source.get(key, "")).strip()
        if _is_placeholder(val):
            errors.append(f"{key} must be set to a non-placeholder value")
        else:
            defines[key] = val

    for secret_key in sorted(FORBIDDEN_CLIENT_SECRET_KEYS):
        defines.pop(secret_key, None)

    platform_spec = PLATFORM_REQUIRED[platform]
    rc_key = platform_spec["revenuecat"]
    rc_val = str(source.get(rc_key, "")).strip()
    if _is_placeholder(rc_val):
        errors.append(f"{rc_key} must be set to a non-placeholder RevenueCat key")
    else:
        defines[rc_key] = rc_val

    for ad_key in platform_spec["admob"]:
        ad_val = str(source.get(ad_key, "")).strip()
        if _is_placeholder(ad_val) or ad_val.startswith(GOOGLE_TEST_AD_PREFIX):
            errors.append(f"{ad_key} must be a production AdMob unit ID")
        else:
            defines[ad_key] = ad_val

    offline_mode_raw = str(source.get("OFFLINE_MODE", "false")).strip().lower() or "false"
    if offline_mode_raw not in {"true", "false"}:
        errors.append("OFFLINE_MODE must be 'true' or 'false'")
    else:
        defines["OFFLINE_MODE"] = offline_mode_raw

    for key in OPTIONAL_PASSTHROUGH_KEYS:
        val = str(source.get(key, "")).strip()
        if val and not _is_placeholder(val):
            defines[key] = val

    if errors:
        raise ValueError("; ".join(errors))

    return defines


def write_dart_defines_file(output_path: Path, defines: dict[str, str]) -> None:
    """Write the JSON dart-defines file with owner-only 0600 permissions."""
    output_path.parent.mkdir(parents=True, exist_ok=True)
    if output_path.exists():
        output_path.unlink()
    fd = os.open(output_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(defines, fh, indent=2, sort_keys=True)
            fh.write("\n")
    finally:
        os.chmod(output_path, 0o600)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Generate a validated Flutter --dart-define-from-file JSON bundle."
    )
    parser.add_argument("--platform", required=True, choices=sorted(PLATFORM_REQUIRED))
    parser.add_argument("--output", required=True, help="Output JSON file path.")
    args = parser.parse_args(argv)

    try:
        defines = build_dart_defines(args.platform)
    except ValueError as exc:
        print(f"ERROR: Invalid mobile release runtime configuration: {exc}", file=sys.stderr)
        return 1

    write_dart_defines_file(Path(args.output), defines)
    print(f"Wrote {len(defines)} validated {args.platform} dart-defines to {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
