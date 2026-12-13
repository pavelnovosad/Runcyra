using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Multi-Point Stadium Floodlight 4-Way Shadow Solver.
    /// Simulates the iconic 4 intersecting soft shadows cast beneath athletes' feet
    /// by the four 45m-tall stadium floodlight corner towers (North-East, North-West, South-East, South-West).
    /// </summary>
    public class RealTimeAthleteDynamicShadowCaster : MonoBehaviour
    {
        [System.Serializable]
        public struct FloodlightShadowRay
        {
            public int towerIndex;               // 0..3
            public Vector2 groundShadowVector;   // Direction and length of shadow projection
            public float shadowLengthMeters;
            public float shadowOpacity01;
            public float softBlurRadius;
        }

        [System.Serializable]
        public struct QuadShadowSummary
        {
            public Vector3 athletePosition;
            public FloodlightShadowRay[] shadowRays;
            public float aggregateGroundShadowIntensity;
            public string shadowDescription;
        }

        private static readonly Vector3[] TowerPositions = new Vector3[]
        {
            new Vector3(-65f, 45f, -110f), // SW Tower
            new Vector3( 65f, 45f, -110f), // SE Tower
            new Vector3(-65f, 45f,  110f), // NW Tower
            new Vector3( 65f, 45f,  110f)  // NE Tower
        };

        /// <summary>
        /// Pure static calculation of 4-way stadium shadow projections.
        /// </summary>
        public static QuadShadowSummary CalculateQuadShadows(Vector3 athletePos, float stadiumLightingIntensity = 1.0f)
        {
            var rays = new FloodlightShadowRay[4];
            float totalIntensity = 0f;

            for (int i = 0; i < 4; i++)
            {
                Vector3 towerPos = TowerPositions[i];
                Vector3 lightDir = (athletePos - towerPos).normalized;

                // Ground projection vector: (dx, dz) scaled by light angle
                float lightHeight = towerPos.y - athletePos.y;
                float horizDist = Vector2.Distance(new Vector2(athletePos.x, athletePos.z), new Vector2(towerPos.x, towerPos.z));
                float shadowLen = (1.85f * horizDist) / Mathf.Max(10f, lightHeight); // 1.85m tall athlete

                Vector2 groundDir = new Vector2(athletePos.x - towerPos.x, athletePos.z - towerPos.z).normalized;
                Vector2 shadowVec = groundDir * shadowLen;

                // Opacity falls off slightly with distance from light
                float opacity = Mathf.Clamp(1.0f - (horizDist / 200f), 0.25f, 0.75f) * stadiumLightingIntensity;
                totalIntensity += opacity;

                rays[i] = new FloodlightShadowRay
                {
                    towerIndex = i,
                    groundShadowVector = shadowVec,
                    shadowLengthMeters = shadowLen,
                    shadowOpacity01 = opacity,
                    softBlurRadius = shadowLen * 0.12f
                };
            }

            return new QuadShadowSummary
            {
                athletePosition = athletePos,
                shadowRays = rays,
                aggregateGroundShadowIntensity = totalIntensity,
                shadowDescription = $"4-Way Intersecting Floodlight Shadows | Combined Opacity: {totalIntensity:F2}"
            };
        }
    }
}
