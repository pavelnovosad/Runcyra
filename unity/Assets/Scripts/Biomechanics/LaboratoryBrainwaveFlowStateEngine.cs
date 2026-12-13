using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class EegBrainwaveDynamics
    {
        public int eegChannelCount = 64; // 64 gold-plated dry electrodes
        public float frontalThetaPowerUv2 = 42.5f; // 4-8Hz cognitive flow state
        public float sensoryMotorRhythmSmrPowerUv2 = 28.2f; // 12-15Hz motor inhibition
        public float preRaceFocusIndexPercent = 94.5f; // Neural concentration index
        public bool isMentalFlowStateAchieved = true; // Optimal zone state
    }

    /// <summary>
    /// Master 64-Channel EEG Brainwave & Motor Flow State Engine.
    /// Simulates 64-channel continuous electroencephalography spectral power decomposition,
    /// tracking frontal theta synchronization (4-8 Hz), sensorimotor rhythm (SMR), and pre-race mental flow state readiness.
    /// </summary>
    public class LaboratoryBrainwaveFlowStateEngine : MonoBehaviour
    {
        public static LaboratoryBrainwaveFlowStateEngine Instance { get; private set; }

        [Header("EEG Telemetry")]
        public EegBrainwaveDynamics activeEeg = new EegBrainwaveDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public EegBrainwaveDynamics AnalyzeMentalFlowState(string athleteName, float focusRating)
        {
            activeEeg.frontalThetaPowerUv2 = Mathf.Lerp(15.0f, 55.0f, focusRating);
            activeEeg.sensoryMotorRhythmSmrPowerUv2 = Mathf.Lerp(10.0f, 34.0f, focusRating);
            activeEeg.preRaceFocusIndexPercent = focusRating * 100.0f;
            activeEeg.isMentalFlowStateAchieved = focusRating >= 0.85f;

            Debug.Log($"[Lab 64-Ch EEG Flow State] 🧠 64KANÁLOVÉ EEG MOZKOVÝCH VLN: Atlet: {athleteName} | Čelní théta vlny (Flow State): {activeEeg.frontalThetaPowerUv2:F1} µV² | Senzorimotorický rytmus (SMR): {activeEeg.sensoryMotorRhythmSmrPowerUv2:F1} µV² | Index koncentrace: {activeEeg.preRaceFocusIndexPercent:F1}% (Stav absolutního soustředění: {(activeEeg.isMentalFlowStateAchieved ? "FLOW STATE DOSAŽEN 🟢" : "V ROZPTÝLENÍ")})!");
            return activeEeg;
        }
    }
}
