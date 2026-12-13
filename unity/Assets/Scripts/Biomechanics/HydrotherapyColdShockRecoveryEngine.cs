using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class HydrotherapyRecoveryStatus
    {
        public float waterTemperatureCelsius = 4.2f;
        public float immersionTimeMinutes = 8.5f;
        public float muscleTemperatureCelsius = 28.5f; // Decreased from 38.5°C
        public float domsSorenessReductionPercent = 42.0f;
        public float heartRateVariabilityRmssdMs = 88.0f; // Parasympathetic recovery rebound
    }

    /// <summary>
    /// Master Hydrotherapy Cold Shock & Heart Rate Variability Recovery Engine.
    /// Simulates peripheral vasoconstriction, norepinephrine surge, muscle cooling,
    /// inflammation reduction, and parasympathetic autonomic rebound in the +4°C plunge pool.
    /// </summary>
    public class HydrotherapyColdShockRecoveryEngine : MonoBehaviour
    {
        public static HydrotherapyColdShockRecoveryEngine Instance { get; private set; }

        [Header("Hydrotherapy Plunge Status")]
        public HydrotherapyRecoveryStatus recoveryStatus = new HydrotherapyRecoveryStatus();
        public bool isAthleteImmersed = false;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public HydrotherapyRecoveryStatus ConductColdPlungeSession(float minutesInPool)
        {
            isAthleteImmersed = true;
            recoveryStatus.immersionTimeMinutes = minutesInPool;

            // Physiological cooling & HRV rebound calculations
            float coolingFactor = Mathf.Clamp01(minutesInPool / 10.0f);
            recoveryStatus.muscleTemperatureCelsius = Mathf.Lerp(38.5f, 27.5f, coolingFactor);
            recoveryStatus.domsSorenessReductionPercent = Mathf.Lerp(15.0f, 48.0f, coolingFactor);
            recoveryStatus.heartRateVariabilityRmssdMs = Mathf.Lerp(45.0f, 95.0f, coolingFactor);

            Debug.Log($"[Hydrotherapy] ❄️ Ledová lázeň (+4°C) dokončena ({minutesInPool:F1} min)! Svalová teplota: {recoveryStatus.muscleTemperatureCelsius:F1}°C | Redukce zánětu: -{recoveryStatus.domsSorenessReductionPercent:F0}% | HRV: {recoveryStatus.heartRateVariabilityRmssdMs:F0} ms!");
            return recoveryStatus;
        }
    }
}
