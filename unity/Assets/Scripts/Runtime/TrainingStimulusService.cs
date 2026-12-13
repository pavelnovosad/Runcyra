using System.Collections.Generic;
using System.Text;
using UnityEngine;
using RunCyra;

/// <summary>
/// Converts the player's <b>real-world</b> fitness activity (synced from the Flutter app as
/// kilometres run and calories burned) into in-game athlete development.
///
/// <para>This is the signature "your real training trains your athlete" loop. It deliberately
/// reuses the existing progression systems rather than inventing a parallel one:</para>
/// <list type="bullet">
///   <item>Distance + intensity are classified into a <see cref="AthleteXPService"/> training
///   type (tempo run → endurance, intervals → speed, mixed → race simulation) and granted as
///   training XP, so the same stat-distribution and level curve as in-game training applies.</item>
///   <item>A sports-science-flavoured <b>load model</b> sits on top: training within a
///   sustainable weekly volume yields a small supercompensation form boost; exceeding it
///   (over-reaching) raises injury risk and dents form and energy.</item>
/// </list>
///
/// <para>Determinism &amp; anti-abuse:</para>
/// <list type="bullet">
///   <item>Only the <i>new</i> kilometres since the last sync are processed
///   (<see cref="WorldGameState.trainingProcessedWeeklyKm"/>), so polling the bridge repeatedly
///   in one week cannot farm XP. The week rollover (weekly total dropping) resets the marker.</item>
///   <item>The caller only invokes this after the sync signature has been verified, so spoofed
///   distances can't drive progression.</item>
///   <item>Pure, side-effect-only-on-<paramref name="state"/> logic → fully unit-testable.</item>
/// </list>
/// </summary>
public static class TrainingStimulusService
{
    // ── Tuning constants (documented so balance changes are a one-line edit) ────────────────

    // Below this much new distance we treat the sync as "nothing meaningful happened".
    private const float MinProcessableKm = 0.25f;

    // Intensity is derived from calories-per-km. ~55 kcal/km is an easy jog, ~105+ is hard
    // interval/tempo effort. We map that band to 0..1.
    private const float EasyKcalPerKm = 55f;
    private const float HardKcalPerKm = 105f;
    private const float AssumedKcalPerKm = 70f; // used when calorie data is missing

    // One "session" worth of XP corresponds to this much distance; the volume multiplier scales
    // the granted XP and is clamped so a single enormous sync can't spike a stat.
    private const float KmPerSession = 8f;
    private const float MinVolumeMult = 0.5f;
    private const float MaxVolumeMult = 4.0f;

    // Sustainable weekly volume = base + recovery/endurance contribution. Above it the athlete
    // is over-reaching.
    private const float BaseSustainableKm = 25f;
    private const float RecoveryKmPerPoint = 0.40f;
    private const float EnduranceKmPerPoint = 0.25f;

    /// <summary>Outcome of processing real-world training — surfaced to the UI / bridge.</summary>
    public struct Result
    {
        public bool applied;            // false when there was nothing new to process
        public float processedKm;       // new real-world km converted this call
        public float intensity01;       // 0 (easy) .. 1 (hard)
        public string trainingType;     // AthleteXPService training type used
        public int xpAwarded;
        public bool overReached;        // weekly volume exceeded the sustainable limit
        public int formDelta;
        public int injuryRiskDelta;
        public int energyDelta;
        public List<(AthleteXPService.Stat stat, int newLevel)> levelUps;
        public string summary;          // human-readable, e.g. for a toast in the app
    }

    private static Result Empty => new Result
    {
        applied = false,
        trainingType = string.Empty,
        levelUps = new List<(AthleteXPService.Stat, int)>(),
        summary = string.Empty,
    };

    /// <summary>
    /// Applies any new real-world distance recorded on <paramref name="state"/> as athlete
    /// progression. Idempotent within a week. Returns a <see cref="Result"/> describing what
    /// changed (or <c>applied == false</c> when there was nothing new).
    /// </summary>
    public static Result ApplyRealWorldTraining(WorldGameState state)
    {
        if (state == null)
        {
            return Empty;
        }

        // 1. How much genuinely-new distance is there since we last processed?
        float weekTotal = Mathf.Max(0f, state.weeklyAccumulatedKm);
        float processedBaseline = state.trainingProcessedWeeklyKm;
        if (weekTotal < processedBaseline)
        {
            // Weekly counter dropped → a new training week began on the app side. Start fresh.
            processedBaseline = 0f;
        }

        float newKm = weekTotal - processedBaseline;
        if (newKm < MinProcessableKm)
        {
            // Nothing actionable, but still re-sync the marker (handles a week rollover with no run).
            state.trainingProcessedWeeklyKm = weekTotal;
            return Empty;
        }

        // 2. Effort/intensity from calories-per-km of today's activity.
        float intensity01 = EstimateIntensity(state.todayCalories, state.todayDistanceKm);

        // 3. Classify into an existing training type so stat distribution is consistent with
        //    in-game training (intervals build speed, tempo builds endurance, etc.).
        string trainingType = ClassifyTraining(newKm, intensity01);

        // 4. Grant XP scaled by how much distance was covered.
        float volumeMult = Mathf.Clamp(newKm / KmPerSession, MinVolumeMult, MaxVolumeMult);

        var before = SnapshotLevels(state);
        int xpAwarded = AthleteXPService.ApplyTrainingXP(state, trainingType, intensity01, volumeMult);
        var levelUps = DiffLevelUps(state, before);

        // 5. Load model: supercompensation vs over-reaching.
        var result = new Result
        {
            applied = true,
            processedKm = newKm,
            intensity01 = intensity01,
            trainingType = trainingType,
            xpAwarded = xpAwarded,
            levelUps = levelUps,
        };
        ApplyLoadModel(state, weekTotal, ref result);

        // 6. Streak + visible training-load gauge, then recompute the injury grade.
        state.trainingStreak = Mathf.Clamp(state.trainingStreak + 1, 0, 999);
        float sustainable = SustainableWeeklyKm(state);
        state.trainingLoad = Mathf.Clamp(Mathf.RoundToInt(weekTotal / Mathf.Max(1f, sustainable) * 50f), 0, 100);
        state.injuryStatus = CareerProgressionService.DetermineInjuryStatus(state.injuryRisk, state.energy);

        // 7. Mark this distance consumed so we never reward it twice.
        state.trainingProcessedWeeklyKm = weekTotal;

        result.summary = BuildSummary(result);
        GameLog.Log($"[TrainingStimulus] {result.summary}");
        return result;
    }

    // ── Helpers ─────────────────────────────────────────────────────────────────────────────

    private static float EstimateIntensity(float todayCalories, float todayDistanceKm)
    {
        float kcalPerKm = todayDistanceKm > 0.1f && todayCalories > 0f
            ? todayCalories / todayDistanceKm
            : AssumedKcalPerKm;
        return Mathf.Clamp01((kcalPerKm - EasyKcalPerKm) / (HardKcalPerKm - EasyKcalPerKm));
    }

    private static string ClassifyTraining(float newKm, float intensity01)
    {
        if (intensity01 >= 0.66f)
        {
            return "speed";       // short, hard effort → sprint-interval stimulus
        }
        if (intensity01 <= 0.33f && newKm >= 6f)
        {
            return "endurance";   // long, easy distance → tempo/aerobic stimulus
        }
        return "race_sim";        // mixed effort → balanced multi-stat stimulus
    }

    private static float SustainableWeeklyKm(WorldGameState state)
    {
        return BaseSustainableKm
               + state.recovery * RecoveryKmPerPoint
               + state.endurance * EnduranceKmPerPoint;
    }

    private static void ApplyLoadModel(WorldGameState state, float weekTotal, ref Result result)
    {
        float sustainable = SustainableWeeklyKm(state);
        if (weekTotal > sustainable)
        {
            // Over-reaching: accumulate injury risk, shed a little form and energy.
            float overload = weekTotal - sustainable;
            int riskAdd = Mathf.Clamp(Mathf.RoundToInt(overload * 0.25f), 1, 15);
            int formPenalty = Mathf.Clamp(Mathf.RoundToInt(overload * 0.15f), 0, 8);
            int energyCost = Mathf.Clamp(Mathf.RoundToInt(overload * 0.10f), 0, 6);

            int newRisk = Mathf.Clamp(state.injuryRisk + riskAdd, 0, 100);
            int newForm = Mathf.Clamp(state.form - formPenalty, 0, 100);
            int newEnergy = Mathf.Clamp(state.energy - energyCost, 0, 100);

            result.injuryRiskDelta = newRisk - state.injuryRisk;
            result.formDelta = newForm - state.form;
            result.energyDelta = newEnergy - state.energy;
            result.overReached = true;

            state.injuryRisk = newRisk;
            state.form = newForm;
            state.energy = newEnergy;
        }
        else
        {
            // Healthy stimulus → modest supercompensation form gain (stronger for quality work).
            int formBoost = result.intensity01 >= 0.33f ? 2 : 1;
            int newForm = Mathf.Clamp(state.form + formBoost, 0, 100);
            result.formDelta = newForm - state.form;
            result.overReached = false;
            state.form = newForm;
        }
    }

    private static int[] SnapshotLevels(WorldGameState state)
    {
        var before = new int[AthleteXPService.StatsCount];
        for (int i = 0; i < AthleteXPService.StatsCount; i++)
        {
            before[i] = AthleteXPService.CurrentStatLevel(state, (AthleteXPService.Stat)i);
        }
        return before;
    }

    private static List<(AthleteXPService.Stat, int)> DiffLevelUps(WorldGameState state, int[] before)
    {
        var ups = new List<(AthleteXPService.Stat, int)>();
        for (int i = 0; i < AthleteXPService.StatsCount; i++)
        {
            int after = AthleteXPService.CurrentStatLevel(state, (AthleteXPService.Stat)i);
            if (after > before[i])
            {
                ups.Add(((AthleteXPService.Stat)i, after));
            }
        }
        return ups;
    }

    private static string BuildSummary(Result r)
    {
        var sb = new StringBuilder();
        sb.Append($"{r.processedKm:F1} km ({r.trainingType}, intensity {r.intensity01:P0}) → +{r.xpAwarded} XP");
        if (r.levelUps != null && r.levelUps.Count > 0)
        {
            sb.Append(" | level up:");
            foreach (var (stat, lvl) in r.levelUps)
            {
                sb.Append($" {stat} {lvl}");
            }
        }
        if (r.overReached)
        {
            sb.Append($" | OVER-REACHED form {r.formDelta}, injury risk +{r.injuryRiskDelta}");
        }
        else if (r.formDelta != 0)
        {
            sb.Append($" | form +{r.formDelta}");
        }
        return sb.ToString();
    }
}
