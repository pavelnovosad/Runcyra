using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Hyperthermic Core Temperature & Evaporative Misting Fan Director.
    /// Simulates extreme internal core hyperthermia (39.8°C to 40.5°C) following summer championship distance finals:
    /// Dermal infrared radiant heat glow, sweat evaporative latent cooling, and trackside high-pressure micro-droplet misting fan recovery.
    /// </summary>
    public class PostRaceHyperthermicEvaporativeCoolingDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct HyperthermiaCoolingState
        {
            public float coreBodyTemperatureCelsius;// 37.0°C to 40.5°C
            public float skinThermalEmissionWatts;  // 120W (rest) to 850W (peak sprint)
            public bool isMistingFanActive;
            public float heatExhaustionRiskPct;    // 0% to 85%
            public string thermalPhysiologyReport;
        }

        /// <summary>
        /// Pure static calculation of core hyperthermia and mist fan cooling efficiency.
        /// </summary>
        public static HyperthermiaCoolingState EvaluateCoreTemperature(
            float raceEffort01,
            float ambientTemperatureCelsius = 32.0f,
            bool isInsideMistBooth = false)
        {
            if (isInsideMistBooth)
            {
                return new HyperthermiaCoolingState
                {
                    coreBodyTemperatureCelsius = 37.8f,
                    skinThermalEmissionWatts = 210f,
                    isMistingFanActive = true,
                    heatExhaustionRiskPct = 5.0f,
                    thermalPhysiologyReport = "MISTING FAN BOOTH ACTIVE: Core temperature reduced to safe 37.8°C via high-pressure micro-mist evaporation."
                };
            }

            float coreTemp = 37.0f + (raceEffort01 * 2.8f) + Mathf.Max(0f, (ambientTemperatureCelsius - 25f) * 0.08f);
            float watts = 120f + (raceEffort01 * 730f);
            float risk = Mathf.Clamp01((coreTemp - 38.5f) / 2.0f) * 100f;

            string report = coreTemp > 39.5f
                ? $"CRITICAL HYPERTHERMIA: Core Temp {coreTemp:F1}°C | Thermal Emission: {watts:F0}W | Heat Exhaustion Risk: {risk:F0}% -> Direct to cooling booth!"
                : $"ELEVATED CORE TEMP: {coreTemp:F1}°C (Thermal Watts: {watts:F0}W).";

            return new HyperthermiaCoolingState
            {
                coreBodyTemperatureCelsius = coreTemp,
                skinThermalEmissionWatts = watts,
                isMistingFanActive = false,
                heatExhaustionRiskPct = risk,
                thermalPhysiologyReport = report
            };
        }
    }
}
