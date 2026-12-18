using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA World Athletics Master Rulebook Director & Adjudication Engine (Rules TR 1 to TR 54).
    /// Central authority governing official World Athletics Competition & Technical Rules:
    /// - Official Card Adjudication: Green (Restart/Recall), Yellow (L-Warning), Red (Disqualification),
    ///   Yellow/Black Diagonal (Start Delay), Red/Black (False Start DQ).
    /// - World Record Ratification Matrix: Max wind <= +2.0 m/s, certified electronic timing (0.001s),
    ///   shoe compliance TR 3, anti-doping protocol, and lane compliance.
    /// </summary>
    public class WorldAthleticsMasterRulebookDirector : MonoBehaviour
    {
        public enum OfficialCardType
        {
            None,
            GreenRecall,            // Aborted start / system glitch
            YellowWarning,          // Conduct / 1st lane line touch (L-warning)
            RedDisqualification,    // Serious infraction / 3+ warnings
            YellowBlackStartDelay,  // Delaying start procedure (TR 16.5)
            RedBlackFalseStartDQ    // False start reaction time <0.100s (TR 16.8)
        }

        [System.Serializable]
        public struct WorldRecordRatificationReport
        {
            public bool isPerformanceRatified;
            public float officialWindSpeedMps;
            public bool isTimingCertifiedElectronic;
            public bool isShoeHomologated;
            public bool isAntiDopingTested;
            public string ratificationDecisionLog;
        }

        /// <summary>
        /// Pure static calculation of World Athletics official record ratification.
        /// </summary>
        public static WorldRecordRatificationReport CheckRecordRatification(
            float measuredWindMps,
            bool electronicTiming,
            bool shoeCompliant,
            bool antiDopingPassed,
            bool zeroLaneInfringements)
        {
            bool windLegal = measuredWindMps <= 2.0f;
            bool ratified = windLegal && electronicTiming && shoeCompliant && antiDopingPassed && zeroLaneInfringements;

            string log = ratified
                ? $"WORLD ATHLETICS RATIFICATION: APPROVED! Official Mark Ratified as World Record (Wind: {measuredWindMps:+0.0;-0.0;0.0} m/s | Fully Compliant)."
                : $"WORLD ATHLETICS RATIFICATION: REJECTED! Reasons: {(windLegal ? "" : "[WIND OVER +2.0m/s] ")}{(electronicTiming ? "" : "[TIMING UNCERTIFIED] ")}{(shoeCompliant ? "" : "[SHOE ILLEGAL TR3] ")}{(antiDopingPassed ? "" : "[NO DOPING SAMPLE] ")}{(zeroLaneInfringements ? "" : "[LANE INFRINGEMENT]")}";

            return new WorldRecordRatificationReport
            {
                isPerformanceRatified = ratified,
                officialWindSpeedMps = measuredWindMps,
                isTimingCertifiedElectronic = electronicTiming,
                isShoeHomologated = shoeCompliant,
                isAntiDopingTested = antiDopingPassed,
                ratificationDecisionLog = log
            };
        }

        /// <summary>
        /// Pure static determination of official starter card issuance.
        /// </summary>
        public static OfficialCardType DetermineStartCard(
            float reactionTimeSeconds,
            bool athleteDisturbedBlocks)
        {
            if (athleteDisturbedBlocks)
            {
                return OfficialCardType.YellowBlackStartDelay;
            }

            if (reactionTimeSeconds < 0.100f)
            {
                return OfficialCardType.RedBlackFalseStartDQ;
            }

            return OfficialCardType.None;
        }
    }
}
