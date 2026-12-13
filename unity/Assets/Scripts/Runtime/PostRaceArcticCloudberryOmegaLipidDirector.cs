using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Arctic Cloudberry Vitamin C & Omega Lipid Dermal Director.
    /// Simulates post-race skin revitalization using wild Arctic cloudberry (Rubus chamaemorus) seed oil and liposomal Vitamin C:
    /// Restores cutaneous lipid barrier (+70%), scavenges oxidative free radicals (-50% cellular damage), and provides a frosty luminescent radiance.
    /// </summary>
    public class PostRaceArcticCloudberryOmegaLipidDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct CloudberryLipidState
        {
            public float lipidBarrierRepairBoostPct;// +70.0%
            public float freeRadicalDefenseBoostPct;// +50.0%
            public float frostyLuminescentRadiance01;// 0.95
            public bool isCloudberrySerumActive;
            public string cloudberryClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Arctic cloudberry and omega lipid therapy.
        /// </summary>
        public static CloudberryLipidState EvaluateCloudberryTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float lipid = 35.0f + ((mins / 30.0f) * 35.0f);   // Up to +70%
            float radical = 25.0f + ((mins / 30.0f) * 25.0f); // Up to +50%
            float glow = 0.65f + ((mins / 30.0f) * 0.30f);    // Up to 0.95

            string summary = $"ARCTIC CLOUDBERRY SERUM: {mins} Mins | Lipid Barrier: +{lipid:F0}% | Radical Defense: +{radical:F0}% | Frost Radiance: {glow * 100:F0}%";

            return new CloudberryLipidState
            {
                lipidBarrierRepairBoostPct = lipid,
                freeRadicalDefenseBoostPct = radical,
                frostyLuminescentRadiance01 = glow,
                isCloudberrySerumActive = true,
                cloudberryClinicalSummary = summary
            };
        }
    }
}
