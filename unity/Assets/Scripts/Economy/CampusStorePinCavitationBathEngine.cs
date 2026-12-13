using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PinCavitationDynamics
    {
        public float ultrasonicFrequencyKhz = 80.0f; // High-intensity cavitation frequency
        public float heatedSolventTemperatureC = 65.0f; // Solvent degreasing temperature
        public float tartanRubberResidueRemovalPercent = 99.98f; // Microscopic residue cleaning
        public float cleanCycleDurationSec = 12.0f; // Ultra-fast cleaning turnaround
        public float cleanThreadFrictionTorqueNm = 1.8f; // Smooth seating torque
        public bool isPinUltrasonicallyCleaned = true; // Cleaned status
    }

    /// <summary>
    /// Master Spike Pin Cavitation Degreasing Engine.
    /// Simulates 80 kHz ultrasonic cavitation scrubbing in heated solvent (65°C),
    /// stripping 99.98% of Tartan rubber debris and dirt from spike threads in 12 seconds.
    /// </summary>
    public class CampusStorePinCavitationBathEngine : MonoBehaviour
    {
        public static CampusStorePinCavitationBathEngine Instance { get; private set; }

        [Header("Cavitation Bath Telemetry")]
        public PinCavitationDynamics activeCavitation = new PinCavitationDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PinCavitationDynamics CleanSpikePins(string pinMaterial, int pinCount)
        {
            activeCavitation.ultrasonicFrequencyKhz = 80.0f;
            activeCavitation.heatedSolventTemperatureC = 65.0f;
            activeCavitation.tartanRubberResidueRemovalPercent = 99.98f;
            activeCavitation.cleanCycleDurationSec = 12.0f;
            activeCavitation.cleanThreadFrictionTorqueNm = 1.8f;
            activeCavitation.isPinUltrasonicallyCleaned = true;

            Debug.Log($"[Campus Pro-Shop 80kHz Cavitation Bath] 🫧 ULTRAZVUKOVÁ KAVITAČNÍ LÁZEŇ HŘEBŮ (80 kHz / 65°C): Materiál: {pinMaterial} ({pinCount} ks) | Odstranění zbytků tartanu a nečistot: {activeCavitation.tartanRubberResidueRemovalPercent:F2}% | Doba cyklu: {activeCavitation.cleanCycleDurationSec:F0} s (Čistota závitů: DOKONALÁ 🟢)!");
            return activeCavitation;
        }
    }
}
