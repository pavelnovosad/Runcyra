using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class CryoInsoleMoldDynamics
    {
        public float subZeroFreezeTempC = -60.0f; // Liquid CO2 cryo-stabilization
        public float moldFreezingTimeSec = 28.5f; // Ultra-fast shape lock
        public float plantarContourPrecisionMm = 0.05f; // Zero creep tolerance
        public float archSupportBiomechanicStabilityPercent = 99.6f; // Arch support stability
        public bool isCryoMoldingCompleted = true; // Insole set
    }

    /// <summary>
    /// Master Cryogenic Insole Shape-Memory Freeze Engine.
    /// Simulates -60°C liquid CO2 sub-zero cryogenic shape-locking in under 30 seconds,
    /// eliminating thermal rebound creep (0.05 mm precision) and providing 99.6% biomechanical arch stability.
    /// </summary>
    public class CampusStoreCryoInsoleMoldEngine : MonoBehaviour
    {
        public static CampusStoreCryoInsoleMoldEngine Instance { get; private set; }

        [Header("Cryo Mold Telemetry")]
        public CryoInsoleMoldDynamics activeMold = new CryoInsoleMoldDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CryoInsoleMoldDynamics FreezeLockInsoleMold(string athleteName, string shoeModel)
        {
            activeMold.subZeroFreezeTempC = -60.0f;
            activeMold.moldFreezingTimeSec = 28.5f;
            activeMold.plantarContourPrecisionMm = 0.05f;
            activeMold.archSupportBiomechanicStabilityPercent = 99.6f;
            activeMold.isCryoMoldingCompleted = true;

            Debug.Log($"[Campus Pro-Shop Cryo Insole Freeze] ❄️ KRYOGENNÍ ZMRAZENÍ TVARU VLOŽEK (-60°C CO2): Atlet: {athleteName} | Model: {shoeModel} | Čas stabilizace tvaru: {activeMold.moldFreezingTimeSec:F1} s | Přesnost otisku klenby: ±{activeMold.plantarContourPrecisionMm:F2} mm | Biomechanická stabilita klenby: {activeMold.archSupportBiomechanicStabilityPercent:F1}% (Tvarová paměť: ZMRAZENA 🟢)!");
            return activeMold;
        }
    }
}
