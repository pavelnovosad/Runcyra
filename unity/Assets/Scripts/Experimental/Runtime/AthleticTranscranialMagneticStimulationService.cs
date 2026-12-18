using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Repetitive Transcranial Magnetic Stimulation (rTMS) M1 Motor Service.
    /// Manages the team's clinical neuro-stimulation laboratory: High-frequency rTMS (10 Hz) targeted to the primary motor cortex (M1),
    /// +25% neuromuscular firing synchronization, motor-evoked potential (MEP) amplification, and -35% central nervous system fatigue.
    /// </summary>
    public class AthleticTranscranialMagneticStimulationService : MonoBehaviour
    {
        [System.Serializable]
        public struct RtmsNeuroState
        {
            public float stimulationFrequencyHz; // 10.0 Hz
            public float neuromuscularSynchronizationBoostPct;// +25.0%
            public float centralFatigueReductionPct;// -35.0%
            public bool isMotorCortexPrimed;
            public string rtmsClinicalLog;
        }

        /// <summary>
        /// Pure static calculation of rTMS motor cortex priming and neural firing gains.
        /// </summary>
        public static RtmsNeuroState EvaluateRtmsSession(
            int sessionPulsesCount)
        {
            int pulses = Mathf.Clamp(sessionPulsesCount, 500, 2000);
            float sync = 10.0f + ((pulses / 2000.0f) * 15.0f); // Up to +25%
            float fatigue = 15.0f + ((pulses / 2000.0f) * 20.0f); // Up to -35%

            string log = $"rTMS NEURO-LAB (10 Hz M1 Priming): {pulses} Magnetic Pulses | Neural Sync: +{sync:F0}% | CNS Fatigue: -{fatigue:F0}%";

            return new RtmsNeuroState
            {
                stimulationFrequencyHz = 10.0f,
                neuromuscularSynchronizationBoostPct = sync,
                centralFatigueReductionPct = fatigue,
                isMotorCortexPrimed = true,
                rtmsClinicalLog = log
            };
        }
    }
}
