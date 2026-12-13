using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Transcutaneous Auricular Vagus Nerve Stimulation (taVNS) HRV Service.
    /// Manages the team's clinical neuro-vagal ear stimulation headsets: Transcutaneous micro-current stimulation
    /// of the auricular vagus nerve (cymba conchae), +45% Heart Rate Variability (HRV rMSSD) rebound, and -50% sympathetic stress clearance.
    /// </summary>
    public class AthleticVagusNerveStimulationService : MonoBehaviour
    {
        [System.Serializable]
        public struct VagusNerveStimulationState
        {
            public float stimulationCurrentMilliAmps;// e.g. 1.2 mA
            public float hrvRmssdReboundPct;        // +45.0%
            public float parasympatheticToneBoostPct;// +50.0%
            public bool isVagalTonePrimed;
            public string vagalStimulationLog;
        }

        /// <summary>
        /// Pure static calculation of taVNS vagus nerve recovery and HRV restoration.
        /// </summary>
        public static VagusNerveStimulationState EvaluateVagusStimulation(
            int stimulationMinutes)
        {
            int mins = Mathf.Clamp(stimulationMinutes, 10, 30);
            float hrv = 20.0f + ((mins / 30.0f) * 25.0f);   // Up to +45%
            float tone = 25.0f + ((mins / 30.0f) * 25.0f);  // Up to +50%

            string log = $"taVNS VAGUS HEADSET (1.2 mA): {mins} Mins Stimulation | HRV rMSSD: +{hrv:F0}% | Parasympathetic Tone: +{tone:F0}%";

            return new VagusNerveStimulationState
            {
                stimulationCurrentMilliAmps = 1.2f,
                hrvRmssdReboundPct = hrv,
                parasympatheticToneBoostPct = tone,
                isVagalTonePrimed = true,
                vagalStimulationLog = log
            };
        }
    }
}
