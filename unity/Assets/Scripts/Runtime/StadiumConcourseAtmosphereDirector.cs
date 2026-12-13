using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Stadium Concourse & Interior Lighting Director.
    /// Manages warm concourse pavilion lights beneath the 3 tiers,
    /// neon gate signs (GATE 1-16, VIP LOUNGE), and pedestrian vomitory tunnel illumination.
    /// </summary>
    public class StadiumConcourseAtmosphereDirector : MonoBehaviour
    {
        [Header("Concourse Warm Lighting")]
        public Light[] concourseLights;
        [ColorUsage(false, true)]
        public Color warmTungstenColor = new Color(1.0f, 0.72f, 0.35f);
        public float concourseIntensity = 1.4f;

        [Header("Neon Wayfinding Signs")]
        public Renderer[] neonSignRenderers;
        [ColorUsage(true, true)]
        public Color neonGateGlow = new Color(0.15f, 0.85f, 1.0f) * 2.8f;

        private MaterialPropertyBlock _propBlock;

        private void Awake()
        {
            _propBlock = new MaterialPropertyBlock();
        }

        private void Start()
        {
            ApplyConcourseLighting();
        }

        public void ApplyConcourseLighting()
        {
            if (concourseLights != null)
            {
                foreach (var l in concourseLights)
                {
                    if (l == null) continue;
                    l.color = warmTungstenColor;
                    l.intensity = concourseIntensity;
                }
            }

            if (neonSignRenderers != null)
            {
                foreach (var r in neonSignRenderers)
                {
                    if (r == null) continue;
                    r.GetPropertyBlock(_propBlock);
                    _propBlock.SetColor("_EmissionColor", neonGateGlow);
                    r.SetPropertyBlock(_propBlock);
                }
            }
        }
    }
}
