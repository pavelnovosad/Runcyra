using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Long jump discipline service.
///
/// Simulates the full field-event experience:
///   1. Approach run phase  — player taps a rhythm sequence to build approach speed
///   2. Takeoff phase       — precise tap at board triggers elevation calculation
///   3. Flight phase        — hold posture (tilt/swipe) to hold hitch-kick form
///   4. Landing phase       — lean forward at the right moment for maximum distance
///   5. Distance calculation — from board to nearest foot/sand imprint mark
///
/// World record context:
///   Men:   Mike Powell 8.95m (1991, with +2.0 m/s wind)
///   Women: Galina Chistyakova 7.52m (1988)
///
/// Minigame structure (6 phases, ~8s total):
///   A. Approach run: 5 rhythm taps at BPM 180 (approach steps)
///   B. Board hit: single precision tap ± 40ms window
///   C. Flight posture: gyro/swipe hold for 2s
///   D. Landing: tap at peak of arc marker
///
/// Distance formula:
///   base    = athlete speed stat × 0.07 + 5.8m
///   mult    = approach score × 0.20 + board score × 0.30 + posture score × 0.25 + landing score × 0.25
///   wind    = windSpeed × 0.03m per m/s
///   distance = base × (0.5 + mult) + wind
///
/// Phase scores are 0.0–1.0.
/// </summary>
public static class LongJumpDisciplineService
{
    // ── Phase definitions ─────────────────────────────────────────────────────
    public enum JumpPhase { Approach, Board, Flight, Landing, Done }

    public struct JumpSession
    {
        public int     attemptNumber;   // 1-6 (athletes get 6 attempts in finals)
        public float   windSpeed;       // m/s (-4 to +4)
        public bool    windLegal;       // ≤ +2.0 m/s
    }

    public struct JumpAttemptInput
    {
        public float approachScore;   // 0-1 from rhythm taps (5 taps)
        public float boardScore;      // 0-1 from precision tap
        public float postureScore;    // 0-1 from hold phase
        public float landingScore;    // 0-1 from landing tap
        public bool  foulBoard;       // foot crossed the board → no mark
    }

    public struct JumpResult
    {
        public float  distance;        // metres (0 if foul)
        public bool   foul;
        public float  overhangMm;      // overhang in millimeters (positive if foul, negative if valid)
        public bool   legal;
        public float  windSpeed;
        public bool   windLegal;
        public bool   isPersonalBest;
        public float  previousBest;
        public string phaseAdvice;
        public int    attemptNumber;
        public int    attemptsRemaining;
    }

    // ── Approach rhythm (mirrors TrainingMinigameService pattern) ─────────────
    public static float[] GetApproachBeatTimestamps()
    {
        const float bpm = 180f;
        float interval  = 60f / bpm;
        float start     = 0.5f;
        var beats = new float[5];
        for (int i = 0; i < 5; i++) beats[i] = start + interval * i;
        return beats;
    }

    public static bool EvaluateApproachTap(float tapTime, float beatTime)
        => Mathf.Abs(tapTime - beatTime) <= 0.12f;   // ±120ms window

    // Board: tighter window than approach
    public static bool EvaluateBoardTap(float tapTime, float boardTime)
        => Mathf.Abs(tapTime - boardTime) <= 0.04f;   // ±40ms

    // Landing: moderate window
    public static bool EvaluateLandingTap(float tapTime, float peakTime)
        => Mathf.Abs(tapTime - peakTime) <= 0.10f;

    // ── Distance calculation ──────────────────────────────────────────────────
    public static JumpResult CalculateJump(WorldGameState state, JumpAttemptInput input,
        JumpSession session, System.Random rng = null)
    {
        rng ??= new System.Random();

        var result = new JumpResult
        {
            foul          = input.foulBoard,
            windSpeed     = session.windSpeed,
            windLegal     = session.windSpeed <= 2.0f,
            attemptNumber = session.attemptNumber,
        };

        if (input.foulBoard)
        {
            result.overhangMm = 0.5f + (float)rng.NextDouble() * 32.5f; // overhang between 0.5mm and 33.0mm
            result.phaseAdvice = $"Foul — your foot crossed the board by {result.overhangMm:0.1} mm. Shorten your penultimate stride.";
            // Notify controller about foul attempt
            StadiumRaceController.Instance?.OnFieldAttemptCompleted(
                session.attemptNumber, 0f, session.windSpeed,
                isFoul: true, isPB: false, isWR: false, overhangMm: result.overhangMm);
            return result;
        }

        result.overhangMm = -(1.0f + (float)rng.NextDouble() * 148f); // board clearance remaining (negative overhang)

        // Gender-differentiated base: women's WR 7.52m / men's WR 8.95m ≈ 0.840 ratio.
        // Different coefficients ensure a world-class female athlete (~stats 90+) realistically
        // achieves ~7.5m while a world-class male achieves ~8.9m.
        bool isFemale = string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase);

        // Use XP-based stat levels (1–100 scale, matching the legacy state.speed/strength range).
        // AthleteXPService.CurrentStatLevel returns an int in [1, MaxStatLevel=100].
        // Both speed and strength contribute directly at their full level values.
        float speedStat    = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed);
        float strengthStat = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength);

        float baseDist = isFemale
            // Women: base 4.87m; max stats yield ~7.1m before multiplier
            ? 4.87f + Mathf.Clamp(speedStat, 0, 100) * 0.018f
                    + Mathf.Clamp(strengthStat, 0, 100) * 0.004f
            // Men: base 5.8m; max stats yield ~8.5m before multiplier
            : 5.8f  + Mathf.Clamp(speedStat, 0, 100) * 0.022f
                    + Mathf.Clamp(strengthStat, 0, 100) * 0.005f;

        // Phase multiplier
        float mult = input.approachScore * 0.20f
                   + input.boardScore   * 0.30f
                   + input.postureScore * 0.25f
                   + input.landingScore * 0.25f;

        // Technique stat bonus (up to +0.3m at max)
        float techBonus = GetInventoryXP(state, "xp_technique") / 10000f * 0.3f;

        // Equipment bonus (jump spikes, runway kit) — max +0.18m from GameDataProvider.ComputeEquipmentDistanceBonus
        float equipBonus = GameDataProvider.ComputeEquipmentDistanceBonus(state);

        // Wind
        float windSpeed = session.windSpeed;
        if (windSpeed < 0f && RunCyra.Athlete.AthleteProceduralAnimation.IsWindRiderActive)
        {
            windSpeed *= 0.5f;
        }
        float windBonus = windSpeed * 0.03f;
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsWindShieldActive)
        {
            windBonus = Mathf.Max(0f, windBonus);
        }

        // Slight random variance (±0.05m)
        float variance = ((float)rng.NextDouble() - 0.5f) * 0.10f;

        float distance = baseDist * (0.5f + mult) + techBonus + equipBonus + windBonus + variance;
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsKineticSurgeActive)
        {
            distance *= 1.20f;
        }
        // Gender-specific ceiling: men WR 8.95m + 0.25m headroom = 9.20m;
        // women WR 7.52m + 0.25m headroom = 7.77m.
        float maxDist = isFemale ? 7.77f : 9.20f;
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsKineticSurgeActive)
        {
            maxDist *= 1.20f;
        }
        distance = Mathf.Clamp(distance, 4.0f, maxDist);

        result.distance = Mathf.Round(distance * 100f) / 100f;  // round to cm
        result.legal    = true;

        // PB check
        float currentBest = GetPersonalBest(state);
        result.previousBest  = currentBest;
        result.isPersonalBest = result.distance > currentBest && result.windLegal;
        if (result.isPersonalBest)
            SetPersonalBest(state, result.distance);

        result.phaseAdvice = $"Valid jump! You hit the board with {-result.overhangMm:0.1} mm to spare. {BuildAdvice(input)}";

        // ── Notify the race controller (scoreboard, crowd, animation, Flutter bridge) ──
        // StadiumRaceController.OnFieldAttemptCompleted handles all downstream wiring.
        StadiumRaceController.Instance?.OnFieldAttemptCompleted(
            session.attemptNumber,
            result.distance,
            session.windSpeed,
            isFoul: false,
            isPB:   result.isPersonalBest,
            isWR:   false,
            overhangMm: result.overhangMm);  // WR detection happens in ApplyRaceProgression

        return result;
    }

    // ── Wind generation ───────────────────────────────────────────────────────
    public static float GenerateWind(System.Random rng = null)
    {
        rng ??= new System.Random();
        // Normal-ish distribution centred on 0, range -4 to +4
        float w = (float)(rng.NextDouble() + rng.NextDouble() - 1.0) * 3f;
        return Mathf.Clamp(w, -4f, 4f);
    }

    // ── Attempt management ────────────────────────────────────────────────────
    public const int MaxAttempts = 6;

    public static JumpSession BeginSession(WorldGameState state, int attemptNumber, System.Random rng = null)
    {
        rng ??= new System.Random();
        float wind = GenerateWind(rng);
        return new JumpSession
        {
            attemptNumber = attemptNumber,
            windSpeed     = wind,
            windLegal     = wind <= 2.0f,
        };
    }

    // ── Formatting ────────────────────────────────────────────────────────────
    public static string FormatDistance(float metres)
    {
        if (metres <= 0) return "FOUL";
        return $"{metres:F2}m";
    }

    public static string FormatWind(float wind)
        => $"{(wind >= 0 ? "+" : "")}{wind:F1} m/s";

    // ── Advice builder ────────────────────────────────────────────────────────
    private static string BuildAdvice(JumpAttemptInput input)
    {
        if (input.boardScore < 0.5f)
            return "Focus on your penultimate stride to hit the board cleanly.";
        if (input.approachScore < 0.5f)
            return "Maintain rhythm through the full approach run.";
        if (input.postureScore < 0.5f)
            return "Hold a stronger hitch-kick posture during flight.";
        if (input.landingScore < 0.5f)
            return "Drive your heels forward at landing — every centimetre counts.";
        return "Strong jump! Keep this approach speed and board precision.";
    }

    // ── Inventory helpers ─────────────────────────────────────────────────────
    private static int GetInventoryXP(WorldGameState state, string key)
    {
        foreach (var e in state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    // Canonical event name used when writing new records.
    private const string CanonicalEventName = "Long Jump";

    private static float GetPersonalBest(WorldGameState state)
    {
        // Accept both canonical "Long Jump" and legacy "lj" saved by older versions.
        foreach (var pr in state.personalRecords)
        {
            if (pr.bestTime > 0 &&
                (string.Equals(pr.eventName, CanonicalEventName, StringComparison.OrdinalIgnoreCase) ||
                 string.Equals(pr.eventName, "lj", StringComparison.OrdinalIgnoreCase)))
                return pr.bestTime;  // bestTime stores distance (metres) for field events
        }
        return 0f;
    }

    private static void SetPersonalBest(WorldGameState state, float distance)
    {
        // Update existing entry — match canonical name or legacy alias.
        foreach (var pr in state.personalRecords)
        {
            if (string.Equals(pr.eventName, CanonicalEventName, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(pr.eventName, "lj", StringComparison.OrdinalIgnoreCase))
            {
                pr.eventName   = CanonicalEventName; // normalise alias on write
                pr.bestTime    = distance;
                pr.pbSeason    = state.season;
                pr.pbWeek      = state.seasonWeek;
                // Update season best
                if (pr.seasonBestIn != state.season || pr.seasonBest <= 0f || distance > pr.seasonBest)
                { pr.seasonBest = distance; pr.seasonBestIn = state.season; }
                return;
            }
        }
        state.personalRecords.Add(new WorldPersonalRecordEntry
        {
            eventName   = CanonicalEventName,
            bestTime    = distance,
            pbSeason    = state.season,
            pbWeek      = state.seasonWeek,
            seasonBest  = distance,
            seasonBestIn= state.season,
        });
        state.personalBestsSet++;
    }
}
