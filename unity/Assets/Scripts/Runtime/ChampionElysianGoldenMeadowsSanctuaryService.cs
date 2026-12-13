using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Elysian Golden Meadows Sovereign Sanctuary Service.
    /// Manages the champion's pastoral paradise sanctuary in the sacred golden meadows of Elysium:
    /// Asphodel golden fields of tranquility, flowing honey and ambrosia rivers, and +100% Pastoral Sovereign Elysian Immortality Prestige.
    /// </summary>
    public class ChampionElysianGoldenMeadowsSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct ElysianMeadowsState
        {
            public string sanctuaryTitle;        // "Elysian Golden Meadows Sovereign Sanctuary"
            public string pastoralArchitecture;  // "Golden Asphodel Fields & Ambrosial Honey Rivers"
            public float elysianPrestigeBonusPct;// +100.0%
            public bool isElysianTranquilityAscended;
            public string elysianManifest;
        }

        /// <summary>
        /// Pure static calculation of Elysian Golden Meadows sanctuary operations and prestige.
        /// </summary>
        public static ElysianMeadowsState EvaluateElysianMeadowsSanctuary(
            int goldenCenturies,
            int careerOlympicGolds)
        {
            int centuries = Mathf.Clamp(goldenCenturies, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (centuries * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"ELYSIAN MEADOWS SANCTUARY: {centuries} Golden Centuries | Asphodel Blossoms Active | Elysian Prestige: +{prestige:F0}% [ELYSIAN APEX]";

            return new ElysianMeadowsState
            {
                sanctuaryTitle = "Elysian Golden Meadows Sovereign Sanctuary",
                pastoralArchitecture = "Golden Asphodel Fields & Ambrosial Honey Rivers",
                elysianPrestigeBonusPct = prestige,
                isElysianTranquilityAscended = true,
                elysianManifest = manifest
            };
        }
    }
}
