using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// Injury and recovery management system with staged recovery phases,
    /// physio minigame model, comeback performance curves, and risk forecasting.
    ///
    /// Recovery phases:
    ///   Acute      → immediate post-injury; max debuff; rest only
    ///   Subacute   → inflammation subsiding; physio can begin
    ///   Rehab      → functional movement restored; alt training unlocked
    ///   ReturnTrain→ sport-specific training resumes; race blocked
    ///   ReturnRace → cleared to race; residual debuff fades over 3 weeks
    ///
    /// Physio minigame (4 rounds per session):
    ///   Each round presents a treatment window (0.5–2.5s).
    ///   Player taps when the indicator hits the green zone.
    ///   Score 0-4 → recovery effectiveness 0.6×–1.6×.
    ///   Perfect session (4/4) + correct phase = bonus healing.
    /// </summary>
    public class InjuryRecoveryService
    {
        public enum InjurySeverity { None, Minor, Moderate, Major, CareerThreatening }
        public enum InjuryType     { None, Hamstring, Achilles, ShinSplint, StressFracture, Ankle, Hip, Back }
        public enum RecoveryMethod { Rest, Physio, AltTraining, RushReturn }

        public enum RecoveryPhase
        {
            Acute,         // days 0-3 equivalent: rest only, max debuff
            Subacute,      // days 4-14 eq: physio unlocked
            Rehab,         // days 15-28 eq: alt training unlocked, reduced debuff
            ReturnTrain,   // can train but not race
            ReturnRace,    // cleared — residual debuff fading
        }

        // ── Injury State ──────────────────────────────────────────────────────
        [Serializable]
        public class InjuryState
        {
            public InjuryType     type;
            public InjurySeverity severity;
            public int            weeksRemaining;
            public RecoveryMethod method;
            public RecoveryPhase  phase;
            public bool           isRehabComplete;
            public int            phaseWeeksElapsed;  // weeks in current phase
            public int            totalWeeksElapsed;
            public int            comebackBonus;      // post-recovery performance spike (0-100)

            public bool IsInjured => severity != InjurySeverity.None && weeksRemaining > 0;
            public bool CanRace   => phase == RecoveryPhase.ReturnRace || severity == InjurySeverity.None;
            public bool CanTrain  => phase >= RecoveryPhase.ReturnTrain || severity == InjurySeverity.None;
        }

        // ── Configuration ─────────────────────────────────────────────────────
        private static readonly Dictionary<InjurySeverity, int> BaseRecoveryWeeks = new()
        {
            { InjurySeverity.None,               0  },
            { InjurySeverity.Minor,              2  },
            { InjurySeverity.Moderate,           5  },
            { InjurySeverity.Major,             12  },
            { InjurySeverity.CareerThreatening, 26  },
        };

        // Phase transition thresholds (fraction of total recovery elapsed)
        private static readonly Dictionary<RecoveryPhase, float> PhaseStartFraction = new()
        {
            { RecoveryPhase.Acute,        0.00f },
            { RecoveryPhase.Subacute,     0.15f },
            { RecoveryPhase.Rehab,        0.40f },
            { RecoveryPhase.ReturnTrain,  0.70f },
            { RecoveryPhase.ReturnRace,   0.85f },
        };

        private static readonly Dictionary<RecoveryMethod, float> RecoveryMultiplier = new()
        {
            { RecoveryMethod.Rest,        1.0f },
            { RecoveryMethod.Physio,      1.5f },
            { RecoveryMethod.AltTraining, 0.7f },
            { RecoveryMethod.RushReturn,  2.0f },
        };

        private static readonly Dictionary<InjurySeverity, (float speed, float endurance, float reaction)> PerfDebuff = new()
        {
            { InjurySeverity.None,               (1.00f, 1.00f, 0.000f) },
            { InjurySeverity.Minor,              (0.97f, 0.95f, 0.005f) },
            { InjurySeverity.Moderate,           (0.92f, 0.85f, 0.020f) },
            { InjurySeverity.Major,              (0.85f, 0.70f, 0.040f) },
            { InjurySeverity.CareerThreatening,  (0.70f, 0.50f, 0.060f) },
        };

        // ── Injury rolling ─────────────────────────────────────────────────────
        /// <summary>
        /// Roll for injury.
        /// <param name="focusEvent">Optional — biases injury type toward event-specific areas.
        /// Jumpers (LJ/TJ) are more prone to Ankle and Achilles injuries from landing impact.</param>
        /// </summary>
        public static InjuryState RollInjury(float fatigue01, float trainingLoad01, int currentStreak,
                                              System.Random rng, string focusEvent = null)
        {
            float risk = fatigue01 * trainingLoad01 * 0.18f;
            risk += Mathf.Clamp01((currentStreak - 3) * 0.02f);
            risk  = Mathf.Clamp01(risk);

            if (rng.NextDouble() > risk)
                return new InjuryState { severity = InjurySeverity.None };

            double roll = rng.NextDouble();
            InjurySeverity sev = roll < 0.55 ? InjurySeverity.Minor
                               : roll < 0.82 ? InjurySeverity.Moderate
                               : roll < 0.96 ? InjurySeverity.Major
                               : InjurySeverity.CareerThreatening;

            // Event-specific injury type biases (realistic WA/medical literature):
            //   Jump athletes (LJ/TJ): 60% chance of landing/push-off injury (Ankle or Achilles)
            //   Middle distance (800m/1500m): 55% chance of repetitive stress injury (ShinSplint or StressFracture)
            //   All other athletes: random from full pool
            string evN = (focusEvent ?? string.Empty).ToUpperInvariant();
            bool isJumper  = evN == "LJ" || evN == "TJ" || evN == "LONG JUMP" || evN == "TRIPLE JUMP";
            bool isMiddle  = evN == "800M" || evN == "1500M";
            InjuryType injType;
            if (isJumper && rng.NextDouble() < 0.60)
            {
                injType = rng.NextDouble() < 0.55 ? InjuryType.Ankle : InjuryType.Achilles;
            }
            else if (isMiddle && rng.NextDouble() < 0.55)
            {
                // Middle distance athletes: high mileage → shin splints and stress fractures
                injType = rng.NextDouble() < 0.60 ? InjuryType.ShinSplint : InjuryType.StressFracture;
            }
            else
            {
                var types = (InjuryType[])Enum.GetValues(typeof(InjuryType));
                injType = types[rng.Next(1, types.Length)];
            }

            return new InjuryState
            {
                type              = injType,
                severity          = sev,
                weeksRemaining    = BaseRecoveryWeeks[sev],
                method            = RecoveryMethod.Rest,
                phase             = RecoveryPhase.Acute,
                phaseWeeksElapsed = 0,
                totalWeeksElapsed = 0,
                comebackBonus     = 0,
            };
        }

        // ── Recovery advancement ────────────────────────────────────────────────
        /// <summary>
        /// Overload that also records the injury week in CareerStatsService.
        /// Preferred call site when WorldGameState is available.
        /// </summary>
        public static InjuryState AdvanceRecovery(InjuryState state, int physioMinigameScore,
                                                   System.Random rng, WorldGameState worldState)
        {
            float extraMult = 0f;
            if (worldState != null)
            {
                bool hasSolar = worldState.runnerKitKey == "avatar_solar" || worldState.runnerKitKey == "spikes_solar";
                bool hasFrost = worldState.runnerKitKey == "avatar_frost" || worldState.runnerKitKey == "spikes_frost";
                if (!hasSolar || !hasFrost)
                {
                    foreach (var entry in worldState.inventory)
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
                    extraMult = 0.25f;
                }
            }

            var result = AdvanceRecovery(state, physioMinigameScore, rng, extraMult);
            if (result.IsInjured)
                CareerStatsService.RecordInjuryWeek(worldState);
            return result;
        }

        public static InjuryState AdvanceRecovery(InjuryState state, int physioMinigameScore,
                                                   System.Random rng, float extraMultiplier = 0f)
        {
            if (!state.IsInjured) return state;

            float mult = RecoveryMultiplier[state.method] + extraMultiplier;

            // Physio minigame bonus: score 0-4, adds 0-0.5× multiplier
            if (state.method == RecoveryMethod.Physio && physioMinigameScore > 0)
                mult += physioMinigameScore * 0.125f;

            // Rush return: check re-injury
            if (state.method == RecoveryMethod.RushReturn && rng.NextDouble() < 0.30)
            {
                state.weeksRemaining    = BaseRecoveryWeeks[state.severity];
                state.method            = RecoveryMethod.Rest;
                state.phase             = RecoveryPhase.Acute;
                state.phaseWeeksElapsed = 0;
                GameLog.Log($"[Injury] Re-injury! Reset: {state.type} ({state.severity}).");
                return state;
            }

            // Phase restrictions: Physio only available from Subacute onward
            if (state.phase == RecoveryPhase.Acute && state.method == RecoveryMethod.Physio)
                mult = RecoveryMultiplier[RecoveryMethod.Rest];  // physio not effective yet

            float weeksHealed   = 1f * mult;
            state.weeksRemaining = Mathf.Max(0, Mathf.RoundToInt(state.weeksRemaining - weeksHealed));
            state.totalWeeksElapsed++;
            state.phaseWeeksElapsed++;

            // Advance phase
            int fullWeeks    = BaseRecoveryWeeks[state.severity];
            float healFrac   = fullWeeks > 0 ? 1f - (float)state.weeksRemaining / fullWeeks : 1f;
            state.phase      = GetPhaseForProgress(healFrac);

            if (state.weeksRemaining <= 0)
            {
                state.severity        = InjurySeverity.None;
                state.isRehabComplete = true;
                // Comeback bonus: accumulated tension during injury = performance spike
                state.comebackBonus   = Mathf.Min(100, state.totalWeeksElapsed * 8);
                GameLog.Log($"[Injury] Recovery complete: {state.type}. Comeback bonus: {state.comebackBonus}");
            }

            return state;
        }

        private static RecoveryPhase GetPhaseForProgress(float healFrac)
        {
            if (healFrac >= PhaseStartFraction[RecoveryPhase.ReturnRace])  return RecoveryPhase.ReturnRace;
            if (healFrac >= PhaseStartFraction[RecoveryPhase.ReturnTrain]) return RecoveryPhase.ReturnTrain;
            if (healFrac >= PhaseStartFraction[RecoveryPhase.Rehab])       return RecoveryPhase.Rehab;
            if (healFrac >= PhaseStartFraction[RecoveryPhase.Subacute])    return RecoveryPhase.Subacute;
            return RecoveryPhase.Acute;
        }

        // ── Performance debuff with comeback curve ────────────────────────────
        public static (float speedMult, float enduranceMult, float reactionAdd)
            GetPerformanceDebuff(InjuryState state)
        {
            if (!state.IsInjured)
            {
                // Post-recovery comeback bonus: fades over 3 races/sessions
                float bonus = state.comebackBonus / 100f * 0.06f;
                return (1f + bonus, 1f + bonus * 0.5f, 0f);
            }

            var d    = PerfDebuff[state.severity];
            int full = BaseRecoveryWeeks[state.severity];

            // Phase-adjusted debuff: Acute phase applies full debuff, later phases taper
            float phaseMultiplier = state.phase switch
            {
                RecoveryPhase.Acute       => 1.0f,
                RecoveryPhase.Subacute    => 0.85f,
                RecoveryPhase.Rehab       => 0.60f,
                RecoveryPhase.ReturnTrain => 0.35f,
                RecoveryPhase.ReturnRace  => 0.15f,
                _                         => 1.0f,
            };

            float progress = full > 0 ? 1f - (float)state.weeksRemaining / full : 0f;
            float lerp     = Mathf.Pow(progress, 0.5f) * (1f - phaseMultiplier * 0.5f);

            return (
                Mathf.Lerp(d.speed,     1f, lerp),
                Mathf.Lerp(d.endurance, 1f, lerp),
                Mathf.Lerp(d.reaction,  0f, lerp)
            );
        }

        // ── Physio Minigame ────────────────────────────────────────────────────
        /// <summary>
        /// Returns 4 treatment window timestamps for the physio minigame.
        /// Each window has a target time and tolerance based on injury severity.
        /// </summary>
        public static (float[] targets, float[] tolerances) GetPhysioMinigameWindows(InjuryState state)
        {
            // Stricter windows for more severe injuries (requires more precision)
            float baseTolerance = state.severity switch
            {
                InjurySeverity.Minor              => 0.30f,
                InjurySeverity.Moderate           => 0.22f,
                InjurySeverity.Major              => 0.16f,
                InjurySeverity.CareerThreatening  => 0.12f,
                _                                 => 0.28f,
            };

            // Rehab phase has slightly looser windows (body is responding)
            if (state.phase >= RecoveryPhase.Rehab) baseTolerance *= 1.25f;

            float[] targets     = { 1.2f, 2.6f, 4.1f, 5.7f };
            float[] tolerances  = { baseTolerance, baseTolerance * 0.9f, baseTolerance, baseTolerance * 0.95f };

            return (targets, tolerances);
        }

        /// <summary>Evaluate a physio tap. Returns quality 0-1.</summary>
        public static float EvaluatePhysioTap(float tapTime, float target, float tolerance)
            => Mathf.Max(0f, 1f - Mathf.Abs(tapTime - target) / tolerance);

        // ── Risk forecasting ──────────────────────────────────────────────────
        public struct InjuryRiskForecast
        {
            public float  riskPercent;       // 0-100
            public string riskLabel;         // Low / Moderate / High / Critical
            public string primaryWarning;    // e.g. "Training load very high"
            public string recommendation;    // e.g. "Take a recovery day before next session"
        }

        public static InjuryRiskForecast ForecastRisk(WorldGameState state)
        {
            float fatigue    = state.energy < 30 ? 1f - state.energy / 30f : 0f;
            float load       = state.trainingLoad / 100f;
            int   streak     = state.trainingStreak;   // consecutive hard sessions
            bool  isInjured  = !string.Equals(state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase);

            float risk = fatigue * load * 0.18f;
            risk += Mathf.Clamp01((streak - 3) * 0.02f);
            if (isInjured) risk += 0.25f;
            if (state.energy < 20) risk += 0.12f;

            // Strength XP reduces injury risk: higher muscular resilience protects connective tissue.
            // Max reduction: 8% at Strength level 100 (strong base → lower overuse injury probability).
            float strLv = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength);
            float strProtection = strLv / AthleteXPService.MaxStatLevel * 0.08f;
            risk = Mathf.Clamp01(risk - strProtection);

            string label = risk < 0.05f ? "Low" : risk < 0.12f ? "Moderate" : risk < 0.22f ? "High" : "Critical";

            string warning = fatigue > 0.7f ? "Energy critically low — high re-injury risk"
                           : load > 0.8f    ? "Training load very high — accumulated fatigue"
                           : streak > 5     ? $"{streak} consecutive hard sessions — overtraining risk"
                           : isInjured      ? "Existing injury — risk of worsening"
                           : "Within safe training range";

            string reco = risk > 0.20f ? "Take 2 recovery sessions before next hard effort"
                        : risk > 0.12f ? "Schedule a recovery session this week"
                        : risk > 0.05f ? "Monitor load — 1 easy day recommended"
                        : "Continue current training plan";

            return new InjuryRiskForecast
            {
                riskPercent    = risk * 100f,
                riskLabel      = label,
                primaryWarning = warning,
                recommendation = reco,
            };
        }

        // ── Comeback boost decay (call after each race post-recovery) ─────────
        public static InjuryState ConsumeComeback(InjuryState state, int amountPerRace = 15)
        {
            state.comebackBonus = Mathf.Max(0, state.comebackBonus - amountPerRace);
            return state;
        }

        // ── Cost/description helpers ───────────────────────────────────────────
        public static int PhysioCost(InjurySeverity severity) => severity switch
        {
            InjurySeverity.Minor              => 500,
            InjurySeverity.Moderate           => 1_200,
            InjurySeverity.Major              => 3_000,
            InjurySeverity.CareerThreatening  => 8_000,
            _                                 => 0,
        };

        public static string GetPhaseDescription(RecoveryPhase phase) => phase switch
        {
            RecoveryPhase.Acute       => "Acute Phase — rest only. Ice, elevation, anti-inflammatories.",
            RecoveryPhase.Subacute    => "Subacute Phase — gentle physio can begin. No impact activity.",
            RecoveryPhase.Rehab       => "Rehab Phase — progressive loading. Pool running, gym work.",
            RecoveryPhase.ReturnTrain => "Return to Training — sport-specific work. Race clearance pending.",
            RecoveryPhase.ReturnRace  => "Return to Competition — cleared but residual fatigue remains.",
            _                         => "Unknown phase.",
        };

        public static string GetInjuryDescription(InjuryState state)
        {
            if (!state.IsInjured) return "Fully fit";
            string sevStr = state.severity switch
            {
                InjurySeverity.Minor              => "Minor",
                InjurySeverity.Moderate           => "Moderate",
                InjurySeverity.Major              => "Major",
                InjurySeverity.CareerThreatening  => "Career-threatening",
                _                                 => "Unknown",
            };
            return $"{sevStr} {state.type} — {state.weeksRemaining} wk · {state.phase}";
        }

        public static string GetInjuryNarrativeHeadline(InjuryState state)
        {
            return state.severity switch
            {
                InjurySeverity.Minor              => $"Slight {state.type} discomfort — a short rest needed.",
                InjurySeverity.Moderate           => $"Doctors confirm a {state.type} strain. Several weeks off.",
                InjurySeverity.Major              => $"Serious {state.type} injury. Season hanging in the balance.",
                InjurySeverity.CareerThreatening  => $"Career-threatening {state.type} injury. Full operation required.",
                _                                 => "Clean bill of health.",
            };
        }

        public static string GetComebackNarrative(InjuryState state)
        {
            if (state.comebackBonus <= 0) return string.Empty;
            return state.comebackBonus > 60
                ? "Comeback form: sharper than ever. The layoff made you hungrier."
                : "Comeback form: building back. Each session is a step toward full strength.";
        }
    }
}
