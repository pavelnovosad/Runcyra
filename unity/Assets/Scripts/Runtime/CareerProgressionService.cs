using System;
using System.Collections.Generic;
using UnityEngine;

public static class CareerProgressionService
{
    public sealed class MeetProgressionResult
    {
        public bool WeekAdvanced;
        public bool QualifiedForNextRound;
        public bool MeetCompleted;
        public string PreviousRound = "training";
        public string NextRound = "training";
        public string Summary = string.Empty;
    }

    private static readonly string[] DefaultMeetRotation =
    {
        "local_opener",
        "local_series",
        "national_qualifier",
        "national_championship",
        "continental_championship",
        "world_championship",
    };

    public static void EnsureSeasonCalendar(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        RaceProgressionService.ApplyMetaProgression(state);
        state.seasonCalendar ??= new List<SeasonCalendarEntry>();
        if (state.seasonCalendar.Count >= 12)
        {
            return;
        }

        state.seasonCalendar.Clear();
        for (var week = 1; week <= 12; week++)
        {
            var meetId = ResolveMeetIdForWeek(state, week);
            var meet = GameDataProvider.FindMeet(meetId);
            state.seasonCalendar.Add(new SeasonCalendarEntry
            {
                week = week,
                meetId = meetId,
                eventName = meet != null ? meet.eventName : state.focusEvent,
                round = week % 3 == 0 ? "travel" : "training",
                completed = week < state.seasonWeek,
            });
        }

        if (string.IsNullOrEmpty(state.activeMeetId))
        {
            state.activeMeetId = ResolveMeetIdForWeek(state, state.seasonWeek);
        }
    }

    public static void AdvanceWeek(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        EnsureSeasonCalendar(state);
        MarkWeekComplete(state, state.seasonWeek);
        state.seasonWeek++;
        if (state.seasonWeek > 12)
        {
            state.season++;
            state.seasonWeek = 1;
            state.seasonScore = 0;
            state.meetsCompletedThisSeason = 0;
            state.championshipRound = 0;
            state.seasonCalendar.Clear();
            EnsureSeasonCalendar(state);
        }

        state.activeMeetId = ResolveMeetIdForWeek(state, state.seasonWeek);
        state.activeRound = "training";
        state.nextMeetId = state.activeMeetId;
        state.dailyChallengeCompleted = false;
    }

    public static string BookNextMeet(WorldGameState state)
    {
        if (state == null)
        {
            return "Travel desk offline.";
        }

        RaceProgressionService.ApplyMetaProgression(state);
        EnsureSeasonCalendar(state);
        var meetId = ResolveMeetIdForWeek(state, state.seasonWeek);
        var meet = GameDataProvider.FindMeet(meetId);
        if (meet == null)
        {
            return "No meet available this week.";
        }

        state.nextMeetId = meetId;
        state.activeMeetId = meetId;
        state.activeRound = GetOpeningRound(meet);
        MarkCalendarRound(state, state.seasonWeek, state.activeRound);

        var meetName = meet != null ? meet.displayName : meetId.Replace('_', ' ');
        var tier = meet != null ? meet.tier : "local";
        return $"Travel booked: {meetName}.\nOpening round: {FormatRound(state.activeRound)} | Tier {tier} | Week {state.seasonWeek}.";
    }

    public static MeetProgressionResult CompleteMeetRound(WorldGameState state, int place, bool personalBest, bool windLegal)
    {
        var result = new MeetProgressionResult();
        if (state == null)
        {
            result.Summary = "No state available.";
            return result;
        }

        var meet = GameDataProvider.FindMeet(state.activeMeetId);
        var rounds = BuildRoundSequence(meet);
        var currentRound = string.IsNullOrEmpty(state.activeRound) ? GetOpeningRound(meet) : state.activeRound;
        result.PreviousRound = currentRound;
        var currentIndex = rounds.IndexOf(currentRound);
        if (currentIndex < 0)
        {
            currentIndex = 0;
        }

        ApplyRankingUpdate(state, meet, place, personalBest, windLegal);
        RaceProgressionService.ApplyMetaProgression(state);

        var qualifies = place <= GetQualificationThreshold(currentRound, meet);
        var hasNextRound = currentIndex < rounds.Count - 1;
        if (hasNextRound && qualifies)
        {
            result.QualifiedForNextRound = true;
            state.activeRound = rounds[currentIndex + 1];
            result.NextRound = state.activeRound;
            MarkCalendarRound(state, state.seasonWeek, state.activeRound);
            result.Summary = $"Qualified from {FormatRound(currentRound)} to {FormatRound(state.activeRound)}.";
            return result;
        }

        result.MeetCompleted = true;
        result.NextRound = "training";
        if (!qualifies && hasNextRound)
        {
            state.morale = Mathf.Clamp(state.morale - 4, 0, 100);
            state.activeRound = "training";
            MarkWeekComplete(state, state.seasonWeek);
            AdvanceWeek(state);
            result.WeekAdvanced = true;
            result.Summary = $"Eliminated in {FormatRound(currentRound)}. Recovery week scheduled.";
            return result;
        }

        state.meetsCompletedThisSeason++;
        state.activeRound = "training";
        MarkWeekComplete(state, state.seasonWeek);
        AdvanceWeek(state);
        result.WeekAdvanced = true;
        result.Summary = $"Meet complete after {FormatRound(currentRound)}. Next week prepared.";
        return result;
    }

    public static void ApplyWeeklyTraining(WorldGameState state, string sourceZone)
    {
        if (state == null)
        {
            return;
        }

        EnsureSeasonCalendar(state);
        var loadShift = sourceZone switch
        {
            "gym" => 10,
            "coach" => 6,
            "lab" => 4,
            "recovery" => -12,
            "nutrition" => -4,
            _ => 0,
        };
        state.trainingLoad = Mathf.Clamp(state.trainingLoad + loadShift, 0, 100);
        state.form = Mathf.Clamp(state.form + Mathf.Max(1, loadShift / 2), 0, 100);
        state.energy = Mathf.Clamp(state.energy - Mathf.Max(0, loadShift / 3), 0, 100);

        // Injury risk accumulation: reduced by equipment protection, high strength XP,
        // and genetics (PPARGC1A mitochondrial repair and ACE cardiovascular efficiency).
        float equipProtect  = RunCyra.Career.EquipmentStatService.GetEquipmentStats(state).injuryProtect;
        float strengthFrac  = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength)
                              / (float)AthleteXPService.MaxStatLevel;
        
        // pparLevel (1-5): up to +10% protection; aceLevel (1-5): up to +5% protection
        float pparProtect   = Mathf.Clamp((state.pparLevel - 1) * 0.025f, 0f, 0.10f);
        float aceProtect    = Mathf.Clamp((state.aceLevel - 1) * 0.0125f, 0f, 0.05f);
        
        float totalProtect  = Mathf.Clamp01(equipProtect + strengthFrac * 0.12f + pparProtect + aceProtect);
        int rawRiskDelta  = Mathf.Max(0, loadShift / 4);
        int riskDelta     = Mathf.Max(0, rawRiskDelta - Mathf.RoundToInt(totalProtect * rawRiskDelta));
        state.injuryRisk = Mathf.Clamp(state.injuryRisk + riskDelta, 0, 100);
        state.injuryStatus = DetermineInjuryStatus(state.injuryRisk, state.energy);
        RaceProgressionService.ApplyMetaProgression(state);
    }

    /// <summary>
    /// Returns one of the five canonical injury grades:
    ///   healthy | minor | moderate | major | career_threatening
    /// Thresholds mirror WeeklyProgressionService and AppLifecycleManager.
    /// </summary>
    public static string DetermineInjuryStatus(int injuryRisk, int energy)
    {
        // Five canonical grades — must match WeeklyProgressionService.AdvanceInjuryHealing
        // and SaveMigrationService.Validate.
        if (injuryRisk >= 95 || energy <= 3)
        {
            return "career_threatening";
        }
        if (injuryRisk >= 85 || energy <= 8)
        {
            return "major";
        }
        if (injuryRisk >= 60 || energy <= 18)
        {
            return "moderate";
        }
        if (injuryRisk >= 30 || energy <= 35)
        {
            return "minor";
        }

        return "healthy";
    }

    public static void RecordRaceHistory(
        WorldGameState state, string meetId, string round, string eventName,
        int laneAssignment, float finishTime, bool windLegal, bool personalBest,
        int place = 1, int fansGained = 0, int coinsGained = 0,
        int xpGained = 0, int rankingPoints = 0)
    {
        if (state == null) return;

        state.raceHistoryV2 ??= new List<WorldRaceHistoryEntry>();
        state.raceHistoryV2.Insert(0, new WorldRaceHistoryEntry
        {
            meetId         = meetId,
            round          = round,
            eventName      = eventName,
            laneAssignment = laneAssignment,
            finishTime     = finishTime,
            windLegal      = windLegal,
            personalBest   = personalBest,
            season         = state.season,
            week           = state.seasonWeek,
            place          = place,
            fansGained     = fansGained,
            coinsGained    = coinsGained,
            xpGained       = xpGained,
            rankingPoints  = rankingPoints,
            timestampUtcMs = System.DateTimeOffset.UtcNow.ToUnixTimeMilliseconds(),
        });

        while (state.raceHistoryV2.Count > 32)
            state.raceHistoryV2.RemoveAt(state.raceHistoryV2.Count - 1);
    }

    private static void MarkWeekComplete(WorldGameState state, int week)
    {
        for (var i = 0; i < state.seasonCalendar.Count; i++)
        {
            if (state.seasonCalendar[i].week == week)
            {
                state.seasonCalendar[i].completed = true;
                return;
            }
        }
    }

    private static void MarkCalendarRound(WorldGameState state, int week, string round)
    {
        if (state?.seasonCalendar == null)
        {
            return;
        }

        for (var i = 0; i < state.seasonCalendar.Count; i++)
        {
            if (state.seasonCalendar[i].week == week)
            {
                state.seasonCalendar[i].round = round;
                return;
            }
        }
    }

    private static string GetOpeningRound(MeetData meet)
    {
        if (meet == null)
        {
            return "final";
        }

        if (meet.hasHeats)
        {
            return "heat";
        }
        if (meet.hasSemifinals)
        {
            return "semifinal";
        }

        return "final";
    }

    private static List<string> BuildRoundSequence(MeetData meet)
    {
        var rounds = new List<string>();
        if (meet == null)
        {
            rounds.Add("final");
            return rounds;
        }

        if (meet.hasHeats)
        {
            rounds.Add("heat");
        }
        if (meet.hasSemifinals)
        {
            rounds.Add("semifinal");
        }
        if (meet.hasFinal || rounds.Count == 0)
        {
            rounds.Add("final");
        }

        return rounds;
    }

    private static int GetQualificationThreshold(string round, MeetData meet)
    {
        if (string.Equals(round, "heat", StringComparison.OrdinalIgnoreCase))
        {
            // Diamond League and World Championship heats are tighter (top 2 advance)
            bool eliteTier = meet != null &&
                             (string.Equals(meet.tier, "world",   StringComparison.OrdinalIgnoreCase) ||
                              string.Equals(meet.tier, "diamond", StringComparison.OrdinalIgnoreCase));
            return eliteTier ? 2 : 3;
        }
        if (string.Equals(round, "semifinal", StringComparison.OrdinalIgnoreCase))
        {
            return 2;
        }

        return 8;
    }

    private static void ApplyRankingUpdate(WorldGameState state, MeetData meet, int place, bool personalBest, bool windLegal)
    {
        var tierFactor = meet != null ? meet.tier switch
        {
            "diamond"     => 2.40f,
            "world"       => 1.85f,
            "continental" => 1.45f,
            "national"    => 1.20f,
            "regional"    => 1.10f,
            _             => 1f,
        } : 1f;
        var placementFactor = place <= 1 ? 1.25f : place <= 3 ? 0.85f : place <= 5 ? 0.50f : 0.20f;
        var pbFactor = personalBest ? 0.28f : 0f;
        var legalFactor = windLegal ? 0.12f : -0.05f;
        var rankingSwing = Mathf.RoundToInt((18f + state.prestige * 0.6f) * tierFactor * (placementFactor + pbFactor + legalFactor));

        state.nationalRank = Mathf.Max(1, state.nationalRank - rankingSwing);
        state.worldRank = Mathf.Max(1, state.worldRank - Mathf.RoundToInt(rankingSwing * Mathf.Lerp(0.45f, 0.90f, Mathf.Clamp01(tierFactor / 2.40f))));
    }

    private static string FormatRound(string round)
    {
        return round switch
        {
            "heat" => "Heat",
            "semifinal" => "Semifinal",
            "final" => "Final",
            "travel" => "Travel",
            _ => "Training",
        };
    }

    private static string ResolveMeetIdForWeek(WorldGameState state, int week)
    {
        var preferredMeet = DefaultMeetRotation[(week - 1) % DefaultMeetRotation.Length];
        var preferredData = GameDataProvider.FindMeet(preferredMeet);
        if (CanEnterMeet(state, preferredData))
        {
            return preferredMeet;
        }

        if (week >= 11 && CanEnterMeet(state, GameDataProvider.FindMeet("world_championship")))
        {
            return "world_championship";
        }
        if (week >= 9 && CanEnterMeet(state, GameDataProvider.FindMeet("continental_championship")))
        {
            return "continental_championship";
        }
        if (week >= 6 && CanEnterMeet(state, GameDataProvider.FindMeet("national_championship")))
        {
            return "national_championship";
        }

        var catalog = GameDataProvider.Catalog;
        if (catalog?.meets != null)
        {
            MeetData bestEligible = null;
            for (var i = 0; i < catalog.meets.Length; i++)
            {
                var meet = catalog.meets[i];
                if (!CanEnterMeet(state, meet))
                {
                    continue;
                }

                if (bestEligible == null || CompareMeetTier(meet.tier) > CompareMeetTier(bestEligible.tier))
                {
                    bestEligible = meet;
                }
            }

            if (bestEligible != null)
            {
                return bestEligible.meetId;
            }
        }

        return "local_opener";
    }

    private static bool CanEnterMeet(WorldGameState state, MeetData meet)
    {
        if (meet == null || state == null)
        {
            return false;
        }

        return state.prestige >= meet.entryPrestigeRequired && state.fans >= meet.entryFansRequired;
    }

    private static int CompareMeetTier(string tier)
    {
        return tier switch
        {
            "diamond"     => 6,
            "world"       => 5,
            "continental" => 4,
            "national"    => 3,
            "regional"    => 2,
            _             => 1,   // local and unknown
        };
    }
}
