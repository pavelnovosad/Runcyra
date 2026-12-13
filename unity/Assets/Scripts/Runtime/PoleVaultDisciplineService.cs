using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Pole Vault Discipline & Fiberglass/Carbon Elastic Physics Engine.
    /// Simulates approach run with pole carriage, plant box collision timing,
    /// pole flex energy storage (Ep = 0.5 * k * x^2), rock-back inversion, vertical push-off extension,
    /// bar clearance clearance dynamics, and Mondo Duplantis 6.00m+ world class benchmarks.
    /// </summary>
    public class PoleVaultDisciplineService : MonoBehaviour
    {
        [System.Serializable]
        public struct PoleVaultAttemptResult
        {
            public float targetHeightMeters;      // e.g. 5.80m, 6.00m, 6.26m (WR)
            public int attemptNumber;             // 1, 2, or 3
            public bool isCleared;                // True if bar stayed on pegs
            public bool isCrossbarTouched;        // Bar wobble detection
            public float clearanceMarginCm;       // Margin over bar
            public float maxPoleFlexMeters;       // Depth of pole bend
            public float takeoffSpeedMps;         // 9.0 to 9.8 m/s
            public float plantBoxTimingDeltaSec;  // Sweet spot ±40ms
            public float inversionTimingDeltaSec; // Timing of legs going skyward
            public float pushOffImpulseSpeedMps;  // Vertical rocket push off top of pole
            public string attemptSummary;         // "O", "X", or "XXO"
        }

        // ── World Record Benchmarks ───────────────────────────────────────────
        public const float MenWRHeightMeters   = 6.26f; // Armand "Mondo" Duplantis (2024)
        public const float WomenWRHeightMeters = 5.06f; // Yelena Isinbayeva (2009)

        /// <summary>
        /// Pure static physics calculation of Pole Vault attempt.
        /// </summary>
        public static PoleVaultAttemptResult CalculateVault(
            float targetHeightMeters,
            int attemptNumber,
            float approachSpeedMps,
            float plantTimingDeltaSec,
            float inversionTimingDeltaSec,
            float pushOffTimingDeltaSec,
            float poleStiffnessRating = 1.0f)
        {
            // Plant precision
            float plantQuality = 1.0f - Mathf.Clamp01(Mathf.Abs(plantTimingDeltaSec) / 0.08f);

            // Approach velocity (elite sprinters reach 9.2 - 9.8 m/s with pole)
            float effectiveSpeed = Mathf.Clamp(approachSpeedMps, 7.0f, 10.2f);
            
            // Kinetic energy to elastic strain energy conversion
            float kineticEnergy = 0.5f * 80f * (effectiveSpeed * effectiveSpeed);
            float storedFlexEnergy = kineticEnergy * (0.65f + 0.35f * plantQuality);
            float poleBend = Mathf.Clamp(storedFlexEnergy / 1800f, 0.4f, 1.45f) * poleStiffnessRating;

            // Inversion & extension timing (legs vertical along pole)
            float inversionQuality = 1.0f - Mathf.Clamp01(Mathf.Abs(inversionTimingDeltaSec) / 0.07f);
            float pushOffQuality = 1.0f - Mathf.Clamp01(Mathf.Abs(pushOffTimingDeltaSec) / 0.06f);

            // Vertical recoil velocity from unbending pole + athlete push-off
            float verticalVelocity = (Mathf.Sqrt((2f * storedFlexEnergy) / 80f) * 0.88f * inversionQuality) + (pushOffQuality * 2.2f);

            // Peak height calculation: h_peak = h_grip + (v_y^2 / 2g)
            float gripHeight = 4.85f + (poleStiffnessRating * 0.35f);
            float maxApexHeight = gripHeight + ((verticalVelocity * verticalVelocity) / (2f * 9.81f)) - 1.2f;

            float marginMeters = maxApexHeight - targetHeightMeters;
            float marginCm = marginMeters * 100f;

            bool isCleared = marginCm >= 0f;
            bool isTouched = marginCm >= -4.0f && marginCm < 6.0f;

            string summary = isCleared ? "O" : "X";

            return new PoleVaultAttemptResult
            {
                targetHeightMeters = targetHeightMeters,
                attemptNumber = attemptNumber,
                isCleared = isCleared,
                isCrossbarTouched = isTouched,
                clearanceMarginCm = marginCm,
                maxPoleFlexMeters = poleBend,
                takeoffSpeedMps = effectiveSpeed,
                plantBoxTimingDeltaSec = plantTimingDeltaSec,
                inversionTimingDeltaSec = inversionTimingDeltaSec,
                pushOffImpulseSpeedMps = verticalVelocity,
                attemptSummary = summary
            };
        }
    }
}
