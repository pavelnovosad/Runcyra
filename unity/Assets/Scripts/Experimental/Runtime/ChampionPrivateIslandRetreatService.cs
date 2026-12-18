using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Private Island Off-Season Retreat & Rejuvenation Service.
    /// Simulates an ultra-exclusive Caribbean private island estate (Mustique / Necker style):
    /// Secluded oceanfront sand sprint track, complete psychological rejuvenation, and +35% Season Opener Form boost.
    /// </summary>
    public class ChampionPrivateIslandRetreatService : MonoBehaviour
    {
        [System.Serializable]
        public struct PrivateIslandRetreatReport
        {
            public string islandEstateName;      // e.g. "Isla de Cyra • Caribbean"
            public int retreatDurationDays;
            public float mentalBurnoutReset01;   // 0.00 (Zero burnout)
            public float seasonOpenerFormBoostPct;// +25% to +38%
            public float mediaPrivacyAuraPct;    // 100.0% (Zero paparazzi intrusion)
            public long islandCharterCostEc;     // 80,000 EC
            public string retreatManifestSummary;
        }

        /// <summary>
        /// Pure static calculation of private island retreat recovery and season opener surge.
        /// </summary>
        public static PrivateIslandRetreatReport BookIslandRetreat(
            int days = 14)
        {
            float formBoost = Mathf.Clamp(days * 2.4f, 20.0f, 38.0f);
            long cost = days * 5500;

            string summary = $"PRIVATE ISLAND RETREAT: {days} Days on Isla de Cyra | Burnout Reset: 100% | Season Opener Form: +{formBoost:F1}% | Full Paparazzi Privacy";

            return new PrivateIslandRetreatReport
            {
                islandEstateName = "Isla de Cyra • Exuma Cays (Caribbean)",
                retreatDurationDays = days,
                mentalBurnoutReset01 = 0.0f,
                seasonOpenerFormBoostPct = formBoost,
                mediaPrivacyAuraPct = 100.0f,
                islandCharterCostEc = cost,
                retreatManifestSummary = summary
            };
        }
    }
}
