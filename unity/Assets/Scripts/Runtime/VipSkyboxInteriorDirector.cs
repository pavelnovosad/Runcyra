using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master VIP Skybox Luxury Suites & Interior Atmosphere Director.
    /// Controls warm interior hospitality lounge illumination, polarized glass facade reflectivity,
    /// and mahogany dining table lighting beneath the upper tier.
    /// </summary>
    public class VipSkyboxInteriorDirector : MonoBehaviour
    {
        [Header("VIP Suite Light Fixtures")]
        public Light[] skyboxInteriorLights;
        [ColorUsage(false, true)]
        public Color luxuryWarmGold = new Color(1.0f, 0.82f, 0.45f);
        public float suiteIntensity = 1.6f;

        [Header("Polarized Glass Facade")]
        public Renderer[] skyboxGlassRenderers;
        public Material polarizedGlassMaterial;

        private void Start()
        {
            ApplySkyboxLighting();
        }

        public void ApplySkyboxLighting()
        {
            if (skyboxInteriorLights != null)
            {
                foreach (var l in skyboxInteriorLights)
                {
                    if (l == null) continue;
                    l.color = luxuryWarmGold;
                    l.intensity = suiteIntensity;
                }
            }
        }
    }
}
