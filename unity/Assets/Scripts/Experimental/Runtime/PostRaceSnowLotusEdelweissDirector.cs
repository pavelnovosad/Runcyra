using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Himalayan Snow Lotus & Alpine Edelweiss Dermal Director.
    /// Simulates extreme alpine cryo-botanical dermal restoration using wild Himalayan Snow Lotus (Saussurea involucrata) and organic Alpine Edelweiss:
    /// Delivers extreme cold-weather cellular cryo-protection (+85%), mitigates solar UV oxidation (-65%), and provides a frosty iridescent crystalline sheen.
    /// </summary>
    public class PostRaceSnowLotusEdelweissDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SnowLotusEdelweissState
        {
            public float cellularCryoProtectionBoostPct;// +85.0%
            public float uvOxidationDefensePct;        // +65.0%
            public float frostyCrystallineLuster01;    // 0.98
            public bool isSnowLotusTreatmentActive;
            public string snowLotusClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Snow Lotus and Edelweiss dermal treatment.
        /// </summary>
        public static SnowLotusEdelweissState EvaluateSnowLotusTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float cryo = 50.0f + ((mins / 30.0f) * 35.0f);   // Up to +85%
            float uv = 35.0f + ((mins / 30.0f) * 30.0f);     // Up to +65%
            float frost = 0.75f + ((mins / 30.0f) * 0.23f);  // Up to 0.98

            string summary = $"SNOW LOTUS & EDELWEISS WRAP: {mins} Mins | Cryo-Shield: +{cryo:F0}% | UV Defense: +{uv:F0}% | Frost Sheen: {frost * 100:F0}%";

            return new SnowLotusEdelweissState
            {
                cellularCryoProtectionBoostPct = cryo,
                uvOxidationDefensePct = uv,
                frostyCrystallineLuster01 = frost,
                isSnowLotusTreatmentActive = true,
                snowLotusClinicalSummary = summary
            };
        }
    }
}
