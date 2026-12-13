using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PhosphocreatineNmrDynamics
    {
        public float pcrRecoveryTimeConstantTauSec = 22.5f; // Mitochondrial recovery speed (< 30s elite)
        public float restingPhosphocreatineMmolKg = 32.5f; // Cellular PCr concentration
        public float postSprintPhosphocreatineMmolKg = 4.8f; // Depleted PCr pool
        public float intracellularMusclePh = 6.45f; // Acidification level
        public float cellularProtonBufferingCapacity = 78.0f; // Acid buffering index
        public bool isMitochondrialPhosphorylationElite = true; // Oxidative capacity
    }

    /// <summary>
    /// Master Phosphocreatine Kinetics & Intramuscular pH Spectroscopy Engine.
    /// Simulates 3.0 Tesla Phosphorus-31 (31P) Magnetic Resonance Spectroscopy (MRS),
    /// tracking phosphocreatine breakdown and recovery time constant (tau 22.5s) for mitochondrial oxidative capacity.
    /// </summary>
    public class LaboratoryPhosphocreatineNmrEngine : MonoBehaviour
    {
        public static LaboratoryPhosphocreatineNmrEngine Instance { get; private set; }

        [Header("31P-NMR Telemetry")]
        public PhosphocreatineNmrDynamics activeNmr = new PhosphocreatineNmrDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PhosphocreatineNmrDynamics TrackPcrRecovery(string muscleGroup, float postSprintPCr)
        {
            activeNmr.postSprintPhosphocreatineMmolKg = postSprintPCr;
            activeNmr.pcrRecoveryTimeConstantTauSec = 22.5f;
            activeNmr.intracellularMusclePh = 6.45f;
            activeNmr.isMitochondrialPhosphorylationElite = activeNmr.pcrRecoveryTimeConstantTauSec <= 26.0f;

            Debug.Log($"[Lab 31P-NMR Spectroscopy] 🧲 3.0T MAGNETICKÁ REZONANČNÍ SPEKTROSKOPIE (31P): Sval: {muscleGroup.ToUpper()} | Hladina fosfokreatinu (PCr): {activeNmr.postSprintPhosphocreatineMmolKg:F1} mmol/kg | Časová konstanta resyntézy (τ): {activeNmr.pcrRecoveryTimeConstantTauSec:F1} s | Nitrosvalové pH: {activeNmr.intracellularMusclePh:F2} (Oxidativní fosforylace mitochondrií: {(activeNmr.isMitochondrialPhosphorylationElite ? "SVĚTOVÁ TŘÍDA 🟢" : "STANDARD")})!");
            return activeNmr;
        }
    }
}
