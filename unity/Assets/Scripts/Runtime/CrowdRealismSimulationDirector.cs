using System.Collections;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Dynamic Spectator Crowd Simulation Director.
    /// Controls crowd excitement levels, Mexican wave (La Ola), waving national flags,
    /// standing ovations during the final 20m, and camera flashbulbs.
    /// </summary>
    public class CrowdRealismSimulationDirector : MonoBehaviour
    {
        [Header("Crowd Excitement Dynamics")]
        [Range(0f, 1f)]
        public float crowdExcitementLevel = 0.2f; // 0.0 = quiet pre-race, 1.0 = ecstatic finish roar

        [Header("Crowd Sections & Stand References")]
        public Transform[] grandstandSections;
        public Light[] crowdFlashbulbs;

        [Header("Mexican Wave (La Ola)")]
        public bool isWaveActive = false;
        public float waveSpeed = 1.8f;

        private float _wavePhase = 0f;

        private void Update()
        {
            if (isWaveActive)
            {
                _wavePhase += Time.deltaTime * waveSpeed;
            }
        }

        /// <summary>
        /// Transition crowd from silent 'On your marks' to electric finish-line sprint roar.
        /// </summary>
        public void SetRaceProgress(float runnerDistanceMeters)
        {
            if (runnerDistanceMeters < 0.1f)
            {
                crowdExcitementLevel = 0.05f; // Intense hush before the gun
                isWaveActive = false;
            }
            else if (runnerDistanceMeters < 30f)
            {
                crowdExcitementLevel = Mathf.Lerp(0.15f, 0.45f, runnerDistanceMeters / 30f);
            }
            else if (runnerDistanceMeters < 70f)
            {
                crowdExcitementLevel = Mathf.Lerp(0.45f, 0.80f, (runnerDistanceMeters - 30f) / 40f);
            }
            else
            {
                crowdExcitementLevel = Mathf.Lerp(0.80f, 1.0f, (runnerDistanceMeters - 70f) / 30f);
            }
        }

        public void TriggerVictoryCheer()
        {
            crowdExcitementLevel = 1.0f;
            isWaveActive = true;
            StartCoroutine(VictoryFlashRoutine());
        }

        private IEnumerator VictoryFlashRoutine()
        {
            float elapsed = 0f;
            while (elapsed < 5f)
            {
                elapsed += Time.deltaTime;
                if (crowdFlashbulbs != null && crowdFlashbulbs.Length > 0)
                {
                    var light = crowdFlashbulbs[Random.Range(0, crowdFlashbulbs.Length)];
                    if (light != null)
                    {
                        light.enabled = true;
                        light.intensity = Random.Range(3f, 8f);
                        yield return new WaitForSeconds(Random.Range(0.02f, 0.06f));
                        light.enabled = false;
                    }
                }
                yield return new WaitForSeconds(Random.Range(0.05f, 0.2f));
            }
        }
    }
}
