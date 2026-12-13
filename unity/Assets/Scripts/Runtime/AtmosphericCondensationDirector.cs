using System;
using UnityEngine;

namespace RunCyra.Environment
{
    /// <summary>
    /// Master Atmospheric Dew & Condensation Evaporation Director.
    /// Simulates morning dew drop specular sheen on stadium handrails and VIP glass,
    /// and rising thermal evaporation steam particles from the red Mondo Tartan.
    /// </summary>
    public class AtmosphericCondensationDirector : MonoBehaviour
    {
        [Header("Thermal Evaporation Steam")]
        public ParticleSystem trackSteamParticles;

        [Header("Dew Droplets Sheen")]
        public Material glassHandrailMaterial;
        [Range(0f, 1f)]
        public float dewSpecularSheen = 0.45f;

        private void Start()
        {
            if (trackSteamParticles != null && !trackSteamParticles.isPlaying)
            {
                trackSteamParticles.Play();
            }
        }

        public void SetThermalSunBurst(bool sunBurstActive)
        {
            if (trackSteamParticles != null)
            {
                var emission = trackSteamParticles.emission;
                emission.rateOverTime = sunBurstActive ? 35f : 8f;
            }
        }
    }
}
