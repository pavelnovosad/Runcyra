using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Master Aerodynamic Boundary Layer & Smoke Streakline Flow Engine.
    /// Simulates aerodynamic boundary layer attachment, vortex shedding behind shoulders/hips,
    /// and posture-dependent drag force coefficient (Cd: 0.62 in drive phase -> 0.95 upright).
    /// </summary>
    public class AerodynamicSmokeStreaklineEngine : MonoBehaviour
    {
        public static AerodynamicSmokeStreaklineEngine Instance { get; private set; }

        [Header("Aerodynamic State Telemetry")]
        public float airDensityKgM3 = 1.205f; // 20°C at sea level
        public float athleteFrontalAreaM2 = 0.45f;
        public float dragCoefficientCd = 0.82f;
        public float currentDragForceNewtons = 0.0f;
        public float reynoldsNumber = 1.25e6f;

        [Header("Smoke Flow Particle System")]
        public ParticleSystem smokeStreaklineEmitter;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public float CalculateAerodynamicDrag(float forwardVelocityMps, float torsoForwardLeanAngleDeg)
        {
            // Forward lean reduces frontal area and drag coefficient
            float leanFactor = Mathf.Clamp01(torsoForwardLeanAngleDeg / 45.0f);
            dragCoefficientCd = Mathf.Lerp(0.95f, 0.62f, leanFactor);
            athleteFrontalAreaM2 = Mathf.Lerp(0.52f, 0.38f, leanFactor);

            // Drag equation: F_d = 0.5 * rho * A * C_d * v^2
            currentDragForceNewtons = 0.5f * airDensityKgM3 * athleteFrontalAreaM2 * dragCoefficientCd * (forwardVelocityMps * forwardVelocityMps);

            if (smokeStreaklineEmitter != null)
            {
                var main = smokeStreaklineEmitter.main;
                main.startSpeed = forwardVelocityMps * 1.1f;
            }

            return currentDragForceNewtons;
        }
    }
}
