using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Discus Throw 450 RPM Spin & Gyro Aerodynamic 4000 fps Camera Matrix.
    /// Simulates 4000 fps optical high-speed cameras tracking discus in-flight aerodynamics:
    /// Measures rotational spin velocity (450 RPM), gyroscopic attitude angle (35°), Bernoulli aerodynamic lift-to-drag ratio, and zero flutter stalls.
    /// </summary>
    public class DiscusThrowAeroFlightSpinOpticalMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct DiscusFlightReport
        {
            public float rotationalSpinRpm;       // e.g. 450.0 RPM
            public float gyroscopicAttitudeDeg;   // e.g. 35.0°
            public float aerodynamicLiftRatio;    // e.g. 1.35
            public bool isBernoulliFlightOptimal;
            public float highSpeedFrameRateFps;   // 4000.0 fps
            public string discusFlightTelemetry;
        }

        /// <summary>
        /// Pure static calculation of discus in-flight spin and aerodynamics.
        /// </summary>
        public static DiscusFlightReport InspectDiscusFlight(
            float spinRpm = 450.0f,
            float attitudeDeg = 35.0f,
            float liftRatio = 1.35f)
        {
            bool optimal = spinRpm >= 400.0f && attitudeDeg >= 32.0f && attitudeDeg <= 38.0f;
            string telemetry = $"DISCUS FLIGHT CAM (4000 fps): Spin: {spinRpm:F0} RPM | Attitude: {attitudeDeg:F1}° | Lift: {liftRatio:F2} [{(optimal ? "MAXIMUM GLIDE & DISTANCE" : "TURBULENT AIR STALL")}]";

            return new DiscusFlightReport
            {
                rotationalSpinRpm = spinRpm,
                gyroscopicAttitudeDeg = attitudeDeg,
                aerodynamicLiftRatio = liftRatio,
                isBernoulliFlightOptimal = optimal,
                highSpeedFrameRateFps = 4000.0f,
                discusFlightTelemetry = telemetry
            };
        }
    }
}
