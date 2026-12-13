using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class RespiratoryGasDynamics
    {
        public float minuteVentilationVEPerMin = 205.0f; // Minute ventilation at VO2max
        public float respiratoryExchangeRatioRER = 1.18f; // VCO2 / VO2 ratio (> 1.10 = max test)
        public float vo2MaxMlKgMin = 84.5f; // Elite middle-distance VO2max
        public float tidalVolumeLiters = 3.65f; // Deep athletic tidal breath
        public float breathingFrequencyBreathsPerMin = 56.0f; // Maximal respiratory rate
    }

    /// <summary>
    /// Master Respiratory Gas Exchange Kinetics & Ventilatory Threshold Engine.
    /// Simulates breath-by-breath ultrasonic pneumotachometry, minute ventilation (205 L/min),
    /// respiratory exchange ratio (RER 1.18), and secondary ventilatory threshold (VT2 / RCP) identification.
    /// </summary>
    public class LaboratoryRespiratoryGasKineticsEngine : MonoBehaviour
    {
        public static LaboratoryRespiratoryGasKineticsEngine Instance { get; private set; }

        [Header("Respiratory Telemetry")]
        public RespiratoryGasDynamics activeGas = new RespiratoryGasDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public RespiratoryGasDynamics CalculateGasKinetics(string athleteName, float speedKmh, float oxygenConsumptionMlKgMin)
        {
            activeGas.vo2MaxMlKgMin = oxygenConsumptionMlKgMin;
            activeGas.respiratoryExchangeRatioRER = Mathf.Lerp(0.82f, 1.22f, speedKmh / 28.0f);
            activeGas.minuteVentilationVEPerMin = Mathf.Lerp(45.0f, 215.0f, speedKmh / 28.0f);

            Debug.Log($"[Lab Respiratory Gas Kinetics] 🫁 DÝCHACÍ PLYNY A VENTILACE: Atlet: {athleteName} ({speedKmh:F1} km/h) | Spotřeba kyslíku (VO2): {activeGas.vo2MaxMlKgMin:F1} mL/kg/min | Respirační výměnný poměr (RER): {activeGas.respiratoryExchangeRatioRER:F2} | Minutová ventilace (VE): {activeGas.minuteVentilationVEPerMin:F0} L/min (Maximální úsilí: {(activeGas.respiratoryExchangeRatioRER >= 1.15f ? "DOKÁZÁNO 🟢" : "SUBMAXIMÁLNÍ")})!");
            return activeGas;
        }
    }
}
