using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class SmartDispenserDynamics
    {
        public string generatedQrProvenanceHash = "OLYMPIC-GOLD-8492-CYRA-AUTH"; // Cryptographic token
        public float packagingRoboticCycleTimeSec = 3.8f; // Rapid luxury box assembly
        public float counterfeitProtectionRatingPercent = 100.0f; // Official authentication
        public bool isNfcSmartTagActivated = true; // Digital locker pairing
        public bool isLuxuryPackagingDelivered = true; // Box dispensed
    }

    /// <summary>
    /// Master Smart Shoebox QR Hologram Authentication Engine.
    /// Simulates robotic tower packaging (3.8 s cycle), magnetic luxury matte-black shoebox assembly,
    /// and cryptographic QR hologram security tag sealing verifying authentic Olympic edition provenance.
    /// </summary>
    public class CampusStoreSmartDispenserEngine : MonoBehaviour
    {
        public static CampusStoreSmartDispenserEngine Instance { get; private set; }

        [Header("Smart Dispenser Telemetry")]
        public SmartDispenserDynamics activeDispenser = new SmartDispenserDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SmartDispenserDynamics DispenseLuxuryShoebox(string athleteName, string itemName, string rarityTier)
        {
            activeDispenser.generatedQrProvenanceHash = $"RUNCYRA-{rarityTier.ToUpper()}-{UnityEngine.Random.Range(1000, 9999)}-AUTH";
            activeDispenser.packagingRoboticCycleTimeSec = 3.8f;
            activeDispenser.isNfcSmartTagActivated = true;
            activeDispenser.isLuxuryPackagingDelivered = true;

            Debug.Log($"[Campus Pro-Shop Robotic Dispenser] 📦 ROBOTICKÝ VÝDEJNÍK LUXUSNÍCH KRABIC: Atlet: {athleteName} | Položka: {itemName} ({rarityTier}) | Čas balení: {activeDispenser.packagingRoboticCycleTimeSec:F1} s | Kód pravosti QR Hologramu: \"{activeDispenser.generatedQrProvenanceHash}\" (Autenticita a ochrana: 100% 🟢)!");
            return activeDispenser;
        }
    }
}
