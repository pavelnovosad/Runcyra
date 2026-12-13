using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class HrvHemodynamicsDynamics
    {
        public float heartRateVariabilityRmssdMs = 86.5f; // Parasympathetic recovery index
        public float strokeVolumeMl = 168.0f; // Left ventricular stroke volume
        public float cardiacOutputLitersPerMin = 32.8f; // Peak athletic cardiac output
        public float systemicVascularResistanceDyn = 680.0f; // Low afterload resistance
        public bool isAutonomicBalanceOptimal = true; // Recovery ready status
    }

    /// <summary>
    /// Master Autonomic Heart Rate Variability & Hemodynamic Cardiac Output Engine.
    /// Simulates thoracic electrical bioimpedance cardiography (ICG), measuring stroke volume (168 mL),
    /// cardiac output (32.8 L/min), and ultra-precise millisecond R-R interval HRV time-domain RMSSD (86.5 ms).
    /// </summary>
    public class LaboratoryHrvHemodynamicsEngine : MonoBehaviour
    {
        public static LaboratoryHrvHemodynamicsEngine Instance { get; private set; }

        [Header("HRV & ICG Telemetry")]
        public HrvHemodynamicsDynamics activeHemo = new HrvHemodynamicsDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public HrvHemodynamicsDynamics MeasureCardiovascularProfile(string athleteName, float restingHeartRateBpm)
        {
            activeHemo.heartRateVariabilityRmssdMs = Mathf.Clamp(130.0f - (restingHeartRateBpm * 0.95f), 45.0f, 115.0f);
            activeHemo.strokeVolumeMl = 168.0f;
            activeHemo.cardiacOutputLitersPerMin = (activeHemo.strokeVolumeMl * 195.0f) / 1000.0f; // At max sprint HR
            activeHemo.isAutonomicBalanceOptimal = activeHemo.heartRateVariabilityRmssdMs >= 65.0f;

            Debug.Log($"[Lab HRV & Hemodynamics] 🫀 IMPEDAČNÍ KARDIOGRAFIE A HRV: Atlet: {athleteName} (Klidový tep: {restingHeartRateBpm:F0} bpm) | Variabilita srdečního tepu (RMSSD): {activeHemo.heartRateVariabilityRmssdMs:F1} ms | Tepový objem (SV): {activeHemo.strokeVolumeMl:F0} mL | Minutový srdeční výdej v maximu: {activeHemo.cardiacOutputLitersPerMin:F1} L/min (Autonomní regenerace: {(activeHemo.isAutonomicBalanceOptimal ? "VYNIKAJÍCÍ 🟢" : "PŘETÍŽENÍ")})!");
            return activeHemo;
        }
    }
}
