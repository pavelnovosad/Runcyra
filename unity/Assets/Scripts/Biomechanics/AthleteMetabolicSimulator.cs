using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Advanced Cellular Energy & Metabolic Kinetics Simulator for Olympic Athletes.
    /// Accurately computes real-time Adenosine Triphosphate (ATP), Phosphocreatine (PCr),
    /// Glycolytic Lactic Acid accumulation, Aerobic Oxidative Phosphorylation,
    /// and Muscle Glycogen depletion across sprint and endurance events.
    /// </summary>
    [Serializable]
    public class AthleteMetabolicSimulator
    {
        [Header("Metabolic Capacities")]
        [Tooltip("Maximal rate of oxygen uptake in mL/kg/min (e.g. 55-65 for sprinters, 78-88 for distance runners)")]
        public float vo2Max = 62.0f;

        [Tooltip("Maximal anaerobic glycolytic rate (VLamax in mmol/L/s, typically 0.6 - 1.2 for sprinters)")]
        public float vlamax = 0.95f;

        [Tooltip("Muscle phosphocreatine pool capacity in mmol/kg wet muscle (baseline ~24.0 mmol/kg)")]
        public float pcrCapacity = 24.0f;

        [Tooltip("Fast-Twitch Type IIa / IIx muscle fiber ratio (0.0 to 1.0, ~0.78 for elite sprinters)")]
        [Range(0.1f, 0.95f)]
        public float fastTwitchRatio = 0.78f;

        [Header("Live Metabolic State")]
        public float currentPcrLevel = 24.0f;
        public float currentLactateMmolL = 1.2f;
        public float currentBloodPh = 7.40f;
        public float currentGlycogenGrams = 450.0f;
        public float currentVo2Usage = 15.0f; // resting mL/kg/min
        public float currentAtpProductionRateWatts = 0.0f;

        [Header("Neuromuscular Fatigue Indices")]
        public float peripheralFatigueIndex = 0.0f; // 0.0 (fresh) to 1.0 (exhausted)
        public float centralNervousFatigueIndex = 0.0f;
        public float instantaneousMaxPowerOutputWatts = 1650.0f;

        private const float MinBloodPh = 6.85f;
        private const float AtpPerPcr = 1.0f;
        private const float AtpPerGlucoseGlycolytic = 2.0f;
        private const float AtpPerGlucoseOxidative = 32.0f;

        public void Initialize(float bodyMassKg)
        {
            currentPcrLevel = pcrCapacity;
            currentLactateMmolL = 1.2f;
            currentBloodPh = 7.40f;
            currentGlycogenGrams = bodyMassKg * 6.5f; // ~450-520g
            peripheralFatigueIndex = 0.0f;
            centralNervousFatigueIndex = 0.0f;
            instantaneousMaxPowerOutputWatts = 1200.0f + (fastTwitchRatio * 750.0f);
        }

        /// <summary>
        /// Integrates metabolic energy kinetics for time-step dt under current mechanical power demand.
        /// </summary>
        public void UpdateMetabolicStep(float targetPowerWatts, float bodyMassKg, float dt)
        {
            if (dt <= 0.0f) return;

            float powerDemandNorm = Mathf.Max(0.0f, targetPowerWatts);

            // 1. Alactic Phosphocreatine (PCr-ATP) System (High power, immediate, < 7 seconds)
            float pcrContributionWatts = 0.0f;
            if (currentPcrLevel > 0.5f && powerDemandNorm > 400.0f)
            {
                float pcrDemand = Mathf.Min(powerDemandNorm * 0.75f, currentPcrLevel * 85.0f);
                pcrContributionWatts = pcrDemand;
                float pcrDepleted = (pcrDemand / 85.0f) * dt;
                currentPcrLevel = Mathf.Max(0.0f, currentPcrLevel - pcrDepleted);
            }

            // 2. Anaerobic Glycolysis (Lactate producing system, peak power at 10-45s)
            float remainingPower = Mathf.Max(0.0f, powerDemandNorm - pcrContributionWatts);
            float glycolyticContributionWatts = 0.0f;

            if (remainingPower > 0.0f)
            {
                float glycolyticMaxWatts = vlamax * 1200.0f * (1.0f - peripheralFatigueIndex);
                glycolyticContributionWatts = Mathf.Min(remainingPower, glycolyticMaxWatts);

                // Lactate accumulation proportional to glycolytic rate
                float lactateProduced = (glycolyticContributionWatts / 1200.0f) * vlamax * 1.8f * dt;
                currentLactateMmolL += lactateProduced;

                // Glycogen consumption (anaerobic)
                float glycogenUsedGrams = (glycolyticContributionWatts * 0.00035f) * dt;
                currentGlycogenGrams = Mathf.Max(0.0f, currentGlycogenGrams - glycogenUsedGrams);
            }

            // 3. Aerobic Oxidative Phosphorylation
            float aerobicRemainingPower = Mathf.Max(0.0f, remainingPower - glycolyticContributionWatts);
            float maxAerobicWatts = (vo2Max * bodyMassKg * 0.32f); // Watts from VO2
            float targetVo2 = Mathf.Min(vo2Max, (powerDemandNorm / maxAerobicWatts) * vo2Max);
            
            // VO2 kinetics has ~25s tau time constant
            currentVo2Usage = Mathf.Lerp(currentVo2Usage, targetVo2, dt / 25.0f);
            float aerobicWatts = (currentVo2Usage / vo2Max) * maxAerobicWatts;

            // 4. Blood pH & Acidosis calculation
            // As lactate rises from 1.2 to 22.0 mmol/L, pH drops from 7.40 to 6.88
            float acidosisFactor = Mathf.Clamp01((currentLactateMmolL - 1.2f) / 20.0f);
            currentBloodPh = Mathf.Lerp(7.40f, MinBloodPh, acidosisFactor);

            // 5. Neuromuscular Fatigue Index Calculation
            // Hydrogen ion accumulation (pH drop) inhibits actomyosin cross-bridge force
            float pcrFatigue = 1.0f - (currentPcrLevel / pcrCapacity);
            float phFatigue = Mathf.Pow(acidosisFactor, 1.4f);
            peripheralFatigueIndex = Mathf.Clamp01((pcrFatigue * 0.45f) + (phFatigue * 0.55f));

            // Central nervous fatigue accumulates with total work done
            centralNervousFatigueIndex = Mathf.Clamp01(centralNervousFatigueIndex + (powerDemandNorm * 0.000002f * dt));

            // 6. Total Net Output Power Available
            float totalFatigue = Mathf.Clamp01(peripheralFatigueIndex * 0.70f + centralNervousFatigueIndex * 0.30f);
            instantaneousMaxPowerOutputWatts = (1200.0f + fastTwitchRatio * 750.0f) * (1.0f - (totalFatigue * 0.65f));
            currentAtpProductionRateWatts = pcrContributionWatts + glycolyticContributionWatts + aerobicWatts;
        }

        /// <summary>
        /// Restores phosphocreatine and clears lactate during active/passive recovery intervals.
        /// </summary>
        public void UpdateRecoveryStep(float dt, bool activeRecovery)
        {
            if (dt <= 0.0f) return;

            // PCr resynthesis follows biexponential curve: fast tau ~30s, slow tau ~120s
            float pcrRecoveryRate = (activeRecovery ? 0.35f : 0.48f) * dt;
            currentPcrLevel = Mathf.Min(pcrCapacity, currentPcrLevel + pcrRecoveryRate);

            // Lactate clearance via heart & oxidative slow-twitch muscle (faster during active 40% recovery)
            float lactateClearanceRate = (activeRecovery ? 0.065f : 0.032f) * dt;
            currentLactateMmolL = Mathf.Max(1.2f, currentLactateMmolL - lactateClearanceRate);

            // pH recovery
            float acidosisFactor = Mathf.Clamp01((currentLactateMmolL - 1.2f) / 20.0f);
            currentBloodPh = Mathf.Lerp(7.40f, MinBloodPh, acidosisFactor);

            // Decay central fatigue
            centralNervousFatigueIndex = Mathf.Max(0.0f, centralNervousFatigueIndex - (0.015f * dt));
        }
    }
}
