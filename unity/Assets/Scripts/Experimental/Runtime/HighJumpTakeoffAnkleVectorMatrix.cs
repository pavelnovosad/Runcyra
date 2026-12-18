using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA High Jump J-Curve Takeoff Plant Ankle 5000 fps Camera Matrix.
    /// Simulates 5000 fps optical cameras embedded flush at the high jump curved apron takeoff plant coordinate:
    /// Measures plant ankle eversion stability (0.14s ground contact), vertical impulse lift vector (7.5g reaction force), and 28.5° centripetal body lean.
    /// </summary>
    public class HighJumpTakeoffAnkleVectorMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct TakeoffAnkleReport
        {
            public float plantContactTimeSec;     // e.g. 0.14 s
            public float verticalLiftImpulseGUnits;// e.g. 7.5 g
            public float centripetalInwardLeanDeg;// e.g. 28.5°
            public bool isTakeoffVectorOptimal;
            public float highSpeedFrameRateFps;   // 5000.0 fps
            public string takeoffAnkleTelemetry;
        }

        /// <summary>
        /// Pure static calculation of high jump takeoff ankle camera tracking.
        /// </summary>
        public static TakeoffAnkleReport InspectTakeoffAnkle(
            float contactSec = 0.14f,
            float impulseG = 7.5f,
            float leanDeg = 28.5f)
        {
            bool optimal = contactSec <= 0.16f && impulseG >= 7.0f && leanDeg >= 25.0f;
            string telemetry = $"HIGH JUMP ANKLE CAM (5000 fps): Contact: {contactSec:F2}s | Vertical Lift: {impulseG:F1}g | Lean: {leanDeg:F1}° [{(optimal ? "FLAWLESS J-CURVE IMPULSE" : "ENERGY SINK / FLAT PLANT")}]";

            return new TakeoffAnkleReport
            {
                plantContactTimeSec = contactSec,
                verticalLiftImpulseGUnits = impulseG,
                centripetalInwardLeanDeg = leanDeg,
                isTakeoffVectorOptimal = optimal,
                highSpeedFrameRateFps = 5000.0f,
                takeoffAnkleTelemetry = telemetry
            };
        }
    }
}
