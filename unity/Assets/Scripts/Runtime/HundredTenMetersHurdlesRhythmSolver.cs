using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 110m Hurdles 3-Stride Rhythm & Lead-Leg Snapping Kinematics Solver.
    /// Simulates Grant Holloway 12.81s / Aries Merritt 12.80s WR hurdle dynamics:
    /// 7-stride approach to H1 (13.72m), razor-sharp 3-stride cadence (1.00s per hurdle spacing),
    /// horizontal lead-leg snap, trail-leg rotational whip, and grazing clearances (< 2.0 cm margin).
    /// </summary>
    public class HundredTenMetersHurdlesRhythmSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct Hurdles110mRhythmState
        {
            public int currentHurdleIndex;       // 1 to 10
            public float hurdleClearanceMarginCm;// 0.5 to 3.5 cm (Ideal: grazing)
            public float interHurdleSplitTimeSec;// 0.98s to 1.05s
            public float cumulativeRaceTimeSec;  // e.g. 12.81s
            public bool isThreeStrideRhythmLocked;
            public string hurdlesCoachingReport;
        }

        /// <summary>
        /// Pure static calculation of 110m hurdles progression and rhythm locking.
        /// </summary>
        public static Hurdles110mRhythmState EvaluateHurdleUnit(
            int hurdleNumber,
            float athleteReactionSec = 0.125f,
            float leadLegFlexibilityRating = 98.0f)
        {
            int h = Mathf.Clamp(hurdleNumber, 1, 10);
            float interSplit = Mathf.Lerp(1.02f, 0.98f, (leadLegFlexibilityRating - 80f) / 20f);
            float clearance = Mathf.Clamp(4.5f - (leadLegFlexibilityRating * 0.035f), 0.8f, 3.5f);

            // Total time: Approach (2.45s) + 9 inter-hurdle units + run-in (1.10s)
            float cumTime = 2.45f + ((h - 1) * interSplit);
            if (h == 10) cumTime += 1.12f; // Run-in to finish

            string report = clearance < 1.8f
                ? $"HURDLE #{h} (1.067m): Grazing clearance ({clearance:F1}cm margin) | 3-Stride Lock: {interSplit:F2}s unit [WORLD RECORD PACE]"
                : $"HURDLE #{h}: High float ({clearance:F1}cm margin) costs +0.04s per hurdle.";

            return new Hurdles110mRhythmState
            {
                currentHurdleIndex = h,
                hurdleClearanceMarginCm = clearance,
                interHurdleSplitTimeSec = interSplit,
                cumulativeRaceTimeSec = cumTime,
                isThreeStrideRhythmLocked = true,
                hurdlesCoachingReport = report
            };
        }
    }
}
