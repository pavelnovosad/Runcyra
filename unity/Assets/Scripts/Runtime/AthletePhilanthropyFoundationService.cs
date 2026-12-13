using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athlete Philanthropy Foundation & Global Track Building Service.
    /// Enables world champion athletes to fund all-weather running tracks in developing regions (Iten Kenya, Kingston Jamaica, Prague),
    /// donate spikes to youth clinics, and unlock the "Global Legacy Humanitarian" aura (+20% fan loyalty).
    /// </summary>
    public class AthletePhilanthropyFoundationService : MonoBehaviour
    {
        public enum PhilanthropyProjectTier
        {
            YouthSpikeEquipmentGrants,
            HighSchoolTartanTrackConstruction,
            RegionalSportsOlympicAcademy
        }

        [System.Serializable]
        public struct FoundationProjectReport
        {
            public PhilanthropyProjectTier projectTier;
            public string projectLocation;
            public long donationCostEc;
            public float humanitarianKarmaScore; // 0 to 100
            public float fanLoyaltyMultiplier;   // 1.05x to 1.25x
            public string projectLegacySummary;
        }

        /// <summary>
        /// Pure static calculation of philanthropy investment and global legacy impact.
        /// </summary>
        public static FoundationProjectReport FundPhilanthropyProject(
            PhilanthropyProjectTier tier,
            string locationName)
        {
            long cost;
            float karma;
            float loyalty;
            string desc;

            switch (tier)
            {
                case PhilanthropyProjectTier.RegionalSportsOlympicAcademy:
                    cost = 100000;
                    karma = 95.0f;
                    loyalty = 1.25f;
                    desc = $"Built High-Performance Olympic Academy in {locationName}. Hundreds of future champions empowered.";
                    break;

                case PhilanthropyProjectTier.HighSchoolTartanTrackConstruction:
                    cost = 50000;
                    karma = 70.0f;
                    loyalty = 1.15f;
                    desc = $"Constructed 8-lane IAAF Certified Tartan Track in {locationName}.";
                    break;

                case PhilanthropyProjectTier.YouthSpikeEquipmentGrants:
                default:
                    cost = 15000;
                    karma = 40.0f;
                    loyalty = 1.08f;
                    desc = $"Donated 500 pairs of carbon-plated spikes to young athletes in {locationName}.";
                    break;
            }

            return new FoundationProjectReport
            {
                projectTier = tier,
                projectLocation = locationName,
                donationCostEc = cost,
                humanitarianKarmaScore = karma,
                fanLoyaltyMultiplier = loyalty,
                projectLegacySummary = desc
            };
        }
    }
}
