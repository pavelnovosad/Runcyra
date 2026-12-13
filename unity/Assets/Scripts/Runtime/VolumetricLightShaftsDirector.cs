using System;
using UnityEngine;

namespace RunCyra.Rendering
{
    /// <summary>
    /// Volumetric Lighting & Atmospheric Dust Motes Director.
    /// Casts cinematic light shafts (God Rays) from the 4 stadium floodlights
    /// and directional sun through stadium haze.
    /// </summary>
    public class VolumetricLightShaftsDirector : MonoBehaviour
    {
        [Header("Light Shaft Meshes")]
        public GameObject[] floodlightShaftCones;
        public Light[] sourceLights;

        [Header("Atmospheric Dust Motes")]
        public ParticleSystem dustMotesParticles;

        [Header("Shaft Dynamics")]
        [Range(0f, 1f)]
        public float shaftIntensity = 0.45f;
        public float flickerFrequency = 0.8f;

        private void Start()
        {
            if (dustMotesParticles != null && !dustMotesParticles.isPlaying)
            {
                dustMotesParticles.Play();
            }
        }

        private void Update()
        {
            // Subtle atmospheric turbulence in light beam opacity
            float noise = Mathf.PerlinNoise(Time.time * flickerFrequency, 0f);
            float currentIntensity = Mathf.Lerp(shaftIntensity * 0.8f, shaftIntensity * 1.2f, noise);

            if (floodlightShaftCones != null)
            {
                foreach (var cone in floodlightShaftCones)
                {
                    if (cone == null) continue;
                    var rend = cone.GetComponent<Renderer>();
                    if (rend != null && rend.material != null)
                    {
                        Color c = rend.material.color;
                        c.a = currentIntensity * 0.35f;
                        rend.material.color = c;
                    }
                }
            }
        }
    }
}
