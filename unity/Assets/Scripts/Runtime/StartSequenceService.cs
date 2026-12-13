/// <summary>
/// The starter's sequence: "On your marks… Set…" then the gun. The hold in the Set position is
/// randomised so the athlete can't anticipate the gun, and the reaction is judged under World
/// Athletics rules (moving before the gun, or reacting in under 0.100 s, is a false start → DQ).
/// Builds on the already-tested <see cref="RaceResultRulesServiceV2.CheckReaction"/>.
///
/// Pure, deterministic logic → unit-testable; the gameplay layer plays the audio cues, measures
/// the tap time relative to the gun, and feeds it to <see cref="Evaluate"/>.
/// </summary>
public static class StartSequenceService
{
    public const float MinSetHoldSeconds = 1.4f;
    public const float MaxSetHoldSeconds = 2.4f;

    public enum Grade { Anticipated, FalseStart, Elite, Excellent, Good, SlowLegal }

    public struct StartResult
    {
        public bool disqualified;
        public bool falseStart;
        public bool anticipated;     // moved before the gun fired
        public float reactionTime;   // seconds from the gun (negative = before it)
        public Grade grade;
        public string message;
    }

    /// <summary>Randomised, anticipation-proof hold in the Set position. Deterministic per seed.</summary>
    public static float SetHoldSeconds(int seed)
    {
        var rng = new System.Random(seed);
        return MinSetHoldSeconds + (float)rng.NextDouble() * (MaxSetHoldSeconds - MinSetHoldSeconds);
    }

    /// <summary>
    /// Judges the start. <paramref name="reactionFromGunSeconds"/> is the time between the gun and
    /// the athlete's drive; negative means they moved before the gun.
    /// </summary>
    public static StartResult Evaluate(float reactionFromGunSeconds)
    {
        if (reactionFromGunSeconds < 0f)
        {
            return new StartResult
            {
                disqualified = true,
                falseStart = true,
                anticipated = true,
                reactionTime = reactionFromGunSeconds,
                grade = Grade.Anticipated,
                message = $"Anticipated start — moved {(-reactionFromGunSeconds) * 1000f:F0} ms before the gun. Disqualified.",
            };
        }

        var rr = RaceResultRulesServiceV2.CheckReaction(reactionFromGunSeconds, isStartPistolFired: true);

        Grade grade;
        if (rr.isFalseStart)
        {
            grade = Grade.FalseStart;
        }
        else if (reactionFromGunSeconds <= 0.120f)
        {
            grade = Grade.Elite;
        }
        else if (reactionFromGunSeconds <= 0.150f)
        {
            grade = Grade.Excellent;
        }
        else if (reactionFromGunSeconds <= 0.200f)
        {
            grade = Grade.Good;
        }
        else
        {
            grade = Grade.SlowLegal;
        }

        return new StartResult
        {
            disqualified = rr.disqualified,
            falseStart = rr.isFalseStart,
            anticipated = false,
            reactionTime = reactionFromGunSeconds,
            grade = grade,
            message = rr.message,
        };
    }
}
