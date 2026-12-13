using System;
using UnityEngine;

/// Generates and applies behavioral AI profiles for race opponents.
/// Supports: fast-starter, strong-finisher, pressure-athlete, consistent-runner,
/// poor-reaction-high-speed, hurdle-rhythm, long-race-pacing, false-start-risk behaviors.
/// Covers items 719-730 of the RunCyra upgrade plan.
public static class RaceAIBehaviorService
{
    // -------------------------------------------------------------------------
    // AiRaceProfile
    // -------------------------------------------------------------------------

    public struct AiRaceProfile
    {
        public string behaviorType;
        public float reactionSkill;       // 0-1
        public float accelerationSkill;   // 0-1
        public float maxSpeedSkill;       // 0-1
        public float enduranceSkill;      // 0-1
        public float pressureSkill;       // 0-1
        public float falseStartRisk;      // 0-1
        public float laneBiasStrength;    // 0-1
        public float weatherSensitivity;  // 0-1
        public float hurdleRhythmScore;   // 0-1
        public float pacingPatience;      // 0-1
        public string displayName;
        public string tacticalCue;
    }

    // -------------------------------------------------------------------------
    // AiBehaviorType constants
    // -------------------------------------------------------------------------

    public static class AiBehaviorType
    {
        // ── Track behavior types ──────────────────────────────────────────────
        public const string FastStarter           = "fast-starter";
        public const string StrongFinisher        = "strong-finisher";
        public const string Pressure              = "pressure-athlete";
        public const string Consistent            = "consistent-runner";
        public const string PoorReactionHighSpeed = "poor-reaction-high-speed";
        public const string HurdleRhythm          = "hurdle-rhythm";
        public const string LongRace              = "long-race-pacing";
        public const string FalseStartRisk        = "false-start-risk";

        // ── Field event (LJ / TJ) behavior types ─────────────────────────────
        /// Rapidly builds approach speed — produces high peak velocity into the board.
        public const string ExplosiveApproach     = "explosive-approach";
        /// Exceptional board precision — very low foul rate, consistent strike zone.
        public const string TechnicalBoard        = "technical-board";
        /// Strong hop and step phases but weaker final jump; distance skews mid-range.
        public const string PhasePower            = "phase-power";
        /// Very consistent marks; low variance; rarely fouls; rarely peaks.
        public const string ConsistentJumper      = "consistent-jumper";
    }

    // -------------------------------------------------------------------------
    // BuildProfileFromOpponentData
    // -------------------------------------------------------------------------

    public static AiRaceProfile BuildProfileFromOpponentData(OpponentProfileData data)
    {
        if (data == null)
            return GenerateDefaultProfile(AiBehaviorType.Consistent, 0.70f);

        var behaviorType = InferBehaviorType(data);

        return new AiRaceProfile
        {
            behaviorType      = behaviorType,
            reactionSkill     = Mathf.Clamp01(data.reactionSkill),
            accelerationSkill = Mathf.Clamp01(data.accelerationSkill),
            maxSpeedSkill     = Mathf.Clamp01(data.maxSpeedSkill),
            enduranceSkill    = Mathf.Clamp01(data.enduranceSkill),
            pressureSkill     = Mathf.Clamp01(data.pressureSkill),
            falseStartRisk    = ComputeFalseStartRiskFromReaction(data.reactionSkill, behaviorType),
            laneBiasStrength  = 0.015f,
            weatherSensitivity = ComputeWeatherSensitivity(data.enduranceSkill),
            hurdleRhythmScore = string.Equals(behaviorType, AiBehaviorType.HurdleRhythm, StringComparison.Ordinal)
                                    ? 0.88f : 0.50f,
            pacingPatience    = ComputePacingPatience(behaviorType, data.enduranceSkill),
            displayName       = data.displayName ?? "Opponent",
            tacticalCue       = data.tacticalCue ?? string.Empty,
        };
    }

    // -------------------------------------------------------------------------
    // GenerateRandomProfile
    // -------------------------------------------------------------------------

    public static AiRaceProfile GenerateRandomProfile(string meetTier, int place, System.Random rng,
        string eventName = null)
    {
        rng ??= new System.Random();

        // Skill ceiling scales with all 6 canonical tiers
        var tierLower = (meetTier ?? "local").ToLowerInvariant();
        float skillCeiling = tierLower switch
        {
            "diamond"     => 1.00f,
            "world"       => 0.98f,
            "continental" => 0.92f,
            "national"    => 0.88f,
            "regional"    => 0.80f,
            _             => 0.74f,   // "local" and unknown
        };

        // Higher place (worse) = lower skills
        var placeScalar = Mathf.Clamp01(1f - (place - 1) * 0.06f);
        var effectiveCeiling = skillCeiling * placeScalar;
        var floor = Mathf.Max(0.30f, effectiveCeiling - 0.30f);

        // Pick behavior pool — field events get field-specific archetypes.
        bool isField = StadiumRaceController.IsFieldDiscipline(eventName);

        string[] behaviorTypes;
        if (isField)
        {
            behaviorTypes = new[]
            {
                AiBehaviorType.ExplosiveApproach,
                AiBehaviorType.TechnicalBoard,
                AiBehaviorType.PhasePower,
                AiBehaviorType.ConsistentJumper,
            };
        }
        else
        {
            behaviorTypes = new[]
            {
                AiBehaviorType.FastStarter,
                AiBehaviorType.StrongFinisher,
                AiBehaviorType.Pressure,
                AiBehaviorType.Consistent,
                AiBehaviorType.PoorReactionHighSpeed,
                AiBehaviorType.LongRace,
                AiBehaviorType.FalseStartRisk,
            };
        }
        var behaviorType = behaviorTypes[rng.Next(behaviorTypes.Length)];

        float RandomSkill() => floor + (float)rng.NextDouble() * (effectiveCeiling - floor);

        var reactionSkill = RandomSkill();
        var enduranceSkill = RandomSkill();

        return new AiRaceProfile
        {
            behaviorType      = behaviorType,
            reactionSkill     = reactionSkill,
            accelerationSkill = RandomSkill(),
            maxSpeedSkill     = RandomSkill(),
            enduranceSkill    = enduranceSkill,
            pressureSkill     = RandomSkill(),
            falseStartRisk    = ComputeFalseStartRiskFromReaction(reactionSkill, behaviorType),
            laneBiasStrength  = 0.010f + (float)rng.NextDouble() * 0.010f,
            weatherSensitivity = ComputeWeatherSensitivity(enduranceSkill),
            hurdleRhythmScore = string.Equals(behaviorType, AiBehaviorType.HurdleRhythm, StringComparison.Ordinal)
                                    ? RandomSkill() : 0.45f + (float)rng.NextDouble() * 0.20f,
            pacingPatience    = ComputePacingPatience(behaviorType, enduranceSkill),
            displayName       = FormatBehaviorDisplayName(behaviorType),
            tacticalCue       = GetTacticalCue(behaviorType),
        };
    }

    // -------------------------------------------------------------------------
    // ComputeOpponentTime
    // -------------------------------------------------------------------------

    /// <summary>
    /// Computes the AI opponent's result.
    ///
    /// For track events:  returns finish time in seconds (lower = better).
    ///   <paramref name="baseResult"/> is the expected finish time for an average athlete.
    ///   Positive skill → result moves DOWN (faster).
    ///
    /// For field events:  returns distance in metres (higher = better).
    ///   <paramref name="baseResult"/> is the expected distance for an average athlete.
    ///   Positive skill → result moves UP (farther).
    ///
    /// <paramref name="conditionDelta"/> is weather + wind combined penalty:
    ///   for track,  positive = slower (time penalty);
    ///   for field,  positive = shorter (distance penalty — headwind, rain, etc.).
    /// </summary>
    public static float ComputeOpponentTime(AiRaceProfile profile, float baseResult,
        float weather_penalty, float wind_seconds, bool isFieldEvent = false)
    {
        var skillAverage = (profile.maxSpeedSkill     * 0.40f
                          + profile.enduranceSkill    * 0.30f
                          + profile.accelerationSkill * 0.20f
                          + profile.reactionSkill     * 0.10f);

        float behaviorOffset;
        float conditionEffect;

        if (!isFieldEvent)
        {
            // ── Track: offset lowers time (better = smaller number) ──────────────
            // Better skill → closer to (or below) base time
            var skillOffset   = Mathf.Lerp( 0.60f, -0.25f, skillAverage);
            var reactionBonus = Mathf.Lerp( 0.08f,   0.0f, profile.reactionSkill);
            behaviorOffset = 0f;
            if (string.Equals(profile.behaviorType, AiBehaviorType.StrongFinisher,        StringComparison.Ordinal)) behaviorOffset = -0.03f;
            else if (string.Equals(profile.behaviorType, AiBehaviorType.FastStarter,      StringComparison.Ordinal)) behaviorOffset =  0.02f;
            else if (string.Equals(profile.behaviorType, AiBehaviorType.PoorReactionHighSpeed, StringComparison.Ordinal)) behaviorOffset = -0.02f;
            conditionEffect = weather_penalty * profile.weatherSensitivity + wind_seconds;
            return baseResult + skillOffset + reactionBonus + behaviorOffset + conditionEffect;
        }
        else
        {
            // ── Field: offset raises distance (better = larger number) ───────────
            // Scale skill gain proportionally to base distance so 2.2m High Jump isn't varied
            // by the same absolute metres as a 90m Javelin throw.
            float scale = Mathf.Max(1.8f, baseResult);
            float skillGain = scale * Mathf.Lerp(-0.06f, 0.08f, skillAverage);

            behaviorOffset = 0f;
            if (string.Equals(profile.behaviorType, AiBehaviorType.ExplosiveApproach, StringComparison.Ordinal))
                behaviorOffset = scale * 0.035f;
            else if (string.Equals(profile.behaviorType, AiBehaviorType.TechnicalBoard, StringComparison.Ordinal))
                behaviorOffset = scale * 0.020f;
            else if (string.Equals(profile.behaviorType, AiBehaviorType.PhasePower, StringComparison.Ordinal))
                behaviorOffset = scale * 0.010f;
            else if (string.Equals(profile.behaviorType, AiBehaviorType.ConsistentJumper, StringComparison.Ordinal))
                behaviorOffset = -scale * 0.010f;

            // Wind penalty: headwind (positive wind_seconds proxy) hurts field events too.
            conditionEffect = -(weather_penalty * profile.weatherSensitivity * 0.10f
                               + Mathf.Max(0f, wind_seconds) * 0.05f);
            return Mathf.Max(0.5f, baseResult + skillGain + behaviorOffset + conditionEffect);
        }
    }

    // -------------------------------------------------------------------------
    // ComputeReactionDelay
    // -------------------------------------------------------------------------

    public static float ComputeReactionDelay(AiRaceProfile profile, System.Random rng)
    {
        rng ??= new System.Random();
        const float minDelay = 0.100f;
        const float maxDelay = 0.250f;

        // Higher reactionSkill = faster (lower) reaction delay
        var baseDelay = Mathf.Lerp(maxDelay, minDelay, profile.reactionSkill);
        var jitter = (float)(rng.NextDouble() - 0.5) * 0.030f;
        return Mathf.Clamp(baseDelay + jitter, minDelay, maxDelay);
    }

    // -------------------------------------------------------------------------
    // ShouldFalseStart
    // -------------------------------------------------------------------------

    public static bool ShouldFalseStart(AiRaceProfile profile, System.Random rng)
    {
        rng ??= new System.Random();
        return (float)rng.NextDouble() < profile.falseStartRisk;
    }

    // -------------------------------------------------------------------------
    // GetPaceMultiplierAtProgress
    // -------------------------------------------------------------------------

    public static float GetPaceMultiplierAtProgress(AiRaceProfile profile, float raceProgress01)
    {
        var t = Mathf.Clamp01(raceProgress01);

        if (string.Equals(profile.behaviorType, AiBehaviorType.FastStarter, StringComparison.Ordinal))
        {
            // Fast early, fades after 60%
            if (t < 0.35f) return Mathf.Lerp(1.06f, 1.10f, t / 0.35f);
            if (t < 0.65f) return Mathf.Lerp(1.10f, 1.00f, (t - 0.35f) / 0.30f);
            return Mathf.Lerp(1.00f, 0.96f, (t - 0.65f) / 0.35f);
        }

        if (string.Equals(profile.behaviorType, AiBehaviorType.StrongFinisher, StringComparison.Ordinal))
        {
            // Conservative mid-race, surges last 25%
            if (t < 0.50f) return Mathf.Lerp(0.98f, 0.96f, t / 0.50f);
            if (t < 0.75f) return Mathf.Lerp(0.96f, 1.00f, (t - 0.50f) / 0.25f);
            return Mathf.Lerp(1.00f, 1.10f, (t - 0.75f) / 0.25f);
        }

        if (string.Equals(profile.behaviorType, AiBehaviorType.Pressure, StringComparison.Ordinal))
        {
            // Steady high output throughout
            return 1.02f + Mathf.Sin(t * Mathf.PI) * 0.02f;
        }

        if (string.Equals(profile.behaviorType, AiBehaviorType.PoorReactionHighSpeed, StringComparison.Ordinal))
        {
            // Slow start, dominant mid-to-late
            if (t < 0.20f) return Mathf.Lerp(0.90f, 0.97f, t / 0.20f);
            return Mathf.Lerp(0.97f, 1.08f, (t - 0.20f) / 0.80f);
        }

        if (string.Equals(profile.behaviorType, AiBehaviorType.LongRace, StringComparison.Ordinal))
        {
            // Patience: slow build, strong last third
            if (t < 0.60f) return Mathf.Lerp(0.97f, 1.00f, t / 0.60f);
            return Mathf.Lerp(1.00f, 1.06f, (t - 0.60f) / 0.40f);
        }

        if (string.Equals(profile.behaviorType, AiBehaviorType.FalseStartRisk, StringComparison.Ordinal))
        {
            // Explosive but uneven rhythm
            if (t < 0.40f) return 1.08f - (float)Math.Sin(t * Math.PI * 3.0) * 0.03f;
            return 1.01f;
        }

        if (string.Equals(profile.behaviorType, AiBehaviorType.HurdleRhythm, StringComparison.Ordinal))
        {
            // Rhythmic, dips slightly at each hurdle interval (~every 10%)
            var hurdleDip = (float)Math.Sin(t * Math.PI * 10.0) * 0.015f;
            return 1.00f - hurdleDip;
        }

        // ── Field event behaviors (pace multiplier controls approach speed profile) ─
        if (string.Equals(profile.behaviorType, AiBehaviorType.ExplosiveApproach, StringComparison.Ordinal))
        {
            // Rapid acceleration through the approach — peaks at ~80% (board strike)
            if (t < 0.80f) return Mathf.Lerp(0.90f, 1.14f, t / 0.80f);
            return Mathf.Lerp(1.14f, 0.80f, (t - 0.80f) / 0.20f); // post-board deceleration
        }

        if (string.Equals(profile.behaviorType, AiBehaviorType.TechnicalBoard, StringComparison.Ordinal))
        {
            // Controlled, slightly slower approach for board precision — very consistent
            if (t < 0.70f) return Mathf.Lerp(0.94f, 1.05f, t / 0.70f);
            return Mathf.Lerp(1.05f, 0.85f, (t - 0.70f) / 0.30f);
        }

        if (string.Equals(profile.behaviorType, AiBehaviorType.PhasePower, StringComparison.Ordinal))
        {
            // Strong hop/step energy output, slight drop in jump phase
            if (t < 0.50f) return Mathf.Lerp(1.00f, 1.10f, t / 0.50f);
            if (t < 0.80f) return Mathf.Lerp(1.10f, 0.98f, (t - 0.50f) / 0.30f);
            return 0.98f;
        }

        if (string.Equals(profile.behaviorType, AiBehaviorType.ConsistentJumper, StringComparison.Ordinal))
        {
            // Very flat — low variance approach
            return 1.00f + Mathf.Sin(t * Mathf.PI) * 0.005f;
        }

        // Consistent: very flat
        return 1.00f + Mathf.Sin(t * Mathf.PI) * 0.01f;
    }

    // -------------------------------------------------------------------------
    // ApplyWeatherResponse
    // -------------------------------------------------------------------------

    public static void ApplyWeatherResponse(ref AiRaceProfile profile, string weatherId)
    {
        weatherId ??= string.Empty;

        if (string.Equals(weatherId, "rain", StringComparison.OrdinalIgnoreCase))
            profile.weatherSensitivity = Mathf.Clamp01(profile.weatherSensitivity + 0.15f);
        else if (string.Equals(weatherId, "hot", StringComparison.OrdinalIgnoreCase))
            profile.weatherSensitivity = Mathf.Clamp01(profile.weatherSensitivity + 0.10f);
        else if (string.Equals(weatherId, "cold", StringComparison.OrdinalIgnoreCase))
            profile.weatherSensitivity = Mathf.Clamp01(profile.weatherSensitivity + 0.08f);
        else if (string.Equals(weatherId, "clear", StringComparison.OrdinalIgnoreCase))
            profile.weatherSensitivity = Mathf.Clamp01(profile.weatherSensitivity - 0.05f);
    }

    // -------------------------------------------------------------------------
    // ApplyChampionshipPressure
    // -------------------------------------------------------------------------

    public static void ApplyChampionshipPressure(ref AiRaceProfile profile, string meetTier)
    {
        meetTier ??= string.Empty;

        var tierLow = meetTier.ToLowerInvariant();
        float pressureAmplifier = tierLow switch
        {
            "diamond"     => 0.16f,
            "world"       => 0.12f,
            "continental" => 0.08f,
            "national"    => 0.06f,
            "regional"    => 0.02f,
            _             => 0f,   // "local" — no pressure effect
        };

        if (pressureAmplifier == 0f) return;

        // High pressure skill athletes handle it and run closer to ceiling
        // Low pressure skill athletes regress
        var pressureEffect = (profile.pressureSkill - 0.50f) * pressureAmplifier;

        profile.maxSpeedSkill     = Mathf.Clamp01(profile.maxSpeedSkill     + pressureEffect);
        profile.accelerationSkill = Mathf.Clamp01(profile.accelerationSkill + pressureEffect * 0.7f);
        profile.enduranceSkill    = Mathf.Clamp01(profile.enduranceSkill    + pressureEffect * 0.5f);

        // Higher-tier events increase false start anxiety for risky athletes
        if (string.Equals(profile.behaviorType, AiBehaviorType.FalseStartRisk, StringComparison.Ordinal))
            profile.falseStartRisk = Mathf.Clamp01(profile.falseStartRisk + pressureAmplifier * 0.5f);
    }

    // -------------------------------------------------------------------------
    // GetOrderedPlacings
    // -------------------------------------------------------------------------

    /// <summary>
    /// Returns the ordered result array for a set of AI opponents.
    ///
    /// For track events (<paramref name="isFieldEvent"/>=false): sorted ascending (fastest time first).
    /// For field events (<paramref name="isFieldEvent"/>=true):  sorted descending (longest jump first).
    ///
    /// Each element is the opponent's computed result (seconds for track; metres for field).
    /// </summary>
    public static float[] GetOrderedPlacings(
        AiRaceProfile[] profiles,
        float[]         baseResults,
        float           weather_penalty,
        float           wind_seconds,
        System.Random   rng,
        bool            isFieldEvent = false)
    {
        if (profiles == null || baseResults == null) return Array.Empty<float>();
        rng ??= new System.Random();

        var count   = Math.Min(profiles.Length, baseResults.Length);
        var results = new float[count];

        for (var i = 0; i < count; i++)
        {
            var raw      = ComputeOpponentTime(profiles[i], baseResults[i], weather_penalty, wind_seconds, isFieldEvent);
            var variance = (float)(rng.NextDouble() - 0.5) * (isFieldEvent ? 0.08f : 0.040f);
            float floor = isFieldEvent ? 1.5f : 5.0f;
            results[i]   = Mathf.Max(floor, raw + variance);
        }

        if (isFieldEvent)
        {
            // Field: descending (best distance first)
            Array.Sort(results);
            Array.Reverse(results);
        }
        else
        {
            // Track: ascending (fastest first)
            Array.Sort(results);
        }
        return results;
    }

    // -------------------------------------------------------------------------
    // BuildOpponentDisplayName
    // -------------------------------------------------------------------------

    public static string BuildOpponentDisplayName(AiRaceProfile profile, int lane)
    {
        var tag = GetShortBehaviorTag(profile.behaviorType);
        return $"L{lane} {tag}";
    }

    // -------------------------------------------------------------------------
    // Private helpers
    // -------------------------------------------------------------------------

    private static string InferBehaviorType(OpponentProfileData data)
    {
        if (data.reactionSkill >= 0.85f && data.accelerationSkill >= 0.80f)
            return AiBehaviorType.FastStarter;
        if (data.enduranceSkill >= 0.82f && data.maxSpeedSkill >= 0.75f)
            return AiBehaviorType.StrongFinisher;
        if (data.pressureSkill >= 0.84f)
            return AiBehaviorType.Pressure;
        if (data.reactionSkill <= 0.50f && data.maxSpeedSkill >= 0.80f)
            return AiBehaviorType.PoorReactionHighSpeed;
        if (data.enduranceSkill >= 0.80f && data.pressureSkill <= 0.60f)
            return AiBehaviorType.LongRace;
        if (data.reactionSkill >= 0.88f)
            return AiBehaviorType.FalseStartRisk;
        return AiBehaviorType.Consistent;
    }

    private static float ComputeFalseStartRiskFromReaction(float reactionSkill, string behaviorType)
    {
        // Very aggressive reactors have higher false-start probability
        var baseRisk = Mathf.Lerp(0.005f, 0.040f, reactionSkill);
        if (string.Equals(behaviorType, AiBehaviorType.FalseStartRisk, StringComparison.Ordinal))
            baseRisk += 0.030f;
        return Mathf.Clamp01(baseRisk);
    }

    private static float ComputeWeatherSensitivity(float enduranceSkill)
    {
        // Lower endurance = more weather sensitive
        return Mathf.Lerp(0.80f, 0.20f, enduranceSkill);
    }

    private static float ComputePacingPatience(string behaviorType, float enduranceSkill)
    {
        if (string.Equals(behaviorType, AiBehaviorType.LongRace, StringComparison.Ordinal))
            return Mathf.Clamp01(enduranceSkill + 0.15f);
        if (string.Equals(behaviorType, AiBehaviorType.FastStarter, StringComparison.Ordinal))
            return Mathf.Clamp01(enduranceSkill - 0.20f);
        return enduranceSkill;
    }

    private static AiRaceProfile GenerateDefaultProfile(string behaviorType, float skill)
    {
        return new AiRaceProfile
        {
            behaviorType      = behaviorType,
            reactionSkill     = skill,
            accelerationSkill = skill,
            maxSpeedSkill     = skill,
            enduranceSkill    = skill,
            pressureSkill     = skill,
            falseStartRisk    = 0.015f,
            laneBiasStrength  = 0.015f,
            weatherSensitivity = 0.40f,
            hurdleRhythmScore = 0.50f,
            pacingPatience    = skill,
            displayName       = "Opponent",
            tacticalCue       = string.Empty,
        };
    }

    private static string FormatBehaviorDisplayName(string behaviorType)
    {
        return behaviorType switch
        {
            AiBehaviorType.FastStarter           => "Fast Starter",
            AiBehaviorType.StrongFinisher        => "Strong Finisher",
            AiBehaviorType.Pressure              => "Pressure Athlete",
            AiBehaviorType.Consistent            => "Consistent Runner",
            AiBehaviorType.PoorReactionHighSpeed => "Speed Demon",
            AiBehaviorType.HurdleRhythm          => "Hurdle Rhythm",
            AiBehaviorType.LongRace              => "Pacer",
            AiBehaviorType.FalseStartRisk        => "False Start Risk",
            // Field event archetypes
            AiBehaviorType.ExplosiveApproach     => "Explosive Approach",
            AiBehaviorType.TechnicalBoard        => "Technical Board",
            AiBehaviorType.PhasePower            => "Phase Power",
            AiBehaviorType.ConsistentJumper      => "Consistent Jumper",
            _                                    => "Opponent",
        };
    }

    private static string GetTacticalCue(string behaviorType)
    {
        return behaviorType switch
        {
            AiBehaviorType.FastStarter           => "Explodes from blocks, fades in the final straight.",
            AiBehaviorType.StrongFinisher        => "Patient through the middle, devastating in the home straight.",
            AiBehaviorType.Pressure              => "Pushes hard and makes rivals uncomfortable throughout.",
            AiBehaviorType.Consistent            => "Even splits, rarely takes risks.",
            AiBehaviorType.PoorReactionHighSpeed => "Slow to react but reaches blistering top speed.",
            AiBehaviorType.HurdleRhythm          => "Maintains tight hurdle rhythm and recovers quickly.",
            AiBehaviorType.LongRace              => "Conserves energy early, builds through the race.",
            AiBehaviorType.FalseStartRisk        => "Hyper-alert — can misfire under pressure.",
            // Field event archetypes
            AiBehaviorType.ExplosiveApproach     => "Blazing approach speed — watch out for the big ones.",
            AiBehaviorType.TechnicalBoard        => "Rarely fouls; every jump counts.",
            AiBehaviorType.PhasePower            => "Dominant hop and step, may fade in the final phase.",
            AiBehaviorType.ConsistentJumper      => "Safe, repeatable marks — rarely peaks, rarely fouls.",
            _                                    => string.Empty,
        };
    }

    // -------------------------------------------------------------------------
    // GetPaceMultiplierForBehavior (lightweight overload — takes only the type string)
    // -------------------------------------------------------------------------

    /// <summary>
    /// Returns the pacing multiplier for the given behavior type at the given
    /// race progress fraction (0-1).  Equivalent to constructing a minimal
    /// AiRaceProfile and calling GetPaceMultiplierAtProgress, but avoids the
    /// struct allocation in hot per-frame AI simulation code.
    /// </summary>
    public static float GetPaceMultiplierForBehavior(string behaviorType, float raceProgress01)
    {
        // Reuse GetPaceMultiplierAtProgress — only behaviorType is read.
        return GetPaceMultiplierAtProgress(
            new AiRaceProfile { behaviorType = behaviorType ?? AiBehaviorType.Consistent },
            raceProgress01);
    }

    private static string GetShortBehaviorTag(string behaviorType)
    {
        return behaviorType switch
        {
            AiBehaviorType.FastStarter           => "FAST",
            AiBehaviorType.StrongFinisher        => "STRONG",
            AiBehaviorType.Pressure              => "PRESS",
            AiBehaviorType.Consistent            => "STEADY",
            AiBehaviorType.PoorReactionHighSpeed => "SPEED",
            AiBehaviorType.HurdleRhythm          => "RHYTHM",
            AiBehaviorType.LongRace              => "PACER",
            AiBehaviorType.FalseStartRisk        => "RISK",
            // Field event archetypes
            AiBehaviorType.ExplosiveApproach     => "EXPL",
            AiBehaviorType.TechnicalBoard        => "TECH",
            AiBehaviorType.PhasePower            => "PHASE",
            AiBehaviorType.ConsistentJumper      => "CONS",
            _                                    => "OPP",
        };
    }
}
