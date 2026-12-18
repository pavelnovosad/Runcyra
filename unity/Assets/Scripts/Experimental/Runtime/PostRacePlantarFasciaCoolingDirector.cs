using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Plantar Fascia Cooling & Blister Friction Shield Director.
    /// Simulates post-walking/distance racing foot restoration: Eucalyptus & peppermint cryo-balm massage,
    /// plantar fascia myofascial arch relief, hydrocolloid friction blister padding, and ice foot bath soothing.
    /// </summary>
    public class PostRacePlantarFasciaCoolingDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct PlantarCoolingState
        {
            public float plantarFasciaTensionReliefPct;// +55.0%
            public float blisterFrictionShield01;    // 0.0 to 0.95
            public bool isIceFootBathCompleted;
            public string plantarCareSummary;
        }

        /// <summary>
        /// Pure static calculation of plantar fascia cryo-care and blister shielding.
        /// </summary>
        public static PlantarCoolingState EvaluatePlantarCare(
            int footBathDurationMins,
            bool applyBlisterShield = true)
        {
            int mins = Mathf.Clamp(footBathDurationMins, 5, 20);
            float relief = 25.0f + ((mins / 20.0f) * 30.0f); // Up to +55%
            float shield = applyBlisterShield ? 0.95f : 0.0f;

            string summary = $"PLANTAR CRYOCARE: {mins} Mins Ice Bath | Fascia Relief: +{relief:F0}% | Blister Shield: {(applyBlisterShield ? "ACTIVE (95%)" : "NONE")}";

            return new PlantarCoolingState
            {
                plantarFasciaTensionReliefPct = relief,
                blisterFrictionShield01 = shield,
                isIceFootBathCompleted = mins >= 10,
                plantarCareSummary = summary
            };
        }
    }
}
