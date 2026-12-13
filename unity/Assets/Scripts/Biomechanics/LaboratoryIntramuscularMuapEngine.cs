using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class IntramuscularMuapDynamics
    {
        public int singleMotorUnitsTrackedCount = 28; // Decomposed single units
        public float peakMuapAmplitudeUv = 420.0f; // Fine-wire action potential
        public float meanDischargeRatePps = 38.5f; // Pulses per second
        public float coefficientOfVariationDischargeRatePercent = 6.4f; // Neural drive smoothness (< 10%)
        public float deepMuscleRecruitmentThresholdPercent = 82.0f; // Deep stabilizer recruitment
    }

    /// <summary>
    /// Master Deep-Layer Intramuscular Single Motor Unit Decomposition Engine.
    /// Simulates 32-channel fine-wire electrode needle electromyography, decomposing individual
    /// Motor Unit Action Potentials (MUAP) in deep stabilizers (popliteus, tibialis posterior, transversus abdominis).
    /// </summary>
    public class LaboratoryIntramuscularMuapEngine : MonoBehaviour
    {
        public static LaboratoryIntramuscularMuapEngine Instance { get; private set; }

        [Header("Intramuscular EMG Telemetry")]
        public IntramuscularMuapDynamics activeMuap = new IntramuscularMuapDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public IntramuscularMuapDynamics DecomposeMotorUnits(string deepMuscleName, float muscleLoadPercent)
        {
            activeMuap.peakMuapAmplitudeUv = Mathf.Lerp(120.0f, 550.0f, muscleLoadPercent);
            activeMuap.meanDischargeRatePps = Mathf.Lerp(12.0f, 45.0f, muscleLoadPercent);
            activeMuap.coefficientOfVariationDischargeRatePercent = 6.2f;

            Debug.Log($"[Lab Intramuscular Fine-Wire EMG] 🪡 INTRAMUSKULÁRNÍ JEHLOVÉ EMG: Hluboký sval: {deepMuscleName.ToUpper()} | Zátěž: {muscleLoadPercent * 100f:F0}% | Amplituda akčního potenciálu (MUAP): {activeMuap.peakMuapAmplitudeUv:F0} µV | Frekvence výbojů: {activeMuap.meanDischargeRatePps:F1} Hz | Variabilita výbojů (CV): {activeMuap.coefficientOfVariationDischargeRatePercent:F1}% (Hladký nervový signál 🟢)!");
            return activeMuap;
        }
    }
}
