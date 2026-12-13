using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA World Athletics Relays (Bahamas) & Olympic Qualification Selection Service.
    /// Simulates the official global relay qualification tournament: Automatic Olympic quota slot allocations
    /// (Top 14 nations qualify for Paris/LA), squad exchange chemistry index (0 to 100), and national federation prize purse.
    /// </summary>
    public class WorldRelaysChampionshipSelectionService : MonoBehaviour
    {
        public enum RelayTournamentDiscipline
        {
            Relay_4x100m_Men,
            Relay_4x100m_Women,
            Relay_4x400m_Men,
            Relay_4x400m_Women,
            Relay_4x400m_Mixed
        }

        [System.Serializable]
        public struct WorldRelaysQualificationResult
        {
            public RelayTournamentDiscipline discipline;
            public int finalPlacementRank;       // 1st to 16th
            public bool isOlympicQuotaSecured;   // True if Top 14
            public float squadChemistryScore;    // 0 to 100
            public long federationPrizePurseEc;  // e.g. 40,000 EC for Gold
            public string qualificationStatusSummary;
        }

        /// <summary>
        /// Pure static evaluation of World Relays tournament placement and Olympic qualification.
        /// </summary>
        public static WorldRelaysQualificationResult EvaluateRelayChampionship(
            RelayTournamentDiscipline eventType,
            int finishingRank,
            float squadChemistryRating = 88.0f)
        {
            bool qualified = finishingRank <= 14;

            long prize = finishingRank == 1 ? 50000 : (finishingRank == 2 ? 30000 : (finishingRank == 3 ? 20000 : 8000));

            string summary = qualified
                ? $"OLYMPIC QUOTA SECURED: Rank #{finishingRank} in {eventType} at World Relays! (Prize: {prize:N0} EC | Squad Chemistry: {squadChemistryRating:F0}/100)"
                : $"QUALIFICATION MISSED: Rank #{finishingRank} in {eventType}. Must seek qualification via World Athletics Top-List.";

            return new WorldRelaysQualificationResult
            {
                discipline = eventType,
                finalPlacementRank = finishingRank,
                isOlympicQuotaSecured = qualified,
                squadChemistryScore = squadChemistryRating,
                federationPrizePurseEc = prize,
                qualificationStatusSummary = summary
            };
        }
    }
}
