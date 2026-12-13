using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class CryotherapyDynamics
    {
        public float cryoChamberTempCelsius = -160.0f; // Ultra-low nitrogen vapor
        public float skinSurfaceTempCelsius = 9.5f; // Drop from 33°C to 9.5°C
        public float peripheralVasoconstrictionPercent = 88.0f; // Intense cutaneous constriction
        public float antiInflammatoryCytokineSurgePercent = 45.0f; // IL-10 / IL-1ra surge
        public float delayedOnsetMuscleSorenessReductionPercent = 42.0f; // DOMS recovery
    }

    /// <summary>
    /// Master Whole-Body -160°C Cryotherapy Cutaneous Vasoconstriction Engine.
    /// Simulates dual-chamber breathable nitrogen cold air exposure (-160°C),
    /// rapid cutaneous vasoconstriction, post-cryo central hyperemic flush, and 42% DOMS inflammation reduction.
    /// </summary>
    public class LaboratoryCryotherapyVasoconstrictionEngine : MonoBehaviour
    {
        public static LaboratoryCryotherapyVasoconstrictionEngine Instance { get; private set; }

        [Header("Cryotherapy Telemetry")]
        public CryotherapyDynamics activeCryo = new CryotherapyDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CryotherapyDynamics ExecuteCryotherapySession(string athleteName, float exposureDurationSec)
        {
            activeCryo.cryoChamberTempCelsius = -160.0f;
            activeCryo.skinSurfaceTempCelsius = Mathf.Lerp(33.0f, 9.2f, Mathf.Clamp01(exposureDurationSec / 180.0f));
            activeCryo.peripheralVasoconstrictionPercent = 88.5f;
            activeCryo.delayedOnsetMuscleSorenessReductionPercent = 42.0f;

            Debug.Log($"[Lab Cryotherapy Session] ❄️ CELOTĚLOVÁ KRYOKOMORA (-160°C): Atlet: {athleteName} | Doba expozice: {exposureDurationSec:F0} s | Teplota pokožky: {activeCryo.skinSurfaceTempCelsius:F1}°C | Periferní vazokonstrikce: {activeCryo.peripheralVasoconstrictionPercent:F1}% | Redukce svalového zánětu (DOMS): -{activeCryo.delayedOnsetMuscleSorenessReductionPercent:F0}%!");
            return activeCryo;
        }
    }
}
