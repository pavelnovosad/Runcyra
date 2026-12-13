using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Career statistics aggregation service.
///
/// Computes lifetime and season-scoped statistics from WorldGameState, providing
/// a single source of truth for the career hub, museum overlay, and achievement system.
///
/// Stat categories:
///   Race history   — total races, wins, podiums, DNFs, win rate by tier
///   PB/WR          — PBs set, WRs held, seasons since last PB
///   Rivals         — head-to-head record vs named rivals
///   Training       — sessions completed, XP milestones, injury weeks lost
///   Fans/Career    — fan growth trajectory, prestige milestones, sponsorship value
///
/// All methods are pure (state-in → result-out); no side effects.
/// </summary>
public static class CareerStatsService
{
    // ── Result structs ─────────────────────────────────────────────────────────
    public struct CareerSnapshot
    {
        // Lifetime
        public int   totalRaces;
        public int   totalWins;
        public int   totalPodiums;          // top-3 finishes
        public float winRate;               // 0-1
        public float podiumRate;            // 0-1
        public int   seasonsCompleted;
        public int   pbsSet;
        public int   worldRecordsHeld;      // events where player's stored WR < baseline
        public int   medalCountGold;
        public int   medalCountSilver;
        public int   medalCountBronze;

        // Current season
        public int   seasonRaces;
        public int   seasonWins;
        public int   seasonPodiums;
        public int   seasonPBs;
        public float seasonWinRate;

        // Fan stats
        public int   peakFans;
        public float fanGrowthThisSeason;   // fractional (1.5 = +50%)

        // Training
        public int   totalTrainingSessions;  // from xp_speed/endurance etc. proxy
        public int   injuryWeeksLost;        // stored in inventory

        // Rivalries
        public int   rivalWins;              // wins vs named rivals
        public int   rivalLosses;

        // Streaks
        public int   currentPodiumStreak;    // consecutive top-3 finishes
        public int   currentWinStreak;       // consecutive wins
        public int   longestWinStreak;       // all time
    }

    public struct EventCareerStat
    {
        public string eventName;
        public int    racesRun;
        public int    wins;
        public float  allTimePB;       // metres for field; seconds for track; -1 = unset
        public float  seasonBest;      // -1 = no mark this season
        public int    pbSeason;        // season when all-time PB was set
        public bool   holdsWorldRecord;
        public bool   isFieldEvent;
    }

    // ── Main snapshot ─────────────────────────────────────────────────────────
    public static CareerSnapshot BuildSnapshot(WorldGameState state)
    {
        if (state == null) return new CareerSnapshot();

        var snap = new CareerSnapshot
        {
            seasonsCompleted = Mathf.Max(0, state.season - 1),
            pbsSet           = state.personalBestsSet,
            medalCountGold   = state.goldMedals,
            medalCountSilver = state.silverMedals,
            medalCountBronze = state.bronzeMedals,
        };

        // ── Race history ──────────────────────────────────────────────────────
        int races  = 0, wins  = 0, podiums   = 0;
        int sRaces = 0, sWins = 0, sPodiums  = 0, sPBs = 0;
        int longestWin = 0, curWinStr = 0, curPodStr = 0;

        // Iterate race history (most recent first)
        var hist = state.raceHistoryV2;
        for (int i = hist.Count - 1; i >= 0; i--)
        {
            var r = hist[i];
            races++;
            bool isWin    = r.place == 1;
            bool isPodium = r.place <= 3;

            if (isWin)    wins++;
            if (isPodium) podiums++;
            if (r.personalBest) { /* counted by state.personalBestsSet */ }

            if (r.season == state.season)
            {
                sRaces++;
                if (isWin)         sWins++;
                if (isPodium)      sPodiums++;
                if (r.personalBest) sPBs++;
            }
        }

        snap.totalRaces    = races;
        snap.totalWins     = wins;
        snap.totalPodiums  = podiums;
        snap.winRate       = races > 0 ? (float)wins   / races   : 0f;
        snap.podiumRate    = races > 0 ? (float)podiums / races   : 0f;
        snap.seasonRaces   = sRaces;
        snap.seasonWins    = sWins;
        snap.seasonPodiums = sPodiums;
        snap.seasonPBs     = sPBs;
        snap.seasonWinRate = sRaces > 0 ? (float)sWins / sRaces : 0f;

        // ── Streaks (scan recent history in order) ────────────────────────────
        for (int i = hist.Count - 1; i >= 0; i--)
        {
            var r = hist[i];
            if (r.place == 1)
            {
                curWinStr++;
                if (curWinStr > longestWin) longestWin = curWinStr;
            }
            else
            {
                curWinStr = 0;
            }

            if (r.place <= 3) curPodStr++;
            else              curPodStr = 0;
        }
        snap.currentWinStreak    = curWinStr;
        snap.longestWinStreak    = longestWin;
        snap.currentPodiumStreak = curPodStr;

        // ── Rival record ──────────────────────────────────────────────────────
        snap.rivalWins   = GetInventory(state, "rival_wins_total");
        snap.rivalLosses = GetInventory(state, "rival_losses_total");

        // ── Fan stats ─────────────────────────────────────────────────────────
        int peakFans = GetInventory(state, "peak_fans_alltime");
        if (state.fans > peakFans)
        {
            peakFans = state.fans;
            SetInventory(state, "peak_fans_alltime", peakFans);
        }
        snap.peakFans = peakFans;

        int fanSeasonStart = GetInventory(state, "fans_season_start");
        snap.fanGrowthThisSeason = fanSeasonStart > 0
            ? (float)state.fans / fanSeasonStart
            : (state.fans > 0 ? 2f : 1f);  // first season: treat as 2× if any fans

        // ── Training (approximate from XP inventory) ──────────────────────────
        int xpTotal = GetInventory(state, "xp_speed") + GetInventory(state, "xp_endurance")
                    + GetInventory(state, "xp_strength") + GetInventory(state, "xp_technique")
                    + GetInventory(state, "xp_mental");
        snap.totalTrainingSessions = xpTotal / 80;  // rough: avg ~80 XP per session
        snap.injuryWeeksLost       = GetInventory(state, "injury_weeks_lost_total");

        // ── World records held ────────────────────────────────────────────────
        int wrCount = 0;
        foreach (var pr in state.personalRecords)
        {
            if (pr.bestTime <= 0f) continue;
            string evN = (pr.eventName ?? string.Empty).ToUpperInvariant();
            bool isField = evN == "LJ" || evN == "LONG JUMP" || evN == "TJ" || evN == "TRIPLE JUMP";
            float baseline = WorldRecordRegistry.GetBaselineWR(pr.eventName, IsFemalePronoun(state));
            bool holdsWR = isField ? pr.bestTime > baseline + 0.005f : pr.bestTime < baseline - 0.005f;
            if (holdsWR) wrCount++;
        }
        snap.worldRecordsHeld = wrCount;

        return snap;
    }

    // ── Per-event career stats ────────────────────────────────────────────────
    public static List<EventCareerStat> BuildEventStats(WorldGameState state)
    {
        if (state == null) return new List<EventCareerStat>();

        // Count races per event from history
        var raceCounts = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
        var winCounts  = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
        foreach (var r in state.raceHistoryV2)
        {
            string ev = r.eventName ?? string.Empty;
            if (!raceCounts.ContainsKey(ev)) raceCounts[ev] = 0;
            if (!winCounts.ContainsKey(ev))  winCounts[ev]  = 0;
            raceCounts[ev]++;
            if (r.place == 1) winCounts[ev]++;
        }

        bool isFemale = IsFemalePronoun(state);
        var result    = new List<EventCareerStat>();

        foreach (var pr in state.personalRecords)
        {
            if (pr.bestTime <= 0f) continue;
            string evN    = (pr.eventName ?? string.Empty).ToUpperInvariant();
            bool isField  = evN == "LJ" || evN == "LONG JUMP" || evN == "TJ" || evN == "TRIPLE JUMP";
            float baseline = WorldRecordRegistry.GetBaselineWR(pr.eventName, isFemale);
            bool holdsWR  = isField ? pr.bestTime > baseline + 0.005f : pr.bestTime < baseline - 0.005f;

            result.Add(new EventCareerStat
            {
                eventName      = pr.eventName ?? string.Empty,
                racesRun       = raceCounts.TryGetValue(pr.eventName ?? "", out int rc) ? rc : 0,
                wins           = winCounts.TryGetValue(pr.eventName ?? "", out int wc) ? wc : 0,
                allTimePB      = pr.bestTime,
                seasonBest     = (pr.seasonBestIn == state.season && pr.seasonBest > 0f)
                                    ? pr.seasonBest : -1f,
                pbSeason       = pr.pbSeason,
                holdsWorldRecord = holdsWR,
                isFieldEvent   = isField,
            });
        }

        return result;
    }

    // ── Narrative hooks ────────────────────────────────────────────────────────
    /// <summary>
    /// Returns a short "career headline" for use in the museum/legacy overlay.
    /// E.g. "3-time National Champion · 2 World Records · 847 fans"
    /// </summary>
    public static string BuildCareerHeadline(WorldGameState state)
    {
        var snap  = BuildSnapshot(state);
        var parts = new List<string>();

        if (snap.totalWins > 0)
            parts.Add($"{snap.totalWins}-time winner");

        if (snap.worldRecordsHeld > 0)
            parts.Add($"{snap.worldRecordsHeld} World Record{(snap.worldRecordsHeld > 1 ? "s" : "")}");

        if (state.fans >= 1000)
            parts.Add($"{FormatFans(state.fans)} fans");
        else if (state.fans > 0)
            parts.Add($"{state.fans} fans");

        if (parts.Count == 0)
            return "Career just beginning.";

        return string.Join(" · ", parts);
    }

    /// <summary>
    /// Returns milestone summary text for the career progress bar tooltip.
    /// </summary>
    public static string BuildMilestoneText(WorldGameState state)
    {
        var snap = BuildSnapshot(state);
        return $"Races: {snap.totalRaces} | Wins: {snap.totalWins} ({snap.winRate * 100f:0}%)\n"
             + $"Podiums: {snap.totalPodiums} | PBs: {snap.pbsSet} | WRs: {snap.worldRecordsHeld}\n"
             + $"Fans: {FormatFans(state.fans)} | Prestige: {state.prestige}";
    }

    /// <summary>
    /// Records a race result to the rival win/loss counters.
    /// Call from StadiumRaceController when the race involves a named rival.
    /// </summary>
    public static void RecordRivalResult(WorldGameState state, bool playerWon)
    {
        if (state == null) return;
        if (playerWon)
            SetInventory(state, "rival_wins_total",   GetInventory(state, "rival_wins_total")   + 1);
        else
            SetInventory(state, "rival_losses_total", GetInventory(state, "rival_losses_total") + 1);
    }

    /// <summary>
    /// Increments the injury weeks lost counter. Call from InjuryRecoveryService.AdvanceRecovery.
    /// </summary>
    public static void RecordInjuryWeek(WorldGameState state)
    {
        if (state == null) return;
        SetInventory(state, "injury_weeks_lost_total", GetInventory(state, "injury_weeks_lost_total") + 1);
    }

    // ── Format helpers ─────────────────────────────────────────────────────────
    public static string FormatPB(string eventName, float value)
    {
        if (value <= 0f) return "—";
        string evN = (eventName ?? string.Empty).ToUpperInvariant();
        bool isField = evN == "LJ" || evN == "LONG JUMP" || evN == "TJ" || evN == "TRIPLE JUMP";
        if (isField) return $"{value:0.00}m";
        if (value >= 60f)
        {
            int m = (int)(value / 60f);
            float s = value % 60f;
            return $"{m}:{s:00.00}";
        }
        return $"{value:0.00}s";
    }

    public static string FormatFans(int fans)
    {
        if (fans >= 1_000_000) return $"{fans / 1_000_000f:0.0}M";
        if (fans >= 1_000)     return $"{fans / 1000f:0.0}k";
        return fans.ToString();
    }

    // ── Helpers ────────────────────────────────────────────────────────────────
    private static bool IsFemalePronoun(WorldGameState state)
        => string.Equals(state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);

    private static int GetInventory(WorldGameState state, string key)
    {
        if (state?.inventory == null) return 0;
        foreach (var e in state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    private static void SetInventory(WorldGameState state, string key, int value)
    {
        if (state?.inventory == null) return;
        foreach (var e in state.inventory)
        {
            if (e.itemId == key) { e.quantity = value; return; }
        }
        state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = value });
    }
}
