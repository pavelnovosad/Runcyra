using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Zero-Gravity Parabolic Aircraft Flight & Vestibular Flight Service.
    /// Manages the champion's private Zero-G parabolic training flights (30 parabolas of 22 seconds weightlessness):
    /// Total musculoskeletal spinal de-compression, elite 3D vestibular recalibration, and +70% Astronautic Sovereign Prestige.
    /// </summary>
    public class ChampionZeroGravityParabolicFlightService : MonoBehaviour
    {
        [System.Serializable]
        public struct ZeroGravityFlightState
        {
            public string flightCallsign;        // "Novaspace Zero-G • Airbus A310"
            public int completedParabolasCount;  // 30 parabolas
            public float totalWeightlessDurationSec;// 660 seconds (~11 mins total zero-G)
            public float astronauticPrestigeBonusPct;// +70.0%
            public bool isSpinalDecompressionAchieved;
            public string zeroGravityFlightManifest;
        }

        /// <summary>
        /// Pure static calculation of zero-G parabolic flight and astronautic prestige.
        /// </summary>
        public static ZeroGravityFlightState EvaluateZeroGravityFlight(
            int parabolas,
            int careerOlympicGolds)
        {
            int count = Mathf.Clamp(parabolas, 10, 30);
            float weightlessSec = count * 22.0f; // Up to 660s
            float prestige = Mathf.Clamp(35.0f + (count * 0.75f) + (careerOlympicGolds * 4.0f), 35.0f, 70.0f);

            string manifest = $"ZERO-G PARABOLIC FLIGHT (Airbus A310): {count} Parabolas ({weightlessSec:F0}s Zero-G) | Spinal Decompression [ACHIEVED] | Astronautic Prestige: +{prestige:F0}%";

            return new ZeroGravityFlightState
            {
                flightCallsign = "Airbus A310 Zero-G Research Flight",
                completedParabolasCount = count,
                totalWeightlessDurationSec = weightlessSec,
                astronauticPrestigeBonusPct = prestige,
                isSpinalDecompressionAchieved = true,
                zeroGravityFlightManifest = manifest
            };
        }
    }
}
