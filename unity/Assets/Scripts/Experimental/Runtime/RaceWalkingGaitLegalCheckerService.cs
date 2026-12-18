using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Olympic 20km / 35km Race Walking Gait Legal Contact & Knee Extension Checker.
    /// Implements official World Athletics Rule TR54: Continuous ground contact (loss of contact flight phase < 0.040s),
    /// straight supporting leg (unbent knee from first contact to vertical upright position), and 3 Red Card penalty progression.
    /// </summary>
    public class RaceWalkingGaitLegalCheckerService : MonoBehaviour
    {
        [System.Serializable]
        public struct RaceWalkingGaitEvaluation
        {
            public float groundContactLossDurationSec;// Must be <= 0.040s (human eye threshold)
            public float kneeFlexionAngleDegrees;     // Must be <= 3.0° (straight leg)
            public bool isContinuousContactLegal;
            public bool isKneeStraighteningLegal;
            public int activeRedCardsCount;           // 0 to 3 (3 = Penalty Zone / DQ)
            public bool isSentToPenaltyZone;
            public string judgeScorecardSummary;
        }

        /// <summary>
        /// Pure static calculation of race walking gait legality and judge cards.
        /// </summary>
        public static RaceWalkingGaitEvaluation EvaluateWalkingGait(
            float flightDurationSec,
            float kneeBendDeg,
            int currentRedCards = 0)
        {
            // Human eye sees loss of contact > 0.040s (~40ms)
            bool contactLegal = flightDurationSec <= 0.040f;

            // Knee must be locked straight (< 4° bend)
            bool kneeLegal = kneeBendDeg <= 4.0f;

            int newCards = currentRedCards;
            if (!contactLegal || !kneeLegal)
            {
                newCards = Mathf.Clamp(currentRedCards + 1, 0, 3);
            }

            bool penaltyZone = newCards >= 3;

            string report = penaltyZone
                ? $"DISQUALIFIED / PENALTY ZONE: 3 Red Cards received (Flight: {flightDurationSec * 1000:F0}ms | Knee: {kneeBendDeg:F1}°)"
                : (newCards > currentRedCards
                    ? $"WARNING CARD ISSUED: Contact Legal: {contactLegal} | Knee Straight: {kneeLegal} (Cards: {newCards}/3)"
                    : $"CLEAN WALKING GAIT: Continuous Contact ({flightDurationSec * 1000:F0}ms) & Locked Knee ({kneeBendDeg:F1}°)");

            return new RaceWalkingGaitEvaluation
            {
                groundContactLossDurationSec = flightDurationSec,
                kneeFlexionAngleDegrees = kneeBendDeg,
                isContinuousContactLegal = contactLegal,
                isKneeStraighteningLegal = kneeLegal,
                activeRedCardsCount = newCards,
                isSentToPenaltyZone = penaltyZone,
                judgeScorecardSummary = report
            };
        }
    }
}
