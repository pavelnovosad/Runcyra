using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// Master Wind Particle & Anemometer Streamers VFX Director.
    /// Controls fluttering trackside wind ribbons and micro-leaf drift particles
    /// from the Solarpunk vertical garden canopy according to live wind direction.
    /// </summary>
    public class WindParticleVFXDirector : MonoBehaviour
    {
        [Header("Wind Ribbon Streamers")]
        public Transform[] windRibbons;
        public Vector3 windDirection = new Vector3(0f, 0f, 1f);
        public float windStrengthMps = 0.9f;

        [Header("Canopy Leaf Particles")]
        public ParticleSystem foliageDriftParticles;

        private void Start()
        {
            if (foliageDriftParticles != null && !foliageDriftParticles.isPlaying)
            {
                foliageDriftParticles.Play();
            }
        }

        private void Update()
        {
            if (windRibbons != null)
            {
                float flutterAngle = Mathf.Sin(Time.time * 8.0f) * 12.0f * (windStrengthMps / 2.0f);
                foreach (var ribbon in windRibbons)
                {
                    if (ribbon == null) continue;
                    ribbon.localRotation = Quaternion.Euler(0f, flutterAngle, 0f);
                }
            }
        }

        public void SetWindVector(Vector3 dir, float speedMps)
        {
            windDirection = dir.normalized;
            windStrengthMps = speedMps;

            if (foliageDriftParticles != null)
            {
                var force = foliageDriftParticles.forceOverLifetime;
                force.enabled = true;
                force.x = windDirection.x * windStrengthMps * 0.5f;
                force.z = windDirection.z * windStrengthMps * 0.5f;
            }
        }
    }
}
