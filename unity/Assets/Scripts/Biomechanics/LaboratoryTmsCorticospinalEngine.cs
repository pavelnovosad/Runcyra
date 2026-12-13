using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class TmsCorticospinalDynamics
    {
        public float magneticFieldIntensityTesla = 2.5f; // Peak magnetic pulse field
        public float motorEvokedPotentialMepMv = 2.85f; // MEP peak-to-peak amplitude
        public float centralMotorConductionTimeMs = 5.2f; // Corticospinal latency
        public float restingMotorThresholdPercent = 54.0f; // Excitability threshold
        public bool isNeuralRecruitmentPrimed = true; // Central nervous system priming
    }

    /// <summary>
    /// Master Transcranial Magnetic Stimulation Corticospinal Excitability Engine.
    /// Simulates 2.5 Tesla focal magnetic stimulation of the primary motor cortex (M1),
    /// Motor-Evoked Potential (MEP) amplitude facilitation (2.85 mV), and central motor conduction time (CMCT 5.2 ms).
    /// </summary>
    public class LaboratoryTmsCorticospinalEngine : MonoBehaviour
    {
        public static LaboratoryTmsCorticospinalEngine Instance { get; private set; }

        [Header("TMS Telemetry")]
        public TmsCorticospinalDynamics activeTms = new TmsCorticospinalDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TmsCorticospinalDynamics DeliverTranscranialPulse(string athleteName, float stimulationIntensityPercent)
        {
            activeTms.magneticFieldIntensityTesla = 2.5f;
            activeTms.motorEvokedPotentialMepMv = Mathf.Lerp(0.8f, 3.4f, stimulationIntensityPercent / 100f);
            activeTms.centralMotorConductionTimeMs = 5.2f;
            activeTms.isNeuralRecruitmentPrimed = true;

            Debug.Log($"[Lab TMS Neuro-Stimulation] ⚡ TRANSKRANIÁLNÍ MAGNETICKÁ STIMULACE (TMS M1): Atlet: {athleteName} | Magnetické pole: {activeTms.magneticFieldIntensityTesla:F1} Tesla | Amplituda motorického potenciálu (MEP): {activeTms.motorEvokedPotentialMepMv:F2} mV | Centrální motorický čas vedení (CMCT): {activeTms.centralMotorConductionTimeMs:F1} ms (Priming nervového systému: DOKONČEN 🟢)!");
            return activeTms;
        }
    }
}
