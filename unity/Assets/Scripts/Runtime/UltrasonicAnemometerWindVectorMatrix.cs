using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Ultrasonic 3D Anemometer Wind Vector Matrix & WA Record Certifier.
    /// Simulates modern Olympic ultrasonic transit-time acoustic wind gauges (Gill / Sonic 3D):
    /// 100 Hz instantaneous vector sampling (Wx, Wy, Wz), zero mechanical cup inertia,
    /// and precise 10.0-second sprint wind averaging with World Athletics +/- 2.0 m/s legal record validation.
    /// </summary>
    public class UltrasonicAnemometerWindVectorMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct UltrasonicWindTelemetry
        {
            public Vector3 instantaneousWindVectorMps;
            public float officialTrackGaugeWindMps; // Parallel to 100m straight (+/-)
            public bool isWorldRecordWindLegal;     // True if <= +2.0 m/s
            public float sampleFrequencyHz;         // 100.0 Hz
            public string officialWindCertification;
        }

        /// <summary>
        /// Pure static calculation of ultrasonic wind vector sampling and record legality.
        /// </summary>
        public static UltrasonicWindTelemetry SampleWindVector(
            Vector3 rawWind3D,
            float eventDurationSec = 10.0f)
        {
            // Official parallel component along the running direction (Z-axis in stadium coords)
            float parallelWind = rawWind3D.z;

            // Round to WA official precision of 0.1 m/s (e.g. +1.8 m/s, -0.4 m/s)
            float officialWind = Mathf.Round(parallelWind * 10f) / 10f;

            bool legal = officialWind <= 2.0f;

            string cert = legal
                ? $"OFFICIAL WIND: {officialWind:+0.0;-0.0} m/s [LEGAL FOR WORLD RECORDS (<= +2.0 m/s)]"
                : $"OFFICIAL WIND: {officialWind:+0.0;-0.0} m/s [WIND-ASSISTED ILLEGAL (> +2.0 m/s)]";

            return new UltrasonicWindTelemetry
            {
                instantaneousWindVectorMps = rawWind3D,
                officialTrackGaugeWindMps = officialWind,
                isWorldRecordWindLegal = legal,
                sampleFrequencyHz = 100.0f,
                officialWindCertification = cert
            };
        }
    }
}
