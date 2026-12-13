using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Whole-Body -160°C Cryo-Electric (HD-EMS) Neuromuscular Reset Service.
    /// Manages the team's clinical whole-body nitrogen vapor cryo-chamber (-160°C) coupled with simultaneous High-Density Electrical Muscle Stimulation (HD-EMS):
    /// Instant sympathetic-to-parasympathetic autonomic nervous reset, -65% systemic cortisol reduction, and +50% motor unit firing synchronization.
    /// </summary>
    public class AthleticCryoElectricNeuromuscularResetService : MonoBehaviour
    {
        [System.Serializable]
        public struct CryoElectricResetState
        {
            public float chamberTemperatureCelsius;// -160.0°C
            public float motorNeuronReadinessBoostPct;// +50.0%
            public float systemicCortisolReductionPct;// -65.0%
            public bool isNeuromuscularResetCompleted;
            public string cryoElectricReport;
        }

        /// <summary>
        /// Pure static calculation of whole-body cryo-electric reset therapy.
        /// </summary>
        public static CryoElectricResetState EvaluateCryoElectricReset(
            int sessionSeconds)
        {
            int secs = Mathf.Clamp(sessionSeconds, 60, 180);
            float neuron = 25.0f + ((secs / 180.0f) * 25.0f); // Up to +50%
            float cortisol = 35.0f + ((secs / 180.0f) * 30.0f);// Up to -65%

            string report = $"CRYO-ELECTRIC RESET (-160°C • HD-EMS): {secs}s Sub-Zero Pulse | Motor Readiness: +{neuron:F0}% | Cortisol: -{cortisol:F0}%";

            return new CryoElectricResetState
            {
                chamberTemperatureCelsius = -160.0f,
                motorNeuronReadinessBoostPct = neuron,
                systemicCortisolReductionPct = cortisol,
                isNeuromuscularResetCompleted = true,
                cryoElectricReport = report
            };
        }
    }
}
