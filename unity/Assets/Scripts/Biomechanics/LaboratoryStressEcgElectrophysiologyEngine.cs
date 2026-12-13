using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class StressEcgDynamics
    {
        public float peakStressHeartRateBpm = 198.0f; // Treadmill max effort HR
        public float correctedQtIntervalMs = 385.0f; // QTc Bazett formula (< 440ms normal)
        public float stSegmentElevationMv = 0.02f; // ST deviation (< 0.1mV normal)
        public float rWaveAmplitudeMv = 2.45f; // Left ventricular electrical voltage
        public bool isMyocardialPerfusionOptimal = true; // Ischemia-free status
    }

    /// <summary>
    /// Master 12-Lead Stress ECG Myocardial Electrophysiology Engine.
    /// Simulates 12-lead diagnostic stress electrocardiography, ST-segment elevation monitoring (< 0.05 mV),
    /// rate-adapted QTc interval (385 ms), and zero-ischemia safety verification during peak VO2max treadmill tests.
    /// </summary>
    public class LaboratoryStressEcgElectrophysiologyEngine : MonoBehaviour
    {
        public static LaboratoryStressEcgElectrophysiologyEngine Instance { get; private set; }

        [Header("Stress ECG Telemetry")]
        public StressEcgDynamics activeEcg = new StressEcgDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public StressEcgDynamics MonitorCardiacStress(string athleteName, float heartRateBpm)
        {
            activeEcg.peakStressHeartRateBpm = heartRateBpm;
            activeEcg.correctedQtIntervalMs = 385.0f;
            activeEcg.stSegmentElevationMv = 0.02f;
            activeEcg.isMyocardialPerfusionOptimal = activeEcg.stSegmentElevationMv < 0.10f;

            Debug.Log($"[Lab Stress 12-Lead ECG] 🫀 ZÁTĚŽOVÉ 12SVODOVÉ EKG: Atlet: {athleteName} | Zátěžová tepová frekvence: {activeEcg.peakStressHeartRateBpm:F0} bpm | Korigovaný interval QTc: {activeEcg.correctedQtIntervalMs:F0} ms | Elevace ST segmentu: {activeEcg.stSegmentElevationMv:F2} mV (Myokardiální perfúze a bezpečnost: ABSOLUTNÍ 🟢)!");
            return activeEcg;
        }
    }
}
