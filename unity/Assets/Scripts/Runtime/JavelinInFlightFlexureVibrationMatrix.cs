using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Javelin In-Flight Flexure Damping & Aerodynamic 4000 fps Camera Matrix.
    /// Simulates 4000 fps cameras tracking the airborne harmonic oscillation damping of 800g/600g composite javelins:
    /// Measures shaft bending flexure frequency (24 Hz resonance damping), pitch angle of attack (+2.5°), and self-correcting aerodynamic lift stabilization.
    /// </summary>
    public class JavelinInFlightFlexureVibrationMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct JavelinFlightReport
        {
            public float shaftFlexureDampingHz;  // e.g. 24.0 Hz
            public float pitchAngleOfAttackDeg;  // e.g. +2.5°
            public float aerodynamicGlideEfficiencyPct;// e.g. 91.5%
            public bool isShaftFlutterDamped;
            public float highSpeedFrameRateFps;  // 4000.0 fps
            public string javelinFlightTelemetry;
        }

        /// <summary>
        /// Pure static calculation of javelin in-flight flexure damping tracking.
        /// </summary>
        public static JavelinFlightReport InspectJavelinFlight(
            float dampingHz = 24.0f,
            float pitchDeg = 2.5f,
            float glideEffPct = 91.5f)
        {
            bool damped = dampingHz >= 20.0f && pitchDeg >= 1.5f && pitchDeg <= 4.0f;
            string telemetry = $"JAVELIN FLIGHT CAM (4000 fps): Damping: {dampingHz:F1} Hz | Pitch: {pitchDeg:F1}° | Glide Eff: {glideEffPct:F1}% [{(damped ? "PERFECT SELF-STABILIZING GLIDE" : "TURBULENT SHAFT WOBBLE / DRAG")}]";

            return new JavelinFlightReport
            {
                shaftFlexureDampingHz = dampingHz,
                pitchAngleOfAttackDeg = pitchDeg,
                aerodynamicGlideEfficiencyPct = glideEffPct,
                isShaftFlutterDamped = damped,
                highSpeedFrameRateFps = 4000.0f,
                javelinFlightTelemetry = telemetry
            };
        }
    }
}
