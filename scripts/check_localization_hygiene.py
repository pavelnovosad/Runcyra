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

# Core Training, Map, and Onboarding screens locked against Czech UI regressions.
LOCKED_NO_CZECH_SCREENS = (
    "lib/main.dart",
    "lib/screens/training/zone_calibration_screen.dart",
    "lib/screens/training/training_plan_review_screen.dart",
    "lib/screens/training/training_calendar_screen.dart",
    "lib/screens/training/training_plan_screen.dart",
    "lib/screens/map/map_screen.dart",
    "lib/screens/setup/welcome_onboarding_screen.dart",
    "lib/screens/wellness/gym_anatomy/anatomical_body_painters.dart",
    "lib/screens/wellness/gym_anatomy/gym_strength_section_part.dart",
    "lib/screens/wellness/gym_anatomy_atlas_screen.dart",
    "lib/screens/training/sports_intelligence_reports_screen.dart",
    "lib/screens/training/tactical_race_pacing_screen.dart",
    "lib/screens/training/cardio_drift_screen.dart",
    "lib/screens/training/gym_workout_review_screen.dart",
    "lib/screens/training/supercompensation_taper_screen.dart",
    "lib/screens/training/live_gym_workout_screen.dart",
    "lib/screens/training/race_predictor_screen.dart",
    "lib/screens/training/training_session_detail_screen.dart",
    "lib/screens/training/training_shell.dart",
    "lib/screens/training/activity_recording_screen.dart",
    "lib/screens/training/training_plan_insights_part.dart",
    "lib/screens/command_deck/unified_command_center_hub.dart",
    "lib/screens/map/widgets/route_itinerary_sheet.dart",
    "lib/widgets/whoop/habit_impact_analytics_sheet.dart",
    "lib/widgets/calendar/activity_calendar.dart",
    "lib/widgets/social/gym_workout_story_share_modal.dart",
    "lib/widgets/profile/profile_equipment_section.dart",
    "lib/screens/command_deck_screen.dart",
    "lib/screens/command_deck/coach_decision_priorities.dart",
    "lib/widgets/whoop/today_whoop_dashboard_card.dart",
    "lib/screens/game_world_safe_screen.dart",
    "lib/widgets/map/territory_sheets.dart",
    "lib/widgets/training/send_workout_to_watch_sheet.dart",
    "lib/screens/profile/recovery_center_screen.dart",
    "lib/screens/nutrition/nutrition_command_center_screen.dart",
    "lib/widgets/personal_bests/personal_bests_progression_hub.dart",
    "lib/screens/wellness/hrv_breathing_screen.dart",
    "lib/widgets/whoop/habit_impact_journal_sheet.dart",
    "lib/screens/gamification/cyra_arena_screen.dart",
    "lib/widgets/social/run_finisher_story_share_modal.dart",
    "lib/widgets/training/workout_ingestion_picker_sheet.dart",
    "lib/widgets/today/today_shoe_wear_card.dart",
    "lib/widgets/talent/talent_detail_panel.dart",
    "lib/widgets/effects/spatial_3d_discus_vortex.dart",
    "lib/widgets/training/aerobic_decoupling_card.dart",
    "lib/widgets/privacy/privacy_zone_settings_sheet.dart",
    "lib/widgets/game/stadium_guide_dialog.dart",
    "lib/screens/nutrition/race_fueling_strategy_screen.dart",
    "lib/widgets/effects/spatial_3d_pole_vault_mechanics.dart",
    "lib/screens/widget_studio_screen.dart",
    "lib/screens/social/athlete_search_screen.dart",
    "lib/widgets/training/pace_and_split_calculator_modal.dart",
    "lib/widgets/social/athlete_connections_sheet.dart",
    "lib/widgets/analytics/metabolic_ramp_test_modal.dart",
    "lib/screens/map/widgets/route_elevation_profile_sheet.dart",
    "lib/widgets/gamification/streak_wager_modal.dart",
    "lib/widgets/analytics/metabolic_threshold_card.dart",
    "lib/screens/social/feed_screen.dart",
    "lib/widgets/talent/talent_node_card.dart",
    "lib/screens/shareable_athlete_cards_screen.dart",
    "lib/screens/profile/athlete_holographic_trophy_screen.dart",
    "lib/widgets/training/garmin_race_predictor_card.dart",
    "lib/widgets/training/best_efforts_medal_grid.dart",
    "lib/widgets/today/unified_muscle_readiness_card.dart",
    "lib/widgets/talent/talent_side_console.dart",
    "lib/widgets/talent/talent_presets_sheet.dart",
    "lib/widgets/nutrition/nutrition_summary_card.dart",
    "lib/widgets/map/segment_finish_celebration_dialog.dart",
    "lib/widgets/map/territory_share_card_modal.dart",
    "lib/screens/social_hub_screen.dart",
    "lib/widgets/game_mode/shop/shop_panels.dart",
    "lib/widgets/game_mode/shop/shop_loadout_sheet.dart",
    "lib/widgets/game_mode/shop/shop_navigation.dart",
    "lib/widgets/game_mode/shop/shop_cards.dart",
    "lib/widgets/game_mode/shop/shop_bundle_card.dart",
    "lib/widgets/game_mode/shop/shop_wishlist.dart",
    "lib/widgets/common/apple_metric_score_card.dart",
    "lib/screens/command_deck/athlete_identity_hub.dart",
    "lib/widgets/training/matched_run_history_card.dart",
    "lib/widgets/training/interactive_route_scrubber_card.dart",
    "lib/widgets/today/today_watch_ecosystem_card.dart",
    "lib/screens/athlete_spotlight_screen.dart",
    "lib/widgets/training/matched_run_ghost_slider.dart",
    "lib/widgets/effects/spatial_3d_javelin_aero.dart",
    "lib/widgets/whoop/shoe_cushioning_whoop_ring.dart",
    "lib/widgets/training/best_efforts_section.dart",
    "lib/widgets/talent/talent_resonance_bar.dart",
    "lib/widgets/talent/talent_list_view.dart",
    "lib/widgets/talent/talent_ascension_strip.dart",
    "lib/widgets/social/athlete_qr_sheet.dart",
    "lib/widgets/privacy/privacy_zone_config_tile.dart",
    "lib/widgets/nutrition/premium_hydration_card.dart",
    "lib/screens/nutrition/custom_food_screen.dart",
    "lib/screens/game_mode/currency_vault_screen.dart",
    "lib/screens/fantasy_athletics_screen.dart",
    "lib/widgets/talent/talent_hud.dart",
    "lib/widgets/live/live_telemetry_hud.dart",
    "lib/widgets/analytics/live_fueling_widget.dart",
    "lib/screens/social/athlete_qr_scanner_screen.dart",
    "lib/screens/profile/wellness_detail_screen.dart",
    "lib/screens/game_mode/training_screen.dart",
    "lib/screens/game_mode/race_result_screen.dart",
    "lib/widgets/training/live_split_hud_banner.dart",
    "lib/widgets/talent/talent_projection_card.dart",
    "lib/widgets/map/live_segment_duel_hud.dart",
    "lib/widgets/live/live_training_bar.dart",
    "lib/widgets/game_mode/race_simulator_screen.dart",
    "lib/screens/nutrition/recommendation_screen.dart",
    "lib/screens/nutrition/glucose_command_center_screen.dart",
    "lib/screens/game_mode/p2p_wager_duels_screen.dart",
    "lib/screens/command_deck/priority_launches_hub.dart",
    "lib/screens/command_deck/biofeedback_system_hub.dart",
    "lib/widgets/whoop/weekly_mileage_whoop_ring.dart",
    "lib/widgets/wellness/wellness_dashboard_section.dart",
    "lib/widgets/talent/talent_stat_console.dart",
    "lib/widgets/talent/talent_loadout_bar.dart",
    "lib/widgets/live/live_cheer_bar.dart",
    "lib/screens/unity_world_screen.dart",
    "lib/screens/profile/system_health_screen.dart",
    "lib/screens/event_hub_screen.dart",
)
CZECH_DIACRITIC_RE = re.compile(r"[ěščřžýáíéůúďťňóĚŠČŘŽÝÁÍÉŮÚĎŤŇÓ]")
NON_DIACRITIC_CZ_BLOCKLIST = (
    "VRSTVY MAPY",
    "Vrstvy mapy",
    "FILTR AKTIVIT",
    "Moje trasy",
    "Moje poloha",
    "Den volna a regenerace",
    "'Historie",
    "'Sval'",
    "'Cvik'",
    "Osmoprotekce",
    "Smazat tento den",
    "'Intervaly'",
    "'Posilovna'",
    "'Volno'",
    "Chyba synchronizace",
    "'Dnes'",
    "'Kolo'",
    "Konzistence",
    "'Cviky'",
    "'Regenerace'",
    "'Zopakovat'",
    "'Zapsat'",
    "NOHY READY",
    "PAUZA",
    "Souhrn aktivity",
    "Export overlaye",
    "Vybrat trasu",
)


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
            depth = 1
            i += 2
            while i < n and depth > 0:
                if text[i : i + 2] == "/*":
                    depth += 1
                    i += 2
                elif text[i : i + 2] == "*/":
                    depth -= 1
                    i += 2
                else:
                    i += 1
        else:
            break
    return i


def _scan_interp_braces(text: str, i: int, out: set[str]) -> int:
    """Scan inside `${...}` collecting nested string literals until matching `}`."""
    n = len(text)
    depth = 1
    while i < n and depth > 0:
        ch = text[i]
        if ch == "{":
            depth += 1
            i += 1
        elif ch == "}":
            depth -= 1
            i += 1
        elif ch == "/" and i + 1 < n and text[i + 1] in ("/", "*"):
            i = skip_ws_comments(text, i)
        elif ch == "r" and i + 1 < n and text[i + 1] in ("'", '"'):
            pieces, i = _scan_string_atom(text, i, out)
            out.update(pieces)
        elif ch in ("'", '"'):
            pieces, i = _scan_string_atom(text, i, out)
            out.update(pieces)
        else:
            i += 1
    return i


def _scan_string_atom(text: str, i: int, out: set[str]) -> tuple[list[str], int]:
    """Scan one Dart string literal (raw/triple/single/double), recursing into `${}`."""
    n = len(text)
    is_raw = False
    if text[i] == "r" and i + 1 < n and text[i + 1] in ("'", '"'):
        is_raw = True
        i += 1
    quote = text[i]
    if text[i : i + 3] == quote * 3:
        delim = quote * 3
        i += 3
    else:
        delim = quote
        i += 1
    dlen = len(delim)
    start = i
    while i < n:
        ch = text[i]
        if not is_raw and ch == "\\":
            i += 2
            continue
        if not is_raw and ch == "$" and i + 1 < n and text[i + 1] == "{":
            i = _scan_interp_braces(text, i + 2, out)
            continue
        if text[i : i + dlen] == delim:
            return [normalize_escapes(text[start:i])], i + dlen
        i += 1
    return [], n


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
        i = 0
        n = len(text)
        while i < n:
            ch = text[i]
            if ch == "/" and i + 1 < n and text[i + 1] in ("/", "*"):
                i = skip_ws_comments(text, i)
                continue
            if ch in ("'", '"') or (
                ch == "r"
                and i + 1 < n
                and text[i + 1] in ("'", '"')
                and (i == 0 or not (text[i - 1].isalnum() or text[i - 1] == "_"))
            ):
                pieces: list[str] = []
                while i < n:
                    if text[i] in ("'", '"') or (
                        text[i] == "r"
                        and i + 1 < n
                        and text[i + 1] in ("'", '"')
                    ):
                        part, i = _scan_string_atom(text, i, lits)
                        pieces.extend(part)
                        i = skip_ws_comments(text, i)
                    else:
                        break
                if pieces:
                    lits.add("".join(pieces))
                    for pc in pieces:
                        lits.add(pc)
                continue
            i += 1
    return lits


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
    cs_rev_only_set = {
        normalize_escapes(k)
        for _, _, k, v in locales.get("cs", [])
        if normalize_escapes(k) not in all_lits and normalize_escapes(v) in all_lits
    }

    for loc, entries in sorted(locales.items()):
        for start, _, key, val in entries:
            line = src.count("\n", 0, start) + 1
            nk = normalize_escapes(key)
            if r"\$" in key and nk not in allow_norm:
                errors.append(
                    f"unmatchable escaped key in {loc} (L{line}): {key[:60]!r}"
                )
            elif not is_live_entry(loc, key, val, all_lits):
                if loc == "cs" or nk not in cs_rev_only_set:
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

    # Enforce strict cs/de/es key parity (matching production_hardening_test.dart).
    cs_entries = locales.get("cs", [])
    de_keys = {normalize_escapes(k) for _, _, k, _ in locales.get("de", [])}
    es_keys = {normalize_escapes(k) for _, _, k, _ in locales.get("es", [])}
    cs_keys = {normalize_escapes(k) for _, _, k, _ in cs_entries}
    cs_rev_only = {
        normalize_escapes(k)
        for _, _, k, v in cs_entries
        if normalize_escapes(k) not in all_lits and normalize_escapes(v) in all_lits
    }
    for loc, lkeys in (("de", de_keys), ("es", es_keys)):
        missing = sorted(cs_keys - lkeys)
        extra = sorted(lkeys - cs_keys)
        for k in missing[:10]:
            errors.append(f"parity mismatch: {loc} missing {k[:60]!r}")
        for k in extra[:10]:
            errors.append(f"parity mismatch: {loc} has extra {k[:60]!r}")

    for rel in LOCKED_NO_CZECH_SCREENS:
        screen_path = REPO_ROOT / rel
        if not screen_path.is_file():
            continue
        for idx, line in enumerate(
            screen_path.read_text(encoding="utf-8").splitlines(), start=1
        ):
            stripped = line.strip()
            if stripped.startswith("//") or stripped.startswith("///"):
                continue
            code = line.split("//", 1)[0]
            if CZECH_DIACRITIC_RE.search(code):
                errors.append(f"czech diacritic leak in {rel}:{idx}: {stripped[:60]!r}")
            code_lower = code.lower()
            for token in NON_DIACRITIC_CZ_BLOCKLIST:
                if token.lower() in code_lower:
                    errors.append(
                        f"czech UI token leak ({token}) in {rel}:{idx}: {stripped[:60]!r}"
                    )

    # Enforce zero $-interpolated .tr() calls anywhere under lib/.
    interp_tr_re = re.compile(
        r"(['\"])(?:(?!\1).)*\$[a-zA-Z_{](?:(?!\1).)*\1\s*\.tr\(",
        re.DOTALL,
    )
    for dart_path in sorted(LIB_DIR.rglob("*.dart")):
        text = dart_path.read_text(encoding="utf-8", errors="ignore")
        rel = dart_path.relative_to(REPO_ROOT).as_posix()
        for m in interp_tr_re.finditer(text):
            line_start = text.rfind("\n", 0, m.start()) + 1
            if text[line_start : m.start()].lstrip().startswith("//"):
                continue
            line_no = text.count("\n", 0, m.start()) + 1
            snippet = m.group(0).replace("\n", " ")[:60]
            errors.append(
                f"interpolated .tr() call in {rel}:{line_no} (use .trWith): {snippet!r}"
            )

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
