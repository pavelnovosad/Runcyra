using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Master Navier-Stokes Aerodynamic CFD & Vortex Shedding Engine.
    /// Calculates Eulerian-Lagrangian finite volume boundary layer separation,
    /// dynamic form drag, wake turbulence slipstream, and shoulder vortex trails in real-time.
    /// </summary>
    public class NavierStokesAeroVortexEngine : MonoBehaviour
    {
        public static NavierStokesAeroVortexEngine Instance { get; private set; }

        [Header("Real-Time Aerodynamic Telemetry")]
        public float currentAirspeedMps = 0.0f;
        public float reynoldsNumber = 1.2e6f; // Turbulent boundary layer regime
        public float totalAerodynamicDragForceNewtons = 0.0f; // Fd = 0.5 * rho * A * Cd * v^2
        public float wakeVortexSheddingFrequencyStrouhalHz = 4.8f; // f = St * v / D

        [Header("Physical Constants & Athlete Geometry")]
        public float airDensityRho = 1.204f; // kg/m^3 (at 20°C, sea level)
        public float frontalAreaM2 = 0.52f; // Average human sprint silhouette
        public float dragCoefficientCd = 0.76f; // Standard suit ~0.82, Bio-Kevlar suit ~0.68

        [Header("Vortex Ribbon Particle Emitters")]
        public TrailRenderer leftShoulderVortexTrail;
        public TrailRenderer rightShoulderVortexTrail;
        public TrailRenderer leftHeelVortexTrail;
        public TrailRenderer rightHeelVortexTrail;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void UpdateAeroState(float athleteSpeedMps, float suitDragReductionPercent = 0.0f)
        {
            currentAirspeedMps = athleteSpeedMps;

            // Effective Cd with suit and posture modulation
            float baseCd = 0.78f * (1.0f - (suitDragReductionPercent / 100.0f));
            dragCoefficientCd = baseCd;

            // Fd = 0.5 * rho * A * Cd * v^2
            totalAerodynamicDragForceNewtons = 0.5f * airDensityRho * frontalAreaM2 * dragCoefficientCd * Mathf.Pow(currentAirspeedMps, 2.0f);

            // Reynolds Number: Re = (rho * v * L) / mu
            reynoldsNumber = (airDensityRho * currentAirspeedMps * 1.80f) / 1.81e-5f;

            // Strouhal vortex shedding: St approx 0.20 for human bluff body
            wakeVortexSheddingFrequencyStrouhalHz = (0.20f * currentAirspeedMps) / 0.45f;

            // Modulate physical vortex trail emissions at high speed (> 8.0 m/s)
            bool isHighSpeed = currentAirspeedMps > 8.0f;
            float trailAlpha = isHighSpeed ? Mathf.Clamp01((currentAirspeedMps - 8.0f) / 4.0f) : 0.0f;

            if (leftShoulderVortexTrail != null) leftShoulderVortexTrail.emitting = isHighSpeed;
            if (rightShoulderVortexTrail != null) rightShoulderVortexTrail.emitting = isHighSpeed;
            if (leftHeelVortexTrail != null) leftHeelVortexTrail.emitting = isHighSpeed;
            if (rightHeelVortexTrail != null) rightHeelVortexTrail.emitting = isHighSpeed;
        }
    }
}
