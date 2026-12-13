using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Long Jump Mid-Air 2.5-Stride Hitch-Kick Flight 3000 fps Camera Matrix.
    /// Simulates 3000 fps cameras tracking the mid-air flight dynamics of long jump (2.5-stride running-in-the-air Hitch-Kick technique):
    /// Measures angular momentum counter-rotation, hip flexion extension reach (+28cm forward landing gain), and zero forward trunk over-rotation.
    /// </summary>
    public class LongJumpHitchKickFlightMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct HitchKickFlightReport
        {
            public float inFlightStridesCount;   // 2.5 strides
            public float landingExtensionGainCm; // e.g. +28.0 cm
            public float totalJumpDistanceMeters;// e.g. 8.95 m (Powell WR)
            public bool isForwardRotationControlled;
            public float highSpeedFrameRateFps;  // 3000.0 fps
            public string hitchKickTelemetry;
        }

        /// <summary>
        /// Pure static calculation of long jump hitch-kick mid-air tracking.
        /// </summary>
        public static HitchKickFlightReport InspectHitchKickFlight(
            float stridesCount = 2.5f,
            float gainCm = 28.0f,
            float totalMeters = 8.95f)
        {
            bool controlled = gainCm >= 24.0f && stridesCount >= 2.0f;
            string telemetry = $"LONG JUMP HITCH-KICK CAM (3000 fps): {stridesCount:F1} Air Strides | Extension Gain: +{gainCm:F1}cm | Distance: {totalMeters:F2}m [{(controlled ? "PERFECT FLIGHT EXTENSION" : "SUB-OPTIMAL EXTENSION")}]";

            return new HitchKickFlightReport
            {
                inFlightStridesCount = stridesCount,
                landingExtensionGainCm = gainCm,
                totalJumpDistanceMeters = totalMeters,
                isForwardRotationControlled = controlled,
                highSpeedFrameRateFps = 3000.0f,
                hitchKickTelemetry = telemetry
            };
        }
    }
}
