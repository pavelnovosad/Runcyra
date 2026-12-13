using System.Collections;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Stadium Pyrotechnics, Flame Shooters & Laser Light Show Director.
    /// Controls CO2 cryo jets, vertical flame emitters, and 360-degree laser sweeps
    /// during night grand prix meets and victory celebrations.
    /// </summary>
    public class StadiumPyrotechnicsLaserDirector : MonoBehaviour
    {
        [Header("Flame & Cryo Shooters")]
        public ParticleSystem[] verticalFlameShooters;
        public ParticleSystem[] cryoJetShooters;

        [Header("Laser Projectors")]
        public Transform[] laserProjectorHeads;
        public LineRenderer[] laserBeams;
        public float laserSweepSpeed = 2.5f;

        [Header("Roof Fireworks")]
        public ParticleSystem[] roofFireworkCannons;

        public void TriggerVictoryPyrotechnics()
        {
            StartCoroutine(PyrotechnicsShowRoutine());
        }

        private IEnumerator PyrotechnicsShowRoutine()
        {
            // 1. Initial CO2 cryo jet burst
            if (cryoJetShooters != null)
            {
                foreach (var jet in cryoJetShooters)
                {
                    if (jet != null) jet.Play();
                }
            }

            yield return new WaitForSeconds(0.4f);

            // 2. Vertical flame bursts
            if (verticalFlameShooters != null)
            {
                foreach (var flame in verticalFlameShooters)
                {
                    if (flame != null) flame.Play();
                }
            }

            // 3. Roof fireworks finale
            yield return new WaitForSeconds(0.8f);
            if (roofFireworkCannons != null)
            {
                foreach (var fireworks in roofFireworkCannons)
                {
                    if (fireworks != null) fireworks.Play();
                }
            }
        }
    }
}
