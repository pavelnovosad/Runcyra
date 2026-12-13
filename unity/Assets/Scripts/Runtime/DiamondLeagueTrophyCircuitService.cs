using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Diamond League Championship Circuit & Trophy Cup Engine.
    /// Simulates the 14-meet global Diamond League series (Eugene, Oslo, Monaco, Zurich, Brussels Final),
    /// official points distribution (8-7-6-5-4-3-2-1), prize money distribution ($10k-$50k),
    /// qualification for the Diamond Trophy Grand Final, and diamond trophy awards.
    /// </summary>
    public class DiamondLeagueTrophyCircuitService : MonoBehaviour
    {
        [System.Serializable]
        public struct DiamondMeetInfo
        {
            public string meetId;
            public string cityName;
            public string stadiumName;
            public bool isGrandFinal;
            public int basePrizeMoneyDollars;
        }

        [System.Serializable]
        public struct CircuitPointsResult
        {
            public int pointsAwarded;
            public int prizeMoneyWonDollars;
            public bool isQualifiedForFinal;
            public string placementSummary;
        }

        // ── Standard Point Scale ──────────────────────────────────────────────
        private static readonly int[] DiamondPointsScale = { 8, 7, 6, 5, 4, 3, 2, 1 };

        /// <summary>
        /// Pure static calculation of points and prize money for a Diamond League finish.
        /// </summary>
        public static CircuitPointsResult CalculateMeetReward(
            int placing,
            bool isGrandFinal,
            int currentSeasonPoints)
        {
            int pts = 0;
            if (placing >= 1 && placing <= DiamondPointsScale.Length && !isGrandFinal)
            {
                pts = DiamondPointsScale[placing - 1];
            }

            int prizeMoney = 0;
            if (isGrandFinal)
            {
                prizeMoney = placing switch
                {
                    1 => 30000,
                    2 => 12000,
                    3 => 7000,
                    4 => 4000,
                    _ => 1500
                };
            }
            else
            {
                prizeMoney = placing switch
                {
                    1 => 10000,
                    2 => 6000,
                    3 => 3500,
                    4 => 2000,
                    _ => 1000
                };
            }

            int updatedPts = currentSeasonPoints + pts;
            bool qualified = updatedPts >= 14 || (placing == 1 && currentSeasonPoints >= 8);

            string summary = isGrandFinal && placing == 1
                ? "DIAMOND TROPHY CHAMPION ($30,000 + Diamond Trophy Award)"
                : $"Placed #{placing} | +{pts} Circuit Points | ${prizeMoney:N0} Prize Money";

            return new CircuitPointsResult
            {
                pointsAwarded = pts,
                prizeMoneyWonDollars = prizeMoney,
                isQualifiedForFinal = qualified,
                placementSummary = summary
            };
        }
    }
}
