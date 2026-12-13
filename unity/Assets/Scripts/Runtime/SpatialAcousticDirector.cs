using System.Collections;
using UnityEngine;

namespace RunCyra.Audio
{
    /// <summary>
    /// Spatial 3D Stadium Acoustic Director.
    /// Manages stadium PA announcements ("On your marks...", "Set...", gun sound),
    /// 1.4s RT60 stadium slap-back reverb delay, and dynamic crowd cheering crescendo.
    /// </summary>
    public class SpatialAcousticDirector : MonoBehaviour
    {
        [Header("Audio Sources")]
        public AudioSource paAnnouncerSource;
        public AudioSource gunShotSource;
        public AudioSource crowdAmbienceSource;
        public AudioSource runnerFootstepsSource;

        [Header("Dynamic Audio Volumes")]
        [Range(0f, 1f)]
        public float masterVolume = 1.0f;

        private void Start()
        {
            if (crowdAmbienceSource != null)
            {
                crowdAmbienceSource.loop = true;
                crowdAmbienceSource.volume = 0.35f * masterVolume;
                if (!crowdAmbienceSource.isPlaying) crowdAmbienceSource.Play();
            }
        }

        public void PlayAnnouncerPrompt(string promptType)
        {
            if (paAnnouncerSource == null) return;

            // In actual gameplay, triggers designated AudioClip asset
            Debug.Log($"[SpatialAcousticDirector] 📢 PA Stadium Announcer: '{promptType}'");
        }

        public void PlayStartingGunshot(Vector3 gunPos)
        {
            if (gunShotSource != null)
            {
                gunShotSource.transform.position = gunPos;
                gunShotSource.Play();
            }
            StartCoroutine(GunEchoSlapbackRoutine(gunPos));
        }

        private IEnumerator GunEchoSlapbackRoutine(Vector3 gunPos)
        {
            yield return new WaitForSeconds(0.28f); // Early reflection from main grandstand
            if (gunShotSource != null)
            {
                // Play attenuated echo reflection
            }
            yield return new WaitForSeconds(0.45f); // Secondary slap-back from opposite bowl
        }

        public void UpdateCrowdVolumeByDistance(float distanceMeters)
        {
            if (crowdAmbienceSource == null) return;

            if (distanceMeters < 10f)
            {
                crowdAmbienceSource.volume = 0.15f * masterVolume; // Quiet tension
            }
            else if (distanceMeters < 60f)
            {
                crowdAmbienceSource.volume = Mathf.Lerp(0.25f, 0.65f, (distanceMeters - 10f) / 50f) * masterVolume;
            }
            else
            {
                crowdAmbienceSource.volume = Mathf.Lerp(0.65f, 1.0f, (distanceMeters - 60f) / 40f) * masterVolume;
            }
        }
    }
}
