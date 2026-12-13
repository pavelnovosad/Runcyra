using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// [SUPERSEDED] All race result persistence is now handled inline by
/// StadiumRaceController.ApplyRaceProgression, which uses the same
/// services (AthleteXPService, FanGrowthService, LeaderboardService)
/// with the correct bridge wiring. This class is kept for reference only
/// and is NOT called anywhere in the active code paths.
///
/// Do NOT call Persist() — it will double-count stats and fans.
/// </summary>
[System.Obsolete("Use StadiumRaceController.ApplyRaceProgression instead.")]
public static class RaceResultPersistenceService
{
    public struct RacePersistResult
    {
        public bool   isNewPB;
        public bool   isWorldRecord;
        public float  previousPB;
        public float  newPB;
        public float  improvement;
        public int    xpGained;
        public int    fansGained;
        public int    coinsGained;
        public bool   fanMilestone;
        public int    milestoneFans;
        public int    milestoneCoins;
        public bool   viralMoment;
        public string viralReason;
        public int    newNationalRank;
        public int    newWorldRank;
        public List<string> unlockedAchievements;
        public List<(AthleteXPService.Stat stat, int newLevel)> statLevelUps;
    }

    // ── Coin rewards per tier × place ─────────────────────────────────────────
    private static readonly int[] PlaceCoins  = { 500, 250, 125, 60, 40, 25, 15, 10 };
    private static readonly float[] TierCoinMult = { 1f, 1.5f, 2f, 3f, 5f, 8f };
    // index: local=0, regional=1, national=2, continental=3, world=4, diamond=5

    private static int TierIndex(string tier) => (tier ?? "local").ToLowerInvariant() switch
    {
        "local"       => 0,
        "regional"    => 1,
        "national"    => 2,
        "continental" => 3,
        "world"       => 4,
        "diamond"     => 5,
        _             => 0,
    };

    // ── Main entry point ──────────────────────────────────────────────────────
    public static RacePersistResult Persist(
        WorldGameState    state,
        string            eventName,
        float             finishTime,
        float             reactionTime,
        float             peakSpeed,
        int               place,
        int               numOpponents,
        string            meetTier,
        bool              windLegal,
        float             windSpeed,
        float             equipXPMult,
        bool              isDramaticComeback,
        System.Random     rng = null)
    {
        rng ??= new System.Random();
        var result = new RacePersistResult();
        result.unlockedAchievements = new List<string>();
        result.statLevelUps = new List<(AthleteXPService.Stat, int)>();

        // ── 1. Global counters ────────────────────────────────────────────────
        state.racesRun++;
        if (place == 1) state.raceWins++;
        if (place <= 3)
        {
            state.podiumFinishes++;
            if (place == 1) state.goldMedals++;
            else if (place == 2) state.silverMedals++;
            else state.bronzeMedals++;
        }
        state.meetsCompletedThisSeason++;

        // ── 2. PB check ───────────────────────────────────────────────────────
        int combo = 0;  // combo would come from RaceInputModel — pass 0 if not available
        var pbResult = LeaderboardService.TryUpdatePersonalBest(
            state, eventName, finishTime, reactionTime, peakSpeed, combo);

        result.isNewPB      = pbResult.isNewPB;
        result.previousPB   = pbResult.previousBest;
        result.newPB        = pbResult.newBest;
        result.improvement  = pbResult.improvement;

        // Check world record — field events (LJ/TJ) require finishTime >= wr (higher = better);
        // track events require finishTime <= wr (lower = faster).
        float wr = RaceResultRulesServiceV2.GetEventWorldRecord(eventName, state.runnerGender);
        string evKey = eventName.ToUpperInvariant();
        bool isFieldEv = evKey == "LJ" || evKey == "LONG JUMP" || evKey == "TJ" || evKey == "TRIPLE JUMP";
        result.isWorldRecord = pbResult.isNewPB && (isFieldEv ? finishTime >= wr : finishTime <= wr);

        // ── 3. Race history ───────────────────────────────────────────────────
        var histEntry = new WorldRaceHistoryEntry
        {
            eventName    = eventName,
            finishTime   = finishTime,
            round        = "final",
            laneAssignment = state.laneAssignment,
            windLegal    = windLegal,
            personalBest = result.isNewPB,
            season       = state.season,
            week         = state.seasonWeek,
            meetId       = state.activeMeetId,
        };
        LeaderboardService.RecordRaceResult(state, histEntry);

        // Also add to recentResults (trimmed to 20)
        state.recentResults.Add(new WorldRaceResultEntry
        {
            eventName  = eventName,
            finishTime = finishTime,
            place      = place,
            wind       = windSpeed,
            windLegal  = windLegal,
            personalBest = result.isNewPB,
            season     = state.season,
            week       = state.seasonWeek,
        });
        if (state.recentResults.Count > 20)
            state.recentResults.RemoveAt(0);

        // ── 4. XP ─────────────────────────────────────────────────────────────
        // Record stat levels BEFORE applying XP so we can diff for level-up events.
        // Note: DetectLevelUps also calls DistributeXP internally which would double-apply;
        // use the snapshot pattern here to avoid that bug.
        int[] levelsBefore = new int[AthleteXPService.StatsCount];
        for (int i = 0; i < AthleteXPService.StatsCount; i++)
            levelsBefore[i] = AthleteXPService.CurrentStatLevel(state, (AthleteXPService.Stat)i);

        result.xpGained = AthleteXPService.ApplyRaceXP(
            state, place, numOpponents, meetTier,
            result.isNewPB, result.isWorldRecord, equipXPMult);

        // Diff levels to find level-ups (avoids calling DetectLevelUps which mutates state)
        result.statLevelUps = new List<(AthleteXPService.Stat stat, int newLevel)>();
        for (int i = 0; i < AthleteXPService.StatsCount; i++)
        {
            int after = AthleteXPService.CurrentStatLevel(state, (AthleteXPService.Stat)i);
            if (after > levelsBefore[i])
                result.statLevelUps.Add(((AthleteXPService.Stat)i, after));
        }

        // ── 5. Coins ──────────────────────────────────────────────────────────
        int placeIdx = Mathf.Clamp(place - 1, 0, PlaceCoins.Length - 1);
        int coins    = Mathf.RoundToInt(PlaceCoins[placeIdx] * TierCoinMult[TierIndex(meetTier)]);
        if (result.isNewPB) coins = Mathf.RoundToInt(coins * 1.3f);
        state.coins         += coins;
        result.coinsGained   = coins;

        // ── 6. Fans ───────────────────────────────────────────────────────────
        DateTime lastActive = DateTime.UtcNow - TimeSpan.FromDays(0.5); // assume active now
        var fanResult = FanGrowthService.CalculateRaceFanGain(
            state, place, numOpponents, meetTier,
            result.isNewPB, result.isWorldRecord, isDramaticComeback);

        result.fansGained      = fanResult.fansGained;
        result.fanMilestone    = fanResult.triggeredMilestone;
        result.milestoneFans   = fanResult.newMilestoneFans;
        result.milestoneCoins  = fanResult.milestoneCoins;
        result.viralMoment     = fanResult.viralMoment;
        result.viralReason     = fanResult.viralReason;

        // ── 7. Ranking ────────────────────────────────────────────────────────
        if (windLegal)
        {
            bool isFemaleRanker = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
            int natRank   = LeaderboardService.EstimateNationalRank(eventName, finishTime, isFemaleRanker);
            int wldRank   = LeaderboardService.EstimateWorldRank(eventName, finishTime, isFemaleRanker);
            state.nationalRank = Mathf.Min(state.nationalRank, natRank);
            state.worldRank    = Mathf.Min(state.worldRank,    wldRank);
            result.newNationalRank = state.nationalRank;
            result.newWorldRank    = state.worldRank;
        }

        // ── 8. Achievements ───────────────────────────────────────────────────
        EvaluateAchievements(state, result);

        // ── 9. Flutter bridge ─────────────────────────────────────────────────
        var bridgeData = new RunCyra.Bridge.FlutterBridgeController.RaceFinishData
        {
            discipline    = eventName,
            finishTime    = finishTime,
            place         = place,
            windSpeed     = windSpeed,
            isPB          = result.isNewPB,
            isWR          = result.isWorldRecord,
            reactionTime  = reactionTime,
            rankingPoints = RaceResultRulesServiceV2.ComputeRankingPoints(
                place, meetTier, result.isNewPB, windSpeed <= 2.0f),
        };
        RunCyra.Bridge.FlutterBridgeController.SendRaceFinish(bridgeData);

        return result;
    }

    // ── Achievement evaluation ────────────────────────────────────────────────
    // Alias for brevity
    private static class Aid
    {
        // Mirror AchievementNotificationService.AchievementId so callers use the same
        // namespaced strings and TryUnlock's dedup works across all call sites.
        public const string FirstRace      = "race.first_race";
        public const string FirstWin       = "race.first_win";        // = AchievementId.FirstWin
        public const string TenWins        = "race.ten_wins";
        public const string FirstPB        = "race.first_pb";         // = AchievementId.FirstPB
        public const string WorldRecord    = "race.world_record";     // = AchievementId.WorldRecord
        public const string Fans1k         = "career.fans_1000";      // = AchievementId.Fans1k
        public const string Fans10k        = "career.fans_10000";     // = AchievementId.Fans10k
        public const string PodiumHatTrick = "race.podium_hat_trick";
    }

    private static void EvaluateAchievements(WorldGameState state, RacePersistResult result)
    {
        var svc = RunCyra.Career.AchievementNotificationService.Instance;
        if (svc == null) return;

        if (state.racesRun == 1)
            svc.TryUnlock(Aid.FirstRace,      "First Steps",   "Complete your first race",           "common");
        if (state.raceWins == 1)
            svc.TryUnlock(Aid.FirstWin,       "Winner",        "Win your first race",                "rare");
        if (state.raceWins >= 10)
            svc.TryUnlock(Aid.TenWins,        "Dominant",      "Win 10 races",                       "rare");
        if (result.isNewPB)
            svc.TryUnlock(Aid.FirstPB,        "Personal Best", "Set your first personal best",       "common");
        if (result.isWorldRecord)
            svc.TryUnlock(Aid.WorldRecord,    "World Record",  "Break a world record",               "legendary");
        if (state.fans >= 10_000)
            svc.TryUnlock(Aid.Fans10k,        "World Icon",    "Reach 10,000 fans",                  "epic");
        else if (state.fans >= 1_000)
            svc.TryUnlock(Aid.Fans1k,         "Fan Favourite", "Reach 1,000 fans",                   "rare");
        if (state.podiumFinishes >= 3)
            svc.TryUnlock(Aid.PodiumHatTrick, "Hat-trick",     "Three podium finishes",              "rare");
    }

    // ── XP amount preview (for level-up detection) ────────────────────────────
    private static int CalculateRaceXPAmount(int place, int opponents, string tier,
        bool isPB, bool isWR, float xpMult)
    {
        float tierMult = (tier ?? "local").ToLowerInvariant() switch
        {
            "local" => 1f, "regional" => 1.3f, "national" => 1.7f,
            "continental" => 2.2f, "world" => 3f, "diamond" => 4f, _ => 1f
        };
        float placeMult = Mathf.Lerp(1f, 3f, 1f - (float)(place - 1) / Mathf.Max(opponents, 1));
        int baseXP = Mathf.RoundToInt(100 * tierMult * placeMult);
        if (isPB) baseXP += 300;
        if (isWR) baseXP += 1000;
        return Mathf.RoundToInt(baseXP * xpMult);
    }
}
