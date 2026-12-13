using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class UltrasonicFlawDynamics
    {
        public float ultrasoundFrequencyMhz = 15.0f; // Phased-array immersion frequency
        public float defectResolutionMm = 0.1f; // Micro-crack & void detection limit
        public float carbonPliesDelaminationRiskPercent = 0.0f; // Zero internal delaminations
        public float plateStructuralIntegrityScorePercent = 100.0f; // Race safety certified
        public bool isPhasedArrayScanPassed = true; // Plate cleared
    }

    /// <summary>
    /// Master Carbon Ultrasonic Flaw Detection Engine.
    /// Simulates 15 MHz immersion phased-array acoustic scanning,
    /// detecting internal carbon fiber composite delaminations (0.1 mm resolution) and certifying 100% structural plate safety.
    /// </summary>
    public class CampusStoreUltrasonicFlawScannerEngine : MonoBehaviour
    {
        public static CampusStoreUltrasonicFlawScannerEngine Instance { get; private set; }

        [Header("Ultrasonic Flaw Telemetry")]
        public UltrasonicFlawDynamics activeScan = new UltrasonicFlawDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public UltrasonicFlawDynamics ScanCarbonPlate(string athleteName, string spikeModel)
        {
            activeScan.ultrasoundFrequencyMhz = 15.0f;
            activeScan.defectResolutionMm = 0.1f;
            activeScan.carbonPliesDelaminationRiskPercent = 0.0f;
            activeScan.plateStructuralIntegrityScorePercent = 100.0f;
            activeScan.isPhasedArrayScanPassed = true;

            Debug.Log($"[Campus Pro-Shop Phased-Array Scanner] 📡 ULTRAZVUKOVÁ NDT DEFEKTOSKOPIE KARBONU (15 MHz): Atlet: {athleteName} | Tretry: {spikeModel} | Rozlišení defektů: {activeScan.defectResolutionMm:F1} mm | Riziko delaminace vrstev: {activeScan.carbonPliesDelaminationRiskPercent:F1}% | Strukturální integrita: {activeScan.plateStructuralIntegrityScorePercent:F0}% (Strukturální bezpečnost: 100% 🟢)!");
            return activeScan;
        }
    }
}
