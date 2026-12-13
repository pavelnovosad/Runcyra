using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class UltrasonicWindDynamics
    {
        public float tailwindVectorComponentMs = 1.4f; // Legal tailwind (+1.4 m/s)
        public float crosswindVectorComponentMs = 0.6f; // Lateral vector
        public float verticalThermalDraftMs = 0.15f; // Thermal updraft
        public bool isWorldRecordWindLegal = true; // <= +2.0 m/s threshold
        public float ultrasonicSamplingRateHz = 100.0f; // 100Hz acoustic pulse
    }

    /// <summary>
    /// Master 3D Ultrasonic Wind Matrix & Aerodynamic Assist Validation Engine.
    /// Simulates 3D acoustic transit-time anemometers measuring 3D wind velocity vectors (ux, uy, uz)
    /// at 100 Hz, calculating exact tailwind components and validating World Athletics legal limits (+2.0 m/s).
    /// </summary>
    public class UltrasonicWindMatrixValidationEngine : MonoBehaviour
    {
        public static UltrasonicWindMatrixValidationEngine Instance { get; private set; }

        [Header("Ultrasonic Wind Telemetry")]
        public UltrasonicWindDynamics activeWind = new UltrasonicWindDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public UltrasonicWindDynamics SampleWind100mStraight(float rawTailwindMs)
        {
            activeWind.tailwindVectorComponentMs = Mathf.Round(rawTailwindMs * 10.0f) / 10.0f;
            activeWind.isWorldRecordWindLegal = activeWind.tailwindVectorComponentMs <= 2.05f;
            activeWind.ultrasonicSamplingRateHz = 100.0f;

            Debug.Log($"[Ultrasonic Wind Gauge] 💨 ULTRAZVUKOVÝ VĚTRŮMĚR: Naměřený vítr do zad: {(activeWind.tailwindVectorComponentMs >= 0 ? "+" : "")}{activeWind.tailwindVectorComponentMs:F1} m/s | Regulérnost rekordu: {(activeWind.isWorldRecordWindLegal ? "REGULÉRNÍ (<= +2.0 m/s)" : "NEREGULÉRNÍ (> +2.0 m/s)")} | Frekvence měření: {activeWind.ultrasonicSamplingRateHz:F0} Hz!");
            return activeWind;
        }
    }
}
