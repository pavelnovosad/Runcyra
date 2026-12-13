using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class InStoreGaitDynamics
    {
        public float testSpeedKmH = 36.5f; // Slat-belt sprint speed in store
        public float groundContactTimeMs = 108.0f; // Rapid forefoot stance phase
        public float forefootStrikeAngleDeg = 14.2f; // Plantar angle at initial ground contact
        public float strideFrequencyHz = 4.85f; // High sprint cadence
        public float fittingSatisfactionConfidencePercent = 99.4f; // In-store purchase confidence
        public bool isOptimalSpikeModelConfirmed = true; // Fit confirmed
    }

    /// <summary>
    /// Master In-Store Gait Video Analysis & Spike Grip Engine.
    /// Simulates in-store high-speed 1000 FPS video sprint test runs on the curved treadmill,
    /// evaluating forefoot strike angle (14.2 deg), contact time (108 ms), and confirming shoe stiffness compatibility.
    /// </summary>
    public class CampusStoreGaitAnalysisEngine : MonoBehaviour
    {
        public static CampusStoreGaitAnalysisEngine Instance { get; private set; }

        [Header("In-Store Gait Telemetry")]
        public InStoreGaitDynamics activeGait = new InStoreGaitDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public InStoreGaitDynamics RunInStoreTreadmillTest(string athleteName, string spikeModelName)
        {
            activeGait.testSpeedKmH = 36.5f;
            activeGait.groundContactTimeMs = 108.0f;
            activeGait.forefootStrikeAngleDeg = 14.2f;
            activeGait.strideFrequencyHz = 4.85f;
            activeGait.fittingSatisfactionConfidencePercent = 99.4f;
            activeGait.isOptimalSpikeModelConfirmed = true;

            Debug.Log($"[Campus Pro-Shop Sprint Treadmill] 🏃 1000 FPS ANALÝZA KROKU NA BĚŽECKÉM PÁSU: Atlet: {athleteName} | Testované tretry: {spikeModelName} | Čas kontaktu se zemí: {activeGait.groundContactTimeMs:F1} ms | Úhel došlapu na přednoží: {activeGait.forefootStrikeAngleDeg:F1}° | Frekvence: {activeGait.strideFrequencyHz:F2} kroků/s (Kompatibilita s tretrou: 100% POTVRZENA 🟢)!");
            return activeGait;
        }
    }
}
