using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 400m Hurdles Stride Rhythm (13-14-15 Strides) & Alternate Lead Leg Solver.
    /// Simulates Karsten Warholm / Rai Benjamin / Sydney McLaughlin 13-stride mastery,
    /// seamless transitions between Left and Right lead legs, and fatigue-induced rhythm changes under 20 mmol/L lactate.
    /// </summary>
    public class Hurdles400mStridePatternSolver : MonoBehaviour
    {
        public enum HurdleLeadLeg
        {
            LeftLegLead,
            RightLegLead
        }

        [System.Serializable]
        public struct HurdleSegmentRhythmState
        {
            public int hurdleNumber;             // 1 to 10 hurdles (35m inter-hurdle spacing)
            public int strideCountForSegment;    // 13, 14, or 15 strides
            public HurdleLeadLeg leadLegUsed;
            public float hurdleClearanceLossSec; // +0.00s (smooth) to +0.22s (stutter step)
            public bool isStutterStepTriggered;  // True if forced stride chop before takeoff
            public string rhythmSegmentSummary;
        }

        /// <summary>
        /// Pure static calculation of 400m hurdle stride pattern and lead leg clearance.
        /// </summary>
        public static HurdleSegmentRhythmState EvaluateHurdleSegment(
            int hurdleIndex,
            float currentFatiguePct,
            int targetStridePattern = 13,
            bool canLeadWithBothLegs = true)
        {
            int strides = targetStridePattern;

            // Severe fatigue (Hurdles 7 to 10) forces transition to 14 or 15 strides
            if (hurdleIndex >= 7 && currentFatiguePct > 65.0f)
            {
                strides = targetStridePattern + 1; // e.g. 14 strides
            }
            if (hurdleIndex >= 9 && currentFatiguePct > 85.0f)
            {
                strides = targetStridePattern + 2; // e.g. 15 strides
            }

            // In 14-stride rhythm, alternate lead leg is required
            HurdleLeadLeg leadLeg = (strides % 2 == 1)
                ? HurdleLeadLeg.LeftLegLead
                : (canLeadWithBothLegs ? HurdleLeadLeg.RightLegLead : HurdleLeadLeg.LeftLegLead);

            // Stutter step occurs if forced to use preferred leg on an even stride count
            bool stutter = (strides % 2 == 0) && !canLeadWithBothLegs;
            float loss = stutter ? 0.22f : (strides == 13 ? 0.00f : 0.06f);

            string report = stutter
                ? $"HURDLE #{hurdleIndex}: STUTTER STEP! Forced chop to find left leg (+{loss:F2}s loss)"
                : $"HURDLE #{hurdleIndex}: Smooth {strides}-Stride Rhythm ({leadLeg}) | Loss: +{loss:F2}s";

            return new HurdleSegmentRhythmState
            {
                hurdleNumber = hurdleIndex,
                strideCountForSegment = strides,
                leadLegUsed = leadLeg,
                hurdleClearanceLossSec = loss,
                isStutterStepTriggered = stutter,
                rhythmSegmentSummary = report
            };
        }
    }
}
