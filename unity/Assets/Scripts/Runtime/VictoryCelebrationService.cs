using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Victory & Emotional Celebration Choreographer.
    /// Manages post-race cutscenes, victory lap with national flags, camera sequences,
    /// fan interaction gestures, and crowd cheer spikes.
    /// </summary>
    public class VictoryCelebrationService : MonoBehaviour
    {
        public enum CelebrationType
        {
            None,
            FistPump,          // Basic solid win
            TrackKiss,         // Emotional milestone win
            VictoryLapFlag,    // National / International championship
            ScoreboardPose,    // World Record / Personal Best photo
            CrowdHighFive,     // Home stadium fan favorite
            GoldMedalBite      // Podium ceremony
        }

        [System.Serializable]
        public struct CelebrationSequence
        {
            public CelebrationType type;
            public string celebrationName;
            public float durationSeconds;
            public int fanGainBonus;
            public int prestigeBonus;
            public string cameraTrackName;      // e.g. "CineTrack_VictoryLap"
            public string audioCrowdChant;      // e.g. "Crowd_Chant_Championship"
            public string narrativeSummary;     // Story feed string
        }

        /// <summary>
        /// Pure static method to select the most dramatic celebration based on race context.
        /// </summary>
        public static CelebrationSequence SelectCelebration(
            int placing,
            bool isPersonalBest,
            bool isWorldRecord,
            string meetTier,
            int totalCareerWins,
            float athletePrestige)
        {
            if (placing != 1)
            {
                return new CelebrationSequence
                {
                    type = CelebrationType.None,
                    celebrationName = "Standard Finish",
                    durationSeconds = 2.0f,
                    fanGainBonus = placing <= 3 ? 10 : 2,
                    prestigeBonus = placing <= 3 ? 1 : 0,
                    cameraTrackName = "Cam_FinishWide",
                    audioCrowdChant = "Crowd_Applause",
                    narrativeSummary = $"Finished in place #{placing}."
                };
            }

            string tier = (meetTier ?? "local").ToLowerInvariant();
            bool isDiamondOrWorld = tier.Contains("diamond") || tier.Contains("world") || tier.Contains("championship");

            if (isWorldRecord)
            {
                return new CelebrationSequence
                {
                    type = CelebrationType.ScoreboardPose,
                    celebrationName = "World Record Scoreboard Moment",
                    durationSeconds = 6.5f,
                    fanGainBonus = 750,
                    prestigeBonus = 25,
                    cameraTrackName = "CineTrack_WR_Scoreboard",
                    audioCrowdChant = "Crowd_Roar_Explosive",
                    narrativeSummary = "Celebrated next to the LED clock displaying a new WORLD RECORD mark!"
                };
            }

            if (isDiamondOrWorld)
            {
                return new CelebrationSequence
                {
                    type = CelebrationType.VictoryLapFlag,
                    celebrationName = "Championship Victory Lap",
                    durationSeconds = 5.5f,
                    fanGainBonus = 350,
                    prestigeBonus = 12,
                    cameraTrackName = "CineTrack_VictoryLap",
                    audioCrowdChant = "Crowd_Chant_Championship",
                    narrativeSummary = "Draped in the national flag, running a triumphant victory lap for thousands of cheering fans."
                };
            }

            if (isPersonalBest)
            {
                return new CelebrationSequence
                {
                    type = CelebrationType.TrackKiss,
                    celebrationName = "Emotional PB Celebration",
                    durationSeconds = 4.0f,
                    fanGainBonus = 120,
                    prestigeBonus = 5,
                    cameraTrackName = "CineTrack_GroundFocus",
                    audioCrowdChant = "Crowd_Cheer_Major",
                    narrativeSummary = "Knelt on the track in pure joy after smashing a personal best time."
                };
            }

            return new CelebrationSequence
            {
                type = CelebrationType.CrowdHighFive,
                celebrationName = "High-Five The Front Row",
                durationSeconds = 3.5f,
                fanGainBonus = 60,
                prestigeBonus = 3,
                cameraTrackName = "CineTrack_FrontRow",
                audioCrowdChant = "Crowd_Cheer_Medium",
                narrativeSummary = "High-fived fans along the perimeter rail celebrating a clean victory."
            };
        }
    }
}
