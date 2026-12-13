using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Smart coach advisor with stat-gap analysis, periodization planning,
/// session prescriptions, fatigue-load management, and adaptation feedback.
///
/// Periodization phases:
///   Base      → high volume, low intensity. Build aerobic and strength foundations.
///   Build     → moderate volume, increasing intensity. Introduce race-specific work.
///   Peak      → low volume, high intensity. Race sharpening, speed work.
///   Taper     → very low volume. Race week. Protect form.
///   Transition → post-season. Active recovery. Reset for next block.
///
/// Session prescription priority:
///   1. Fill the weakest stat gap (vs target for current tier)
///   2. Respect current fatigue / injury status
///   3. Match periodization phase emphasis
///   4. Maintain rhythm with recovery days
/// </summary>
public static class CoachAdvisorService
{
    public enum CoachPersona
    {
        DataNerd,
        Sergeant,
        Zen,
        Cheerleader
    }

    public static CoachPersona GetPersona(WorldGameState state)
    {
        if (state == null || string.IsNullOrEmpty(state.coachPersona))
            return CoachPersona.DataNerd;

        if (Enum.TryParse<CoachPersona>(state.coachPersona, true, out var result))
        {
            return result;
        }
        return CoachPersona.DataNerd;
    }

    public enum PeriodizationPhase
    {
        Base,
        Build,
        Peak,
        Taper,
        Transition,
    }

    public struct CoachSessionPrescription
    {
        public TrainingMinigameService.TrainingType  recommendedType;
        public string                                reasoning;
        public string                                coachQuote;
        public int                                   suggestedDays;      // days until next hard session
        public float                                 expectedGain;       // estimated stat gain %
        public bool                                  isRecoveryRequired;  // must rest first
    }

    public struct WeeklyPlan
    {
        public PeriodizationPhase phase;
        public List<(string day, TrainingMinigameService.TrainingType type, string focus)> sessions;
        public string weeklyGoal;
        public int    volumeScore;   // 0-100
        public int    intensityScore;// 0-100
    }

    public struct AdaptationFeedback
    {
        public string  headline;
        public string  detail;
        public float   progressPercent;   // toward current season goal
        public string  nextMilestone;
        public bool    isOnTrack;
    }

    // ── Stat targets per tier (0-100 scale, what athlete needs to compete) ────
    private static readonly Dictionary<string, int[]> TierStatTargets = new()
    {
        //                        Speed  Accel  Endur  Reac   Tech   Ment   Recov  Str
        ["local"]        = new[] {   45,    45,    40,   40,    40,   40,    45,   40 },
        ["regional"]     = new[] {   55,    55,    52,   48,    50,   48,    55,   50 },
        ["national"]     = new[] {   65,    65,    62,   58,    62,   60,    65,   60 },
        ["continental"]  = new[] {   75,    75,    72,   68,    74,   72,    72,   70 },
        ["world"]        = new[] {   85,    85,    84,   80,    86,   84,    80,   80 },
        ["diamond"]      = new[] {   95,    95,    94,   92,    95,   94,    88,   90 },
    };

    // Stat names matching target array indices
    private static readonly string[] StatNames =
        { "speed", "acceleration", "endurance", "reaction", "technique", "mental", "recovery", "strength" };

    // ── Prescribe next session ─────────────────────────────────────────────────
    public static CoachSessionPrescription PrescribeNextSession(WorldGameState state,
        PeriodizationPhase phase, System.Random rng = null)
    {
        rng ??= new System.Random();
        CoachPersona persona = GetPersona(state);

        // Hard block: must rest
        if (state.energy < 15 || state.trainingLoad > 88)
        {
            switch (persona)
            {
                case CoachPersona.Sergeant:
                    return new CoachSessionPrescription
                    {
                        recommendedType    = TrainingMinigameService.TrainingType.RecoverySession,
                        reasoning          = "You are redlining the engine. Active recovery is mandatory to avoid breaking down.",
                        coachQuote         = "Even the sharpest weapons need polishing. Rest today, soldier.",
                        suggestedDays      = 1,
                        expectedGain       = 0f,
                        isRecoveryRequired = true,
                    };
                case CoachPersona.Zen:
                    return new CoachSessionPrescription
                    {
                        recommendedType    = TrainingMinigameService.TrainingType.RecoverySession,
                        reasoning          = "Your body requests silence. Embrace recovery to restore your inner balance.",
                        coachQuote         = "Stillness is where progress integrates. Walk gently today.",
                        suggestedDays      = 1,
                        expectedGain       = 0f,
                        isRecoveryRequired = true,
                    };
                case CoachPersona.Cheerleader:
                    return new CoachSessionPrescription
                    {
                        recommendedType    = TrainingMinigameService.TrainingType.RecoverySession,
                        reasoning          = "Time out! Your body needs a little self-love. Let's do some active rest and pamper those muscles!",
                        coachQuote         = "Rest is just training in disguise! Treat yourself to some cozy stretching today!",
                        suggestedDays      = 1,
                        expectedGain       = 0f,
                        isRecoveryRequired = true,
                    };
                default:
                    return new CoachSessionPrescription
                    {
                        recommendedType    = TrainingMinigameService.TrainingType.RecoverySession,
                        reasoning          = "Your body is at capacity. A recovery session now protects next week's training.",
                        coachQuote         = "Champions know when to rest. Today's recovery is tomorrow's performance.",
                        suggestedDays      = 1,
                        expectedGain       = 0f,
                        isRecoveryRequired = true,
                    };
            }
        }

        // Injury block
        if (!string.Equals(state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase))
        {
            switch (persona)
            {
                case CoachPersona.Sergeant:
                    return new CoachSessionPrescription
                    {
                        recommendedType    = TrainingMinigameService.TrainingType.RecoverySession,
                        reasoning          = "Injury management protocol. Active recovery, physio, and core work only.",
                        coachQuote         = "An injured soldier is no use to the squad. Follow the rehab plan exactly.",
                        suggestedDays      = 1,
                        expectedGain       = 0f,
                        isRecoveryRequired = true,
                    };
                case CoachPersona.Zen:
                    return new CoachSessionPrescription
                    {
                        recommendedType    = TrainingMinigameService.TrainingType.RecoverySession,
                        reasoning          = "Nurture your healing body. Passive alignment and targeted physical therapy.",
                        coachQuote         = "The fastest way back is the patient way back. Let go of haste.",
                        suggestedDays      = 1,
                        expectedGain       = 0f,
                        isRecoveryRequired = true,
                    };
                case CoachPersona.Cheerleader:
                    return new CoachSessionPrescription
                    {
                        recommendedType    = TrainingMinigameService.TrainingType.RecoverySession,
                        reasoning          = "We are going to nurse you back to 100%! Only light healing movements today.",
                        coachQuote         = "A setback is just a setup for a spectacular comeback! You got this!",
                        suggestedDays      = 1,
                        expectedGain       = 0f,
                        isRecoveryRequired = true,
                    };
                default:
                    return new CoachSessionPrescription
                    {
                        recommendedType    = TrainingMinigameService.TrainingType.RecoverySession,
                        reasoning          = "Active recovery only while managing your injury. Physio and pool work.",
                        coachQuote         = "The fastest way back is the patient way back.",
                        suggestedDays      = 1,
                        expectedGain       = 0f,
                        isRecoveryRequired = true,
                    };
            }
        }

        // Find weakest stat gap vs tier targets
        string tier = SeasonProgressionService.GetCurrentTier(state);
        int[] targets = TierStatTargets.TryGetValue((tier ?? "local").ToLowerInvariant(), out var t) ? t : TierStatTargets["local"];
        int[] currentStats = GetCurrentStats(state);

        int worstGap = -1;
        int worstStatIdx = 0;
        for (int i = 0; i < targets.Length; i++)
        {
            int gap = targets[i] - currentStats[i];
            if (gap > worstGap) { worstGap = gap; worstStatIdx = i; }
        }

        // Map stat to training type
        var (type, reasoning, quote) = PhaseAndStatToTraining(worstStatIdx, phase, state);

        // Customize regular session advice by persona
        switch (persona)
        {
            case CoachPersona.Sergeant:
                reasoning = $"[DISCIPLINE] Your {StatNames[worstStatIdx]} needs work. {reasoning}";
                quote = $"Quit slacking! {quote}";
                break;
            case CoachPersona.Zen:
                reasoning = $"[MINDFUL] Focus gently on your {StatNames[worstStatIdx]}. {reasoning}";
                quote = $"Breathe through the effort. {quote}";
                break;
            case CoachPersona.Cheerleader:
                reasoning = $"[YAY!] Let's supercharge your {StatNames[worstStatIdx]} today! {reasoning}";
                quote = $"Woohoo! You're doing amazing! {quote}";
                break;
        }

        // Compute expected gain from prescription
        float energyFactor = Mathf.InverseLerp(0, 100, state.energy);
        float expectedGain = worstGap * 0.015f * energyFactor;

        int restDays = state.trainingLoad > 70 ? 2 : state.trainingLoad > 50 ? 1 : 0;

        return new CoachSessionPrescription
        {
            recommendedType    = type,
            reasoning          = reasoning,
            coachQuote         = quote,
            suggestedDays      = restDays,
            expectedGain       = expectedGain,
            isRecoveryRequired = false,
        };
    }

    // ── Generate weekly training plan ─────────────────────────────────────────
    public static WeeklyPlan GenerateWeeklyPlan(WorldGameState state, PeriodizationPhase phase,
        bool raceThisWeek)
    {
        var sessions = new List<(string, TrainingMinigameService.TrainingType, string)>();

        // Detect athlete discipline type for plan personalisation.
        string focEvNW   = (state?.focusEvent ?? "100m").ToUpperInvariant();
        bool isJumpW     = focEvNW == "LJ" || focEvNW == "TJ" || focEvNW == "LONG JUMP" || focEvNW == "TRIPLE JUMP";
        bool isMiddleW   = focEvNW == "800M" || focEvNW == "1500M";

        // Technique session variant per discipline
        var techDrills       = isJumpW ? TrainingMinigameService.TrainingType.JumpDrills     : TrainingMinigameService.TrainingType.TechniqueDrills;
        string techDesc      = isJumpW ? "Approach rhythm + board precision drills"          : isMiddleW ? "Running economy drills — cadence, posture" : "A/B drills, acceleration mechanics";
        string techBuildDesc = isJumpW ? "Jump drills — phase technique + run-up rhythm"     : isMiddleW ? "Race pace mechanics — tempo + stride length"  : "Race mechanics + start reaction work";
        string techPeakDesc  = isJumpW ? "Full run-up rehearsal + phase timing"              : isMiddleW ? "Race model rehearsal — pace variations"        : "Race model rehearsal — full run-through";
        string techTaperDesc = isJumpW ? "Light jump drills — board contact only"            : isMiddleW ? "Light stride-outs — feel race pace"            : "Light technical work only — stay sharp";

        // Middle-distance-specific training labels
        const string mdSpeedDesc = "Speed endurance — 600m repeats × 4";
        const string mdSharpDesc = "Race-specific intervals — 400m × 6 @ race pace";
        const string mdFinDesc   = "Finishing kick — 200m × 5 @ 95%";

        switch (phase)
        {
            case PeriodizationPhase.Base:
                sessions.Add(("Monday",    TrainingMinigameService.TrainingType.WeightsGym,       isMiddleW ? "Strength base — squats, core stability" : "Lower body power — squats, power cleans"));
                sessions.Add(("Tuesday",   TrainingMinigameService.TrainingType.TempoRun,          isMiddleW ? "Aerobic base — 40min at 70% effort" : "Aerobic base — 30min at 75% effort"));
                sessions.Add(("Wednesday", techDrills,                                             techDesc));
                sessions.Add(("Thursday",  TrainingMinigameService.TrainingType.RecoverySession,   "Active recovery — pool, mobility"));
                sessions.Add(("Friday",    isMiddleW ? TrainingMinigameService.TrainingType.TempoRun : TrainingMinigameService.TrainingType.SprintIntervals,
                                           isMiddleW ? "Long aerobic run — 50min at conversational pace" : "Short speed — 30m × 8 from blocks"));
                sessions.Add(("Saturday",  TrainingMinigameService.TrainingType.TempoRun,          isMiddleW ? "Fartlek — 30min with effort surges" : "Longer aerobic run — 45min"));
                sessions.Add(("Sunday",    TrainingMinigameService.TrainingType.RecoverySession,   "Full rest or light walk"));
                break;

            case PeriodizationPhase.Build:
                sessions.Add(("Monday",    isMiddleW ? TrainingMinigameService.TrainingType.SprintIntervals : TrainingMinigameService.TrainingType.SprintIntervals,
                                           isMiddleW ? mdSpeedDesc : "Speed endurance — 60m × 6 @ 95%"));
                sessions.Add(("Tuesday",   TrainingMinigameService.TrainingType.WeightsGym,        isMiddleW ? "Leg strength + core — race power base" : "Heavy lower body — max strength day"));
                sessions.Add(("Wednesday", techDrills,                                             techBuildDesc));
                sessions.Add(("Thursday",  TrainingMinigameService.TrainingType.RecoverySession,   "Recovery — ice, massage, stretch"));
                sessions.Add(("Friday",    isMiddleW ? TrainingMinigameService.TrainingType.SprintIntervals : TrainingMinigameService.TrainingType.SprintIntervals,
                                           isMiddleW ? mdSharpDesc : "Flying 30s + block starts"));
                sessions.Add(("Saturday",  raceThisWeek
                    ? TrainingMinigameService.TrainingType.RaceSimulation
                    : TrainingMinigameService.TrainingType.TempoRun,
                    raceThisWeek ? "Race simulation — race pace effort" : isMiddleW ? "Tempo run — 35min at threshold pace" : "Tempo maintenance"));
                sessions.Add(("Sunday",    TrainingMinigameService.TrainingType.RecoverySession,   "Full recovery"));
                break;

            case PeriodizationPhase.Peak:
                sessions.Add(("Monday",    TrainingMinigameService.TrainingType.SprintIntervals,   isMiddleW ? mdFinDesc : "Race-specific speed — 80m × 4 @ 98%"));
                sessions.Add(("Tuesday",   techDrills,                                             techPeakDesc));
                sessions.Add(("Wednesday", TrainingMinigameService.TrainingType.RecoverySession,   "Physio + mental preparation"));
                sessions.Add(("Thursday",  TrainingMinigameService.TrainingType.SprintIntervals,   isMiddleW ? "Race pace pickups — 300m × 3" : "Sharpening — 20m × 6 max effort"));
                sessions.Add(("Friday",    TrainingMinigameService.TrainingType.RecoverySession,   "Active recovery — pre-race prep"));
                sessions.Add(("Saturday",  TrainingMinigameService.TrainingType.RaceSimulation,    "Race day / full simulation"));
                sessions.Add(("Sunday",    TrainingMinigameService.TrainingType.RecoverySession,   "Post-race recovery"));
                break;

            case PeriodizationPhase.Taper:
                sessions.Add(("Monday",    techDrills,                                             techTaperDesc));
                sessions.Add(("Tuesday",   TrainingMinigameService.TrainingType.RecoverySession,   "Physio"));
                sessions.Add(("Wednesday", TrainingMinigameService.TrainingType.SprintIntervals,   isMiddleW ? "Easy strides — 2 × 300m at race feel" : "3 × 30m — feel the speed, nothing more"));
                sessions.Add(("Thursday",  TrainingMinigameService.TrainingType.RecoverySession,   "Rest"));
                sessions.Add(("Friday",    TrainingMinigameService.TrainingType.RecoverySession,   "Pre-race — walk through, mental cues"));
                sessions.Add(("Saturday",  TrainingMinigameService.TrainingType.RaceSimulation,    "RACE DAY"));
                sessions.Add(("Sunday",    TrainingMinigameService.TrainingType.RecoverySession,   "Recovery — celebrate or debrief"));
                break;

            case PeriodizationPhase.Transition:
                sessions.Add(("Monday",    TrainingMinigameService.TrainingType.RecoverySession,   "Active rest — easy jog or bike"));
                sessions.Add(("Wednesday", TrainingMinigameService.TrainingType.WeightsGym,        "Light gym — maintenance only"));
                sessions.Add(("Friday",    TrainingMinigameService.TrainingType.TempoRun,          "Easy run — reflect on the season"));
                break;
        }

        var (vol, intensity) = GetPhaseVolumeIntensity(phase);

        return new WeeklyPlan
        {
            phase          = phase,
            sessions       = sessions,
            weeklyGoal     = GetWeeklyGoal(phase, raceThisWeek),
            volumeScore    = vol,
            intensityScore = intensity,
        };
    }

    // ── Determine current periodization phase ─────────────────────────────────
    public static PeriodizationPhase GetCurrentPhase(WorldGameState state)
    {
        int week = state.seasonWeek;
        if (week <= 0) return PeriodizationPhase.Transition;

        // Derive actual season length from the calendar so local/regional athletes
        // aren't stuck in Base phase all season.
        // Fallback: tier-based typical lengths (local ≈ 7w, regional ≈ 8w, etc.).
        int totalWks = 20; // default
        if (state.seasonCalendar != null && state.seasonCalendar.Count > 0)
        {
            int maxCalWeek = 0;
            foreach (var e in state.seasonCalendar)
                if (e.week > maxCalWeek) maxCalWeek = e.week;
            if (maxCalWeek > 0) totalWks = maxCalWeek + 1; // +1 for a taper week after last event
        }
        else
        {
            // Fallback from tier if calendar is not built yet
            string tier = SeasonProgressionService.GetCurrentTier(state).ToLowerInvariant();
            totalWks = tier switch
            {
                "local"       => 8,
                "regional"    => 9,
                "national"    => 11,
                "continental" => 13,
                "world"       => 17,
                "diamond"     => 17,
                _             => 12,
            };
        }

        float progress = (float)week / totalWks;

        if (progress < 0.30f) return PeriodizationPhase.Base;
        if (progress < 0.60f) return PeriodizationPhase.Build;
        if (progress < 0.80f) return PeriodizationPhase.Peak;
        return PeriodizationPhase.Taper;
    }

    // ── Adaptation feedback ────────────────────────────────────────────────────
    public static AdaptationFeedback GetAdaptationFeedback(WorldGameState state)
    {
        string tier     = SeasonProgressionService.GetCurrentTier(state);
        int[]  targets  = TierStatTargets.TryGetValue((tier ?? "local").ToLowerInvariant(), out var t) ? t : TierStatTargets["local"];
        int[]  current  = GetCurrentStats(state);

        int totalGap  = 0;
        int totalMax  = 0;
        for (int i = 0; i < targets.Length; i++)
        {
            totalGap += Mathf.Max(0, targets[i] - current[i]);
            totalMax += targets[i];
        }

        float progress = totalMax > 0 ? 1f - (float)totalGap / totalMax : 1f;
        bool onTrack   = progress > 0.70f;

        CoachPersona persona = GetPersona(state);
        string headline = "";
        if (onTrack)
        {
            switch (persona)
            {
                case CoachPersona.Sergeant:
                    headline = "Excellent work. We are meeting the expected standards, but don't slack off.";
                    break;
                case CoachPersona.Zen:
                    headline = "Your body is finding perfect alignment with the flow of training.";
                    break;
                case CoachPersona.Cheerleader:
                    headline = "Oh my gosh! You are adapting so beautifully to the workload!";
                    break;
                default:
                    headline = "Strong adaptation — your body is responding to the training load.";
                    break;
            }
        }
        else
        {
            switch (persona)
            {
                case CoachPersona.Sergeant:
                    headline = "Consistency is lacking. We need to push harder to meet our targets.";
                    break;
                case CoachPersona.Zen:
                    headline = "Progress is a quiet path. Step by step, alignment will come.";
                    break;
                case CoachPersona.Cheerleader:
                    headline = "Every single step counts, and you are getting stronger every day!";
                    break;
                default:
                    headline = "Progress is building — consistency will close the remaining gap.";
                    break;
            }
        }

        // Find next milestone stat
        int    nextGap  = int.MaxValue;
        string nextStat = "technique";
        for (int i = 0; i < targets.Length; i++)
        {
            int gap = targets[i] - current[i];
            if (gap > 0 && gap < nextGap) { nextGap = gap; nextStat = StatNames[i]; }
        }

        return new AdaptationFeedback
        {
            headline        = headline,
            detail          = $"Your {nextStat} is closest to the next breakpoint. Focus here next week.",
            progressPercent = progress * 100f,
            nextMilestone   = $"{nextStat.ToUpper()} +{nextGap} pts to {tier} standard",
            isOnTrack       = onTrack,
        };
    }

    public static string GetLoadManagementWarning(WorldGameState state)
    {
        CoachPersona persona = GetPersona(state);
        if (state.trainingLoad > 85 && state.energy < 25)
        {
            switch (persona)
            {
                case CoachPersona.Sergeant:
                    return "CRITICAL DANGER: You are pushing too hard and redlining! Rest immediately. That is an order!";
                case CoachPersona.Zen:
                    return "Your training load is excessive. Sustainable longevity requires immediate stillness and breath.";
                case CoachPersona.Cheerleader:
                    return "Oh no, you're in the red zone! Let's take a cozy break so we can stay safe and happy!";
                default:
                    return "DANGER: You're in the overreaching zone. Rest immediately or injury risk is critical.";
            }
        }
        if (state.trainingLoad > 75)
        {
            switch (persona)
            {
                case CoachPersona.Sergeant:
                    return "High training load. Back off and recover before the next fight.";
                case CoachPersona.Zen:
                    return "A heavy flow of effort. Seek balance before moving forward.";
                case CoachPersona.Cheerleader:
                    return "Wow, you've been working so hard! Let's get some good rest now!";
                default:
                    return "High training load this week. Schedule at least 2 recovery days before next race.";
            }
        }
        if (state.energy < 30)
        {
            switch (persona)
            {
                case CoachPersona.Sergeant:
                    return "Energy is depleted. Focus on recharging immediately.";
                case CoachPersona.Zen:
                    return "Energy is low. Stillness is required to restore the spirit.";
                case CoachPersona.Cheerleader:
                    return "Phew, energy is a bit low! Time for a super fun recharge!";
                default:
                    return "Low energy. Your next session should be recovery-focused.";
            }
        }
        if (state.trainingLoad < 20 && state.energy > 80)
        {
            switch (persona)
            {
                case CoachPersona.Sergeant:
                    return "Undertrained. Step up and put in the work.";
                case CoachPersona.Zen:
                    return "The stream is quiet. Add some movement to find the flow.";
                case CoachPersona.Cheerleader:
                    return "You have so much energy! Let's do another awesome session!";
                default:
                    return "Undertrained this week. Add one more quality session to maintain adaptation.";
            }
        }
        return string.Empty;
    }

    // ── Helpers ───────────────────────────────────────────────────────────────
    private static (TrainingMinigameService.TrainingType type, string reason, string quote)
        PhaseAndStatToTraining(int statIdx, PeriodizationPhase phase, WorldGameState state)
    {
        string statName = StatNames[statIdx];

        // Discipline-specific overrides for training type recommendations.
        string focEvN = (state?.focusEvent ?? "100m").ToUpperInvariant();
        bool isJumpAthlete    = focEvN == "LJ" || focEvN == "TJ" || focEvN == "LONG JUMP" || focEvN == "TRIPLE JUMP";
        bool isMiddleAthlete  = focEvN == "800M" || focEvN == "1500M";

        // Jump athletes: replace speed and technique prescriptions with event-specific Jump Drills.
        if (isJumpAthlete && (statName == "speed" || statName == "technique"))
        {
            return (TrainingMinigameService.TrainingType.JumpDrills,
                "Jump drills build approach speed and board precision simultaneously — the highest ROI session for a jumper.",
                "The runway tells the truth. Your run-up is your race.");
        }

        // Middle-distance athletes: "speed" gap should be addressed with race-pace speed endurance
        // intervals (600m–1000m reps), not pure sprint work with block starts.
        if (isMiddleAthlete && statName == "speed")
        {
            return (TrainingMinigameService.TrainingType.SprintIntervals,
                "Finishing kick speed is your biggest gap. Race-pace reps (600m × 4) will build the lactate tolerance you need.",
                "The bell lap is won in training. Push the final 200m rep past comfortable.");
        }

        // Middle-distance "technique" = running economy + pacing precision, not sprint mechanics.
        if (isMiddleAthlete && statName == "technique")
        {
            return (TrainingMinigameService.TrainingType.TechniqueDrills,
                "Running economy is improvable. Cadence drills and posture work reduce your energy cost per lap.",
                "A relaxed stride at race pace is a skill. Earn it in training.");
        }

        return (statName, phase) switch
        {
            ("speed",        PeriodizationPhase.Base)    => (TrainingMinigameService.TrainingType.SprintIntervals,  $"Speed is your biggest gap vs {SeasonProgressionService.GetCurrentTier(state)} standard. Short sprint volume.", "Speed is built in metres. Count them carefully."),
            ("speed",        _)                           => (TrainingMinigameService.TrainingType.SprintIntervals,  "Your top speed needs work. Flying 30s, block starts, max velocity runs.",  "Faster doesn't happen overnight. Faster happens every session."),
            ("endurance",    _)                           => (TrainingMinigameService.TrainingType.TempoRun,          "Your aerobic base is limiting your race endurance. Tempo run priority.", "The engine determines the ceiling. Build the engine."),
            ("strength",     _)                           => (TrainingMinigameService.TrainingType.WeightsGym,       "Strength deficiency is holding back power output. Gym session needed.", "Power wins races when everything else is equal."),
            ("technique",    _)                           => (TrainingMinigameService.TrainingType.TechniqueDrills,  "Your technique has the most room to grow. Drill work will directly translate to race time.",  "Technical gains are the cheapest speed you'll ever find."),
            ("mental",       _)                           => (TrainingMinigameService.TrainingType.RaceSimulation,   "Your mental game needs conditioning. Race simulation builds composure.", "The race is won in the mind before it's run on the track."),
            _                                             => (TrainingMinigameService.TrainingType.RecoverySession,  "Recovery investment now pays off in session quality next week.", "Recovery is training. Never mistake it for laziness."),
        };
    }

    private static int[] GetCurrentStats(WorldGameState state)
    {
        // Use XP-based stat levels (1–100 scale) so coaching responds to actual training progress.
        // Legacy state.speed/endurance/etc. are frozen after v3 migration and do not reflect XP gains.
        // Indices must match StatNames: Speed, Accel, Endurance, Reaction, Technique, Mental, Recovery, Strength.
        int spLv   = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed);
        int endLv  = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance);
        int strLv  = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength);
        int techLv = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique);
        int menLv  = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.MentalFocus);
        // Acceleration, reaction, and recovery have no direct XP equivalent;
        // approximate from related XP stats so tier-gap logic remains useful.
        int accelLv   = (spLv  + techLv) / 2;  // acceleration = blend of speed + technique
        int reactionLv= (spLv  + menLv)  / 2;  // reaction     = blend of speed + mental
        int recoveryLv= (endLv + menLv)  / 2;  // recovery     = blend of endurance + mental (lifestyle composite)
        return new[]
        {
            spLv, accelLv, endLv, reactionLv, techLv, menLv, recoveryLv, strLv,
        };
    }

    private static (int volume, int intensity) GetPhaseVolumeIntensity(PeriodizationPhase phase) => phase switch
    {
        PeriodizationPhase.Base       => (80, 40),
        PeriodizationPhase.Build      => (70, 65),
        PeriodizationPhase.Peak       => (50, 85),
        PeriodizationPhase.Taper      => (25, 90),
        PeriodizationPhase.Transition => (30, 20),
        _                             => (60, 60),
    };

    private static string GetWeeklyGoal(PeriodizationPhase phase, bool raceThisWeek) => phase switch
    {
        PeriodizationPhase.Base       => "Build aerobic and strength foundation. Volume over intensity.",
        PeriodizationPhase.Build      => raceThisWeek ? "Stay sharp. One quality session, then taper into race day." : "Increase speed endurance and race-specific conditioning.",
        PeriodizationPhase.Peak       => raceThisWeek ? "Protect form. Light sharpening, then execute." : "Race-sharp training. Every session has a specific purpose.",
        PeriodizationPhase.Taper      => "Protect what you've built. Less is more this week.",
        PeriodizationPhase.Transition => "Active recovery. Reflect on the season. Reset for next block.",
        _                             => "Follow the plan. Consistent quality beats sporadic brilliance.",
    };
}
