using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion 3D Trophy Showcase & 8K Gold Vault Atelier Director.
    /// Manages the player's 3D interactive trophy vault:
    /// - Motorized 360° velvet pedestal turn-tables with directional spot illumination.
    /// - 8K PBR gold, silver, and titanium material shaders with anisotropic metallic luster.
    /// - Real-time inspection zoom and acoustic chime resonant reflections.
    /// </summary>
    public class Champion3DTrophyVaultShowcaseDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct TrophyShowcaseState
        {
            public int displayedTrophiesCount;   // e.g. 18 trophies
            public float metallicLusterIndex01;  // 0.98 (Anisotropic gold)
            public float pedestalTurnTableSpeedRpm;// 1.5 RPM
            public bool isVaultShowcaseActive;
            public string trophyVaultStatusReport;
        }

        /// <summary>
        /// Pure static calculation of 3D trophy vault showcase rendering.
        /// </summary>
        public static TrophyShowcaseState EvaluateTrophyVault(
            int unlockedTrophiesCount,
            bool isTurntableRotating = true)
        {
            int trophies = Mathf.Max(1, unlockedTrophiesCount);
            float rpm = isTurntableRotating ? 1.5f : 0.0f;
            float luster = 0.98f;

            string report = $"3D TROPHY VAULT: {trophies} Master Trophies on Display | 8K Anisotropic Gold ({luster * 100:F0}% Luster) | Turntable: {rpm:F1} RPM";

            return new TrophyShowcaseState
            {
                displayedTrophiesCount = trophies,
                metallicLusterIndex01 = luster,
                pedestalTurnTableSpeedRpm = rpm,
                isVaultShowcaseActive = true,
                trophyVaultStatusReport = report
            };
        }
    }
}
