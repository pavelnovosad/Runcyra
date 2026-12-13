using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Master Digital Bio-Twin Cellular Energy & Metabolic Engine.
    /// Simulates intracellular ATP-CP hydrolysis, anaerobic glycolytic lactate production,
    /// hydrogen ion [H+] accumulation, and cross-bridge force decline in sprint events.
    /// </summary>
    public class CellularMetabolismAtpEngine : MonoBehaviour
    {
        public static CellularMetabolismAtpEngine Instance { get; private set; }

        [Header("Intracellular Bio-Energy Reservoirs (mmol / kg dry muscle)")]
        public float intracellularAtpMmol = 24.5f; // Baseline resting ~24 mmol/kg
        public float creatinePhosphateMmol = 82.0f; // Rapid phosphagen buffer
        public float muscleGlycogenPercent = 100.0f;

        [Header("Metabolic Byproducts & Acidity")]
        public float bloodLactateMmolPerLiter = 1.2f; // Resting 1.2 -> Max sprint ~18.5 mmol/L
        public float intracellularPh = 7.35f; // Resting 7.35 -> Acidotic fatigue ~6.75
        public float muscleTemperatureCelsius = 37.2f; // Warms to 39.8°C during peak contraction

        [Header("Oxygen Kinetics & Respiratory Quotient")]
        public float vo2OxygenConsumptionMlPerKgMin = 12.0f; // Max ~82 ml/kg/min
        public float oxygenDebtAccumulatedLiters = 0.0f;

        [Header("Contractile Efficiency Modifier (0.0 to 1.0)")]
        public float actinMyosinForceMultiplier = 1.0f;

        private bool _isRacing = false;
        private float _raceDurationSeconds = 0.0f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void StartMetabolicSprint()
        {
            _isRacing = true;
            _raceDurationSeconds = 0.0f;
        }

        public void StopMetabolicSprint()
        {
            _isRacing = false;
        }

        private void Update()
        {
            if (_isRacing)
            {
                _raceDurationSeconds += Time.deltaTime;
                SimulateMetabolicKinetics(Time.deltaTime);
            }
            else
            {
                // Recovery kinetics (CP re-synthesis via mitochondrial oxidative phosphorylation)
                if (creatinePhosphateMmol < 82.0f)
                {
                    creatinePhosphateMmol = Mathf.MoveTowards(creatinePhosphateMmol, 82.0f, Time.deltaTime * 0.85f);
                }
                if (intracellularPh < 7.35f)
                {
                    intracellularPh = Mathf.MoveTowards(intracellularPh, 7.35f, Time.deltaTime * 0.025f);
                }
                if (bloodLactateMmolPerLiter > 1.2f)
                {
                    bloodLactateMmolPerLiter = Mathf.MoveTowards(bloodLactateMmolPerLiter, 1.2f, Time.deltaTime * 0.05f);
                }
            }

            // Calculate instantaneous actin-myosin cross-bridge force capacity based on pH and CP
            // Acidosis (pH drop) inhibits phosphofructokinase and competitive calcium binding on troponin C
            float phInhibitionFactor = Mathf.Clamp01((intracellularPh - 6.60f) / (7.35f - 6.60f));
            float cpEnergyAvailability = Mathf.Clamp01(creatinePhosphateMmol / 82.0f);
            
            actinMyosinForceMultiplier = Mathf.Clamp(0.72f + (0.28f * phInhibitionFactor * (0.5f + 0.5f * cpEnergyAvailability)), 0.65f, 1.0f);
        }

        private void SimulateMetabolicKinetics(float dt)
        {
            // 0 - 4s: Immediate ATP-CP alactic explosive drive
            if (_raceDurationSeconds < 4.5f)
            {
                creatinePhosphateMmol = Mathf.Max(creatinePhosphateMmol - (dt * 12.5f), 15.0f);
                intracellularAtpMmol = 23.8f; // Maintained constant by creatine kinase reaction
                intracellularPh = Mathf.Max(intracellularPh - (dt * 0.015f), 7.15f);
            }
            // 4.5 - 12s: Anaerobic fast glycolysis acceleration & Lactate/H+ surge
            else
            {
                creatinePhosphateMmol = Mathf.Max(creatinePhosphateMmol - (dt * 4.0f), 8.0f);
                bloodLactateMmolPerLiter = Mathf.Min(bloodLactateMmolPerLiter + (dt * 1.85f), 19.5f);
                intracellularPh = Mathf.Max(intracellularPh - (dt * 0.055f), 6.78f);
                muscleGlycogenPercent = Mathf.Max(muscleGlycogenPercent - (dt * 0.4f), 85.0f);
            }

            muscleTemperatureCelsius = Mathf.Min(muscleTemperatureCelsius + (dt * 0.18f), 40.2f);
            oxygenDebtAccumulatedLiters += dt * 0.12f;
        }
    }
}
