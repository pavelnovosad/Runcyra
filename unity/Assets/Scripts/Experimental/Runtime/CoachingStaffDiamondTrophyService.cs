using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Coaching Staff Diamond Trophy & Masterclass Ring Service.
    /// Manages head coach career progression: World Athletics Coach of the Year honors,
    /// Diamond League coaching rings, and +25% acceleration to youth academy athlete progression.
    /// </summary>
    public class CoachingStaffDiamondTrophyService : MonoBehaviour
    {
        public enum MasterCoachRank
        {
            CertifiedNationalCoach,
            DiamondLeagueEliteCoach,
            WorldAthleticsMasterLegendCoach
        }

        [System.Serializable]
        public struct CoachAccoladeProfile
        {
            public MasterCoachRank coachRank;
            public string coachName;
            public int athleteGoldMedalsMentored;
            public float squadProgressionBoostPct; // +10% to +28%
            public bool hasDiamondChampionshipRing;
            public string coachProfileManifest;
        }

        /// <summary>
        /// Pure static evaluation of coaching accolades and squad training boosts.
        /// </summary>
        public static CoachAccoladeProfile EvaluateCoachAccolades(
            string name,
            int goldMedalsCount)
        {
            MasterCoachRank rank;
            float boost;
            bool ring;

            if (goldMedalsCount >= 6)
            {
                rank = MasterCoachRank.WorldAthleticsMasterLegendCoach;
                boost = 28.0f;
                ring = true;
            }
            else if (goldMedalsCount >= 2)
            {
                rank = MasterCoachRank.DiamondLeagueEliteCoach;
                boost = 18.0f;
                ring = true;
            }
            else
            {
                rank = MasterCoachRank.CertifiedNationalCoach;
                boost = 10.0f;
                ring = false;
            }

            string manifest = $"COACH [{name}]: {rank} | Mentored {goldMedalsCount} Golds | Squad XP Boost: +{boost:F0}% | Diamond Ring: {ring}";

            return new CoachAccoladeProfile
            {
                coachRank = rank,
                coachName = name,
                athleteGoldMedalsMentored = goldMedalsCount,
                squadProgressionBoostPct = boost,
                hasDiamondChampionshipRing = ring,
                coachProfileManifest = manifest
            };
        }
    }
}
