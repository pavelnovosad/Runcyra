#!/usr/bin/env python3
"""Verify AppStrings localization hygiene under lib/localization/app_strings.dart.

Checks:
1. No unmatchable escaped Dart interpolation keys (`\\$...`) outside the documented
   live shoe-wear templates substituted via `.replaceAll()`.
2. No orphaned entries in `_translations` or `_englishSourceOverrides` that do not
   match any Dart string literal in `lib/` or `test/` (accounting for adjacent
   concatenated literals and `_czechToEnglish` reverse lookup values in `cs`).
3. Key-set parity across `cs`, `de`, and `es` beyond documented `cs` reverse-lookup
   entries whose Czech values are live in `lib/`.
"""

from __future__ import annotations

from pathlib import Path
import re
import sys

REPO_ROOT = Path(__file__).resolve().parent.parent
LIB_DIR = REPO_ROOT / "lib"
TEST_DIR = REPO_ROOT / "test"
APP_STRINGS = LIB_DIR / "localization" / "app_strings.dart"

# Live templates in add_edit_training_session_screen.dart substituted via replaceAll().
SHOE_WEAR_ALLOWLIST = frozenset(
    {
        r"Critical wear: Cushioning integrity is at \$percentage%. "
        r"Consider replacing this shoe.",
        r"Shoe exceeded 500 km: \$distance km. Cushioning integrity is \$percentage%.",
        r"Low cushioning: Integrity is at \$percentage%. "
        r"We recommend adding a new pair to rotation.",
    }
)

TRANSLATIONS_RE = re.compile(
    r"_translations\s*=\s*<String,\s*Map<String,\s*String>>\s*\{"
)
OVERRIDES_RE = re.compile(r"_englishSourceOverrides\s*=\s*<String,\s*String>\s*\{")
ADJ_STR_RE = re.compile(
    r"(?:r?(?:'(?:\\.|[^'\\])*'|\"(?:\\.|[^\"\\])*\"))"
    r"(?:\s+(?:r?(?:'(?:\\.|[^'\\])*'|\"(?:\\.|[^\"\\])*\")))*"
)
PIECE_RE = re.compile(r"r?(?:'((?:\\.|[^'\\])*)'|\"((?:\\.|[^\"\\])*)\")")


def normalize_escapes(raw: str) -> str:
    """Normalize quote escapes so single- and double-quoted literals compare equal."""
    return raw.replace(r"\'", "'").replace(r'\"', '"')


def skip_ws_comments(text: str, i: int) -> int:
    n = len(text)
    while i < n:
        if text[i].isspace():
            i += 1
        elif text[i : i + 2] == "//":
            nl = text.find("\n", i)
            i = n if nl == -1 else nl + 1
        elif text[i : i + 2] == "/*":
            end = text.find("*/", i + 2)
            i = n if end == -1 else end + 2
        else:
            break
    return i


def parse_dart_string(text: str, i: int) -> tuple[str, int]:
    quote = text[i]
    j = i + 1
    while j < len(text):
        ch = text[j]
        if ch == "\\":
            j += 2
            continue
        if ch == quote:
            return text[i + 1 : j], j + 1
        j += 1
    raise ValueError(f"Unclosed Dart string literal at offset {i}")


def parse_concat_string(text: str, i: int) -> tuple[str, int]:
    parts: list[str] = []
    while i < len(text) and text[i] in ("'", '"'):
        part, i = parse_dart_string(text, i)
        parts.append(part)
        i = skip_ws_comments(text, i)
    return "".join(parts), i


def parse_map_entries(
    text: str, open_brace_idx: int
) -> tuple[list[tuple[int, int, str, str]], int]:
    entries: list[tuple[int, int, str, str]] = []
    i = open_brace_idx + 1
    n = len(text)
    while i < n:
        i = skip_ws_comments(text, i)
        if i >= n or text[i] == "}":
            return entries, i + 1
        key_start = i
        if text[i] not in ("'", '"'):
            raise ValueError(f"Expected string key at offset {i}: {text[i:i + 40]!r}")
        key, i = parse_concat_string(text, i)
        i = skip_ws_comments(text, i)
        if text[i] != ":":
            raise ValueError(f"Expected ':' at offset {i}: {text[i:i + 20]!r}")
        i = skip_ws_comments(text, i + 1)
        val, i = parse_concat_string(text, i)
        i = skip_ws_comments(text, i)
        if i < n and text[i] == ",":
            i += 1
        entries.append((key_start, i, key, val))
    raise ValueError("Unclosed map literal")


def parse_app_strings(
    src: str,
) -> tuple[
    dict[str, list[tuple[int, int, str, str]]],
    list[tuple[int, int, str, str]],
]:
    m_tr = TRANSLATIONS_RE.search(src)
    if m_tr is None:
        raise ValueError("Could not locate _translations map")
    i = m_tr.end()
    locales: dict[str, list[tuple[int, int, str, str]]] = {}
    while i < len(src):
        i = skip_ws_comments(src, i)
        if src[i] == "}":
            break
        loc, i = parse_dart_string(src, i)
        i = skip_ws_comments(src, i)
        if src[i] != ":":
            raise ValueError(f"Expected ':' after locale {loc!r}")
        brace = src.find("{", i)
        entries, i = parse_map_entries(src, brace)
        locales[loc] = entries
        i = skip_ws_comments(src, i)
        if i < len(src) and src[i] == ",":
            i += 1

    m_ov = OVERRIDES_RE.search(src)
    if m_ov is None:
        raise ValueError("Could not locate _englishSourceOverrides map")
    ov_entries, _ = parse_map_entries(src, m_ov.end() - 1)
    return locales, ov_entries


def collect_literals(root_dir: Path, *, exclude: Path | None = None) -> set[str]:
    lits: set[str] = set()
    if not root_dir.is_dir():
        return lits
    excl_res = exclude.resolve() if exclude is not None else None
    for path in root_dir.rglob("*.dart"):
        if not path.is_file():
            continue
        if excl_res is not None and path.resolve() == excl_res:
            continue
        text = path.read_text(encoding="utf-8", errors="ignore")
        for match in ADJ_STR_RE.finditer(text):
            pieces = [
                pm.group(1) if pm.group(1) is not None else pm.group(2)
                for pm in PIECE_RE.finditer(match.group(0))
            ]
            joined = "".join(pieces)
            lits.add(normalize_escapes(joined))
            for pc in pieces:
                lits.add(normalize_escapes(pc))
    return lits


def is_live_entry(
    loc: str,
    key: str,
    val: str,
    all_lits: set[str],
) -> bool:
    nk = normalize_escapes(key)
    nv = normalize_escapes(val)
    return nk in all_lits or (loc == "cs" and nv in all_lits)


def main() -> int:
    src = APP_STRINGS.read_text(encoding="utf-8")
    locales, ov_entries = parse_app_strings(src)
    lib_lits = collect_literals(LIB_DIR, exclude=APP_STRINGS)
    test_lits = collect_literals(TEST_DIR)
    all_lits = lib_lits | test_lits

    errors: list[str] = []
    allow_norm = {normalize_escapes(k) for k in SHOE_WEAR_ALLOWLIST}

    for loc, entries in sorted(locales.items()):
        for start, _, key, val in entries:
            line = src.count("\n", 0, start) + 1
            nk = normalize_escapes(key)
            if r"\$" in key and nk not in allow_norm:
                errors.append(
                    f"unmatchable escaped key in {loc} (L{line}): {key[:60]!r}"
                )
            elif not is_live_entry(loc, key, val, all_lits):
                errors.append(f"orphaned key in {loc} (L{line}): {key[:60]!r}")

    for start, _, key, _ in ov_entries:
        line = src.count("\n", 0, start) + 1
        nk = normalize_escapes(key)
        if r"\$" in key and nk not in allow_norm:
            errors.append(
                f"unmatchable escaped override (L{line}): {key[:60]!r}"
            )
        elif nk not in all_lits:
            errors.append(f"orphaned override (L{line}): {key[:60]!r}")

    # Enforce parity across cs/de/es for non-reverse-lookup keys.
    cs_entries = locales.get("cs", [])
    de_keys = {normalize_escapes(k) for _, _, k, _ in locales.get("de", [])}
    es_keys = {normalize_escapes(k) for _, _, k, _ in locales.get("es", [])}
    cs_keys = {normalize_escapes(k) for _, _, k, _ in cs_entries}
    cs_rev_only = {
        normalize_escapes(k)
        for _, _, k, v in cs_entries
        if normalize_escapes(k) not in all_lits and normalize_escapes(v) in all_lits
    }
    expected_non_rev = cs_keys - cs_rev_only
    for loc, lkeys in (("de", de_keys), ("es", es_keys)):
        missing = sorted(expected_non_rev - lkeys)
        extra = sorted(lkeys - cs_keys)
        for k in missing[:10]:
            errors.append(f"parity mismatch: {loc} missing {k[:60]!r}")
        for k in extra[:10]:
            errors.append(f"parity mismatch: {loc} has extra {k[:60]!r}")

    if errors:
        print(f"Localization hygiene FAILED ({len(errors)} issue(s)):")
        for err in errors[:30]:
            print(f"  - {err}")
        if len(errors) > 30:
            print(f"  ... and {len(errors) - 30} more")
        return 1

    counts = {loc: len(es) for loc, es in sorted(locales.items())}
    print(
        f"Localization hygiene OK (locales={counts}, "
        f"overrides={len(ov_entries)}, reverse_only_cs={len(cs_rev_only)})."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
