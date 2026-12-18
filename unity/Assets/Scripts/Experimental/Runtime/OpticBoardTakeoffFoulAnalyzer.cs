using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Optic Board Takeoff 2000 fps Foul Analyzer & Micro-Overhang Scanner.
    /// Simulates official Olympic horizontal jump optical takeoff line cameras (replacing legacy plasticine):
    /// 2000 fps edge-aligned optical sensor, 0.1 mm micro-overhang detection beyond the 0.0 mm foul plane,
    /// and instant high-definition freeze-frame adjudication for stadium video jumbotrons.
    /// </summary>
    public class OpticBoardTakeoffFoulAnalyzer : MonoBehaviour
    {
        [System.Serializable]
        public struct TakeoffFoulVerdict
        {
            public float toeEdgePositionOffsetMm;// -45.0 mm (behind board) to +12.0 mm (foul)
            public bool isLegalJump;
            public float opticalSensorFrameRateFps;// 2000.0 fps
            public float measurementToleranceMm; // 0.1 mm
            public string officialJudgesVerdict;
        }

        /// <summary>
        /// Pure static calculation of optical takeoff plane adjudication.
        /// </summary>
        public static TakeoffFoulVerdict AdjudicateTakeoff(
            float toeOverhangMm)
        {
            bool legal = toeOverhangMm <= 0.0f;

            string verdict = legal
                ? $"LEGAL TAKEOFF: Toe {Mathf.Abs(toeOverhangMm):F1} mm behind foul plane [WHITE FLAG CONFIRMED]"
                : $"FOUL DETECTED: Toe breached optical vertical plane by +{toeOverhangMm:F1} mm [RED FLAG]";

            return new TakeoffFoulVerdict
            {
                toeEdgePositionOffsetMm = toeOverhangMm,
                isLegalJump = legal,
                opticalSensorFrameRateFps = 2000.0f,
                measurementToleranceMm = 0.1f,
                officialJudgesVerdict = verdict
            };
        }
    }
}
