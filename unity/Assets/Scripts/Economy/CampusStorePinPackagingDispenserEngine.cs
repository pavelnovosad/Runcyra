using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PinPackagingDynamics
    {
        public int pinsPerPackageCount = 12; // 12-pin luxury set
        public float roboticDispensingTimeSec = 4.8f; // Rapid tube hopper packaging
        public float magneticCaseSealingIntegrityPercent = 100.0f; // Tamper-proof magnetic lock
        public bool isCryptographicQrGenerated = true; // World Athletics blockchain authenticity
        public bool isPackagingCompleted = true; // Set completed
    }

    /// <summary>
    /// Master Automated Pin Packaging Dispenser Engine.
    /// Simulates robotic tube hopper pin counting (12 pins in 4.8 seconds),
    /// magnetic presentation case sealing, and cryptographic provenance QR code generation.
    /// </summary>
    public class CampusStorePinPackagingDispenserEngine : MonoBehaviour
    {
        public static CampusStorePinPackagingDispenserEngine Instance { get; private set; }

        [Header("Pin Packaging Telemetry")]
        public PinPackagingDynamics activePackage = new PinPackagingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PinPackagingDynamics DispensePinSet(string pinMaterial, float pinLengthMm)
        {
            activePackage.pinsPerPackageCount = 12;
            activePackage.roboticDispensingTimeSec = 4.8f;
            activePackage.magneticCaseSealingIntegrityPercent = 100.0f;
            activePackage.isCryptographicQrGenerated = true;
            activePackage.isPackagingCompleted = true;

            Debug.Log($"[Campus Pro-Shop Robotic Pin Dispenser] 📦 AUTOMATICKÉ BALENÍ A CERTIFIKACE HŘEBŮ: Materiál: {pinMaterial} ({pinLengthMm:F0} mm - 12 ks) | Čas dávkování: {activePackage.roboticDispensingTimeSec:F1} s | Magnetické zapečetění pouzdra: 100% | Kryptografický QR kód autenticity: VYGENEROVÁN (Původ a certifikace: 100% 🟢)!");
            return activePackage;
        }
    }
}
