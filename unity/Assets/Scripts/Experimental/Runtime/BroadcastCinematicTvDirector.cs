using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Autonomous Cinematic Broadcast TV Director & Multi-Camera Switcher.
    /// Drives dynamic camera cuts across 8 broadcast rigs (Wire-SpiderCam, Ground-RailCam,
    /// Steadicam Track-Walk, Jib Crane, Tower 100m, Drone Apex) with intelligent focus racking.
    /// </summary>
    public class BroadcastCinematicTvDirector : MonoBehaviour
    {
        public enum BroadcastCameraRigType
        {
            SteadicamTrackWalk,
            WireSpiderCamAerial,
            GroundRailCamLowAngle,
            TowerStraightawayTelephoto,
            JibCraneOverhead,
            DroneApexCinematic,
            UltraSlowMoSlitScan,
            InfieldPylonCorner
        }

        [System.Serializable]
        public struct BroadcastCameraCutDecision
        {
            public BroadcastCameraRigType selectedCameraRig;
            public Vector3 cameraPosition;
            public Vector3 cameraLookAtTarget;
            public float cameraFocalLengthMm;   // 24mm to 300mm telephoto
            public float lensApertureFStop;     // f/1.8 to f/8.0
            public float depthOfFieldFocusDistanceMeters;
            public string directorCutReason;
        }

        /// <summary>
        /// Pure static evaluation of optimal camera rig cut based on race phase and events.
        /// </summary>
        public static BroadcastCameraCutDecision SelectCameraCut(
            float raceProgress01,
            bool isPreRace,
            bool isCrossedFinish,
            Vector3 athletePosition)
        {
            BroadcastCameraRigType rig;
            Vector3 camPos;
            float focalMm;
            float fStop;
            string reason;

            if (isPreRace)
            {
                // Tight portrait of athlete face in starting blocks
                rig = BroadcastCameraRigType.SteadicamTrackWalk;
                camPos = athletePosition + new Vector3(0.6f, 0.45f, 1.8f);
                focalMm = 85f;
                fStop = 2.0f; // shallow DoF
                reason = "PRE-RACE: Steadicam operator tracking focused athlete gaze in blocks.";
            }
            else if (isCrossedFinish)
            {
                // Slow-mo dramatic finish angle
                rig = BroadcastCameraRigType.UltraSlowMoSlitScan;
                camPos = athletePosition + new Vector3(-3.5f, 1.2f, 2.5f);
                focalMm = 135f;
                fStop = 2.8f;
                reason = "FINISH: Ultra-slow-motion camera capturing victory celebration.";
            }
            else if (raceProgress01 < 0.45f)
            {
                // Low angle track level showing explosive drive phase
                rig = BroadcastCameraRigType.GroundRailCamLowAngle;
                camPos = athletePosition + new Vector3(-2.2f, 0.20f, -0.5f);
                focalMm = 35f;
                fStop = 4.0f;
                reason = "DRIVE PHASE: Ground-level RailCam capturing 1600N spike push-off.";
            }
            else
            {
                // High-speed wire flying camera following top speed
                rig = BroadcastCameraRigType.WireSpiderCamAerial;
                camPos = athletePosition + new Vector3(0.0f, 4.5f, -3.2f);
                focalMm = 50f;
                fStop = 3.5f;
                reason = "TOP SPEED: Wire SpiderCam swooping 4.5m above sprint field.";
            }

            return new BroadcastCameraCutDecision
            {
                selectedCameraRig = rig,
                cameraPosition = camPos,
                cameraLookAtTarget = athletePosition + new Vector3(0f, 1.2f, 0f),
                cameraFocalLengthMm = focalMm,
                lensApertureFStop = fStop,
                depthOfFieldFocusDistanceMeters = Vector3.Distance(camPos, athletePosition),
                directorCutReason = reason
            };
        }
    }
}
