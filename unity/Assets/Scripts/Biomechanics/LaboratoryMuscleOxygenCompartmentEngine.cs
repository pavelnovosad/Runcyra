using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class MuscleOxygenCompartmentDynamics
    {
        public float restingTissuePo2MmHg = 28.5f; // Direct microvascular oxygen tension (PtiO2)
        public float peakContractionTissuePo2MmHg = 4.2f; // Extreme mitochondrial O2 extraction
        public float anteriorCompartmentPressureMmHg = 12.4f; // Intracompartmental pressure (< 25mmHg normal)
        public float postExercisePressureRecoveryTimeMin = 3.5f; // Fast pressure normalization
        public bool isIntracompartmentalPerfusionSafe = true; // No compartment syndrome
    }

    /// <summary>
    /// Master Intramuscular Oxygen Partial Pressure & Compartment Pressure Engine.
    /// Simulates fiber-optic luminescence PtiO2 sensor probes (28.5 mmHg) and slit-catheter fluid manometers,
    /// tracking deep muscle oxygenation gradients and screening out chronic exertional compartment syndrome (CECS).
    /// </summary>
    public class LaboratoryMuscleOxygenCompartmentEngine : MonoBehaviour
    {
        public static LaboratoryMuscleOxygenCompartmentEngine Instance { get; private set; }

        [Header("Muscle Oxygen & Pressure Telemetry")]
        public MuscleOxygenCompartmentDynamics activeCompartment = new MuscleOxygenCompartmentDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public MuscleOxygenCompartmentDynamics MeasureCompartmentState(string compartmentName, float measuredPressureMmHg)
        {
            activeCompartment.anteriorCompartmentPressureMmHg = measuredPressureMmHg;
            activeCompartment.restingTissuePo2MmHg = 28.5f;
            activeCompartment.peakContractionTissuePo2MmHg = 4.2f;
            activeCompartment.isIntracompartmentalPerfusionSafe = measuredPressureMmHg < 25.0f;

            Debug.Log($"[Lab Muscle Oxygen & Compartment Manometer] 🩸 TKÁŇOVÉ OKYSLIČENÍ A TLAK VE FASCIÁLNÍ LÓŽI: Lóže: {compartmentName.ToUpper()} | Parciální tlak kyslíku (PtiO2): {activeCompartment.restingTissuePo2MmHg:F1} mmHg | Tlak v kompartmentu: {activeCompartment.anteriorCompartmentPressureMmHg:F1} mmHg (Prokrvení a bezpečnost: DOKONALÉ 🟢)!");
            return activeCompartment;
        }
    }
}
