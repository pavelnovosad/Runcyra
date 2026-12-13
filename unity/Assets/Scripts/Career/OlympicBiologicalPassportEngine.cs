using System;
using UnityEngine;

namespace RunCyra.Career
{
    [Serializable]
    public class BiologicalPassportStatus
    {
        public float hematocritPercent = 44.5f; // Normal 40-50%
        public float reticulocytesPercent = 0.85f; // Normal 0.5-1.5%
        public float offScoreIndex = 88.4f; // Hemoglobin (g/L) - 60*sqrt(Ret%)
        public float testosteroneEpitestosteroneRatio = 1.25f; // WADA legal limit is 4.0
        public bool isPassportCleanVerified = true;
        public string verificationCertificate = "WADA-ABP-PASSPORT-CLEAN-2026";
    }

    /// <summary>
    /// Master WADA / World Athletics Athlete Biological Passport (ABP) Simulation Engine.
    /// Simulates haematological and steroid modules, verifying clean athletic status,
    /// natural physiological variance, and anti-doping integrity certificates.
    /// </summary>
    public class OlympicBiologicalPassportEngine : MonoBehaviour
    {
        public static OlympicBiologicalPassportEngine Instance { get; private set; }

        [Header("Athlete Biological Passport Telemetry")]
        public BiologicalPassportStatus passportData = new BiologicalPassportStatus();
        public int testsCompletedCount = 14;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public BiologicalPassportStatus ConductRandomAntiDopingTest(float athleteEnduranceTier)
        {
            testsCompletedCount++;

            // Natural physiological fluctuations based on high-altitude training and hydration
            passportData.hematocritPercent = Mathf.Clamp(43.0f + (athleteEnduranceTier * 0.4f) + UnityEngine.Random.Range(-0.8f, 0.8f), 41f, 48f);
            passportData.reticulocytesPercent = Mathf.Clamp(0.80f + UnityEngine.Random.Range(-0.15f, 0.15f), 0.5f, 1.4f);
            passportData.offScoreIndex = 145.0f - (60.0f * Mathf.Sqrt(passportData.reticulocytesPercent));
            passportData.testosteroneEpitestosteroneRatio = Mathf.Clamp(1.20f + UnityEngine.Random.Range(-0.2f, 0.3f), 0.9f, 2.1f);

            passportData.isPassportCleanVerified = passportData.testosteroneEpitestosteroneRatio < 4.0f && passportData.hematocritPercent < 50.0f;
            passportData.verificationCertificate = passportData.isPassportCleanVerified ? $"WADA-ABP-CLEAN-TEST-#{testsCompletedCount:D3}" : "FLAGGED_ANOMALOUS";

            Debug.Log($"[AntiDoping] 🛡️ Dopingová kontrola #{testsCompletedCount} dokončena! Hematokrit: {passportData.hematocritPercent:F1}% | T/E ratio: {passportData.testosteroneEpitestosteroneRatio:F2} | Certifikát: {passportData.verificationCertificate}");
            return passportData;
        }
    }
}
