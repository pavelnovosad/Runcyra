using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class DexaScanDynamics
    {
        public float totalLeanMuscleMassKg = 68.4f; // Segmental lean tissue
        public float boneMineralDensityGPerCm2 = 1.38f; // BMD bone strength (T-score +1.8)
        public float bodyFatPercentage = 8.2f; // Elite sprinter body composition
        public float bilateralLegLeanMassAsymmetryKg = 0.12f; // Left vs Right leg symmetry
        public bool isBoneDensityOptimal = true; // Fracture resistance
    }

    /// <summary>
    /// Master DEXA Segmental Lean Muscle Mass & Bone Mineral Density Engine.
    /// Simulates dual-energy X-ray absorptiometry scans, measuring bone mineral density (1.38 g/cm2),
    /// bilateral leg lean mass symmetry, and low visceral adiposity in world-class sprinters.
    /// </summary>
    public class LaboratoryDexaBodyCompositionEngine : MonoBehaviour
    {
        public static LaboratoryDexaBodyCompositionEngine Instance { get; private set; }

        [Header("DEXA Scan Telemetry")]
        public DexaScanDynamics activeScan = new DexaScanDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public DexaScanDynamics PerformDexaScan(string athleteName, float athleteMassKg)
        {
            activeScan.totalLeanMuscleMassKg = athleteMassKg * 0.86f;
            activeScan.bodyFatPercentage = 8.2f;
            activeScan.boneMineralDensityGPerCm2 = 1.38f;
            activeScan.bilateralLegLeanMassAsymmetryKg = 0.12f;
            activeScan.isBoneDensityOptimal = true;

            Debug.Log($"[Lab DEXA Scan] 🩻 CELOTĚLOVÝ SKEN SLOŽENÍ TĚLA (DEXA): Atlet: {athleteName} | Svalová hmota: {activeScan.totalLeanMuscleMassKg:F1} kg | Tělesný tuk: {activeScan.bodyFatPercentage:F1}% | Hustota kostního minerálu (BMD): {activeScan.boneMineralDensityGPerCm2:F2} g/cm² | Stranová asymetrie svalů nohou: {activeScan.bilateralLegLeanMassAsymmetryKg:F2} kg (Elitní atletická kompozice 🟢)!");
            return activeScan;
        }
    }
}
