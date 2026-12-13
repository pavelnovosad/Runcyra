using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class PodiumCeremonyDynamics
    {
        public float followSpotIntensity = 3.5f; // 5000K high-intensity spotlight
        public float stadiumGeneralLightDimmingPercent = 75.0f; // Ambient dimming
        public float coldSparkFountainHeightM = 4.2f; // Pyrotechnic spark column
        public bool isNationalAnthemPlaying = true; // Anthem audio sync
        public string goldMedalistName = "Czech Republic - Gold Medalist";
    }

    /// <summary>
    /// Master Olympic Victory Ceremony Lighting & Fanfare Orchestrator.
    /// Simulates authentic medal presentation ceremonies: dims ambient stadium lighting,
    /// engages 5,000K high-intensity follow-spots on the gold medalist, synchronizes national anthems,
    /// and triggers cold-spark indoor-safe pyrotechnic fountains.
    /// </summary>
    public class OlympicPodiumCeremonyOrchestrator : MonoBehaviour
    {
        public static OlympicPodiumCeremonyOrchestrator Instance { get; private set; }

        [Header("Podium Ceremony Telemetry")]
        public PodiumCeremonyDynamics activePodium = new PodiumCeremonyDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PodiumCeremonyDynamics TriggerCeremony(string championName, string disciplineName)
        {
            activePodium.goldMedalistName = championName;
            activePodium.stadiumGeneralLightDimmingPercent = 75.0f;
            activePodium.followSpotIntensity = 3.8f;
            activePodium.coldSparkFountainHeightM = 4.5f;
            activePodium.isNationalAnthemPlaying = true;

            Debug.Log($"[Victory Podium Realism] 🥇 SLAVNOSTNÍ CEREMONIÁL MEDAILÍ: Vítěz: {championName} ({disciplineName}) | Ztlumení stadionu: {activePodium.stadiumGeneralLightDimmingPercent:F0}% | Bodový reflektor: {activePodium.followSpotIntensity:F1}x | Pyrotechnické fontány: {activePodium.coldSparkFountainHeightM:F1} m!");
            return activePodium;
        }
    }
}
