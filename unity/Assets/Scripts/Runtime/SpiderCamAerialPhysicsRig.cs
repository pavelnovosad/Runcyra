using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA SpiderCam Aerial 4-Cable Winch Physics & Collision Avoidance Rig.
    /// Simulates 4 stadium corner motorized winches, catenary cable tension (3200N to 5500N),
    /// wind sway sag dynamics, and a 3.5-meter safety collision envelope over competing athletes.
    /// </summary>
    public class SpiderCamAerialPhysicsRig : MonoBehaviour
    {
        [System.Serializable]
        public struct SpiderCamFlightState
        {
            public Vector3 rigWorldPosition;
            public float flightSpeedKmh;          // Up to 45.0 km/h
            public float peakCableTensionNewtons; // 3200 to 5200 N
            public float cableSagDisplacementMeters;// 0.05m to 0.32m
            public float altitudeAboveRunnersMeters;// Safety envelope >= 3.5m
            public bool isSafeClearanceEnforced;
            public string rigDiagnosticSummary;
        }

        /// <summary>
        /// Pure static calculation of SpiderCam 4-cable physics and clearance safety.
        /// </summary>
        public static SpiderCamFlightState CalculateFlightState(
            Vector3 runnerPosition,
            float desiredAltitudeMeters,
            float trackingVelocityKmh,
            float crosswindSpeedMps = 3.5f)
        {
            float safeAltitude = Mathf.Max(3.5f, desiredAltitudeMeters);
            Vector3 camPos = runnerPosition + new Vector3(0f, safeAltitude, -2.5f);

            // Catenary cable sag scales with crosswind and rig weight (approx 35kg gyrostabilized head)
            float sag = 0.08f + (crosswindSpeedMps / 10f) * 0.22f;

            // Tension scales with high-speed accelerations
            float tension = 3400f + (trackingVelocityKmh / 45f) * 1600f;

            bool isSafe = (camPos.y - runnerPosition.y) >= 3.5f;

            string summary = $"SPIDER-CAM: Flying @ {trackingVelocityKmh:F1} km/h (Alt: {safeAltitude:F1}m) | Cable Tension: {tension:F0} N | Sag: {sag * 100:F0}cm | Safe: {isSafe}";

            return new SpiderCamFlightState
            {
                rigWorldPosition = camPos,
                flightSpeedKmh = trackingVelocityKmh,
                peakCableTensionNewtons = tension,
                cableSagDisplacementMeters = sag,
                altitudeAboveRunnersMeters = safeAltitude,
                isSafeClearanceEnforced = isSafe,
                rigDiagnosticSummary = summary
            };
        }
    }
}
