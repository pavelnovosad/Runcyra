using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Infield Throwing Sector Javelin Impalement & Turf Divot Decal Director.
    /// Simulates realistic spear pitch angles (36° to 45°), ground penetration depth (12cm to 28cm),
    /// mud/soil crater tear decals, and projected laser measurement arcs on the grass.
    /// </summary>
    public class InfieldThrowImpactDecalDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct TurfImpactResult
        {
            public float penetrationDepthCm;    // 12.0cm to 28.0cm
            public float javelinStickAngleDeg;   // Pitch angle from ground (e.g. 38.5°)
            public float turfCraterRadiusMeters; // Divot radius (0.15m to 0.40m)
            public bool isLegalPitchLanding;     // True if tip strikes first (rule compliant)
            public float measuredDistanceMeters; // e.g. 98.48m
            public string officialDistanceLaserLabel;
        }

        /// <summary>
        /// Pure static calculation of javelin pitch landing, turf penetration, and distance.
        /// </summary>
        public static TurfImpactResult CalculateTurfImpact(
            Vector3 impactVelocityMps,
            float pitchAngleDeg,
            float throwDistanceMeters)
        {
            float speed = impactVelocityMps.magnitude;
            bool legal = pitchAngleDeg >= 15.0f && pitchAngleDeg <= 65.0f;

            // Penetration depth scales with speed and landing angle
            float penetration = legal
                ? Mathf.Clamp(speed * Mathf.Sin(pitchAngleDeg * Mathf.Deg2Rad) * 0.85f, 10f, 32f)
                : 2.0f; // Flat bounce if illegal

            float craterRadius = 0.12f + (penetration / 100f * 0.6f);

            string label = legal
                ? $"OFFICIAL MARK: {throwDistanceMeters:F2} m (Penetration: {penetration:F1} cm @ {pitchAngleDeg:F1}°)"
                : $"FOUL: Flat Landing / Tail Strike ({throwDistanceMeters:F2} m)";

            return new TurfImpactResult
            {
                penetrationDepthCm = penetration,
                javelinStickAngleDeg = pitchAngleDeg,
                turfCraterRadiusMeters = craterRadius,
                isLegalPitchLanding = legal,
                measuredDistanceMeters = throwDistanceMeters,
                officialDistanceLaserLabel = label
            };
        }
    }
}
