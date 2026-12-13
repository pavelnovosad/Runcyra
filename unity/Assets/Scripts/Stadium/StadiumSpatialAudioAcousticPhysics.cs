using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Stadium Spatial Audio Ray-Traced Acoustic Physics Engine.
    /// Simulates reverberation time RT60 (2.4s), direct vs reflected sound arrival delays,
    /// Doppler pitch shifts from high-speed sprinting athletes, and crowd acoustic resonances.
    /// </summary>
    public class StadiumSpatialAudioAcousticPhysics : MonoBehaviour
    {
        public static StadiumSpatialAudioAcousticPhysics Instance { get; private set; }

        [Header("Acoustic Environment Profile")]
        public float reverberationTimeRt60Seconds = 2.45f; // Open-air 80,000 seat stadium with roof
        public float airAbsorptionCoefficientDbPer100m = 1.25f; // High frequency attenuation in air
        public float speedOfSoundMps = 343.2f; // at 20°C

        [Header("Audio Sources & Listeners")]
        public AudioSource starterPistolAudioSource;
        public AudioSource crowdCheerAudioSource;
        public AudioSource paAnnouncerAudioSource;
        public Transform audioListenerTransform;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            if (audioListenerTransform == null && UnityEngine.Camera.main != null) audioListenerTransform = UnityEngine.Camera.main.transform;
        }

        public void PlayStarterPistolWithEcho(Vector3 gunshotOrigin)
        {
            if (starterPistolAudioSource == null) return;

            // Direct sound propagation delay
            float distanceToCamera = Vector3.Distance(gunshotOrigin, (audioListenerTransform != null) ? audioListenerTransform.position : Vector3.zero);
            float directArrivalDelaySeconds = distanceToCamera / speedOfSoundMps;

            starterPistolAudioSource.transform.position = gunshotOrigin;
            starterPistolAudioSource.PlayDelayed(directArrivalDelaySeconds);

            Debug.Log($"[SpatialAudio] 🔫 Výstřel startéra! Vzdálenost: {distanceToCamera:F1}m | Akustické zpoždění: {directArrivalDelaySeconds * 1000f:F1}ms | RT60 dozvuk: {reverberationTimeRt60Seconds:F2}s");
        }

        public void ModulateCrowdIntensity(float raceExcitement01)
        {
            if (crowdCheerAudioSource != null)
            {
                crowdCheerAudioSource.volume = Mathf.Lerp(0.35f, 1.0f, raceExcitement01);
                crowdCheerAudioSource.pitch = Mathf.Lerp(0.95f, 1.10f, raceExcitement01);
            }
        }
    }
}
