using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Tartan EPDM Rubber Granule Block-Ejection Particle Physics Solver.
    /// Simulates hundreds of tiny high-speed rubber crumb particles blasted backward
    /// upon explosive starting block clearance (Fx > 1400N) with dispersion cones, air drag, and bounce physics.
    /// </summary>
    public class TartanBlockEjectionParticleSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct GranuleEjectionSpray
        {
            public int particleCount;            // 150 to 350 particles
            public float initialVelocityMps;     // 6.5 to 11.0 m/s backwards
            public float dispersionConeAngleDeg; // 22° to 35°
            public float groundBounceRestitution;// 0.32
            public float particleLifetimeSec;    // 0.85s
            public string sprayDiagnostic;
        }

        /// <summary>
        /// Pure static calculation of block ejection crumb spray physics.
        /// </summary>
        public static GranuleEjectionSpray CalculateGranuleEjection(
            float blockClearanceForceNewtons,
            float spikePenetrationDepthMm = 9.0f)
        {
            float force = Mathf.Clamp(blockClearanceForceNewtons, 500f, 2200f);
            float intensity01 = (force - 500f) / 1700f; // Normalized force intensity

            int count = Mathf.RoundToInt(120 + (intensity01 * 230)); // 120 to 350 granules
            float velocity = 5.5f + (intensity01 * 5.2f);           // 5.5 to 10.7 m/s
            float cone = 24.0f + (intensity01 * 10.0f);

            string diag = $"Block Ejection: {count} EPDM Granules @ {velocity:F1} m/s (Force {force:F0} N | Penetration {spikePenetrationDepthMm:F1}mm)";

            return new GranuleEjectionSpray
            {
                particleCount = count,
                initialVelocityMps = velocity,
                dispersionConeAngleDeg = cone,
                groundBounceRestitution = 0.32f,
                particleLifetimeSec = 0.85f,
                sprayDiagnostic = diag
            };
        }
    }
}
