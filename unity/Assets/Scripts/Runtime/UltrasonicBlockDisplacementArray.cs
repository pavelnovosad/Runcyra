using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Ultrasonic 40 kHz Starting Block Micro-Displacement Transducer Array.
    /// Simulates high-frequency ultrasonic Doppler sensors in the starting block pedals:
    /// Measures sub-millimeter foot compression (0.05 mm precision), pre-gun micro-flinches, and instantaneous block push-off ejection velocity.
    /// </summary>
    public class UltrasonicBlockDisplacementArray : MonoBehaviour
    {
        [System.Serializable]
        public struct UltrasonicBlockTelemetry
        {
            public int laneIndex;                // 1 to 8
            public float footCompressionMm;      // 0.05 to 4.50 mm
            public float pushOffAccelerationG;   // 2.5 to 5.8 G
            public bool isPreGunFlinchDetected;  // Displacement before gun > 0.35 mm
            public float transducerFrequencyKhz; // 40.0 kHz
            public string ultrasonicTelemetryLog;
        }

        /// <summary>
        /// Pure static calculation of ultrasonic block pedal displacement.
        /// </summary>
        public static UltrasonicBlockTelemetry SampleDisplacement(
            int lane,
            float measuredCompressionMm,
            bool isGunFired = true)
        {
            int l = Mathf.Clamp(lane, 1, 8);
            bool flinch = !isGunFired && measuredCompressionMm > 0.35f;
            float accelG = Mathf.Clamp(measuredCompressionMm * 1.25f, 2.0f, 5.8f);

            string log = flinch
                ? $"ULTRASONIC WARNING LANE {l}: Micro-flinch {measuredCompressionMm:F2}mm detected before starting gun!"
                : $"ULTRASONIC BLOCK #{l}: {measuredCompressionMm:F2}mm Compression | Peak Ejection: {accelG:F2} G [40 kHz SAMPLING]";

            return new UltrasonicBlockTelemetry
            {
                laneIndex = l,
                footCompressionMm = measuredCompressionMm,
                pushOffAccelerationG = accelG,
                isPreGunFlinchDetected = flinch,
                transducerFrequencyKhz = 40.0f,
                ultrasonicTelemetryLog = log
            };
        }
    }
}
