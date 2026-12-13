using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// End-of-season orchestration service.
///
/// Called once when the player completes all meets in seasonCalendar
/// or explicitly ends the season from the career hub.
///
/// Responsibilities:
///   1. Calculate season performance summary (meets, wins, PBs, fans gained)
///   2. Promotion / relegation between competition tiers
///   3. Seasonal XP and coin bonus
///   4. Rival advancement (rivals improve stats while player is away)
///   5. Sponsor contract check — trigger renewal if expiring
///   6. Reset seasonal counters and advance season/week
///   7. Build next season calendar
///   8. Push season-end summary to Flutter bridge
///
/// Tier ladder (ascending):
///   Local → Regional → National → Continental → World → Diamond
///
/// Promotion: top-2 finish average this season AND >3 wins
/// Relegation: bottom-3 average AND <1 win
/// </summary>
public static class SeasonProgressionService
{
    public struct SeasonSummary
    {
        public int    season;
        public string tier;                      // tier that just ended
        public string nextTier;                  // tier for next season
        public bool   promoted;
        public bool   relegated;
        public int    meetsCompleted;
        public int    winsThisSeason;
        public int    podiumsThisSeason;
        public bool   newPBThisSeason;
        public int    fansGained;
        public int    coinsBonus;
        public int    xpBonus;
        public List<string> unlockedAchievements;
        public string coachMessage;
    }

    // ── Tier ladder ─────────────────────────────────────────────────────────────
    private static readonly string[] TierLadder =
    {
        "local", "regional", "national", "continental", "world", "diamond"
    };

    private static int TierIndex(string tier)
    {
        for (int i = 0; i < TierLadder.Length; i++)
            if (TierLadder[i].Equals(tier, StringComparison.OrdinalIgnoreCase)) return i;
        return 0;
    }

    // ── Season-end bonuses per tier ──────────────────────────────────────────────
    private static readonly int[] TierXPBonus   = { 200, 400, 700, 1200, 2000, 3500 };
    private static readonly int[] TierCoinBonus = { 100, 250, 500, 1000, 2500, 5000 };

    // ── Calendar templates (weeks → meets) ──────────────────────────────────────
    private static readonly Dictionary<string, List<(int week, string meetId, string round)>> TierCalendars = new()
    {
        ["local"] = new List<(int, string, string)>
        {
            (1, "local_opener",  "final"),
            (3, "local_club",    "final"),
            (5, "local_open",    "final"),
            (7, "local_finals",  "final"),
        },
        ["regional"] = new List<(int, string, string)>
        {
            (1, "regional_open",  "heat"),
            (1, "regional_open",  "final"),
            (4, "regional_champ", "heat"),
            (4, "regional_champ", "final"),
            (8, "regional_gp",    "final"),
        },
        ["national"] = new List<(int, string, string)>
        {
            (1,  "national_open",  "heat"),
            (1,  "national_open",  "final"),
            (5,  "national_champ", "heat"),
            (5,  "national_champ", "semi"),
            (5,  "national_champ", "final"),
            (10, "national_gp",    "final"),
        },
        ["continental"] = new List<(int, string, string)>
        {
            (1,  "continental_open",  "heat"),
            (1,  "continental_open",  "final"),
            (4,  "continental_champ", "heat"),
            (4,  "continental_champ", "semi"),
            (4,  "continental_champ", "final"),
            (8,  "continental_gp_a",  "final"),
            (12, "continental_gp_b",  "final"),
        },
        ["world"] = new List<(int, string, string)>
        {
            (1,  "world_open",    "heat"),
            (1,  "world_open",    "semi"),
            (1,  "world_open",    "final"),
            (5,  "world_champ",   "heat"),
            (5,  "world_champ",   "semi"),
            (5,  "world_champ",   "final"),
            (10, "diamond_qual",  "final"),
            (16, "world_finals",  "final"),
        },
        ["diamond"] = new List<(int, string, string)>
        {
            (1,  "diamond_opener","heat"),
            (1,  "diamond_opener","final"),
            (4,  "diamond_leg_a", "final"),
            (8,  "diamond_leg_b", "final"),
            (12, "diamond_leg_c", "final"),
            (16, "diamond_final", "heat"),
            (16, "diamond_final", "semi"),
            (16, "diamond_final", "final"),
        },
    };

    // ── Entry point ──────────────────────────────────────────────────────────────
    public static SeasonSummary EndSeason(WorldGameState state, System.Random rng = null)
    {
        rng ??= new System.Random();

        // currentTier, seasonWins, seasonPodiums are stored in inventory to avoid
        // new WorldGameState fields (save version stays at v5).
        string currentTier  = GetInventoryString(state, "current_tier") is { Length: > 0 } t ? t : "local";
        int    seasonWins   = GetInventoryQuantity(state, "season_wins");
        int    seasonPodiums= GetInventoryQuantity(state, "season_podiums");

        var summary = new SeasonSummary
        {
            season               = state.season,
            tier                 = currentTier,
            unlockedAchievements = new List<string>(),
        };

        // ── 1. Performance metrics ────────────────────────────────────────────
        summary.meetsCompleted    = state.meetsCompletedThisSeason;
        summary.winsThisSeason    = seasonWins;
        summary.podiumsThisSeason = seasonPodiums;

        // Count PBs this season from raceHistoryV2
        int pbsThisSeason = 0;
        foreach (var entry in state.raceHistoryV2)
            if (entry.season == state.season && entry.personalBest) pbsThisSeason++;
        summary.newPBThisSeason = pbsThisSeason > 0;

        // Fan delta is tricky — store fans at season start in a known inventory slot
        int fansAtSeasonStart = GetInventoryQuantity(state, "fans_season_start");
        summary.fansGained = Mathf.Max(0, state.fans - fansAtSeasonStart);

        // ── 2. Promotion / Relegation ────────────────────────────────────────
        int tierIdx = TierIndex(summary.tier);
        bool canPromote  = tierIdx < TierLadder.Length - 1;
        bool canRelegate = tierIdx > 0;

        bool promoted = canPromote && summary.winsThisSeason >= 3 && summary.meetsCompleted >= 3;
        bool relegated = canRelegate && summary.winsThisSeason == 0 && summary.meetsCompleted >= 2 && summary.podiumsThisSeason == 0;

        // Never relegate on first season in a tier
        if (GetInventoryQuantity(state, "seasons_in_tier") <= 1) relegated = false;

        if (promoted)       tierIdx = Mathf.Min(tierIdx + 1, TierLadder.Length - 1);
        else if (relegated) tierIdx = Mathf.Max(tierIdx - 1, 0);

        summary.promoted   = promoted;
        summary.relegated  = relegated;
        summary.nextTier   = TierLadder[tierIdx];

        // ── 3. Season XP + Coin bonus ─────────────────────────────────────────
        int baseXP = TierXPBonus[TierIndex(summary.tier)];
        if (summary.promoted)           baseXP = Mathf.RoundToInt(baseXP * 1.5f);
        if (summary.newPBThisSeason)    baseXP += 200;
        if (summary.winsThisSeason >= 5) baseXP += 500;
        summary.xpBonus = baseXP;

        int baseCoins = TierCoinBonus[TierIndex(summary.tier)];
        if (summary.promoted) baseCoins = Mathf.RoundToInt(baseCoins * 1.3f);
        summary.coinsBonus = baseCoins;

        // Apply bonuses to state
        state.coins += summary.coinsBonus;
        AthleteXPService.ApplyDailyChallengeXP(state, summary.xpBonus, 1f);  // distributed to all stats

        // ── 4. Rival advancement (delegates to RivalAthleteService to avoid duplication) ─
        RivalAthleteService.AdvanceAtSeasonEnd(state, rng);

        // ── 5. Sponsor contract check ────────────────────────────────────────
        if (!string.IsNullOrEmpty(state.currentContractId))
        {
            int weeksLeft = GetInventoryQuantity(state, "contract_weeks_remaining");
            if (weeksLeft <= 2)
            {
                // Trigger push notification via PushNotificationService (called from here symbolically)
                RunCyra.Core.PushNotificationService.ScheduleSponsorRenewal(
                    state.currentContractId,
                    DateTime.UtcNow + TimeSpan.FromDays(weeksLeft * 7));
            }
            SetInventoryQuantity(state, "contract_weeks_remaining", Mathf.Max(0, weeksLeft - 16));
        }

        // ── 6. Achievements ───────────────────────────────────────────────────
        var achieveSvc = RunCyra.Career.AchievementNotificationService.Instance;
        if (achieveSvc != null)
        {
            if (promoted) achieveSvc.TryUnlock("career.promoted", "Moving Up", "Get promoted to a higher tier", "rare");
            if (string.Equals(summary.tier, "diamond", StringComparison.OrdinalIgnoreCase) && !relegated)
                achieveSvc.TryUnlock("career.diamond_survivor", "Diamond Survivor", "Survive a Diamond League season", "epic");
            if (summary.winsThisSeason >= 5)
                achieveSvc.TryUnlock("career.season_dominator", "Season Dominator", "Win 5 meets in one season", "epic");
        }

        // ── 7. Coach message ──────────────────────────────────────────────────
        summary.coachMessage = BuildCoachMessage(summary);

        // ── 8. Advance season state ───────────────────────────────────────────
        int newSeason = state.season + 1;
        state.season++;
        state.seasonWeek               = 1;
        state.meetsCompletedThisSeason = 0;

        // Season best resets each season — the seasonBestIn field makes this lazy/automatic,
        // but we explicitly log the transition here for clarity. The new season's first result
        // will overwrite seasonBest when seasonBestIn != state.season.
        // (No loop needed — the mismatch check in StadiumRaceController handles it per-event.)
        // Store mutable season fields in inventory (no new WorldGameState fields needed)
        SetInventoryString(state, "current_tier", summary.nextTier);
        SetInventoryQuantity(state, "season_wins",    0);
        SetInventoryQuantity(state, "season_podiums", 0);

        // Track how many consecutive seasons in this tier
        if (summary.promoted || summary.relegated)
            SetInventoryQuantity(state, "seasons_in_tier", 1);
        else
            SetInventoryQuantity(state, "seasons_in_tier", GetInventoryQuantity(state, "seasons_in_tier") + 1);

        // Store season-start fans for next season delta
        SetInventoryQuantity(state, "fans_season_start", state.fans);

        // ── 9. Rebuild calendar for next season ───────────────────────────────
        RebuildCalendar(state, summary.nextTier);

        // ── 10. Send to Flutter ───────────────────────────────────────────────
        SendSeasonSummaryToFlutter(summary);

        GameLog.Log($"[SeasonProgression] Season {summary.season} ended. {summary.tier} → {summary.nextTier}. " +
                  $"W:{summary.winsThisSeason} XP:{summary.xpBonus} Coins:{summary.coinsBonus}");

        return summary;
    }

    /// <summary>
    /// Public entry point for CareerController: builds the first calendar
    /// for a new athlete based on the current (or initial) tier.
    /// </summary>
    public static void BuildSeasonCalendarInternal(WorldGameState state)
    {
        string tier = GetInventoryString(state, "current_tier");
        if (string.IsNullOrEmpty(tier)) tier = "local";
        RebuildCalendar(state, tier);
    }

    // ── Rebuild season calendar ───────────────────────────────────────────────────
    private static void RebuildCalendar(WorldGameState state, string tier)
    {
        string tierKey = (tier ?? "local").ToLowerInvariant();
        if (!TierCalendars.TryGetValue(tierKey, out var template))
            template = TierCalendars["local"];

        state.seasonCalendar = new System.Collections.Generic.List<SeasonCalendarEntry>();
        foreach (var (week, meetId, round) in template)
        {
            state.seasonCalendar.Add(new SeasonCalendarEntry
            {
                week      = week,
                meetId    = meetId,
                eventName = state.focusEvent,
                round     = round,
            });
        }

        // Set next meet
        if (state.seasonCalendar.Count > 0)
        {
            state.nextMeetId   = state.seasonCalendar[0].meetId;
            state.activeMeetId = state.nextMeetId;
        }
    }

    // ── Coach message ─────────────────────────────────────────────────────────────
    private static string BuildCoachMessage(SeasonSummary s)
    {
        if (s.promoted)
            return $"Outstanding season! You've earned your place in {_TierDisplayName(s.nextTier)}. The competition gets tougher, but so do you.";
        if (s.relegated)
            return $"A difficult season. We'll regroup in {_TierDisplayName(s.nextTier)} and come back stronger. Consistency is the key.";
        if (s.winsThisSeason >= 3)
            return "Solid season. Your consistency is improving — keep building that championship mindset.";
        if (s.newPBThisSeason)
            return "Personal bests are the real measure. You're progressing. Stay patient and trust the process.";
        return "Every season teaches you something. Review your training data and identify where you can improve.";
    }

    private static string _TierDisplayName(string tier) => tier switch
    {
        "local"        => "Local",
        "regional"     => "Regional",
        "national"     => "National",
        "continental"  => "Continental",
        "world"        => "World",
        "diamond"      => "Diamond League",
        _              => tier,
    };

    // ── Flutter bridge ────────────────────────────────────────────────────────────
    private static void SendSeasonSummaryToFlutter(SeasonSummary s)
    {
        // Build achievements as a proper List<object> — MiniJSONHelper now handles nested lists
        var achievementsList = new System.Collections.Generic.List<object>(
            s.unlockedAchievements ?? new System.Collections.Generic.List<string>());

        var dict = new System.Collections.Generic.Dictionary<string, object>
        {
            ["type"]                 = "season_end",
            ["season"]               = s.season,
            ["tier"]                 = s.tier,
            ["nextTier"]             = s.nextTier,
            ["promoted"]             = s.promoted,
            ["relegated"]            = s.relegated,
            ["meetsCompleted"]       = s.meetsCompleted,
            ["winsThisSeason"]       = s.winsThisSeason,
            ["podiumsThisSeason"]    = s.podiumsThisSeason,
            ["newPBThisSeason"]      = s.newPBThisSeason,
            ["fansGained"]           = s.fansGained,
            ["coinsBonus"]           = s.coinsBonus,
            ["xpBonus"]              = s.xpBonus,
            ["coachMessage"]         = s.coachMessage,
            ["unlockedAchievements"] = achievementsList,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter("season_end",
            RunCyra.Core.MiniJSONHelper.Serialize(dict));
    }

    // ── Inventory helpers ──────────────────────────────────────────────────────────
    private static int GetInventoryQuantity(WorldGameState state, string key)
    {
        foreach (var e in state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    private static void SetInventoryQuantity(WorldGameState state, string key, int quantity)
    {
        foreach (var e in state.inventory)
        {
            if (e.itemId == key) { e.quantity = quantity; return; }
        }
        state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = quantity });
    }

    /// <summary>
    /// Store a short string value by packing it as a hash (lossy) — only for tier names where
    /// we know the full set and can reconstruct from the hash index.
    /// Tier → int mapping: local=0,regional=1,national=2,continental=3,world=4,diamond=5
    /// </summary>
    private static void SetInventoryString(WorldGameState state, string key, string value)
    {
        int encoded = TierIndex(value);
        SetInventoryQuantity(state, key, encoded);
    }

    private static string GetInventoryString(WorldGameState state, string key)
    {
        int encoded = GetInventoryQuantity(state, key);
        if (encoded < 0 || encoded >= TierLadder.Length) return "";
        return TierLadder[encoded];
    }

    // Expose tier string helpers for RivalAthleteService
    public static string GetCurrentTier(WorldGameState state)
        => GetInventoryString(state, "current_tier") is { Length: > 0 } t ? t : "local";

    public static void RecordWin(WorldGameState state)
    {
        SetInventoryQuantity(state, "season_wins",
            GetInventoryQuantity(state, "season_wins") + 1);
    }

    public static void RecordPodium(WorldGameState state)
    {
        SetInventoryQuantity(state, "season_podiums",
            GetInventoryQuantity(state, "season_podiums") + 1);
    }
}

// ── Shared MiniJSON helper (avoids duplication) ──────────────────────────────────
namespace RunCyra.Core
{
    public static class MiniJSONHelper
    {
        /// <summary>
        /// Serialise a Dictionary&lt;string, object&gt; to a JSON object string.
        /// Values may be primitives, nested Dictionary&lt;string,object&gt;, or IList.
        /// </summary>
        public static string Serialize(System.Collections.Generic.Dictionary<string, object> dict)
        {
            var parts = new System.Collections.Generic.List<string>();
            foreach (var kv in dict)
                parts.Add($"\"{Escape(kv.Key)}\":{SerializeValue(kv.Value)}");
            return "{" + string.Join(",", parts) + "}";
        }

        // ── Value serialiser — handles primitives, dicts and lists recursively ──
        private static string SerializeValue(object v)
        {
            switch (v)
            {
                case null:
                    return "null";
                case bool b:
                    return b ? "true" : "false";
                case int i:
                    return i.ToString();
                case long l:
                    return l.ToString();
                case float f:
                    return f.ToString("R", System.Globalization.CultureInfo.InvariantCulture);
                case double d:
                    return d.ToString("R", System.Globalization.CultureInfo.InvariantCulture);
                case string s:
                    return $"\"{Escape(s)}\"";
                case System.Collections.Generic.Dictionary<string, object> nested:
                    return Serialize(nested);
                case System.Collections.IList list:
                {
                    var items = new System.Collections.Generic.List<string>();
                    foreach (var item in list) items.Add(SerializeValue(item));
                    return "[" + string.Join(",", items) + "]";
                }
                default:
                    return $"\"{Escape(v.ToString())}\"";
            }
        }

        private static string Escape(string s) =>
            s.Replace("\\", "\\\\").Replace("\"", "\\\"")
             .Replace("\n", "\\n").Replace("\r", "\\r").Replace("\t", "\\t");
    }
}
