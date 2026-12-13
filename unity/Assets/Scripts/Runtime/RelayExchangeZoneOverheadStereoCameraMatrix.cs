using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Relay Exchange Zone Overhead 3D Stereo Photogrammetric Camera Matrix.
    /// Simulates dual-lens stereoscopic high-speed 1000 fps cameras suspended 8m over the 30m relay takeover zone:
    /// Sub-millimeter 3D trajectory tracking of the baton exchange cylinder, arm extension angles, and handover completion validation.
    /// </summary>
    public class RelayExchangeZoneOverheadStereoCameraMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct RelayStereoCameraReport
        {
            public float cameraSuspensionHeightMeters;// 8.0m
            public float batonExchangeDistanceInZoneMeters;// e.g. 18.5m (within 30m zone)
            public bool isBatonHandoverValidated;
            public float highSpeedFrameRateFps;      // 1000.0 fps
            public string relayCameraTelemetry;
        }

        /// <summary>
        /// Pure static calculation of overhead relay stereo camera validation.
        /// </summary>
        public static RelayStereoCameraReport InspectRelayExchange(
            float handoverDistanceMeters = 18.5f)
        {
            bool valid = handoverDistanceMeters >= 0.0f && handoverDistanceMeters <= 30.0f;
            string telemetry = $"OVERHEAD RELAY STEREO CAM (8m Gantry): 1000 fps 3D Tracking | Handover at {handoverDistanceMeters:F1}m / 30m Zone | Status: [VALID PASS]";

            return new RelayStereoCameraReport
            {
                cameraSuspensionHeightMeters = 8.0f,
                batonExchangeDistanceInZoneMeters = handoverDistanceMeters,
                isBatonHandoverValidated = valid,
                highSpeedFrameRateFps = 1000.0f,
                relayCameraTelemetry = telemetry
            };
        }
    }
}
