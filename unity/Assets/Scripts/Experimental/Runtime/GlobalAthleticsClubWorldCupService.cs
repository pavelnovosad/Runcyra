using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Global Athletics Club World Cup & Franchise Championship Service.
    /// Manages the annual international club tournament: Top 8 track clubs (MVP Jamaica, Bowerman USA, On Athletics, Prague Academy),
    /// multi-discipline team points matrix, and $500,000 EC championship prize purse.
    /// </summary>
    public class GlobalAthleticsClubWorldCupService : MonoBehaviour
    {
        public enum GlobalClubFranchise
        {
            CyraSpeedAcademy_Prague,
            MvpTrackClub_Kingston,
            BowermanTrackClub_Eugene,
            OnAthleticsClub_StMoritz
        }

        [System.Serializable]
        public struct ClubWorldCupResult
        {
            public GlobalClubFranchise franchise;
            public int totalClubTeamPoints;       // e.g. 142 points
            public int championshipRank;          // 1st to 8th
            public bool isWorldCupWinner;
            public long clubPrizePurseRewardEc;  // 500,000 EC for 1st
            public string clubTournamentSummary;
        }

        /// <summary>
        /// Pure static calculation of Club World Cup tournament scoring and rewards.
        /// </summary>
        public static ClubWorldCupResult CalculateClubStanding(
            GlobalClubFranchise club,
            int firstPlaceWinsCount,
            int podiumFinishesCount)
        {
            int points = (firstPlaceWinsCount * 10) + (podiumFinishesCount * 6);
            int rank = points >= 120 ? 1 : (points >= 95 ? 2 : (points >= 75 ? 3 : 5));
            bool won = rank == 1;

            long prize = won ? 500000 : (rank == 2 ? 250000 : (rank == 3 ? 120000 : 50000));

            string summary = won
                ? $"CLUB WORLD CHAMPIONS! {club} lifts the Global Trophy Cup with {points} pts (Prize: {prize:N0} EC)!"
                : $"CLUB WORLD CUP: {club} finished Rank #{rank} with {points} pts.";

            return new ClubWorldCupResult
            {
                franchise = club,
                totalClubTeamPoints = points,
                championshipRank = rank,
                isWorldCupWinner = won,
                clubPrizePurseRewardEc = prize,
                clubTournamentSummary = summary
            };
        }
    }
}
