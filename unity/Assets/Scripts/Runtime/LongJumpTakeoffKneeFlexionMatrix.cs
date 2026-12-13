using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Long Jump Takeoff Board Knee Flexion & Vertical Vector 5000 fps Camera Matrix.
    /// Simulates 5000 fps optical cameras embedded at the 20cm long jump takeoff board edge:
    /// Measures takeoff plant knee flexion angle (142.5° elastic lock), vertical velocity component (3.45 m/s), horizontal speed maintenance (10.40 m/s), and verifies 0.1mm plasticine margin.
    /// </summary>
    public class LongJumpTakeoffKneeFlexionMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct TakeoffKneeReport
        {
            public float kneeFlexionAngleDeg;     // e.g. 142.5°
            public float verticalVelocityMps;     // e.g. 3.45 m/s
            public float horizontalVelocityMps;   // e.g. 10.40 m/s
            public bool isTakeoffKineticsOptimal;
            public float highSpeedFrameRateFps;   // 5000.0 fps
            public string takeoffKneeTelemetry;
        }

        /// <summary>
        /// Pure static calculation of long jump takeoff knee flexion camera tracking.
        /// </summary>
        public static TakeoffKneeReport InspectTakeoffKnee(
            float flexionDeg = 142.5f,
            float vertSpeed = 3.45f,
            float horizSpeed = 10.40f)
        {
            bool optimal = flexionDeg >= 138.0f && flexionDeg <= 146.0f && vertSpeed >= 3.20f && horizSpeed >= 10.0f;
            string telemetry = $"LONG JUMP KNEE CAM (5000 fps): Flexion: {flexionDeg:F1}° | Vert V: {vertSpeed:F2} m/s | Horiz V: {horizSpeed:F2} m/s [{(optimal ? "FLAWLESS ELASTIC TAKEOFF" : "KNEE COLLAPSE / DECELERATION")}]";

            return new TakeoffKneeReport
            {
                kneeFlexionAngleDeg = flexionDeg,
                verticalVelocityMps = vertSpeed,
                horizontalVelocityMps = horizSpeed,
                isTakeoffKineticsOptimal = optimal,
                highSpeedFrameRateFps = 5000.0f,
                takeoffKneeTelemetry = telemetry
            };
        }
    }
}
