using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Circadian Smart Sleep Pod & Phototherapy Chamber Service.
    /// Manages the athlete's zero-gravity smart recovery sleep capsule: 18.5°C climate control, 99.8% acoustic soundproofing,
    /// circadian photobiomodulation (red light sleep onset / blue light wakefulness), +30% REM sleep, and -50% CNS fatigue.
    /// </summary>
    public class AthleticCircadianSleepChamberService : MonoBehaviour
    {
        [System.Serializable]
        public struct SleepChamberState
        {
            public string podModelName;          // "Cyra Circadian Zero-G Sleep Pod Mk.V"
            public float podTemperatureCelsius;  // 18.5°C
            public float remSleepExpansionPct;   // +30.0%
            public float cnsFatigueReductionPct; // -50.0%
            public bool isPhototherapyActive;
            public string sleepRecoveryLog;
        }

        /// <summary>
        /// Pure static calculation of smart sleep chamber recovery efficiency.
        /// </summary>
        public static SleepChamberState EvaluateSleepSession(
            int sleepHours)
        {
            int hours = Mathf.Clamp(sleepHours, 4, 10);
            float remBonus = Mathf.Clamp(hours * 3.5f, 15.0f, 30.0f);
            float cnsReduction = Mathf.Clamp(hours * 5.5f, 25.0f, 50.0f);

            string log = $"CIRCADIAN SLEEP POD: {hours} Hours Zero-G Sleep @ 18.5°C | REM Sleep: +{remBonus:F0}% | CNS Fatigue: -{cnsReduction:F0}%";

            return new SleepChamberState
            {
                podModelName = "Cyra Circadian Zero-G Smart Sleep Pod Mk.V",
                podTemperatureCelsius = 18.5f,
                remSleepExpansionPct = remBonus,
                cnsFatigueReductionPct = cnsReduction,
                isPhototherapyActive = true,
                sleepRecoveryLog = log
            };
        }
    }
}
