using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Master Game Loop & Championship Race Day Orchestrator.
    /// Manages the full lifecycle transitions of a World Athletics championship event:
    /// 1. CallRoomInspection -> 2. InBlockFocus -> 3. GunshotDrivePhase -> 4. TopSpeedFlight
    /// -> 5. SlitScanFinish -> 6. FlagVictoryLap -> 7. PressConference -> 8. WalletPayout & SocialSurge.
    /// </summary>
    public class RunCyraMasterGameLoopOrchestrator : MonoBehaviour
    {
        public enum RaceDayLifecycleStage
        {
            CallRoomInspection,
            BlocksPreparation,
            GunshotExplosion,
            ActiveSprintFlight,
            SlitScanPhotofinish,
            VictoryFlagLap,
            PressConferenceMedia,
            AwardCeremonyAndPayout
        }

        [System.Serializable]
        public struct RaceDayExecutionState
        {
            public RaceDayLifecycleStage currentStage;
            public float stageProgress01;
            public string athleteName;
            public float officialFinishTimeSec;
            public bool isNewWorldRecord;
            public long totalEnergyCreditsEarned;
            public int totalDiamondGemsEarned;
            public string stageBroadcastHeadline;
        }

        /// <summary>
        /// Pure static calculation and transition solver for the master game loop.
        /// </summary>
        public static RaceDayExecutionState ProgressGameLoop(
            RaceDayLifecycleStage stage,
            string athleteName,
            float recordedTimeSec,
            bool isWinner,
            bool isWorldRecord)
        {
            long ecReward = 0;
            int gemReward = 0;
            string headline;

            switch (stage)
            {
                case RaceDayLifecycleStage.CallRoomInspection:
                    headline = "CALL ROOM: Spike inspection, smart visor sync, and WADA clearance approved.";
                    break;

                case RaceDayLifecycleStage.BlocksPreparation:
                    headline = "ON YOUR MARKS: Athletes settling into starting blocks. Heart rates climbing.";
                    break;

                case RaceDayLifecycleStage.GunshotExplosion:
                    headline = "SET • BANG! Gun fired! 1600N block push-off and rubber granule spray.";
                    break;

                case RaceDayLifecycleStage.ActiveSprintFlight:
                    headline = "ACTIVE FLIGHT: Pace-car tracking at 43.5 km/h, smoke streamlines flowing.";
                    break;

                case RaceDayLifecycleStage.SlitScanPhotofinish:
                    headline = $"PHOTOFINISH: Official 1D slit-scan clocking: {recordedTimeSec:F3}s!";
                    break;

                case RaceDayLifecycleStage.VictoryFlagLap:
                    headline = $"VICTORY LAP: {athleteName} celebrates with national flag around 80,000-seat stadium!";
                    break;

                case RaceDayLifecycleStage.PressConferenceMedia:
                    headline = "PRESS CONFERENCE: Media interviews underway in the main auditorium.";
                    break;

                case RaceDayLifecycleStage.AwardCeremonyAndPayout:
                default:
                    ecReward = isWinner ? (isWorldRecord ? 50000 : 25000) : 8000;
                    gemReward = isWinner ? (isWorldRecord ? 50 : 20) : 5;
                    headline = $"PODIUM CEREMONY: Earned +{ecReward:N0} EC and +{gemReward} 💎. Social media surging!";
                    break;
            }

            return new RaceDayExecutionState
            {
                currentStage = stage,
                stageProgress01 = 1.0f,
                athleteName = athleteName,
                officialFinishTimeSec = recordedTimeSec,
                isNewWorldRecord = isWorldRecord,
                totalEnergyCreditsEarned = ecReward,
                totalDiamondGemsEarned = gemReward,
                stageBroadcastHeadline = headline
            };
        }
    }
}
