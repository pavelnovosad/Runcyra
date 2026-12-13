using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// World Athletics Rule TR55 & Medical Commission Extreme Heat & WBGT Thermoregulation Engine.
    /// Simulates Wet-Bulb Globe Temperature (WBGT), athlete metabolic heat generation (1200+ W),
    /// sweat evaporation, core temperature climb, cardiovascular drift, and Rule TR55.9 cooling station relief.
    /// </summary>
    public class ThermoregulationWbgtEngine : MonoBehaviour
    {
        public static ThermoregulationWbgtEngine Instance { get; private set; }

        public enum HeatRiskLevel
        {
            Low,        // WBGT < 21.0°C (Green)
            Moderate,   // 21.0°C <= WBGT < 25.0°C (Yellow)
            High,       // 25.0°C <= WBGT < 28.0°C (Orange)
            Extreme     // WBGT >= 28.0°C (Black/Red - Medical Emergency Protocol)
        }

        public enum CoolingIntervention
        {
            None,
            MistingStation,
            IceSponging,
            CoolingVest,
            ColdWaterIngestion
        }

        [Serializable]
        public struct WbgtReading
        {
            public float dryBulbTempC;
            public float wetBulbTempC;
            public float blackGlobeTempC;
            public float calculatedWbgt;
            public HeatRiskLevel riskLevel;
            public string riskLabel;
            public string advisoryMessage;
        }

        [Serializable]
        public struct ThermoregulatoryState
        {
            public float coreTemperatureC;
            public float skinTemperatureC;
            public float metabolicHeatProductionWatts;
            public float evaporativeSweatRateLitersPerHour;
            public float cumulativeFluidLossLiters;
            public float dehydrationPercent;
            public float cardiovascularDriftBpm;
            public float performanceThrottleModifier;
            public bool isHyperthermiaWarning;
            public bool isCriticalHeatStrokeRisk;
        }

        [Header("Environmental Sensors")]
        public float ambientDryBulbC = 31.5f;
        public float ambientWetBulbC = 25.2f;
        public float ambientGlobeC = 39.0f;

        [Header("Active Readings")]
        public WbgtReading currentWbgt;
        public ThermoregulatoryState activeState;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            UpdateEnvironment(ambientDryBulbC, ambientWetBulbC, ambientGlobeC);
        }

        public void UpdateEnvironment(float dryBulbC, float wetBulbC, float globeC)
        {
            ambientDryBulbC = dryBulbC;
            ambientWetBulbC = wetBulbC;
            ambientGlobeC = globeC;
            currentWbgt = CalculateWbgt(dryBulbC, wetBulbC, globeC);
        }

        /// <summary>
        /// World Athletics official outdoor WBGT formulation:
        /// WBGT = 0.7 * Tw + 0.2 * Tg + 0.1 * Td
        /// </summary>
        public static WbgtReading CalculateWbgt(float dryBulbC, float wetBulbC, float globeC)
        {
            float wbgt = (0.7f * wetBulbC) + (0.2f * globeC) + (0.1f * dryBulbC);
            HeatRiskLevel risk;
            string label;
            string advisory;

            if (wbgt < 21.0f)
            {
                risk = HeatRiskLevel.Low;
                label = "GREEN (Low Risk)";
                advisory = "Standard hydration protocol. Normal conditions.";
            }
            else if (wbgt < 25.0f)
            {
                risk = HeatRiskLevel.Moderate;
                label = "YELLOW (Moderate Risk)";
                advisory = "Advise regular hydration every 2.5-5km. Monitor sensitive athletes.";
            }
            else if (wbgt < 28.0f)
            {
                risk = HeatRiskLevel.High;
                label = "ORANGE (High Risk)";
                advisory = "Rule TR55.9 cooling/sponging stations mandatory. Active medical monitoring.";
            }
            else
            {
                risk = HeatRiskLevel.Extreme;
                label = "BLACK/RED (Extreme Risk - Emergency Protocol)";
                advisory = "Severe heat stroke danger. Pre-cooling vests, frequent misting, event reschedule evaluation.";
            }

            return new WbgtReading
            {
                dryBulbTempC = dryBulbC,
                wetBulbTempC = wetBulbC,
                blackGlobeTempC = globeC,
                calculatedWbgt = wbgt,
                riskLevel = risk,
                riskLabel = label,
                advisoryMessage = advisory
            };
        }

        /// <summary>
        /// Simulates physiological thermal dynamics over a given race duration.
        /// Accounts for metabolic heat production, sweat rate, environmental load, and cooling interventions.
        /// </summary>
        public static ThermoregulatoryState SimulateHeatDynamics(
            float initialCoreC,
            float durationMinutes,
            float speedMps,
            float athleteWeightKg,
            float wbgtIndex,
            bool appliedCoolingStation)
        {
            // Human mechanical efficiency is ~20-25%; remaining 75-80% converts to metabolic heat
            // Running metabolic power ~ 1.0 kcal/(kg*km) => ~ 4.184 kJ/(kg*km)
            float speedKmh = speedMps * 3.6f;
            float totalMetabolicPowerW = (speedKmh * athleteWeightKg * 1.15f) * 1.16f; // Watts
            float metabolicHeatWatts = totalMetabolicPowerW * 0.78f; // Heat dissipation requirement

            // Evaporative heat dissipation capacity depends on vapor pressure and WBGT
            // High WBGT suppresses evaporative efficiency
            float evaporativeEfficiency = Mathf.Clamp01(1.0f - Mathf.Max(0f, wbgtIndex - 20.0f) * 0.045f);
            float sweatRateLitersPerHour = Mathf.Clamp(0.8f + (metabolicHeatWatts / 1400f) * 1.2f, 0.6f, 2.6f);

            float totalFluidLostLiters = (sweatRateLitersPerHour * (durationMinutes / 60.0f));
            float dehydrationPct = (totalFluidLostLiters / athleteWeightKg) * 100.0f;

            // Core temperature accumulation based on body heat capacity (3.47 kJ / (kg * °C))
            // Heat storage S = uncompensated metabolic heat accumulation over time
            float uncompensatedHeatWatts = Mathf.Max(0f, metabolicHeatWatts * (1.0f - evaporativeEfficiency * 0.82f));
            float bodyHeatCapacityJoulesPerC = athleteWeightKg * 3470.0f;
            float heatStorageWatts = Mathf.Max(120.0f, uncompensatedHeatWatts);
            float coreTempClimbC = (heatStorageWatts * (durationMinutes * 60.0f)) / bodyHeatCapacityJoulesPerC;

            float coolingOffset = appliedCoolingStation ? 0.65f : 0.0f;
            float finalCoreC = Mathf.Clamp(initialCoreC + coreTempClimbC - coolingOffset, 36.5f, 41.5f);

            // Skin temperature approaches globe temperature modulated by sweat
            float skinTempC = Mathf.Clamp(32.0f + (wbgtIndex - 20.0f) * 0.25f - (appliedCoolingStation ? 1.5f : 0f), 30.0f, 38.0f);

            // Cardiovascular drift: heart rate elevates ~1 bpm per 1% body mass dehydration
            float cardioDriftBpm = dehydrationPct * 1.2f + Mathf.Max(0f, finalCoreC - 38.0f) * 8.0f;

            // Performance throttling as core temperature crosses critical safety boundaries
            float throttle = 1.0f;
            if (finalCoreC > 38.5f)
            {
                throttle = Mathf.Clamp01(1.0f - (finalCoreC - 38.5f) * 0.18f);
            }

            bool hyperthermia = finalCoreC >= 39.2f;
            bool criticalHeatStroke = finalCoreC >= 40.0f;

            return new ThermoregulatoryState
            {
                coreTemperatureC = finalCoreC,
                skinTemperatureC = skinTempC,
                metabolicHeatProductionWatts = metabolicHeatWatts,
                evaporativeSweatRateLitersPerHour = sweatRateLitersPerHour,
                cumulativeFluidLossLiters = totalFluidLostLiters,
                dehydrationPercent = dehydrationPct,
                cardiovascularDriftBpm = cardioDriftBpm,
                performanceThrottleModifier = throttle,
                isHyperthermiaWarning = hyperthermia,
                isCriticalHeatStrokeRisk = criticalHeatStroke
            };
        }

        /// <summary>
        /// Applies an active cooling intervention during training or competition.
        /// </summary>
        public static void ApplyCoolingIntervention(ref ThermoregulatoryState state, CoolingIntervention intervention)
        {
            switch (intervention)
            {
                case CoolingIntervention.MistingStation:
                    state.skinTemperatureC = Mathf.Max(31.0f, state.skinTemperatureC - 1.2f);
                    state.coreTemperatureC = Mathf.Max(36.8f, state.coreTemperatureC - 0.25f);
                    break;
                case CoolingIntervention.IceSponging:
                    state.skinTemperatureC = Mathf.Max(30.0f, state.skinTemperatureC - 2.0f);
                    state.coreTemperatureC = Mathf.Max(36.8f, state.coreTemperatureC - 0.40f);
                    break;
                case CoolingIntervention.CoolingVest:
                    state.skinTemperatureC = Mathf.Max(28.0f, state.skinTemperatureC - 3.5f);
                    state.coreTemperatureC = Mathf.Max(36.8f, state.coreTemperatureC - 0.75f);
                    state.performanceThrottleModifier = Mathf.Min(1.0f, state.performanceThrottleModifier + 0.08f);
                    break;
                case CoolingIntervention.ColdWaterIngestion:
                    state.coreTemperatureC = Mathf.Max(36.8f, state.coreTemperatureC - 0.35f);
                    state.cumulativeFluidLossLiters = Mathf.Max(0f, state.cumulativeFluidLossLiters - 0.4f);
                    break;
            }

            state.isHyperthermiaWarning = state.coreTemperatureC >= 39.2f;
            state.isCriticalHeatStrokeRisk = state.coreTemperatureC >= 40.0f;
        }
    }
}
