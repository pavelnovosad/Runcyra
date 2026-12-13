using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// Save file version migration service.
///
/// Upgrades WorldGameState from any previous version (1–4) to current (5).
/// Each migration step is idempotent — applying the same migration twice is safe.
///
/// Version history:
///   v1  : Initial save (name, focusEvent, coins, fans)
///   v2  : Added season calendar, raceHistory, prestige
///   v3  : Added appearance fields (skinTone, hairStyle, bodyType, kitColors)
///   v4  : Added achievement system, personal records, inventory
///   v5  : Added raceHistoryV2, xp-based stat tracking (inventory xp_ entries),
///          nationalRank/worldRank, trainingLoad, injuryStatus, laneAssignment,
///          activeMeetId, currentContractId, podium_streak in inventory
///   v6  : Canonicalised achievement IDs to "race.*" / "career.*" namespaces
///   v7  : Back-filled pbSeason/pbWeek/seasonBest on WorldPersonalRecordEntry;
///          WorldGameStateStore aligned to version 7 (no more version-stamp regression)
///
/// Usage: call Migrate(state) at load time before any other service touches state.
/// </summary>
public static class SaveMigrationService
{
    public const int CurrentVersion = 7;

    // ── Entry point ────────────────────────────────────────────────────────────
    public static bool Migrate(WorldGameState state)
    {
        if (state == null) return false;
        int startVersion = state.saveVersion;

        while (state.saveVersion < CurrentVersion)
        {
            switch (state.saveVersion)
            {
                case 1: MigrateV1toV2(state); break;
                case 2: MigrateV2toV3(state); break;
                case 3: MigrateV3toV4(state); break;
                case 4: MigrateV4toV5(state); break;
                case 5: MigrateV5toV6(state); break;
                case 6: MigrateV6toV7(state); break;
                default:
                    GameLog.Warn($"[SaveMigration] Unknown version {state.saveVersion}, setting to {CurrentVersion}.");
                    state.saveVersion = CurrentVersion;
                    break;
            }
        }

        bool migrated = state.saveVersion > startVersion;
        if (migrated)
            GameLog.Log($"[SaveMigration] Migrated save from v{startVersion} to v{CurrentVersion}.");
        return migrated;
    }

    // ── Validate (call after Migrate) ─────────────────────────────────────────
    public static List<string> Validate(WorldGameState state)
    {
        var issues = new List<string>();

        if (string.IsNullOrEmpty(state.athleteName)) issues.Add("athleteName empty");
        if (state.season < 1)   { state.season = 1;   issues.Add("season reset to 1"); }
        if (state.energy < 0)   { state.energy = 50;  issues.Add("energy clamped"); }
        if (state.morale < 0)   { state.morale = 50;  issues.Add("morale clamped"); }
        if (state.coins < 0)    { state.coins = 0;    issues.Add("coins clamped to 0"); }
        if (state.fans < 0)     { state.fans = 0;     issues.Add("fans clamped to 0"); }
        if (state.inventory == null)       { state.inventory = new System.Collections.Generic.List<WorldInventoryEntry>(); issues.Add("inventory initialised"); }
        if (state.personalRecords == null) { state.personalRecords = new System.Collections.Generic.List<WorldPersonalRecordEntry>(); issues.Add("personalRecords initialised"); }
        if (state.achievements == null)    { state.achievements = new System.Collections.Generic.List<WorldAchievementEntry>(); issues.Add("achievements initialised"); }
        if (state.recentResults == null)   { state.recentResults = new System.Collections.Generic.List<WorldRaceResultEntry>(); issues.Add("recentResults initialised"); }
        if (state.seasonCalendar == null)  { state.seasonCalendar = new System.Collections.Generic.List<SeasonCalendarEntry>(); issues.Add("seasonCalendar initialised"); }
        if (state.raceHistoryV2 == null)   { state.raceHistoryV2 = new System.Collections.Generic.List<WorldRaceHistoryEntry>(); issues.Add("raceHistoryV2 initialised"); }

        // Clamp numeric ranges
        state.energy        = Mathf.Clamp(state.energy,        0, 100);
        state.morale        = Mathf.Clamp(state.morale,        0, 100);
        state.trainingLoad  = Mathf.Clamp(state.trainingLoad,  0, 100);
        state.prestige      = Mathf.Max(0, state.prestige);
        state.season        = Mathf.Max(1, state.season);
        state.seasonWeek    = Mathf.Clamp(state.seasonWeek, 1, 52);
        state.stadiumTier   = Mathf.Clamp(state.stadiumTier, 1, 5);
        state.laneAssignment= Mathf.Clamp(state.laneAssignment, 1, 9);  // tracks have up to 9 lanes
        // strength was introduced in the v7 quality pass; guard against corrupted/missing values.
        if (state.strength <= 0) state.strength = 50;
        state.strength = Mathf.Clamp(state.strength, 1, 100);
        // form is used in RaceSimulationService.ComputeConditionOffset — must stay in [0, 100].
        state.form = Mathf.Clamp(state.form, 0, 100);

        // Valid focus event — must match DisciplineProfiles names in StadiumRaceController
        // and event names used in RaceResultRulesServiceV2.
        var validEvents = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            "60m", "100m", "200m", "300m", "400m", "800m", "1500m",
            "100m Hurdles", "110m Hurdles", "300m Hurdles", "400m Hurdles",
            "Long Jump", "lj",
            "Triple Jump", "tj",
            // Legacy short-form aliases (old saves / Flutter CareerController input)
            "100h", "110h", "300h", "400h",
        };
        if (!validEvents.Contains(state.focusEvent)) { state.focusEvent = "100m"; issues.Add("focusEvent reset"); }

        // Gender-event correction: 110m Hurdles is a men's event (1.067 m hurdles).
        // Female athletes run 100m Hurdles (0.838 m hurdles). Migrate existing saves
        // that have a female athlete with focusEvent "110m Hurdles" so that all three
        // code paths (save data, ApplyDisciplineProfile, EnsureDailyChallenge) agree.
        if (string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase) &&
            string.Equals(state.focusEvent, "110m Hurdles", StringComparison.OrdinalIgnoreCase))
        {
            state.focusEvent = "100m Hurdles";
            issues.Add("focusEvent migrated 110m Hurdles→100m Hurdles for female athlete");
        }

        // Migrate sub-WR daily challenge targets for female athletes.
        // Before Bug #37 fix, all athletes used 10.60/10.75s for 100m — sub-WR for women (WR 10.49s).
        // Reset to 0 so WorldGameStateStore.EnsureDefaults will regenerate a valid gender-aware target.
        bool _isFemMigrate = string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
        if (_isFemMigrate && state.dailyChallengeTarget > 0f && state.dailyChallengeTarget <= 10.60f
            && string.Equals(state.dailyChallengeEvent, "100m", StringComparison.OrdinalIgnoreCase))
        {
            state.dailyChallengeTarget = 0f;   // forces EnsureDefaults to set gender-appropriate value
            issues.Add("dailyChallengeTarget reset (was sub-WR for female athlete)");
        }

        // Valid body type
        var validBodyTypes = new HashSet<string> { "sprinter","middle_distance","hurdler" };
        if (!validBodyTypes.Contains(state.runnerBodyType)) { state.runnerBodyType = "sprinter"; issues.Add("runnerBodyType reset"); }

        // Valid injury status — canonical 5-level grade schema.
        // Legacy aliases ("managed" → "minor", "elevated" → "moderate") are migrated inline.
        switch (state.injuryStatus)
        {
            case "managed":  state.injuryStatus = "minor";    issues.Add("injuryStatus migrated managed→minor");    break;
            case "elevated": state.injuryStatus = "moderate"; issues.Add("injuryStatus migrated elevated→moderate"); break;
        }
        var validInjury = new HashSet<string> { "healthy","minor","moderate","major","career_threatening" };
        if (!validInjury.Contains(state.injuryStatus)) { state.injuryStatus = "healthy"; issues.Add("injuryStatus reset"); }

        return issues;
    }

    // ── Migration steps ────────────────────────────────────────────────────────
    private static void MigrateV1toV2(WorldGameState state)
    {
        // v1 had no season calendar — create a basic one
        if (state.seasonCalendar == null || state.seasonCalendar.Count == 0)
        {
            state.seasonCalendar = new System.Collections.Generic.List<SeasonCalendarEntry>
            {
                new SeasonCalendarEntry { week=1, meetId="local_opener",   eventName=state.focusEvent, round="final" },
                new SeasonCalendarEntry { week=2, meetId="local_club",     eventName=state.focusEvent, round="final" },
                new SeasonCalendarEntry { week=4, meetId="regional_open",  eventName=state.focusEvent, round="final" },
            };
        }
        // v1 had no prestige
        if (state.prestige < 0) state.prestige = 0;

        state.saveVersion = 2;
    }

    private static void MigrateV2toV3(WorldGameState state)
    {
        // v2 had no appearance fields — set sensible defaults
        if (string.IsNullOrEmpty(state.runnerBodyType)) state.runnerBodyType = "sprinter";
        if (string.IsNullOrEmpty(state.runnerGender))   state.runnerGender   = "male";
        if (string.IsNullOrEmpty(state.runnerHairStyle)) state.runnerHairStyle= "short";
        if (state.runnerKitColorValue == 0)
            state.runnerKitColorValue = unchecked((int)0xFF2ED6FF); // BroadcastPrimary cyan
        if (state.runnerSpikeColorValue == 0)
            state.runnerSpikeColorValue = unchecked((int)0xFFF3F5F7);

        state.saveVersion = 3;
    }

    private static void MigrateV3toV4(WorldGameState state)
    {
        // v3 had no achievements / inventory / personalRecords
        if (state.inventory == null)
            state.inventory = new System.Collections.Generic.List<WorldInventoryEntry>();
        if (state.personalRecords == null)
            state.personalRecords = new System.Collections.Generic.List<WorldPersonalRecordEntry>();
        if (state.achievements == null)
            state.achievements = new System.Collections.Generic.List<WorldAchievementEntry>();
        if (state.recentResults == null)
            state.recentResults = new System.Collections.Generic.List<WorldRaceResultEntry>();

        // Retroactively add "first_race" achievement if player has raced
        if (state.racesRun > 0 && !HasAchievement(state, "first_race"))
        {
            state.achievements.Add(new WorldAchievementEntry
            {
                achievementId = "first_race",
                label         = "First Steps",
                unlockedSeason= 1,
                unlockedWeek  = 1,
            });
        }

        state.saveVersion = 4;
    }

    private static void MigrateV4toV5(WorldGameState state)
    {
        // v4 had no raceHistoryV2 (promoted from old raceHistory list)
        if (state.raceHistoryV2 == null)
            state.raceHistoryV2 = new System.Collections.Generic.List<WorldRaceHistoryEntry>();

        // Seed initial stat XP from racesRun and prestige (rough estimate)
        if (state.racesRun > 0 && !HasInventoryItem(state, "xp_speed"))
        {
            int estimatedXP = state.racesRun * 80 + state.prestige * 500;
            state.inventory.Add(new WorldInventoryEntry { itemId = "xp_speed",      quantity = estimatedXP / 2 });
            state.inventory.Add(new WorldInventoryEntry { itemId = "xp_endurance",  quantity = estimatedXP / 5 });
            state.inventory.Add(new WorldInventoryEntry { itemId = "xp_strength",   quantity = estimatedXP / 6 });
            state.inventory.Add(new WorldInventoryEntry { itemId = "xp_technique",  quantity = estimatedXP / 5 });
            state.inventory.Add(new WorldInventoryEntry { itemId = "xp_mental",     quantity = estimatedXP / 10 });
        }

        // Default new v5 fields
        if (state.trainingLoad <= 0) state.trainingLoad = 24;
        if (string.IsNullOrEmpty(state.injuryStatus)) state.injuryStatus = "healthy";
        if (state.laneAssignment <= 0) state.laneAssignment = 4;
        if (string.IsNullOrEmpty(state.nextMeetId)) state.nextMeetId = "local_opener";
        if (string.IsNullOrEmpty(state.activeMeetId)) state.activeMeetId = state.nextMeetId;
        if (state.nationalRank <= 0) state.nationalRank = 999;
        if (state.worldRank    <= 0) state.worldRank    = 9999;

        state.saveVersion = 5;
    }

    private static void MigrateV5toV6(WorldGameState state)
    {
        // v6: canonicalise legacy achievement IDs that used un-namespaced keys
        // (e.g. "first_race" → "race.first_race", "first_win" → "race.first_win").
        // WorldGameStateStore.cs handles the same step on its own migration chain;
        // this ensures SaveMigrationService stays consistent with CurrentVersion = 6.
        if (state.achievements != null)
        {
            foreach (var a in state.achievements)
            {
                if (a.achievementId == null) continue;
                if (!a.achievementId.Contains('.'))
                {
                    // Apply the same prefix rules as WorldGameStateStore v6 migration
                    a.achievementId = a.achievementId.StartsWith("fan") || a.achievementId.StartsWith("season")
                        ? "career." + a.achievementId
                        : "race." + a.achievementId;
                }
            }
        }

        state.saveVersion = 6;
    }

    private static void MigrateV6toV7(WorldGameState state)
    {
        // v7: back-fill new WorldPersonalRecordEntry fields introduced this session.
        //   pbSeason     — season when all-time PB was set     (0 = unknown)
        //   pbWeek       — week  when all-time PB was set      (0 = unknown)
        //   seasonBest   — best mark this season; −1 = unset
        //   seasonBestIn — season number the seasonBest belongs to
        //
        // Strategy:
        //   For each personal record, scan raceHistoryV2 for the earliest race whose
        //   time matches the stored bestTime (within 1 ms for track / 1 mm for field).
        //   If found, use that race's season/week as pbSeason/pbWeek.
        //   Then find the best mark in the CURRENT season to seed seasonBest.

        if (state.personalRecords == null) { state.saveVersion = 7; return; }

        // Build event → list of (season, week, time) from race history for fast lookup
        var histByEvent = new System.Collections.Generic.Dictionary<string,
            System.Collections.Generic.List<(int season, int week, float time)>>(StringComparer.OrdinalIgnoreCase);

        if (state.raceHistoryV2 != null)
        {
            foreach (var r in state.raceHistoryV2)
            {
                string evKey = (r.eventName ?? string.Empty).ToUpperInvariant();
                if (!histByEvent.TryGetValue(evKey, out var list))
                { list = new System.Collections.Generic.List<(int,int,float)>(); histByEvent[evKey] = list; }
                list.Add((r.season, r.week, r.finishTime));
            }
        }

        foreach (var pr in state.personalRecords)
        {
            if (pr.bestTime <= 0f) continue;

            string evKey    = (pr.eventName ?? string.Empty).ToUpperInvariant();
            bool isField    = evKey == "LJ" || evKey == "LONG JUMP" || evKey == "TJ" || evKey == "TRIPLE JUMP";
            float tolerance = isField ? 0.001f : 0.001f; // 1 mm / 1 ms

            // ── Back-fill pbSeason / pbWeek from raceHistoryV2 ────────────────
            if (pr.pbSeason == 0 && histByEvent.TryGetValue(evKey, out var races))
            {
                // For track: match the entry whose finishTime ≈ pr.bestTime (lowest time = PB)
                // For field: match the entry whose finishTime ≈ pr.bestTime (highest distance = PB)
                foreach (var (season, week, time) in races)
                {
                    if (Mathf.Abs(time - pr.bestTime) <= tolerance)
                    {
                        pr.pbSeason = season;
                        pr.pbWeek   = week;
                        break; // first match is fine — they're chronological
                    }
                }
            }

            // ── Seed seasonBest from current-season race history ──────────────
            if (pr.seasonBestIn != state.season && histByEvent.TryGetValue(evKey, out var raceList))
            {
                float bestThisSeason = -1f;
                foreach (var (season, _, time) in raceList)
                {
                    if (season != state.season || time <= 0f) continue;
                    if (bestThisSeason < 0f) { bestThisSeason = time; continue; }
                    // Field: higher = better; Track: lower = better
                    if (isField ? time > bestThisSeason : time < bestThisSeason)
                        bestThisSeason = time;
                }
                if (bestThisSeason > 0f)
                {
                    pr.seasonBest   = bestThisSeason;
                    pr.seasonBestIn = state.season;
                }
            }
        }

        state.saveVersion = 7;
    }

    // ── Helpers ───────────────────────────────────────────────────────────────
    private static bool HasAchievement(WorldGameState state, string id)
    {
        foreach (var a in state.achievements)
            if (a.achievementId == id) return true;
        return false;
    }

    private static bool HasInventoryItem(WorldGameState state, string id)
    {
        foreach (var e in state.inventory)
            if (e.itemId == id) return true;
        return false;
    }
}
