using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA In-Flight Implement Follower High-Speed Aerial Cable Cam Matrix.
    /// Simulates motorized 80 km/h aerial cable cameras traversing parallel along the throwing sector:
    /// Tracks flying javelins, discuses, and hammers in mid-air from circle release to 90m turf impalement in 4K telephoto close-up.
    /// </summary>
    public class InFlightImplementFollowerCableCamMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct ImplementCableCamTelemetry
        {
            public float cableTraverseVelocityKmh;// 0 to 80.0 km/h
            public float opticalZoomFocalLengthMm;// 70mm to 200mm
            public bool isImplementLockedInFrame;
            public float sectorTrackingLengthMeters;// 100.0m
            public string cableCamStatusReport;
        }

        /// <summary>
        /// Pure static calculation of in-flight implement cable camera tracking.
        /// </summary>
        public static ImplementCableCamTelemetry TrackFlyingImplement(
            float implementVelocityMps)
        {
            float kmh = Mathf.Clamp(implementVelocityMps * 3.6f, 30.0f, 80.0f);

            string report = $"CABLE CAM (80 km/h Winch): Tracking Flying Implement @ {kmh:F1} km/h | 135mm Telephoto [CENTER FRAME LOCKED]";

            return new ImplementCableCamTelemetry
            {
                cableTraverseVelocityKmh = kmh,
                opticalZoomFocalLengthMm = 135.0f,
                isImplementLockedInFrame = true,
                sectorTrackingLengthMeters = 100.0f,
                cableCamStatusReport = report
            };
        }
    }
}
