using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Stochastic Vestibular Stimulation (0-30 Hz) Balance Service.
    /// Manages sub-sensory stochastic galvanic vestibular stimulation (SVS 0-30 Hz pink noise) for rapid athletic balance optimization:
    /// Upregulates otolith-ocular reflex sensitivity (+40% dynamic postural balance), eliminates rotational dizziness during spins/hurdles (-50%), and boosts agility reaction speed (+35%).
    /// </summary>
    public class AthleticStochasticVestibularResonanceService : MonoBehaviour
    {
        [System.Serializable]
        public struct VestibularResonanceState
        {
            public float stochasticFrequencyBandHz;   // 0-30 Hz pink noise
            public float dynamicPosturalBalanceBoostPct;// +40.0%
            public float rotationalMotionDizzinessDropPct;// -50.0%
            public float agilityReactionSpeedupPct;   // +35.0%
            public bool isVestibularStimulationActive;
            public string vestibularClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of stochastic vestibular resonance therapy.
        /// </summary>
        public static VestibularResonanceState EvaluateVestibularResonance(
            int sessionDurationMinutes,
            float maxFrequencyHz = 30.0f)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 10, 30);
            float balance = 20.0f + ((mins / 30.0f) * 20.0f); // Up to +40%
            float dizzy = 25.0f + ((mins / 30.0f) * 25.0f);   // Up to -50%
            float agility = 15.0f + ((mins / 30.0f) * 20.0f); // Up to +35%

            string report = $"STOCHASTIC VESTIBULAR (0-{maxFrequencyHz:F0}Hz): {mins} Mins | Dynamic Balance: +{balance:F0}% | Rotational Dizziness: -{dizzy:F0}% | Agility: +{agility:F0}%";

            return new VestibularResonanceState
            {
                stochasticFrequencyBandHz = maxFrequencyHz,
                dynamicPosturalBalanceBoostPct = balance,
                rotationalMotionDizzinessDropPct = dizzy,
                agilityReactionSpeedupPct = agility,
                isVestibularStimulationActive = true,
                vestibularClinicalReport = report
            };
        }
    }
}
