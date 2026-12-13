using System.Collections;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Victory Podium, Multi-Color Confetti Cannons, and Celebration Director.
    /// </summary>
    public class VictoryCelebrationDirector : MonoBehaviour
    {
        [Header("Podium & Apparatus")]
        public GameObject podiumObject;
        public ParticleSystem[] confettiCannons;

        [Header("Celebration Lights")]
        public Light[] celebrationSpotlights;

        public void TriggerVictory(Vector3 finishPos)
        {
            StartCoroutine(CelebrationRoutine(finishPos));
        }

        private IEnumerator CelebrationRoutine(Vector3 finishPos)
        {
            yield return new WaitForSeconds(0.4f);

            // Fire confetti cannons
            if (confettiCannons != null)
            {
                foreach (var cannon in confettiCannons)
                {
                    if (cannon != null) cannon.Play();
                }
            }

            // Animate celebratory sweeping spotlights
            float elapsed = 0f;
            while (elapsed < 6f)
            {
                elapsed += Time.deltaTime;
                if (celebrationSpotlights != null)
                {
                    for (int i = 0; i < celebrationSpotlights.Length; i++)
                    {
                        var spot = celebrationSpotlights[i];
                        if (spot != null)
                        {
                            float angle = Mathf.Sin(Time.time * 2f + i) * 35f;
                            spot.transform.rotation = Quaternion.Euler(60f, angle, 0f);
                        }
                    }
                }
                yield return null;
            }
        }
    }
}
