using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Club Tournament & World Relays Cup Engine.
    /// Simulates 4-athlete club team relay competitions (4x100m, 4x400m, Mixed 4x400m),
    /// baton exchange synergy bonuses, overall team finish times, and global club league standings.
    /// </summary>
    public class ClubTournamentCupService : MonoBehaviour
    {
        public enum RelayCategory
        {
            Men4x100m,
            Women4x100m,
            Men4x400m,
            Mixed4x400m
        }

        [System.Serializable]
        public struct ClubRelayTeam
        {
            public string clubName;
            public string clubTag;              // e.g. "PRG", "BER", "LON", "TYO"
            public float leg1SplitSec;          // Lead-off leg
            public float leg2SplitSec;          // Backstretch flyer
            public float leg3SplitSec;          // Curve specialist
            public float leg4SplitSec;          // Anchor sprinter
            public float batonSynergyRating01;  // 0.0 to 1.0 (team chemistry)
        }

        [System.Serializable]
        public struct TournamentRaceResult
        {
            public string clubName;
            public float grossSumTimeSec;
            public float batonSynergyBonusSec; // Time shaved off from slick passes (up to -0.60s)
            public float officialFinalTimeSec;
            public int championshipPointsAwarded;
            public string resultSummary;
        }

        /// <summary>
        /// Pure static calculation of club relay team result.
        /// </summary>
        public static TournamentRaceResult CalculateRelayResult(ClubRelayTeam team, int tournamentPlacing)
        {
            float rawTime = team.leg1SplitSec + team.leg2SplitSec + team.leg3SplitSec + team.leg4SplitSec;
            
            // Baton chemistry bonus: 3 exchanges can save up to 0.60s total
            float synergyBonus = Mathf.Clamp01(team.batonSynergyRating01) * 0.60f;
            float finalTime = Mathf.Max(35.0f, rawTime - synergyBonus);
            finalTime = Mathf.Round(finalTime * 100f) / 100f;

            int pts = tournamentPlacing switch
            {
                1 => 25,
                2 => 18,
                3 => 15,
                4 => 12,
                5 => 10,
                6 => 8,
                7 => 6,
                8 => 4,
                _ => 1
            };

            string summary = $"{team.clubName} [{team.clubTag}] | {finalTime:F2}s (Synergy: -{synergyBonus:F2}s) | +{pts} Cup Pts";

            return new TournamentRaceResult
            {
                clubName = team.clubName,
                grossSumTimeSec = rawTime,
                batonSynergyBonusSec = synergyBonus,
                officialFinalTimeSec = finalTime,
                championshipPointsAwarded = pts,
                resultSummary = summary
            };
        }
    }
}
