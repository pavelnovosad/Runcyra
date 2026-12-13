using System.Collections.Generic;
using UnityEngine;

public class RaceProgressionResult
{
    public bool IsPersonalBest;
    public bool WindLegalForRecord = true;
    public float PreviousBest = -1f;
    /// <summary>
    /// Performance metric: finish time in seconds for track events,
    /// or best jump distance in metres for field events (Long Jump / Triple Jump).
    /// Populated by StadiumRaceController.ApplyRaceProgression.
    /// </summary>
    public float FinishTime;
    public int Coins;
    public int Fans;
    public int Prestige;
    public int SeasonScore;
    public bool ChallengeCompleted;
    public int Place = 1;
    /// <summary>Ranking points earned. Populated by StadiumRaceController after ApplyRaceProgression.</summary>
    public int RankingPoints;
    public string Medal = string.Empty;
    public float RivalLeftTime;
    public float RivalRightTime;
    public string CoachTip = string.Empty;
    public string AchievementLabel = string.Empty;
    /// <summary>Total XP gained from the race (all stats combined).</summary>
    public int XpGained;
    /// <summary>Stats that levelled up this race. Populated by StadiumRaceController.</summary>
    public List<(AthleteXPService.Stat stat, int newLevel)> StatLevelUps = new();
    /// <summary>True when this result broke the world record (track or field).</summary>
    public bool IsWorldRecord;
    /// <summary>True if a viral moment occurred (e.g. dramatic comeback, WR). Set by FanGrowthService.</summary>
    public bool ViralMoment;
    /// <summary>Description of the viral moment if any. Set by FanGrowthService.</summary>
    public string ViralReason = string.Empty;
    /// <summary>True when FanGrowthService already applied fan gains to state — prevents double-counting.</summary>
    public bool FansAppliedByService;

    /// <param name="finishTime">Race finish time in seconds, or jump distance in metres for field events.</param>
    /// <param name="isFieldEvent">True for Long Jump / Triple Jump; inverts PB delta direction and uses "m" unit.</param>
    public string Summary(float finishTime, bool isFieldEvent = false)
    {
        // Determine result unit and formatting for the time display.
        bool isMiddleForPB = !isFieldEvent && (finishTime >= 60f || PreviousBest >= 60f);
        string unit = isFieldEvent ? "m" : (isMiddleForPB ? "" : "s");  // no suffix for m:ss format

        // Helper: format a track time correctly for display.
        System.Func<float, string> fmt = t =>
        {
            if (isFieldEvent) return $"{t:0.00}m";
            if (t >= 60f) { int m = UnityEngine.Mathf.FloorToInt(t / 60f); float s = t - m * 60f; return $"{m}:{s:00.00}"; }
            return $"{t:0.00}s";
        };

        string pbLine;
        if (!WindLegalForRecord)
        {
            pbLine = "Wind-aided mark";
        }
        else if (IsPersonalBest)
        {
            if (PreviousBest > 0f)
            {
                // Track: improvement = how much faster (PreviousBest - finishTime > 0).
                // Field: improvement = how much farther (finishTime - PreviousBest > 0).
                float improvement = isFieldEvent ? finishTime - PreviousBest : PreviousBest - finishTime;
                pbLine = $"New PR by {improvement:0.000}s";  // improvement always in seconds
            }
            else
            {
                pbLine = "First official PR";
            }
        }
        else
        {
            pbLine = PreviousBest > 0f ? $"PR {fmt(PreviousBest)}" : "PR not set";
        }

        var challengeLine  = ChallengeCompleted ? $"\nDaily challenge complete | +{SeasonScore} score" : SeasonScore > 0 ? $"\n+{SeasonScore} season score" : string.Empty;
        var achievementLine = string.IsNullOrEmpty(AchievementLabel) ? string.Empty : $"\nAchievement: {AchievementLabel}";
        var placeLine       = Place <= 1 ? "Win" : Place <= 3 ? $"P{Place} podium" : $"P{Place}";
        var medalLine       = string.IsNullOrEmpty(Medal) ? string.Empty : $" | {Medal}";
        var coachLine       = string.IsNullOrEmpty(CoachTip) ? string.Empty : $"\nCoach: {CoachTip}";
        // Rival comparison: field = metres; middle distance = m:ss; sprint = seconds.
        bool isMiddleForRival = !isFieldEvent && (RivalLeftTime >= 60f || RivalRightTime >= 60f);
        string rivalFmt;
        if (isFieldEvent)
            rivalFmt = $"Rivals {RivalLeftTime:0.00}m / {RivalRightTime:0.00}m";
        else if (isMiddleForRival)
        {
            int lm = UnityEngine.Mathf.FloorToInt(RivalLeftTime  / 60f); float ls = RivalLeftTime  - lm * 60f;
            int rm = UnityEngine.Mathf.FloorToInt(RivalRightTime / 60f); float rs = RivalRightTime - rm * 60f;
            rivalFmt = $"Rivals {lm}:{ls:00.00} / {rm}:{rs:00.00}";
        }
        else
            rivalFmt = $"Rivals {RivalLeftTime:00.00}s / {RivalRightTime:00.00}s";
        return $"{placeLine}{medalLine} | {pbLine}\n{rivalFmt}\n+{Coins} coins | +{Fans} fans | +{Prestige} prestige{challengeLine}{achievementLine}{coachLine}";
    }
}

public static class RaceProgressionService
{
    public static RewardTableData RewardTableForMeet(MeetData meet)
    {
        var byTier = GameDataProvider.FindRewardTable(meet != null ? meet.tier : string.Empty);
        return byTier ?? GameDataProvider.DefaultRewardTable();
    }

    public static void ApplyMetaProgression(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        var bestPhase = ResolveCareerPhase(state);
        if (bestPhase != null)
        {
            state.careerPhase = bestPhase.phaseId;
            state.trainingLoad = Mathf.Clamp(state.trainingLoad, 0, Mathf.Max(30, bestPhase.trainingLoadCap));
            state.recovery = Mathf.Clamp(state.recovery + Mathf.Max(0, bestPhase.recoveryBonus / 2), 1, 100);
        }

        var targetStadiumTier = ResolveStadiumTierLevel(state);
        if (targetStadiumTier > state.stadiumTier)
        {
            state.stadiumTier = targetStadiumTier;
        }

        state.injuryStatus = CareerProgressionService.DetermineInjuryStatus(state.injuryRisk, state.energy);
        SponsorContractService.EnsureBestAvailableContract(state);
    }

    public static float ComputeEquipmentTimeBonus(WorldGameState state)
    {
        var catalogBonus = GameDataProvider.ComputeEquipmentTimeBonus(state);
        if (Mathf.Abs(catalogBonus) > 0.0001f)
        {
            return catalogBonus;
        }

        var bonus = 0f;
        if (HasInventory(state, "kit_pro_circuit")) bonus -= 0.06f;
        if (HasInventory(state, "kit_elite_finish")) bonus -= 0.08f;
        if (HasInventory(state, "kit_world_elite")) bonus -= 0.12f;
        if (HasInventory(state, "badge_rhythm_master")) bonus -= 0.04f;
        return Mathf.Clamp(bonus, -0.25f, 0f);
    }

    public static bool HasInventory(WorldGameState state, string itemId)
    {
        if (state?.inventory == null)
        {
            return false;
        }

        for (var i = 0; i < state.inventory.Count; i++)
        {
            if (state.inventory[i].itemId == itemId && state.inventory[i].quantity > 0)
            {
                return true;
            }
        }

        return false;
    }

    public static string MedalForPlace(int place)
    {
        return place switch
        {
            1 => "Gold",
            2 => "Silver",
            3 => "Bronze",
            _ => string.Empty,
        };
    }

    private static CareerPhaseData ResolveCareerPhase(WorldGameState state)
    {
        var catalog = GameDataProvider.Catalog;
        if (catalog?.careerPhases == null || catalog.careerPhases.Length == 0)
        {
            return GameDataProvider.FindCareerPhase(state?.careerPhase);
        }

        CareerPhaseData best = null;
        for (var i = 0; i < catalog.careerPhases.Length; i++)
        {
            var phase = catalog.careerPhases[i];
            if (phase == null)
            {
                continue;
            }

            if ((state?.prestige ?? 0) < phase.minimumPrestige || (state?.racesRun ?? 0) < phase.minimumRaces)
            {
                continue;
            }

            if (best == null ||
                phase.minimumPrestige > best.minimumPrestige ||
                (phase.minimumPrestige == best.minimumPrestige && phase.minimumRaces > best.minimumRaces))
            {
                best = phase;
            }
        }

        return best ?? GameDataProvider.FindCareerPhase(state?.careerPhase);
    }

    private static int ResolveStadiumTierLevel(WorldGameState state)
    {
        var catalog = GameDataProvider.Catalog;
        if (catalog?.stadiumTiers == null || catalog.stadiumTiers.Length == 0)
        {
            return Mathf.Max(1, state?.stadiumTier ?? 1);
        }

        var bestLevel = Mathf.Max(1, state?.stadiumTier ?? 1);
        for (var i = 0; i < catalog.stadiumTiers.Length; i++)
        {
            var tier = catalog.stadiumTiers[i];
            if (tier == null)
            {
                continue;
            }

            if ((state?.prestige ?? 0) < tier.prestigeRequired || (state?.fans ?? 0) < tier.fanRequired)
            {
                continue;
            }

            bestLevel = Mathf.Max(bestLevel, tier.tierLevel);
        }

        return bestLevel;
    }
}
