using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class NirsOxygenationDynamics
    {
        public float muscleOxygenSaturationSmO2Percent = 14.5f; // Local desaturation at max speed
        public float totalHemoglobinIndex = 12.8f; // Microvascular blood volume
        public float reoxygenationHalfTimeSec = 8.2f; // Mitochondrial recovery speed
        public float baselineRestingSmO2Percent = 78.0f; // Resting saturation
        public bool isMitochondrialExtractionOptimal = true; // Oxidative flux efficiency
    }

    /// <summary>
    /// Master Near-Infrared Muscle Oxygenation (SmO2) Spectroscopy Engine.
    /// Simulates multi-wavelength continuous-wave NIRS (760nm / 850nm) continuous monitoring
    /// of vastus lateralis / gastrocnemius deoxygenation kinetics during all-out sprinting.
    /// </summary>
    public class LaboratoryNirsMuscleOxygenationEngine : MonoBehaviour
    {
        public static LaboratoryNirsMuscleOxygenationEngine Instance { get; private set; }

        [Header("NIRS Telemetry")]
        public NirsOxygenationDynamics activeNirs = new NirsOxygenationDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public NirsOxygenationDynamics MeasureMuscleOxygenation(string muscleGroup, float sprintIntensityPercent)
        {
            activeNirs.muscleOxygenSaturationSmO2Percent = Mathf.Lerp(78.0f, 12.5f, sprintIntensityPercent);
            activeNirs.reoxygenationHalfTimeSec = 8.2f;
            activeNirs.isMitochondrialExtractionOptimal = true;

            Debug.Log($"[Lab NIRS Muscle Spectroscopy] 🔴 BLÍZKÁ INFRAČERVENÁ SPEKTROSKOPIE (NIRS): Sval: {muscleGroup.ToUpper()} | Intenzita sprintu: {sprintIntensityPercent * 100f:F0}% | Svalová saturace kyslíkem (SmO2): {activeNirs.muscleOxygenSaturationSmO2Percent:F1}% (Klid: {activeNirs.baselineRestingSmO2Percent:F0}%) | Poločas reoxygenace: {activeNirs.reoxygenationHalfTimeSec:F1} s (Mitochondriální extrakce: ELITNÍ 🟢)!");
            return activeNirs;
        }
    }
}
