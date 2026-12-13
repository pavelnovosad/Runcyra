using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Track Surface Wetness, Friction & Aerodynamic Wind Vector Solver.
    /// Calculates friction coefficient, cornering slip risks, and wind drag/assist vectors.
    /// </summary>
    public class TrackWetnessFrictionSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct SurfacePhysicsState
        {
            public float frictionCoefficient;    // Dry ~0.85-0.95, Wet ~0.60-0.72, Icy ~0.35-0.45
            public float slipRisk01;              // 0.0 (safe) to 1.0 (imminent slip in tight curve)
            public float effectiveWindMps;        // + positive = tailwind, - negative = headwind
            public float windAssistMultiplier;    // e.g. 1.025x for +2.0 m/s wind
            public float puddleSplashIntensity01;// VFX spawn rate in rain
            public bool isLegalForRecords;       // Wind <= +2.0 m/s
        }

        // ── Constants ────────────────────────────────────────────────────────
        public const float DryTartanBaseFriction = 0.90f;
        public const float WetTartanBaseFriction = 0.65f;
        public const float MaxLegalWindMps       = 2.0f;
        public const float StandardCurveRadiusMeters = 36.5f; // Standard track bend radius

        [Header("Live Track Physics")]
        [SerializeField] private SurfacePhysicsState _currentState;

        public SurfacePhysicsState State => _currentState;

        /// <summary>
        /// Pure static calculation of surface physics, cornering forces and wind assist.
        /// </summary>
        public static SurfacePhysicsState CalculateSurfacePhysics(
            string weatherCondition,
            float trackTierBonus,
            float athleteSpeedMps,
            bool isInCurve,
            float curveRadiusMeters,
            Vector3 athleteForward,
            Vector3 windVelocityVector)
        {
            float baseFriction = DryTartanBaseFriction;
            float splash = 0f;

            string w = (weatherCondition ?? "clear").ToLowerInvariant();
            if (w.Contains("rain") || w.Contains("storm") || w.Contains("wet"))
            {
                baseFriction = WetTartanBaseFriction;
                splash = Mathf.Clamp01(athleteSpeedMps / 10.0f);
            }
            else if (w.Contains("cold") || w.Contains("frost") || w.Contains("snow"))
            {
                baseFriction = 0.48f;
            }
            else if (w.Contains("hot") || w.Contains("humid"))
            {
                baseFriction = 0.92f; // Sticky hot synthetic rubber
            }

            // Track tier quality bonus — documented range +0.02..+0.08; clamp so a
            // caller can never push friction past physical bounds with a bad value.
            float finalFriction = Mathf.Clamp(baseFriction + Mathf.Clamp(trackTierBonus, 0f, 0.08f), 0.30f, 1.05f);

            // Curve slip: centripetal demand a = v²/r against the LATERAL grip budget.
            // A sprinting athlete spends most of the friction circle on propulsion and
            // braking impulses — only ~42 % of μ·g is realistically available sideways,
            // which is why a fast bend is felt even on dry tartan and why frost makes
            // the same bend genuinely dangerous.
            const float lateralGripBudget = 0.42f;
            float slipRisk = 0f;
            if (isInCurve && athleteSpeedMps > 3.0f)
            {
                float r = Mathf.Max(10f, curveRadiusMeters > 0.1f ? curveRadiusMeters : StandardCurveRadiusMeters);
                float requiredAcc = (athleteSpeedMps * athleteSpeedMps) / r;
                float maxLateralAcc = finalFriction * 9.81f * lateralGripBudget;
                slipRisk = Mathf.Clamp01((requiredAcc - (maxLateralAcc * 0.70f)) / (maxLateralAcc * 0.30f));
            }

            // Wind calculation: Dot product of wind vector with athlete forward vector
            float effectiveWind = Vector3.Dot(windVelocityVector, athleteForward.normalized);
            bool isLegal = effectiveWind <= MaxLegalWindMps;

            // Wind assist multiplier: approximately ~1.2% speed difference per 1.0 m/s wind in 100m sprint
            float windFactor = 1.0f + (effectiveWind * 0.012f);

            return new SurfacePhysicsState
            {
                frictionCoefficient = finalFriction,
                slipRisk01 = slipRisk,
                effectiveWindMps = effectiveWind,
                windAssistMultiplier = Mathf.Clamp(windFactor, 0.90f, 1.10f),
                puddleSplashIntensity01 = splash,
                isLegalForRecords = isLegal
            };
        }

        public void UpdatePhysics(string weather, float trackTierBonus, float speed, bool inCurve, float radius, Vector3 forward, Vector3 windVector)
        {
            _currentState = CalculateSurfacePhysics(weather, trackTierBonus, speed, inCurve, radius, forward, windVector);
        }
    }
}
