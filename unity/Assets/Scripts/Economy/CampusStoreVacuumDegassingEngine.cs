using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class VacuumDegassingDynamics
    {
        public float vacuumChamberPressureMbar = 0.001f; // Deep vacuum desiccation (10^-3 mbar)
        public float carbonCompositeVoidReductionPercent = 99.9f; // Micro-bubble elimination
        public float upperMoistureExtractionPercent = 99.4f; // Non-thermal sweat extraction
        public float soleplateDelaminationPreventionPercent = 100.0f; // Structural bonding durability
        public bool isVacuumDesiccationCompleted = true; // Desiccation complete
    }

    /// <summary>
    /// Master Vacuum Desiccation & Carbon Degassing Engine.
    /// Simulates deep atmospheric vacuum desiccation (10^-3 mbar),
    /// eliminating carbon soleplate bonding micro-voids (< 0.1% void ratio) and extracting deep upper moisture in 35 seconds.
    /// </summary>
    public class CampusStoreVacuumDegassingEngine : MonoBehaviour
    {
        public static CampusStoreVacuumDegassingEngine Instance { get; private set; }

        [Header("Vacuum Degassing Telemetry")]
        public VacuumDegassingDynamics activeVacuum = new VacuumDegassingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public VacuumDegassingDynamics DegasSpikePlate(string athleteName, string spikeModel)
        {
            activeVacuum.vacuumChamberPressureMbar = 0.001f;
            activeVacuum.carbonCompositeVoidReductionPercent = 99.9f;
            activeVacuum.upperMoistureExtractionPercent = 99.4f;
            activeVacuum.soleplateDelaminationPreventionPercent = 100.0f;
            activeVacuum.isVacuumDesiccationCompleted = true;

            Debug.Log($"[Campus Pro-Shop Vacuum Degasser] 🌌 HLUBOKÁ VAKUOVÁ DESIKACE A ODPLYNNĚNÍ (10^-3 mbar): Atlet: {athleteName} | Tretry: {spikeModel} | Eliminace mikroskopických bublin v karbonu: {activeVacuum.carbonCompositeVoidReductionPercent:F1}% | Extrakce vnitřní vlhkosti: {activeVacuum.upperMoistureExtractionPercent:F1}% (Odolnost proti delaminaci: 100% 🟢)!");
            return activeVacuum;
        }
    }
}
