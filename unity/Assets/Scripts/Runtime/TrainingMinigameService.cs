using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Training session system with sport-specific minigame mechanics per training type.
///
/// Each training type has a distinct minigame:
///   SprintIntervals  → Rhythm tapping: hit each stride beat at peak velocity
///   TempoRun         → Pacing gauge: hold a moving needle in the green zone for 4 gates
///   WeightsGym       → Hold-and-release: press and hold at optimal range, release on peak
///   TechniqueDrills  → Sequence memory: repeat the correct drill pattern (A/B drills)
///   RecoverySession  → Breathing rhythm: slow, deep taps synced to recovery cadence
///   RaceSimulation   → Full composite: combines rhythm + pacing + reaction
///
/// Score 0-4 per session → gains scale 0.5×–1.5×.
/// Minigame difficulty adapts to athlete stats and fatigue.
/// </summary>
public static class TrainingMinigameService
{
    public enum TrainingType
    {
        SprintIntervals,
        TempoRun,
        WeightsGym,
        TechniqueDrills,
        RecoverySession,
        RaceSimulation,
        JumpDrills,       // Long Jump / Triple Jump specific: approach rhythm + board/takeoff precision
    }

    // ── Minigame descriptor ───────────────────────────────────────────────────
    public struct MinigameDescriptor
    {
        public string  mechanic;       // "rhythm" | "pacing" | "hold" | "sequence" | "breathing" | "composite"
        public string  instructionText;
        public float   bpm;            // base beat frequency for timing games
        public int     rounds;         // number of scoring windows
        public float   perfectTolerance; // seconds of tolerance for perfect hit
        public float   goodTolerance;    // seconds for "good" hit
        public int[]   sequencePattern; // for TechniqueDrills: correct tap sequence indices
        public float   holdMin;          // for WeightsGym: min hold duration
        public float   holdMax;          // for WeightsGym: max hold duration for perfect
    }

    public struct TrainingSessionConfig
    {
        public TrainingType type;
        public string       displayName;
        public string       description;
        public int          energyCost;
        public int          moraleCost;
        public int          trainingLoadDelta;
        public int          coinCost;
        public float        injuryRiskBase;
        public int          baseXP;
    }

    public struct TrainingOutcome
    {
        public TrainingType type;
        public int          miniGameScore;
        public float        effectivenessMultiplier;
        public int          xpGained;
        public bool         injuryOccurred;
        public string       injuryType;
        public int          energyAfter;
        public int          moraleAfter;
        public int          trainingLoadAfter;
        public string       coachFeedback;
        public string       personalHighlight; // narrative moment if score=4
    }

    // ── Catalog ───────────────────────────────────────────────────────────────
    private static readonly Dictionary<TrainingType, TrainingSessionConfig> Catalog = new()
    {
        [TrainingType.SprintIntervals] = new TrainingSessionConfig
        {
            type = TrainingType.SprintIntervals,
            displayName   = "Sprint Intervals",
            description   = "High-intensity 30m × 10 repeats on the track. Peak speed stimulus.",
            energyCost    = 25, moraleCost = 5, trainingLoadDelta = 12, coinCost = 0,
            injuryRiskBase= 0.04f, baseXP = 90,
        },
        [TrainingType.TempoRun] = new TrainingSessionConfig
        {
            type = TrainingType.TempoRun,
            displayName   = "Tempo Run",
            description   = "30-minute aerobic run at 75% effort. Builds race endurance.",
            energyCost    = 18, moraleCost = 3, trainingLoadDelta = 8, coinCost = 0,
            injuryRiskBase= 0.02f, baseXP = 70,
        },
        [TrainingType.WeightsGym] = new TrainingSessionConfig
        {
            type = TrainingType.WeightsGym,
            displayName   = "Weights & Gym",
            description   = "Lower body compound lifts (squats, power cleans, deadlifts).",
            energyCost    = 20, moraleCost = 2, trainingLoadDelta = 10, coinCost = 0,
            injuryRiskBase= 0.03f, baseXP = 65,
        },
        [TrainingType.TechniqueDrills] = new TrainingSessionConfig
        {
            type = TrainingType.TechniqueDrills,
            displayName   = "Technique Drills",
            description   = "A/B drills, wicket runs, block starts with coach feedback.",
            energyCost    = 15, moraleCost = -5, trainingLoadDelta = 6, coinCost = 0,
            injuryRiskBase= 0.01f, baseXP = 85,
        },
        [TrainingType.RecoverySession] = new TrainingSessionConfig
        {
            type = TrainingType.RecoverySession,
            displayName   = "Recovery & Physio",
            description   = "Ice bath, massage, mobility work. Reduces injury risk.",
            energyCost    = -20, moraleCost = -10, trainingLoadDelta = -8, coinCost = 150,
            injuryRiskBase= -0.05f, baseXP = 30,
        },
        [TrainingType.RaceSimulation] = new TrainingSessionConfig
        {
            type = TrainingType.RaceSimulation,
            displayName   = "Race Simulation",
            description   = "Full race effort with video analysis. Balanced gains across all stats.",
            energyCost    = 30, moraleCost = 8, trainingLoadDelta = 15, coinCost = 0,
            injuryRiskBase= 0.05f, baseXP = 100,
        },
        [TrainingType.JumpDrills] = new TrainingSessionConfig
        {
            type = TrainingType.JumpDrills,
            displayName   = "Jump Drills",
            description   = "Approach rhythm, board precision, and phase technique drills for Long Jump / Triple Jump.",
            energyCost    = 20, moraleCost = 3, trainingLoadDelta = 9, coinCost = 0,
            injuryRiskBase= 0.03f, baseXP = 95,
        },
    };

    public static IReadOnlyDictionary<TrainingType, TrainingSessionConfig> GetCatalog() => Catalog;

    // ── Minigame descriptors ───────────────────────────────────────────────────
    /// <summary>
    /// Returns the minigame descriptor for this training type.
    /// Difficulty scales with athlete stats and fatigue.
    /// </summary>
    public static MinigameDescriptor GetMinigameDescriptor(TrainingType type, WorldGameState state)
    {
        // Use XP-based stat levels (0–20 scale) normalised to 0–1.
        // Falls back to 0.5 when state is unavailable (e.g. unit tests).
        float maxLv       = Mathf.Max(1f, AthleteXPService.MaxStatLevel);
        float speedNorm   = state != null
            ? AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed) / maxLv
            : 0.5f;
        float techNorm    = state != null
            ? AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique) / maxLv
            : 0.5f;
        float fatigueNorm = state != null ? 1f - Mathf.Clamp01(state.energy / 100f) : 0f;

        // Higher stats → tighter windows (skilled athlete is expected to be more precise)
        float skillDiff   = Mathf.Lerp(0f, 0.35f, (speedNorm + techNorm) * 0.5f);
        // Fatigue loosens windows slightly (body can't perform as precisely)
        float fatigueMod  = fatigueNorm * 0.08f;

        return type switch
        {
            TrainingType.SprintIntervals => new MinigameDescriptor
            {
                mechanic        = "rhythm",
                instructionText = "Tap each stride at peak velocity — hit the beat at maximum speed.",
                bpm             = 180f,
                rounds          = 4,
                perfectTolerance= Mathf.Max(0.04f, 0.10f - skillDiff + fatigueMod),
                goodTolerance   = Mathf.Max(0.08f, 0.20f - skillDiff + fatigueMod),
            },

            TrainingType.TempoRun => new MinigameDescriptor
            {
                mechanic        = "pacing",
                instructionText = "Keep your pace gauge in the green zone through all 4 checkpoints.",
                bpm             = 158f,
                rounds          = 4,
                perfectTolerance= Mathf.Max(0.08f, 0.18f - skillDiff * 0.5f + fatigueMod),
                goodTolerance   = Mathf.Max(0.15f, 0.35f - skillDiff * 0.5f + fatigueMod),
            },

            TrainingType.WeightsGym => new MinigameDescriptor
            {
                mechanic        = "hold",
                instructionText = "Press and hold through the lift — release at peak contraction (green zone).",
                bpm             = 72f,
                rounds          = 4,
                perfectTolerance= Mathf.Max(0.06f, 0.14f - skillDiff * 0.4f + fatigueMod),
                goodTolerance   = Mathf.Max(0.12f, 0.28f - skillDiff * 0.4f + fatigueMod),
                holdMin         = 0.55f,
                holdMax         = 0.90f,
            },

            TrainingType.TechniqueDrills => new MinigameDescriptor
            {
                mechanic        = "sequence",
                instructionText = "Repeat the drill pattern shown — A-skip, B-skip, high-knees. Watch and mirror.",
                bpm             = 140f,
                rounds          = 4,
                perfectTolerance= Mathf.Max(0.05f, 0.12f - skillDiff * 0.6f + fatigueMod),
                goodTolerance   = Mathf.Max(0.10f, 0.24f - skillDiff * 0.6f + fatigueMod),
                sequencePattern = GenerateDrillSequence(state),
            },

            TrainingType.RecoverySession => new MinigameDescriptor
            {
                mechanic        = "breathing",
                instructionText = "Breathe with the rhythm — slow, deep, controlled. Tap with each exhale.",
                bpm             = 12f,   // very slow: ~1 breath per 5 seconds
                rounds          = 4,
                perfectTolerance= 0.40f, // very generous — recovery should be stress-free
                goodTolerance   = 0.70f,
            },

            TrainingType.RaceSimulation => new MinigameDescriptor
            {
                mechanic        = "composite",
                instructionText = "Full race simulation: react to the gun, find rhythm, manage the finish.",
                bpm             = 176f,
                rounds          = 4,
                perfectTolerance= Mathf.Max(0.045f, 0.09f - skillDiff + fatigueMod),
                goodTolerance   = Mathf.Max(0.09f, 0.18f - skillDiff + fatigueMod),
            },

            TrainingType.JumpDrills => new MinigameDescriptor
            {
                // Approach rhythm at 175 BPM (same as TripleJumpDisciplineService) with a
                // precision board-hit round at the end. Speed stat drives difficulty.
                mechanic        = "sequence",
                instructionText = "Run-up rhythm (175 BPM) → precise board hit → hold flight posture.",
                bpm             = 175f,
                rounds          = 5,    // 4 approach taps + 1 precision board hit
                perfectTolerance= Mathf.Max(0.030f, 0.065f - skillDiff + fatigueMod),
                goodTolerance   = Mathf.Max(0.060f, 0.130f - skillDiff + fatigueMod),
                sequencePattern = new int[] { 0, 0, 0, 0, 1 },  // 0=approach tap, 1=board tap
            },

            _ => new MinigameDescriptor
            {
                mechanic        = "rhythm",
                instructionText = "Tap in time with the beat.",
                bpm             = 150f,
                rounds          = 4,
                perfectTolerance= 0.12f,
                goodTolerance   = 0.22f,
            },
        };
    }

    private static int[] GenerateDrillSequence(WorldGameState state)
    {
        // Sequence length scales with XP-based technique level (harder drills for advanced athletes).
        // Level ≥ 50 out of 100 = extended 5-element sequence; below that = standard 4.
        int len = state != null && AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique) >= 50 ? 5 : 4;
        var rng = new System.Random(state != null ? state.seasonWeek * 17 : 0);
        var seq = new int[len];
        for (int i = 0; i < len; i++) seq[i] = rng.Next(0, 4);  // 4 drill types: A-skip / B-skip / high-knee / butt-kick
        return seq;
    }

    // ── Availability check ─────────────────────────────────────────────────────
    public static bool CanAfford(WorldGameState state, TrainingType type)
    {
        var cfg = Catalog[type];
        return state.coins >= cfg.coinCost && state.energy > 10;
    }

    public static List<string> GetBlockReasons(WorldGameState state, TrainingType type)
    {
        var reasons = new List<string>();
        var cfg = Catalog[type];
        if (state.coins < cfg.coinCost) reasons.Add($"Need {cfg.coinCost} coins");
        if (state.energy <= 10)         reasons.Add("Too fatigued to train");
        if (!string.Equals(state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase) && type != TrainingType.RecoverySession)
            reasons.Add("Injured — only Recovery sessions allowed");
        return reasons;
    }

    // ── Session outcome ────────────────────────────────────────────────────────
    public static TrainingOutcome ResolveOutcome(WorldGameState state, TrainingType type,
        int miniGameScore, float equipXPMult = 1f, System.Random rng = null)
    {
        rng ??= new System.Random();
        var cfg = Catalog[type];

        // 0-4 taps → 0.5× to 1.5× effectiveness
        float eff = 0.5f + miniGameScore * 0.25f;

        // State modifiers
        float energyMod = state.energy < 30 ? 0.5f : state.energy < 50 ? 0.75f : 1f;
        float moraleMod = state.morale  < 30 ? 0.7f : 1f;
        if (!string.Equals(state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase)) eff *= 0.5f;
        eff *= energyMod * moraleMod;

        // XP
        int xp = AthleteXPService.ApplyTrainingXP(state, TypeToTrainingKey(type), eff, equipXPMult);

        // Morale boost for perfect score
        if (miniGameScore == 4) state.morale = Mathf.Min(100, state.morale + 8);

        // Costs
        int energyCostVal = cfg.energyCost;
        int moraleCostVal = cfg.moraleCost;
        int trainingLoadDeltaVal = cfg.trainingLoadDelta;

        if (type == TrainingType.RecoverySession)
        {
            bool hasSolar = state.runnerKitKey == "avatar_solar" || state.runnerKitKey == "spikes_solar";
            bool hasFrost = state.runnerKitKey == "avatar_frost" || state.runnerKitKey == "spikes_frost";
            if (!hasSolar || !hasFrost)
            {
                foreach (var entry in state.inventory)
                {
                    if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                    {
                        var id = entry.itemId.Substring("item_equipped_".Length);
                        if (id == "avatar_solar" || id == "spikes_solar") hasSolar = true;
                        if (id == "avatar_frost" || id == "spikes_frost") hasFrost = true;
                    }
                }
            }

            if (hasSolar || hasFrost)
            {
                if (energyCostVal < 0) energyCostVal = Mathf.RoundToInt(energyCostVal * 1.30f);
                if (moraleCostVal < 0) moraleCostVal = Mathf.RoundToInt(moraleCostVal * 1.30f);
                if (trainingLoadDeltaVal < 0) trainingLoadDeltaVal = Mathf.RoundToInt(trainingLoadDeltaVal * 1.30f);
            }
        }

        state.energy       = Mathf.Clamp(state.energy       - energyCostVal,       0, 100);
        state.morale       = Mathf.Clamp(state.morale       - moraleCostVal,       0, 100);
        state.trainingLoad = Mathf.Clamp(state.trainingLoad + trainingLoadDeltaVal, 0, 100);
        state.coins        = Mathf.Max(0, state.coins - cfg.coinCost);

        // Injury roll
        bool injured  = false;
        string injType= "";
        float injRisk = cfg.injuryRiskBase;
        if (state.trainingLoad > 80) injRisk += 0.10f;
        if (state.energy < 20)       injRisk += 0.08f;

        if (injRisk > 0 && (float)rng.NextDouble() < injRisk)
        {
            injured  = true;
            injType  = PickInjuryType(type, rng, state);
            double sevRoll  = rng.NextDouble();
            bool   critical = state.trainingLoad > 80 && state.energy < 20;
            string injGrade = (critical && sevRoll < 0.10) ? "major"
                           : (sevRoll < 0.25)             ? "moderate"
                           : "minor";
            state.injuryStatus = injGrade;
            // Ensure injuryRisk is high enough to survive DetermineInjuryStatus
            // re-evaluation in ApplyMetaProgression, so the grade persists.
            int minRisk = injGrade switch
            {
                "major"    => 86,
                "moderate" => 62,
                _          => 32,  // "minor"
            };
            state.injuryRisk = Mathf.Clamp(Mathf.Max(state.injuryRisk, minRisk), 0, 100);
        }

        return new TrainingOutcome
        {
            type                    = type,
            miniGameScore           = miniGameScore,
            effectivenessMultiplier = eff,
            xpGained                = xp,
            injuryOccurred          = injured,
            injuryType              = injType,
            energyAfter             = state.energy,
            moraleAfter             = state.morale,
            trainingLoadAfter       = state.trainingLoad,
            coachFeedback           = BuildFeedback(type, miniGameScore, eff, injured),
            personalHighlight       = miniGameScore == 4 ? GetPerfectHighlight(type) : string.Empty,
        };
    }

    // ── Beat timestamps (unchanged API) ───────────────────────────────────────
    public static float[] GetBeatTimestamps(TrainingType type)
    {
        var desc     = GetMinigameDescriptor(type, null);
        float interval = 60f / desc.bpm;
        float start  = 1.0f;
        return new[] { start, start + interval, start + interval * 2, start + interval * 3 };
    }

    public static bool EvaluateTap(float tapTime, float beatTime) =>
        Mathf.Abs(tapTime - beatTime) <= 0.15f;

    // ── Helpers ────────────────────────────────────────────────────────────────
    private static string TypeToTrainingKey(TrainingType t) => t switch
    {
        TrainingType.SprintIntervals => "speed",
        TrainingType.TempoRun        => "endurance",
        TrainingType.WeightsGym      => "strength",
        TrainingType.TechniqueDrills => "technique",
        TrainingType.RecoverySession => "recovery",
        TrainingType.RaceSimulation  => "race_sim",
        TrainingType.JumpDrills      => "jump_drills",
        _                            => "speed",
    };

    private static string PickInjuryType(TrainingType type, System.Random rng, WorldGameState state = null)
    {
        // Discipline-biased injury types — middle-distance athletes get more shin/stress injuries
        // from the high running volume; hurdle athletes get more ankle/hip injuries.
        string focEvN = (state?.focusEvent ?? "100m").ToUpperInvariant();
        bool isMiddle  = focEvN == "800M" || focEvN == "1500M";
        bool isHurdle  = focEvN.Contains("HURDLE") || focEvN.Contains("110H") || focEvN.Contains("100H");

        var options = type switch
        {
            TrainingType.SprintIntervals when isMiddle  => new[] { "Shin splints", "Calf", "Stress fracture" },
            TrainingType.SprintIntervals when isHurdle  => new[] { "Hamstring", "Hip flexor" },
            TrainingType.SprintIntervals               => new[] { "Hamstring", "Calf" },
            TrainingType.TempoRun        when isMiddle  => new[] { "Shin splints", "Stress fracture", "Achilles" },
            TrainingType.TempoRun                      => new[] { "Hamstring", "Calf", "Ankle" },
            TrainingType.WeightsGym                    => new[] { "Lower back", "Knee" },
            TrainingType.TechniqueDrills               => new[] { "Ankle", "Hip flexor" },
            TrainingType.JumpDrills                    => new[] { "Ankle", "Achilles", "Knee" },
            _                                          => new[] { "Ankle", "Hamstring", "Knee" },
        };
        return options[rng.Next(options.Length)];
    }

    private static string BuildFeedback(TrainingType type, int score, float eff, bool injured)
    {
        if (injured) return "Careful — you pushed too hard. Rest up and recover properly.";

        return (type, score) switch
        {
            (TrainingType.SprintIntervals, 4) => "Explosive! Your rhythm timing matched peak velocity perfectly. The track owes you nothing today.",
            (TrainingType.SprintIntervals, 3) => "Solid sprint session. Timing was on point for most intervals.",
            (TrainingType.SprintIntervals, _) => "Your sprint rhythm needs tightening. Focus on the drive phase next time.",

            (TrainingType.TempoRun, 4) => "Textbook tempo control. Heart rate stayed perfectly managed throughout.",
            (TrainingType.TempoRun, 3) => "Good pacing discipline. A slight drift at gate 3, but controlled overall.",
            (TrainingType.TempoRun, _) => "Pace fluctuated too much. Aim for consistency — feel the effort, not the watch.",

            (TrainingType.WeightsGym, 4) => "Maximum force production! Perfect bar path and explosive finish. Strength gains incoming.",
            (TrainingType.WeightsGym, 3) => "Strong lifting session. A couple of reps rushed at the top — tighten the finish.",
            (TrainingType.WeightsGym, _) => "Lift technique needs work. Don't rush the concentric phase — control means gains.",

            (TrainingType.TechniqueDrills, 4) => "Immaculate technique. Your A/B drill positions were coach-perfect. Race mechanics translating beautifully.",
            (TrainingType.TechniqueDrills, 3) => "Clean drills with minor breakdowns. The pattern is ingraining — keep it.",
            (TrainingType.TechniqueDrills, _) => "Drill sequence breaking down. Slow it down — perfect slow means perfect fast.",

            (TrainingType.RecoverySession, 4) => "Deep recovery achieved. Heart rate variability looking strong. Body fully ready for the next load.",
            (TrainingType.RecoverySession, 3) => "Good recovery session. Take the evening easy too.",
            (TrainingType.RecoverySession, _) => "Restless recovery. The mind needs to switch off too — breathe slower.",

            (TrainingType.RaceSimulation, 4) => "Race-perfect. You executed every phase — start reaction, drive, max velocity, finish. Print this as your race plan.",
            (TrainingType.RaceSimulation, 3) => "Strong simulation. One phase slightly off, but overall race model is sharp.",
            (TrainingType.RaceSimulation, _) => "Simulation exposed some gaps. Note where your focus dropped and drill that phase specifically.",

            (TrainingType.JumpDrills, 4) => "Board precision was millimetre-perfect. Approach rhythm locked in at 175 BPM. Your phase ratios are looking elite.",
            (TrainingType.JumpDrills, 3) => "Solid approach and clean board contact. The step phase drifted slightly — stay tall through the transition.",
            (TrainingType.JumpDrills, _) => "Board contact was inconsistent. Shorten your penultimate stride and work the 3-step pattern until it's automatic.",

            _ => score switch { 4 => "Perfect execution!", 3 => "Solid session.", 2 => "Decent effort.", 1 => "Patchy session.", _ => "Difficult session." }
        };
    }

    private static string GetPerfectHighlight(TrainingType type) => type switch
    {
        TrainingType.SprintIntervals => "Personal best reaction time registered in interval 3. New stride efficiency record.",
        TrainingType.TempoRun        => "Heart rate sat exactly on threshold for all 4 gates. Aerobic efficiency rating: elite.",
        TrainingType.WeightsGym      => "Bar velocity sensor recorded fastest power clean of your career. Peak force: new personal record.",
        TrainingType.TechniqueDrills => "Coach stopped the session to compliment your B-drill — first time they've done that.",
        TrainingType.RecoverySession => "HRV recovery score: best of the season. Body fully supercompensated.",
        TrainingType.RaceSimulation  => "Video analysis flagged ZERO technical errors. Perfect race model execution.",
        TrainingType.JumpDrills      => "Board contact registered at ±2mm from the optimal point. Coach: 'That's championship-level precision.'",
        _                            => "Outstanding session.",
    };
}
