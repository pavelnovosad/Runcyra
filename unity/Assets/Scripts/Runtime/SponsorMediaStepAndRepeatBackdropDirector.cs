using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Sponsor Media Step-and-Repeat Backdrop & Victory Mixed Zone Director.
    /// Manages official post-race photowall backdrops (Omega, Puma, Red Bull, Seiko, Maurten),
    /// multi-camera strobe flash reflections, and sponsor contract visibility impression bonuses (+25%).
    /// </summary>
    public class SponsorMediaStepAndRepeatBackdropDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct MixedZonePhotowallState
        {
            public string[] activeSponsorLogos;
            public int totalCameraFlashesPerSecond; // 15 to 45 flashes/sec
            public float backdropSpecularReflectivity01;// 0.35
            public float sponsorImpressionBonusPct; // +15% to +35%
            public string athleteVictoryPoseType;   // "GoldMedalBite", "TrophyLift", "FlagCape"
            public string photowallSummary;
        }

        /// <summary>
        /// Pure static calculation of mixed zone photowall session and sponsor impression bonus.
        /// </summary>
        public static MixedZonePhotowallState GeneratePhotowallSession(
            bool isGoldMedalist,
            bool isWorldRecordHolder,
            string preferredPose = "GoldMedalBite")
        {
            string[] sponsors = new string[] { "OMEGA", "PUMA", "RED_BULL", "MAURTEN", "WORLD_ATHLETICS" };

            int flashes = isWorldRecordHolder ? 45 : (isGoldMedalist ? 32 : 16);
            float impressionBonus = isWorldRecordHolder ? 35.0f : (isGoldMedalist ? 25.0f : 12.0f);

            string summary = $"MIXED ZONE PHOTO-CALL: {sponsors.Length} Sponsor Brands Displayed | Flashes: {flashes}/sec | Pose: [{preferredPose}] | Impressions +{impressionBonus:F0}%";

            return new MixedZonePhotowallState
            {
                activeSponsorLogos = sponsors,
                totalCameraFlashesPerSecond = flashes,
                backdropSpecularReflectivity01 = 0.38f,
                sponsorImpressionBonusPct = impressionBonus,
                athleteVictoryPoseType = preferredPose,
                photowallSummary = summary
            };
        }
    }
}
