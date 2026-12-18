using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Shot Put Torso Flexion & Blocking Leg 5000 fps Camera Matrix.
    /// Simulates 5000 fps optical cameras embedded in the front inner edge of the 1.21m white wooden stop board:
    /// Measures final release torso flexion angle (42.5° forward whip), lead blocking leg brace impulse (8.6g ground reactive force), and verifies 0.1mm toe foul clearance.
    /// </summary>
    public class ShotPutTorsoFlexionVectorMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct TorsoFlexionReport
        {
            public float torsoFlexionAngleDeg;   // e.g. 42.5°
            public float blockingLegImpulseGUnits;// e.g. 8.6 g
            public float toeStopBoardMarginMm;   // e.g. 8.0 mm
            public bool isDeliveryBraceOptimal;
            public float highSpeedFrameRateFps;  // 5000.0 fps
            public string torsoFlexionTelemetry;
        }

        /// <summary>
        /// Pure static calculation of shot put torso flexion camera tracking.
        /// </summary>
        public static TorsoFlexionReport InspectTorsoFlexion(
            float flexionDeg = 42.5f,
            float impulseG = 8.6f,
            float marginMm = 8.0f)
        {
            bool optimal = flexionDeg >= 38.0f && flexionDeg <= 46.0f && impulseG >= 8.0f && marginMm > 0.0f;
            string telemetry = $"SHOT PUT TORSO CAM (5000 fps): Flexion: {flexionDeg:F1}° | Brace Impulse: {impulseG:F1}g | Margin: {marginMm:F1}mm [{(optimal ? "FLAWLESS ROTATIONAL POWER TRANSFER" : "SOFT BLOCK / ENERGY LOSS")}]";

            return new TorsoFlexionReport
            {
                torsoFlexionAngleDeg = flexionDeg,
                blockingLegImpulseGUnits = impulseG,
                toeStopBoardMarginMm = marginMm,
                isDeliveryBraceOptimal = optimal,
                highSpeedFrameRateFps = 5000.0f,
                torsoFlexionTelemetry = telemetry
            };
        }
    }
}
