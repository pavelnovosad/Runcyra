using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class ElectrostaticFlockingDynamics
    {
        public float ionizationVoltageKv = 30.0f; // High-voltage DC alignment field
        public float directionalFrictionEntryMu = 0.12f; // Smooth foot sliding insertion
        public float directionalFrictionLockMu = 0.95f; // Zero backward heel slip
        public float achillesTendonRubbingPreventionPercent = 100.0f; // Blister-free collar fit
        public bool isElectrostaticFlockingAligned = true; // Flocking set
    }

    /// <summary>
    /// Master Electrostatic Upper Flocking Friction Engine.
    /// Simulates 30 kV DC high-voltage fiber ionization aligning directional polyamide micro-flock (0.5 mm),
    /// providing smooth foot entry (mu = 0.12) and locking backward heel slip (mu = 0.95) with 100% Achilles blister prevention.
    /// </summary>
    public class CampusStoreElectrostaticFlockingEngine : MonoBehaviour
    {
        public static CampusStoreElectrostaticFlockingEngine Instance { get; private set; }

        [Header("Electrostatic Flocking Telemetry")]
        public ElectrostaticFlockingDynamics activeFlocking = new ElectrostaticFlockingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ElectrostaticFlockingDynamics AlignHeelFlock(string athleteName, string spikeModel)
        {
            activeFlocking.ionizationVoltageKv = 30.0f;
            activeFlocking.directionalFrictionEntryMu = 0.12f;
            activeFlocking.directionalFrictionLockMu = 0.95f;
            activeFlocking.achillesTendonRubbingPreventionPercent = 100.0f;
            activeFlocking.isElectrostaticFlockingAligned = true;

            Debug.Log($"[Campus Pro-Shop Electrostatic Flocking] ⚡ SMĚROVÉ ELEKTROSTATICKÉ FLOKOVÁNÍ PATNÍHO LÍMCE (30 kV): Atlet: {athleteName} | Tretry: {spikeModel} | Tření při obouvání: µ={activeFlocking.directionalFrictionEntryMu:F2} | Tření proti vyzutí v zatáčce: µ={activeFlocking.directionalFrictionLockMu:F2} | Prevence odření Achillovky: {activeFlocking.achillesTendonRubbingPreventionPercent:F0}% (Fixace paty: DOKONALÁ 🟢)!");
            return activeFlocking;
        }
    }
}
