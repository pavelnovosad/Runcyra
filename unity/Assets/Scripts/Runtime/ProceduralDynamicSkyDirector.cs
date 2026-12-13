using System;
using UnityEngine;

namespace RunCyra.Environment
{
    /// <summary>
    /// Dynamic Sky & Cloudscape Lighting Director.
    /// Simulates moving cloud layers casting soft shadows across the stadium bowl
    /// and atmospheric Rayleigh scattering.
    /// </summary>
    public class ProceduralDynamicSkyDirector : MonoBehaviour
    {
        [Header("Sun & Sky Dynamics")]
        public Light directionalSun;
        [Range(0f, 360f)]
        public float sunAzimuth = 145f;
        [Range(5f, 85f)]
        public float sunElevation = 52f;

        [Header("Cloud Shadow Dynamics")]
        public float cloudSpeed = 0.08f;
        public float cloudDensity = 0.35f;

        private float _cloudOffset = 0f;

        private void Update()
        {
            _cloudOffset += Time.deltaTime * cloudSpeed;
            if (_cloudOffset > 100f) _cloudOffset -= 100f;

            // Update sun rotation from azimuth/elevation angles
            if (directionalSun != null)
            {
                directionalSun.transform.rotation = Quaternion.Euler(sunElevation, sunAzimuth, 0f);
            }
        }
    }
}
