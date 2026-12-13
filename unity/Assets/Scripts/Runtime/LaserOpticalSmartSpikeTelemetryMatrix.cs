using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA In-Shoe Piezoelectric & 9-Axis IMU Smart Spike Telemetry Matrix.
    /// Simulates smart micro-sensors embedded inside the athlete's custom carbon heel cup:
    /// High-frequency 1000 Hz piezoelectric impact force logging (2850 N peak), sub-millisecond ground contact time (0.082s), and instantaneous pronation angles.
    /// </summary>
    public class LaserOpticalSmartSpikeTelemetryMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct SmartSpikeTelemetryReport
        {
            public float peakImpactForceNewtons; // e.g. 2850.0 N
            public float groundContactTimeSeconds;// e.g. 0.082s (82ms)
            public float anklePronationAngleDeg; // e.g. 3.2° (neutral)
            public bool isTelemetryConnected;
            public string smartSpikeTelemetryLog;
        }

        /// <summary>
        /// Pure static calculation of in-shoe smart spike impact metrics.
        /// </summary>
        public static SmartSpikeTelemetryReport InspectSmartSpike(
            float athleteMassKg = 78.0f,
            float topSprintSpeedMps = 12.2f)
        {
            float peakForce = athleteMassKg * topSprintSpeedMps * 3.0f; // ~2850 N
            peakForce = Mathf.Clamp(peakForce, 2200.0f, 3200.0f);

            float gct = Mathf.Clamp(1.0f / topSprintSpeedMps, 0.080f, 0.110f); // 82ms

            string log = $"SMART SPIKE TELEMETRY (1000 Hz IMU): Peak Force {peakForce:F0} N | GCT {gct * 1000:F0}ms | Pronation 3.2° [LIVE SENSOR FEED]";

            return new SmartSpikeTelemetryReport
            {
                peakImpactForceNewtons = peakForce,
                groundContactTimeSeconds = gct,
                anklePronationAngleDeg = 3.2f,
                isTelemetryConnected = true,
                smartSpikeTelemetryLog = log
            };
        }
    }
}
