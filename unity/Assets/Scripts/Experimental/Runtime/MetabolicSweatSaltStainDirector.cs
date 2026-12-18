using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Metabolic Sweat Salt Stain & Electrolyte Crystallization Director.
    /// Simulates high-heat endurance sweat evaporation (>28°C), sodium/potassium electrolyte crystallization
    /// on facial forehead/cheeks and singlet fabrics, and acute dehydration cramping risk alerts.
    /// </summary>
    public class MetabolicSweatSaltStainDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SweatSaltDepositState
        {
            public float ambientTemperatureCelsius;
            public float sweatRateLitersPerHour;     // 1.0 to 2.8 L/h
            public float sodiumChlorideLossGrams;    // 1.2 to 4.5 g
            public float whiteSaltDepositOpacity01;  // 0.0 to 0.85
            public float muscleCrampRiskPct;         // 0% to 75%
            public string hydrationMedicalReport;
        }

        /// <summary>
        /// Pure static calculation of sweat salt crystallization and cramping probability.
        /// </summary>
        public static SweatSaltDepositState CalculateSaltDeposits(
            float ambientTempC,
            float exertionMinutes,
            float athleteHydrationPct = 85.0f)
        {
            float sweatRate = 1.0f + Mathf.Max(0f, (ambientTempC - 20f) * 0.08f);
            float totalSweatLiters = (exertionMinutes / 60f) * sweatRate;
            float saltLossG = totalSweatLiters * 1.8f; // ~1.8g NaCl per liter of sweat

            // Salt crystallization appears on skin after > 20 mins in heat (> 24C)
            float saltOpacity = Mathf.Clamp01((saltLossG - 1.0f) / 3.0f);

            // Cramp risk rises as hydration drops
            float crampRisk = Mathf.Clamp01((90.0f - athleteHydrationPct) / 30.0f) * 75f;

            string report = $"SWEAT CRUST: {saltLossG:F1}g NaCl Excreted | Salt Opacity: {saltOpacity * 100:F0}% | Cramp Risk: {crampRisk:F0}%";

            return new SweatSaltDepositState
            {
                ambientTemperatureCelsius = ambientTempC,
                sweatRateLitersPerHour = sweatRate,
                sodiumChlorideLossGrams = saltLossG,
                whiteSaltDepositOpacity01 = saltOpacity,
                muscleCrampRiskPct = crampRisk,
                hydrationMedicalReport = report
            };
        }
    }
}
