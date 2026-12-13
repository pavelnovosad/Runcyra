using System.Collections;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// Starter pistol muzzle flash, smoke burst, and spectator crowd camera flashbulbs.
    /// </summary>
    public class StarterPistolVFX : MonoBehaviour
    {
        [Header("Pistol Flash References")]
        public Light muzzleFlashLight;
        public ParticleSystem smokeParticles;

        [Header("Crowd Camera Flashbulbs")]
        public Transform[] crowdFlashPositions;
        public Light[] flashLights;
        public bool enableCrowdFlashes = true;

        private void Start()
        {
            if (muzzleFlashLight != null) muzzleFlashLight.enabled = false;
            if (enableCrowdFlashes)
            {
                StartCoroutine(CrowdFlashRoutine());
            }
        }

        public void TriggerGunshot(Vector3 startLinePos)
        {
            transform.position = startLinePos + new Vector3(0f, 1.8f, 0f);
            if (smokeParticles != null)
            {
                smokeParticles.Play();
            }
            StartCoroutine(MuzzleFlashRoutine());
        }

        private IEnumerator MuzzleFlashRoutine()
        {
            if (muzzleFlashLight != null)
            {
                muzzleFlashLight.enabled = true;
                muzzleFlashLight.intensity = 8.0f;
                yield return new WaitForSeconds(0.04f);
                muzzleFlashLight.intensity = 3.0f;
                yield return new WaitForSeconds(0.04f);
                muzzleFlashLight.enabled = false;
            }
        }

        private IEnumerator CrowdFlashRoutine()
        {
            while (enableCrowdFlashes)
            {
                yield return new WaitForSeconds(Random.Range(0.08f, 0.45f));
                if (flashLights != null && flashLights.Length > 0)
                {
                    int index = Random.Range(0, flashLights.Length);
                    var fl = flashLights[index];
                    if (fl != null)
                    {
                        fl.enabled = true;
                        fl.intensity = Random.Range(4.0f, 9.0f);
                        yield return new WaitForSeconds(Random.Range(0.03f, 0.07f));
                        fl.enabled = false;
                    }
                }
            }
        }
    }
}
