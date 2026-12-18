using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Piloerection (Goosebumps) & Cutaneous Vasoconstriction Micro-Displacement Director.
    /// Simulates cold ambient temperatures (<14°C) and chilly stadium rain:
    /// Sub-surface skin micro-bump piloerection displacement, peripheral capillary vasoconstriction (pale skin tone shift),
    /// and pre-start block shivering micro-tremors.
    /// </summary>
    public class PiloerectionCutaneousVasoconstrictionDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ColdSkinPhysiologyState
        {
            public float ambientTemperatureCelsius;
            public float goosebumpBumpHeightMicrons;// 0 to 450 microns
            public float vasoconstrictionPallor01;  // 0.0 (warm flush) to 0.75 (cold pale)
            public float shiveringTremorFrequencyHz;// 0.0 to 12.0 Hz
            public bool isGoosebumpsActive;
            public string thermalPhysiologySummary;
        }

        /// <summary>
        /// Pure static calculation of skin piloerection and cold-induced vasoconstriction.
        /// </summary>
        public static ColdSkinPhysiologyState CalculateColdSkinReaction(
            float ambientTempC,
            bool isRainActive = false)
        {
            // Effective wind chill temperature
            float effectiveTemp = isRainActive ? ambientTempC - 4.0f : ambientTempC;

            bool active = effectiveTemp < 15.0f;
            float coldSeverity = Mathf.Clamp01((15.0f - effectiveTemp) / 15.0f);

            float bumpMicrons = active ? coldSeverity * 420.0f : 0.0f;
            float pallor = active ? coldSeverity * 0.72f : 0.0f;
            float tremorHz = (active && effectiveTemp < 8.0f) ? 8.5f : 0.0f;

            string report = active
                ? $"COLD STIMULUS: {ambientTempC:F1}°C (Rain: {isRainActive}) | Piloerection: {bumpMicrons:F0}µm Goosebumps | Vasoconstriction Pallor: {pallor * 100:F0}%"
                : $"THERMAL COMFORT: {ambientTempC:F1}°C | Normal Capillary Blood Flow (Zero Piloerection)";

            return new ColdSkinPhysiologyState
            {
                ambientTemperatureCelsius = ambientTempC,
                goosebumpBumpHeightMicrons = bumpMicrons,
                vasoconstrictionPallor01 = pallor,
                shiveringTremorFrequencyHz = tremorHz,
                isGoosebumpsActive = active,
                thermalPhysiologySummary = report
            };
        }
    }
}
