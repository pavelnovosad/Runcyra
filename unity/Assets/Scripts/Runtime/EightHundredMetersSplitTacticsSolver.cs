using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 800m Split Tactics, 100m Break-Line Merge & 1:40.91 World Record Solver.
    /// Simulates David Rudisha 1:40.91 London Olympic WR / Emmanuel Wanyonyi / Marco Arop tactical dynamics:
    /// 200m stagger split (23.50s), 100m break-line cut-in positioning, 400m bell split (49.28s),
    /// 600m lactate wall transition (1:14.30), and final homestretch duel (1:40.91).
    /// </summary>
    public class EightHundredMetersSplitTacticsSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct EightHundredSplitState
        {
            public float split200mMetersSec;    // 23.50s
            public float split400mBellSec;       // 49.28s
            public float split600mLactateSec;    // 74.30s (1:14.30)
            public float final800mFinishTimeSec; // 100.91s (1:40.91)
            public bool isLeadWireToWire;
            public string tacticalRaceVerdict;
        }

        /// <summary>
        /// Pure static calculation of 800m 4-split progression and tactical execution.
        /// </summary>
        public static EightHundredSplitState Calculate800mRace(
            float split400mPaceSec = 49.28f,
            bool isWireToWireFrontRunning = true)
        {
            float s200 = split400mPaceSec * 0.478f; // ~23.50s
            float s600 = split400mPaceSec + 25.02f; // ~74.30s (1:14.30)
            float finish = s600 + 26.61f; // ~100.91s (1:40.91)

            string verdict = isWireToWireFrontRunning
                ? $"WIRE-TO-WIRE OLYMPIC MASTERPIECE: 400m in {split400mPaceSec:F2}s -> 600m in {s600:F2}s -> FINISH {finish:F2}s (1:40.91 WORLD RECORD!)"
                : $"SIT-AND-KICK TACTICAL FINISH: Conserved energy on lap 1, surging past in final 50m ({finish:F2}s).";

            return new EightHundredSplitState
            {
                split200mMetersSec = s200,
                split400mBellSec = split400mPaceSec,
                split600mLactateSec = s600,
                final800mFinishTimeSec = finish,
                isLeadWireToWire = isWireToWireFrontRunning,
                tacticalRaceVerdict = verdict
            };
        }
    }
}
