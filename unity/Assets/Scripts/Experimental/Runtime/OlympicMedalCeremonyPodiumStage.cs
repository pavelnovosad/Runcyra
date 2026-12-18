using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Olympic & Diamond League Victory Ceremony Podium Stage.
    /// Manages 3D medal podium hierarchy (Gold 1.0m, Silver 0.8m, Bronze 0.6m),
    /// national flag hoist elevation rates, victory laurel bouquets, and confetti burst particle physics.
    /// </summary>
    public class OlympicMedalCeremonyPodiumStage : MonoBehaviour
    {
        [System.Serializable]
        public struct PodiumAthletePlacement
        {
            public int placeRank;                // 1, 2, or 3
            public string athleteName;
            public string countryIsoCode;        // e.g. "USA", "JAM", "CZE", "SWE"
            public Vector3 standPositionOffset;  // Local stage position
            public float podiumStepHeightM;      // 1.0m, 0.8m, 0.6m
            public string medalType;             // "Gold", "Silver", "Bronze"
        }

        [System.Serializable]
        public struct CeremonyStageState
        {
            public PodiumAthletePlacement goldAthlete;
            public PodiumAthletePlacement silverAthlete;
            public PodiumAthletePlacement bronzeAthlete;
            public float flagHoistProgress01;    // 0.0 to 1.0 (flags rising up poles)
            public int confettiParticleCount;    // Gold foil particles
            public bool isAnthemPlaying;
            public string ceremonyHeadline;
        }

        /// <summary>
        /// Pure static configuration of medal ceremony podium geometry and flag hoist state.
        /// </summary>
        public static CeremonyStageState ConfigureCeremony(
            string goldName, string goldCountry,
            string silverName, string silverCountry,
            string bronzeName, string bronzeCountry,
            float anthemElapsedSec,
            float anthemTotalSec = 30f)
        {
            var gold = new PodiumAthletePlacement
            {
                placeRank = 1,
                athleteName = goldName ?? "Champion",
                countryIsoCode = goldCountry ?? "CZE",
                standPositionOffset = new Vector3(0f, 1.0f, 0f),
                podiumStepHeightM = 1.0f,
                medalType = "Gold Medal"
            };

            var silver = new PodiumAthletePlacement
            {
                placeRank = 2,
                athleteName = silverName ?? "Runner Up",
                countryIsoCode = silverCountry ?? "USA",
                standPositionOffset = new Vector3(-1.4f, 0.8f, 0f),
                podiumStepHeightM = 0.8f,
                medalType = "Silver Medal"
            };

            var bronze = new PodiumAthletePlacement
            {
                placeRank = 3,
                athleteName = bronzeName ?? "Third Place",
                countryIsoCode = bronzeCountry ?? "JAM",
                standPositionOffset = new Vector3(1.4f, 0.6f, 0f),
                podiumStepHeightM = 0.6f,
                medalType = "Bronze Medal"
            };

            float hoist = Mathf.Clamp01(anthemElapsedSec / Mathf.Max(1f, anthemTotalSec));
            int confetti = anthemElapsedSec < 5f ? 450 : 80;

            return new CeremonyStageState
            {
                goldAthlete = gold,
                silverAthlete = silver,
                bronzeAthlete = bronze,
                flagHoistProgress01 = hoist,
                confettiParticleCount = confetti,
                isAnthemPlaying = anthemElapsedSec < anthemTotalSec,
                ceremonyHeadline = $"VICTORY CEREMONY: 🥇 {gold.athleteName} ({gold.countryIsoCode}) | Flags at {hoist * 100:F0}%"
            };
        }
    }
}
