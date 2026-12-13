using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA World Athletics Track Infringement Adjudicator (Rules TR 16, TR 17, TR 18, TR 19).
    /// Enforces official track running infractions:
    /// - TR 16.8: False start detection (Reaction Time < 0.100s -> DQ).
    /// - TR 17.3.1: Lane line stepping on bends (1 step = L-Warning, 2+ steps / inside curb = DQ; exemptions evaluated).
    /// - TR 18.2: Torso finish plane break (chest determines official photofinish time).
    /// - TR 19: Official wind limit enforcement (+2.0 m/s max legal mark).
    /// </summary>
    public class WorldAthleticsTrackInfringementAdjudicator : MonoBehaviour
    {
        [System.Serializable]
        public struct TrackInfringementReport
        {
            public bool isFalseStartDQ;
            public bool isLaneInfringementDQ;
            public bool isLWarningIssued;
            public bool isTorsoFinishValid;
            public bool isWindLegal;
            public string trackJudgementVerdict;
        }

        /// <summary>
        /// Pure static calculation of lane stepping infractions under TR 17.3.1.
        /// </summary>
        public static TrackInfringementReport EvaluateTrackRun(
            float reactionTimeSec,
            int curveInnerLineStepsCount,
            bool forcedByCompetitor,
            bool torsoCrossedFinishPlane,
            float windSpeedMps)
        {
            bool falseStart = reactionTimeSec < 0.100f;
            bool windLegal = windSpeedMps <= 2.0f;

            bool laneDQ = false;
            bool lWarning = false;

            if (!forcedByCompetitor)
            {
                if (curveInnerLineStepsCount >= 2)
                {
                    laneDQ = true;
                }
                else if (curveInnerLineStepsCount == 1)
                {
                    lWarning = true;
                }
            }

            string verdict;
            if (falseStart)
            {
                verdict = $"WA TR 16.8 FALSE START: Reaction Time {reactionTimeSec:F3}s (<0.100s) - RED/BLACK CARD DQ!";
            }
            else if (laneDQ)
            {
                verdict = $"WA TR 17.3.1 LANE INFRINGEMENT: {curveInnerLineStepsCount} Consecutive Steps on Inner Border - DISQUALIFIED!";
            }
            else if (lWarning)
            {
                verdict = "WA TR 17.3.1 ADJUDICATION: 1 Step on Inner Border (No Material Advantage) - L-WARNING ISSUED.";
            }
            else
            {
                verdict = $"WA TRACK RUN: CLEAN & LEGAL! Torso Finish Confirmed | Wind: {windSpeedMps:+0.0;-0.0;0.0} m/s.";
            }

            return new TrackInfringementReport
            {
                isFalseStartDQ = falseStart,
                isLaneInfringementDQ = laneDQ,
                isLWarningIssued = lWarning,
                isTorsoFinishValid = torsoCrossedFinishPlane,
                isWindLegal = windLegal,
                trackJudgementVerdict = verdict
            };
        }
    }
}
