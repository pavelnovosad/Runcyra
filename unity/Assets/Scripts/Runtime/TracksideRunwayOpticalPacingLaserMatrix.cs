using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Trackside Runway Optical Pacing Laser Matrix & Approach Velocity Scanner.
    /// Simulates Olympic horizontal jumps runway laser arrays: 5-meter interval optical velocity gates,
    /// approach checkmark step accuracy (+/- 1.5 cm), and takeoff board velocity conversion efficiency.
    /// </summary>
    public class TracksideRunwayOpticalPacingLaserMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct RunwayPacingGateTelemetry
        {
            public float runwayDistanceMeters;   // 5m to 45m
            public float approachSpeedMps;       // 6.5 to 10.8 m/s
            public float checkmarkOffsetCm;      // +/- 1.2 cm
            public bool isApproachOnPace;
            public float projectedTakeoffVelocityMps;// e.g. 10.65 m/s
            public string runwayGateDiagnostic;
        }

        /// <summary>
        /// Pure static calculation of runway laser gate approach telemetry.
        /// </summary>
        public static RunwayPacingGateTelemetry SampleRunwayGate(
            float currentRunwayDistanceM,
            float currentApproachSpeedMps,
            float rawCheckmarkStepOffsetCm = 0.8f)
        {
            bool onPace = Mathf.Abs(rawCheckmarkStepOffsetCm) <= 3.0f;
            float projectedTakeoff = Mathf.Min(11.0f, currentApproachSpeedMps * 1.08f);

            string diag = onPace
                ? $"RUNWAY GATE @ {currentRunwayDistanceM:F0}m: Speed {currentApproachSpeedMps:F2} m/s | Checkmark: {rawCheckmarkStepOffsetCm:+0.0;-0.0}cm [OPTIMAL BOARD TARGET]"
                : $"CHECKMARK DRIFT @ {currentRunwayDistanceM:F0}m: Offset {rawCheckmarkStepOffsetCm:+0.0;-0.0}cm risks foul or reaching!";

            return new RunwayPacingGateTelemetry
            {
                runwayDistanceMeters = currentRunwayDistanceM,
                approachSpeedMps = currentApproachSpeedMps,
                checkmarkOffsetCm = rawCheckmarkStepOffsetCm,
                isApproachOnPace = onPace,
                projectedTakeoffVelocityMps = projectedTakeoff,
                runwayGateDiagnostic = diag
            };
        }
    }
}
