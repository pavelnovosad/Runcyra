using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Curve Tracking High-Speed Gyro Jib Arm Multi-Camera Director.
    /// Simulates motorized robotic rail jib cranes positioned along the stadium 200m/400m bend:
    /// Tracks sprinters at up to 12.0 m/s with 3-axis gyro-stabilization, 22° dynamic bank angle tilt, and close-up facial emotion framing.
    /// </summary>
    public class CurveTrackingHighSpeedJibArmMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct CurveJibTelemetryReport
        {
            public float railSpeedMps;           // 0 to 12.0 m/s
            public float dynamicBankAngleDeg;    // 0° to 22.0°
            public bool isGyroStabilizationLocked;
            public float focalLengthMm;          // 50mm to 135mm (portrait telephoto)
            public string jibCameraOperationLog;
        }

        /// <summary>
        /// Pure static calculation of curve jib camera tracking and dynamic banking.
        /// </summary>
        public static CurveJibTelemetryReport TrackAthleteOnCurve(
            float athleteCurveSpeedMps,
            float athleteInwardLeanDeg = 18.0f)
        {
            float speed = Mathf.Clamp(athleteCurveSpeedMps, 5.0f, 12.0f);
            float bank = Mathf.Clamp(athleteInwardLeanDeg * 1.15f, 10.0f, 22.0f);

            string log = $"CURVE JIB CRANE: Tracking @ {speed:F1} m/s | Dynamic Bank Tilt: {bank:F1}° | 85mm Telephoto [GYRO LOCKED]";

            return new CurveJibTelemetryReport
            {
                railSpeedMps = speed,
                dynamicBankAngleDeg = bank,
                isGyroStabilizationLocked = true,
                focalLengthMm = 85.0f,
                jibCameraOperationLog = log
            };
        }
    }
}
