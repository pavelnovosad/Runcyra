using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Electric Trackside Pace-Car & CineDrone Chaser Simulator.
    /// Simulates autonomous trackside electric camera rovers pacing running leaders at up to 45 km/h
    /// with 3-axis gyro gimbal tracking, and high-altitude quadcopter cine-drones swooping through stadium roof cables.
    /// </summary>
    public class ElectricPaceCarDroneChaserService : MonoBehaviour
    {
        [System.Serializable]
        public struct CameraVehicleTelemetry
        {
            public Vector3 paceCarPosition;
            public float paceCarSpeedKmh;
            public Vector3 gimbalLookAtTarget;
            public Vector3 droneWorldPosition;
            public float droneAltitudeMeters;
            public float droneCameraPitchAngleDeg;
            public string vehicleStatusSummary;
        }

        /// <summary>
        /// Pure static calculation of pace-car and cine-drone positions along track.
        /// </summary>
        public static CameraVehicleTelemetry CalculateVehicleTracking(
            Vector3 runnerPosition,
            float runnerSpeedMps,
            float raceProgress01,
            float timeSec)
        {
            // Pace-car runs on the inside grass perimeter (offset by ~4.5m inwards from lane 1)
            Vector3 pacePos = new Vector3(runnerPosition.x - 4.2f, 0.25f, runnerPosition.z);
            float speedKmh = runnerSpeedMps * 3.6f;

            // FPV CineDrone swoops along an elliptical high-altitude trajectory (height 18m to 32m)
            float droneAltitude = 24.0f + (Mathf.Sin(raceProgress01 * Mathf.PI * 2f) * 8.0f);
            Vector3 dronePos = new Vector3(
                runnerPosition.x + Mathf.Cos(timeSec * 0.8f) * 12.0f,
                droneAltitude,
                runnerPosition.z + Mathf.Sin(timeSec * 0.8f) * 15.0f
            );

            // Drone camera pitch angles down toward the runner
            float distToRunner = Vector3.Distance(dronePos, runnerPosition);
            float pitchAngle = Mathf.Atan2(droneAltitude, distToRunner) * Mathf.Rad2Deg;

            return new CameraVehicleTelemetry
            {
                paceCarPosition = pacePos,
                paceCarSpeedKmh = speedKmh,
                gimbalLookAtTarget = runnerPosition + new Vector3(0f, 1.4f, 0f),
                droneWorldPosition = dronePos,
                droneAltitudeMeters = droneAltitude,
                droneCameraPitchAngleDeg = pitchAngle,
                vehicleStatusSummary = $"Pace-Car: {speedKmh:F1} km/h | Drone Alt: {droneAltitude:F1}m (Pitch: -{pitchAngle:F0}°)"
            };
        }
    }
}
