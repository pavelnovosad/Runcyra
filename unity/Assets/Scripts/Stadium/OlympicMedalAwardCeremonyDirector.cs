using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Olympic Medal Ceremony & Award Presentation Director.
    /// Manages the official podium ceremony with national anthem fanfare,
    /// medal placement onto athletes, and CO2 gold confetti blast celebrations.
    /// </summary>
    public class OlympicMedalAwardCeremonyDirector : MonoBehaviour
    {
        public static OlympicMedalAwardCeremonyDirector Instance { get; private set; }

        [Header("Ceremony State Telemetry")]
        public bool isCeremonyActive = false;
        public float ceremonyTimer = 0.0f;
        public string goldWinnerName = "Pavel Novosad";
        public string winningEventTitle = "Men's 100m Olympic Final";

        [Header("Celebration FX References")]
        public ParticleSystem goldConfettiBlastParticles;
        public AudioSource nationalAnthemAudioSource;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void TriggerMedalCeremony(string winner, string eventTitle)
        {
            goldWinnerName = winner;
            winningEventTitle = eventTitle;
            isCeremonyActive = true;
            ceremonyTimer = 0.0f;

            if (goldConfettiBlastParticles != null) goldConfettiBlastParticles.Play();
            if (nationalAnthemAudioSource != null) nationalAnthemAudioSource.Play();

            if (CinematicOlympicBroadcastDirector.Instance != null)
            {
                CinematicOlympicBroadcastDirector.Instance.SwitchBroadcastAngle(BroadcastCameraAngle.VictoryPodiumOrbit);
            }

            Debug.Log($"[MedalCeremony] 🥇 Zahájen slavnostní medailový ceremoniál pro '{winner}' v disciplíně '{eventTitle}'!");
        }
    }
}
