using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    [Serializable]
    public class AthleteAttributes
    {
        [Header("Biomechanical Attributes (1 - 100)")]
        [Range(1, 100)] public int topSpeedMaxVelocity = 75;
        [Range(1, 100)] public int blockDriveExplosiveness = 72;
        [Range(1, 100)] public int reactionTimeLatency = 78;
        [Range(1, 100)] public int lactateToleranceBuffering = 70;
        [Range(1, 100)] public int ankleSpringStiffness = 74;
        [Range(1, 100)] public int clutchMentalFocus = 80;
        [Range(1, 100)] public int injuryResilience = 85;

        [Header("Physical State")]
        public float currentFitnessPercent = 95.0f;
        public float cumulativeFatiguePercent = 12.0f;
        public int skillPointsAvailable = 5;
    }

    public enum CompetitionTier
    {
        NationalChampionships,
        ContinentalChampionships,
        DiamondLeagueInvitational,
        WorldAthleticsChampionships,
        OlympicGamesFinal
    }

    [Serializable]
    public class TourEvent
    {
        public string eventName;
        public string venueCity;
        public CompetitionTier tier;
        public int entryRequirementsRating;
        public int firstPlacePrizeCoins;
        public int experiencePointsReward;
        public bool isCompleted;
        public int playerFinishPosition;
    }

    /// <summary>
    /// Master 4-Year Olympic Career Cycle & RPG Athlete Progression Manager.
    /// Manages athlete training camp progression, skill tree upgrades, sponsor earnings,
    /// Diamond League tour calendar, and Olympic gold medal campaigns.
    /// </summary>
    public class OlympicCareerManager : MonoBehaviour
    {
        [Header("Athlete Profile")]
        public string athleteName = "Pavel Novosad";
        public string nationalityCode = "CZE";
        public int careerYear = 1; // Year 1 to 4 of Olympic quadrennium
        public int currentCareerCoins = 15000;
        public int totalCareerTrophies = 0;

        [Header("Progression Attributes")]
        public AthleteAttributes attributes = new AthleteAttributes();

        [Header("Tour Calendar")]
        public List<TourEvent> seasonalCalendar = new List<TourEvent>();
        public int currentCalendarIndex = 0;

        private void Awake()
        {
            InitializeDefaultCareerCalendar();
        }

        public void InitializeDefaultCareerCalendar()
        {
            seasonalCalendar.Clear();
            seasonalCalendar.Add(new TourEvent { eventName = "Czech National Trials", venueCity = "Prague", tier = CompetitionTier.NationalChampionships, entryRequirementsRating = 50, firstPlacePrizeCoins = 5000, experiencePointsReward = 250 });
            seasonalCalendar.Add(new TourEvent { eventName = "Golden Spike", venueCity = "Ostrava", tier = CompetitionTier.ContinentalChampionships, entryRequirementsRating = 65, firstPlacePrizeCoins = 12000, experiencePointsReward = 500 });
            seasonalCalendar.Add(new TourEvent { eventName = "Bislett Games (Diamond League)", venueCity = "Oslo", tier = CompetitionTier.DiamondLeagueInvitational, entryRequirementsRating = 75, firstPlacePrizeCoins = 30000, experiencePointsReward = 1000 });
            seasonalCalendar.Add(new TourEvent { eventName = "Herculis Diamond League", venueCity = "Monaco", tier = CompetitionTier.DiamondLeagueInvitational, entryRequirementsRating = 80, firstPlacePrizeCoins = 40000, experiencePointsReward = 1200 });
            seasonalCalendar.Add(new TourEvent { eventName = "World Athletics Championships", venueCity = "Tokyo", tier = CompetitionTier.WorldAthleticsChampionships, entryRequirementsRating = 85, firstPlacePrizeCoins = 75000, experiencePointsReward = 2500 });
            seasonalCalendar.Add(new TourEvent { eventName = "Olympic Games 100m Final", venueCity = "Mega Stadium Arena", tier = CompetitionTier.OlympicGamesFinal, entryRequirementsRating = 90, firstPlacePrizeCoins = 150000, experiencePointsReward = 5000 });
        }

        /// <summary>
        /// Invests skill points into selected athlete attribute.
        /// </summary>
        public bool UpgradeAttribute(string attributeKey)
        {
            if (attributes.skillPointsAvailable <= 0) return false;

            switch (attributeKey.ToLower())
            {
                case "topspeed":
                    if (attributes.topSpeedMaxVelocity < 100) { attributes.topSpeedMaxVelocity++; attributes.skillPointsAvailable--; return true; }
                    break;
                case "blockdrive":
                    if (attributes.blockDriveExplosiveness < 100) { attributes.blockDriveExplosiveness++; attributes.skillPointsAvailable--; return true; }
                    break;
                case "reaction":
                    if (attributes.reactionTimeLatency < 100) { attributes.reactionTimeLatency++; attributes.skillPointsAvailable--; return true; }
                    break;
                case "lactate":
                    if (attributes.lactateToleranceBuffering < 100) { attributes.lactateToleranceBuffering++; attributes.skillPointsAvailable--; return true; }
                    break;
                case "anklestiffness":
                    if (attributes.ankleSpringStiffness < 100) { attributes.ankleSpringStiffness++; attributes.skillPointsAvailable--; return true; }
                    break;
                case "clutch":
                    if (attributes.clutchMentalFocus < 100) { attributes.clutchMentalFocus++; attributes.skillPointsAvailable--; return true; }
                    break;
            }
            return false;
        }

        /// <summary>
        /// Book high-altitude training camp to boost VO2 max and lactate buffering.
        /// </summary>
        public bool BookAltitudeTrainingCamp(string campLocation, int costCoins)
        {
            if (currentCareerCoins < costCoins) return false;

            currentCareerCoins -= costCoins;
            attributes.lactateToleranceBuffering = Mathf.Min(100, attributes.lactateToleranceBuffering + 3);
            attributes.currentFitnessPercent = 100.0f;
            attributes.cumulativeFatiguePercent = Mathf.Max(0.0f, attributes.cumulativeFatiguePercent - 8.0f);
            Debug.Log($"[OlympicCareerManager] 🏔️ Altitude training camp completed in {campLocation}!");
            return true;
        }
    }
}
