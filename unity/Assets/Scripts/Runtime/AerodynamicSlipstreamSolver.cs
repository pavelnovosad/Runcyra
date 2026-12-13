using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Aerodynamic Slipstream & Drafting Solver for Athletics.
    /// Calculates air resistance reduction, energy savings, and pack positioning (boxed-in status)
    /// based on computational aerodynamics principles for middle/long distance and sprint pack racing.
    /// </summary>
    public class AerodynamicSlipstreamSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct SlipstreamTelemetry
        {
            public bool inDraftZone;
            public float draftEfficiency01;      // 0.0 (no draft) to 1.0 (maximum draft)
            public float staminaSavingsRate;     // Percentage reduction in stamina consumption (0.0 to 0.25)
            public float dragReductionPct;       // Aerodynamic drag reduction percentage (e.g. 15-30%)
            public float distanceToLeaderMeters; // Physical distance to runner in front
            public float lateralOffsetMeters;    // Lateral distance offset from draft corridor center
            public bool isBoxedIn;               // True if surrounded on inside and front
            public string tacticalStatus;        // "Clean Air", "Drafting Pocket", "Boxed In", "Leading"
        }

        // ── Aerodynamic Constants ─────────────────────────────────────────────
        public const float OptimalDraftMinDist = 0.8f;   // Metres behind leader
        public const float OptimalDraftMaxDist = 2.4f;   // Maximum drafting cone reach
        public const float DraftCorridorHalfWidth = 0.65f;// Width of wake cone
        public const float MaxEnergySavings = 0.22f;     // Max 22% stamina reduction
        public const float MaxDragReduction = 0.32f;     // Max 32% air resistance drop

        [Header("Telemetry Debug")]
        [SerializeField] private SlipstreamTelemetry _currentTelemetry;

        public SlipstreamTelemetry Telemetry => _currentTelemetry;

        /// <summary>
        /// Pure static calculation of slipstream efficiency and drag reduction.
        /// </summary>
        public static SlipstreamTelemetry CalculateDraft(
            Vector3 athletePos,
            Vector3 athleteForward,
            Vector3 leaderPos,
            Vector3 leaderForward,
            float speedMps,
            bool hasInsideBlocker = false,
            bool hasOutsideBlocker = false)
        {
            var result = new SlipstreamTelemetry
            {
                inDraftZone = false,
                draftEfficiency01 = 0f,
                staminaSavingsRate = 0f,
                dragReductionPct = 0f,
                distanceToLeaderMeters = 999f,
                lateralOffsetMeters = 999f,
                isBoxedIn = false,
                tacticalStatus = "Clean Air"
            };

            // Relative position vector from leader to follower
            Vector3 relativePos = athletePos - leaderPos;
            
            // Longitudinal distance (behind leader along leader forward)
            float longitudinalDist = -Vector3.Dot(relativePos, leaderForward.normalized);
            
            // Lateral distance (sideways offset from leader track line)
            Vector3 leaderRight = Vector3.Cross(Vector3.up, leaderForward.normalized);
            float lateralDist = Mathf.Abs(Vector3.Dot(relativePos, leaderRight));

            result.distanceToLeaderMeters = Mathf.Max(0f, longitudinalDist);
            result.lateralOffsetMeters = lateralDist;

            // Must be behind the leader and within draft boundaries
            if (longitudinalDist >= OptimalDraftMinDist && longitudinalDist <= OptimalDraftMaxDist && lateralDist <= DraftCorridorHalfWidth)
            {
                // Longitudinal attenuation: full-efficiency plateau across the optimal
                // pocket (0.8–1.2 m tucked right behind the leader), then a smooth
                // linear falloff to the cone's reach. The previous ramp peaked at the
                // minimum distance only, so the documented optimal pocket never
                // reached max efficiency.
                const float optimalPlateauMax = 1.5f;
                float distFactor = longitudinalDist <= optimalPlateauMax
                    ? 1.0f
                    : 1.0f - Mathf.Clamp01((longitudinalDist - optimalPlateauMax) / (OptimalDraftMaxDist - optimalPlateauMax));
                
                // Lateral cone attenuation (peak at center 0.0m)
                float lateralFactor = 1.0f - Mathf.Clamp01(lateralDist / DraftCorridorHalfWidth);
                
                // Speed scale (drafting matters much more at higher velocities, v^2 drag law)
                float speedFactor = Mathf.Clamp01((speedMps - 4.0f) / 6.0f); // 4 m/s (14.4 km/h) up to 10 m/s (36 km/h)

                float rawEfficiency = distFactor * lateralFactor * (0.5f + 0.5f * speedFactor);
                result.draftEfficiency01 = Mathf.Clamp01(rawEfficiency);
                result.inDraftZone = result.draftEfficiency01 > 0.05f;
                result.staminaSavingsRate = result.draftEfficiency01 * MaxEnergySavings;
                result.dragReductionPct = result.draftEfficiency01 * MaxDragReduction;

                // Boxed in detection
                if (hasInsideBlocker && result.inDraftZone && longitudinalDist < 1.5f)
                {
                    result.isBoxedIn = true;
                    result.tacticalStatus = "Boxed In";
                }
                else
                {
                    result.tacticalStatus = "Drafting Pocket";
                }
            }
            else if (longitudinalDist < 0f && Mathf.Abs(longitudinalDist) < 1.0f)
            {
                result.tacticalStatus = "Leading";
            }
            else
            {
                result.tacticalStatus = "Clean Air";
            }

            return result;
        }

        /// <summary>
        /// Updates live telemetry for a running athlete with respect to field pack.
        /// </summary>
        public void UpdateTelemetry(Vector3 athletePos, Vector3 athleteForward, Vector3 leaderPos, Vector3 leaderForward, float speedMps, bool insideBlocked, bool outsideBlocked)
        {
            _currentTelemetry = CalculateDraft(athletePos, athleteForward, leaderPos, leaderForward, speedMps, insideBlocked, outsideBlocked);
        }
    }
}
