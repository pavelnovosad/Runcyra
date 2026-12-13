using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class StarterBeaconDynamics
    {
        public float xenonFlashLuminanceLumens = 50000.0f; // 50,000 lm optical trigger
        public float flashDurationMs = 1.0f; // Sub-millisecond strobe
        public float audioHornDbSpl = 118.5f; // Starter tone decibels
        public float wirelessRfLatencyMs = 0.45f; // Ultra-fast wireless synchronization
        public bool isOpticalSyncAligned = true; // Slit-scan camera zeroed
    }

    /// <summary>
    /// Master Wireless Starter Beacon & Strobe Flash Synchronizer Engine.
    /// Simulates 50,000 Lumen xenon strobe flash synchronization for photofinish timing zeroing,
    /// 118.5 dB starting horn audio distribution, and dual-band RF trigger transmission with sub-millisecond latency.
    /// </summary>
    public class WirelessStarterBeaconFlashEngine : MonoBehaviour
    {
        public static WirelessStarterBeaconFlashEngine Instance { get; private set; }

        [Header("Starter Beacon Telemetry")]
        public StarterBeaconDynamics activeBeacon = new StarterBeaconDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public StarterBeaconDynamics TriggerStartSignal(string raceEventName)
        {
            activeBeacon.flashDurationMs = 1.0f;
            activeBeacon.wirelessRfLatencyMs = 0.42f;
            activeBeacon.isOpticalSyncAligned = true;

            Debug.Log($"[Wireless Starter Beacon] ⚡ STARTOVNÍ ZÁBLESKOVÝ MAJÁK ({raceEventName}): Záblesk xenonu: {activeBeacon.xenonFlashLuminanceLumens:F0} Lumenů | Doba záblesku: {activeBeacon.flashDurationMs:F1} ms | Akustický tlak klaksonu: {activeBeacon.audioHornDbSpl:F1} dB | RF latence: {activeBeacon.wirelessRfLatencyMs:F2} ms (Fotofiniš nulován: ANO)!");
            return activeBeacon;
        }
    }
}
