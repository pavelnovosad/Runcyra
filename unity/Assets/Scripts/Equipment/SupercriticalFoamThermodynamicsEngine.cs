using System;
using UnityEngine;

namespace RunCyra.Equipment
{
    /// <summary>
    /// Supercritical Midsole Foam Viscoelastic Hysteresis & Thermodynamics Engine.
    /// Simulates modern Olympic & World Athletics marathon and sprint shoe foams:
    /// 1. World Athletics Rule TR5.2 Sole Stack Height Certification:
    ///    - Sprints (up to 400m): max 20.0 mm
    ///    - Track Distance (800m+): max 25.0 mm
    ///    - Road Events (Marathon, Half Marathon, Race Walking): max 40.0 mm
    /// 2. Viscoelastic Hysteresis loop: Storage Modulus E', Loss Modulus E'', Loss Tangent tan(delta).
    /// 3. High-resilience energy return (85% - 93% for PEBAX / supercritical TPU vs 65% standard EVA).
    /// 4. Repeated impact thermal dissipation & foam softening across 25,000 marathon strides.
    /// 5. Carbon rocker leverage and forefoot MTP flexion work reduction.
    /// </summary>
    public static class SupercriticalFoamThermodynamicsEngine
    {
        public enum ShoeDisciplineCategory
        {
            TrackSprint,     // Limit 20.0mm
            TrackDistance,   // Limit 25.0mm
            RoadMarathon,    // Limit 40.0mm
            FieldJumps       // Limit 20.0mm
        }

        public enum MidsolePolymerType
        {
            StandardCompressionMoldedEva, // ~65% energy return
            NitrogenInfusedTpu,           // ~82% energy return
            SupercriticalPebaxBlockCopolymer, // ~89-93% energy return
            AliphaticPolyetherBlockAmide  // Ultra-resilient Olympic foam
        }

        public struct RuleTR5Certification
        {
            public float measuredForefootStackMm;
            public float measuredHeelStackMm;
            public float maxPermittedStackMm;
            public bool isForefootCompliant;
            public bool isHeelCompliant;
            public bool isWorldAthleticsApproved;
            public string certificationDocket;
        }

        public struct MidsoleThermodynamicsResult
        {
            public float storageModulusEPrimeMpa;     // Elastic stiffness
            public float lossModulusEDoublePrimeMpa;  // Damping
            public float lossTangentTanDelta;         // tan(delta) = E'' / E'
            public float energyReturnPercentage;      // 1 - tan(delta)
            public float energyStoredPerStepJoules;
            public float energyReturnedPerStepJoules;
            public float dissipatedHeatJoules;
            public float foamTemperatureCelsius;
            public float thermalSofteningFactor;
            public float mtpFlexionSavingsWatts;
            public RuleTR5Certification ruleTR5Certification;
            public string performanceDebrief;
        }

        /// <summary>
        /// Validates shoe stack height against official World Athletics Rule TR5.2 regulations.
        /// </summary>
        public static RuleTR5Certification ValidateRuleTR5Compliance(
            ShoeDisciplineCategory category,
            float forefootStackMm,
            float heelStackMm)
        {
            float maxAllowed = category switch
            {
                ShoeDisciplineCategory.TrackSprint => 20.0f,
                ShoeDisciplineCategory.TrackDistance => 25.0f,
                ShoeDisciplineCategory.RoadMarathon => 40.0f,
                ShoeDisciplineCategory.FieldJumps => 20.0f,
                _ => 20.0f
            };

            bool forefootLegal = forefootStackMm <= maxAllowed + 0.05f;
            bool heelLegal = heelStackMm <= maxAllowed + 0.05f;
            bool approved = forefootLegal && heelLegal;

            string docket = approved
                ? $"WA RULE TR5.2 COMPLIANT: Measured Heel {heelStackMm:F1}mm / Forefoot {forefootStackMm:F1}mm (Limit {maxAllowed:F1}mm for {category}). Certified for official competition."
                : $"WA RULE TR5.2 DISQUALIFIED: Stack height exceeds {maxAllowed:F1}mm limit (Heel: {heelStackMm:F1}mm, Forefoot: {forefootStackMm:F1}mm). Illegal sole thickness.";

            return new RuleTR5Certification
            {
                measuredForefootStackMm = forefootStackMm,
                measuredHeelStackMm = heelStackMm,
                maxPermittedStackMm = maxAllowed,
                isForefootCompliant = forefootLegal,
                isHeelCompliant = heelLegal,
                isWorldAthleticsApproved = approved,
                certificationDocket = docket
            };
        }

        /// <summary>
        /// Simulates the viscoelastic hysteresis loop and thermal accumulation of the midsole foam.
        /// </summary>
        public static MidsoleThermodynamicsResult EvaluateMidsoleThermodynamics(
            ShoeDisciplineCategory category,
            MidsolePolymerType polymer,
            float forefootStackMm,
            float heelStackMm,
            float runnerMassKg = 68.0f,
            int completedStrides = 5000,
            float ambientTempCelsius = 18.0f,
            bool hasFullLengthCarbonPlate = true)
        {
            var cert = ValidateRuleTR5Compliance(category, forefootStackMm, heelStackMm);

            // Baseline polymer mechanical properties (DMA at 20°C, 2 Hz frequency)
            float baseStorageModulusMpa;
            float baseTanDelta;

            switch (polymer)
            {
                case MidsolePolymerType.SupercriticalPebaxBlockCopolymer:
                case MidsolePolymerType.AliphaticPolyetherBlockAmide:
                    baseStorageModulusMpa = 1.65f;
                    baseTanDelta = 0.085f; // ~91.5% resilience
                    break;
                case MidsolePolymerType.NitrogenInfusedTpu:
                    baseStorageModulusMpa = 2.10f;
                    baseTanDelta = 0.170f; // ~83.0% resilience
                    break;
                default: // Standard EVA
                    baseStorageModulusMpa = 2.60f;
                    baseTanDelta = 0.350f; // ~65.0% resilience
                    break;
            }

            // Thermal buildup from repeated hysteresis dissipation:
            // Heat generated per step: ~1.5 - 3.5 Joules depending on damping
            float totalSteps = Mathf.Max(1, completedStrides);
            float thermalRiseCelsius = Mathf.Clamp(Mathf.Log10(totalSteps) * 2.8f * (baseTanDelta / 0.10f), 0f, 18.0f);
            float currentFoamTemp = ambientTempCelsius + thermalRiseCelsius;

            // Thermal softening: modulus drops by ~0.8% per °C above 20°C
            float deltaT = Mathf.Max(0f, currentFoamTemp - 20.0f);
            float softeningFactor = 1.0f - (deltaT * 0.008f);
            float dynamicStorageModulus = baseStorageModulusMpa * softeningFactor;
            float dynamicLossModulus = dynamicStorageModulus * baseTanDelta;

            // Energy stored per step: E_stored = 0.5 * (F_peak * delta_x)
            // F_peak ~ 2.6 * body weight, delta_x ~ 55% of heel stack
            float peakForceN = runnerMassKg * 9.81f * 2.6f;
            float maxCompressionM = (heelStackMm * 0.55f) / 1000.0f;
            float storedJoules = 0.5f * peakForceN * maxCompressionM;

            // Energy returned and dissipated
            float energyReturnFraction = Mathf.Clamp01(1.0f - baseTanDelta);
            float returnedJoules = storedJoules * energyReturnFraction;
            float dissipatedJoules = storedJoules * (1.0f - energyReturnFraction);

            // Carbon plate rocker saves MTP joint bending energy (~1.5% to 4.0% energetic cost)
            float mtpSavingsWatts = hasFullLengthCarbonPlate ? 7.2f : 1.5f;

            string debrief = $"[SUPERCRITICAL FOAM DMA REPORT]\n" +
                             $"Polymer: {polymer} | Temp: {currentFoamTemp:F1}°C (ΔT=+{thermalRiseCelsius:F1}°C)\n" +
                             $"DMA Moduli: E'={dynamicStorageModulus:F2} MPa, E''={dynamicLossModulus:F3} MPa, tan(δ)={baseTanDelta:F3}\n" +
                             $"Energy Return: {energyReturnFraction * 100.0f:F1}% (Stored: {storedJoules:F1} J/step, Returned: {returnedJoules:F1} J/step)\n" +
                             $"Carbon Rocker Plate: {(hasFullLengthCarbonPlate ? $"INSTALLED (+{mtpSavingsWatts:F1}W MTP lever savings)" : "NONE")}\n" +
                             $"Docket: {cert.certificationDocket}";

            return new MidsoleThermodynamicsResult
            {
                storageModulusEPrimeMpa = dynamicStorageModulus,
                lossModulusEDoublePrimeMpa = dynamicLossModulus,
                lossTangentTanDelta = baseTanDelta,
                energyReturnPercentage = energyReturnFraction * 100.0f,
                energyStoredPerStepJoules = storedJoules,
                energyReturnedPerStepJoules = returnedJoules,
                dissipatedHeatJoules = dissipatedJoules,
                foamTemperatureCelsius = currentFoamTemp,
                thermalSofteningFactor = softeningFactor,
                mtpFlexionSavingsWatts = mtpSavingsWatts,
                ruleTR5Certification = cert,
                performanceDebrief = debrief
            };
        }
    }
}
