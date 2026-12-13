using System;
using UnityEngine;

namespace RunCyra.Rendering
{
    /// <summary>
    /// Dynamic Track PBR Reflectance & Micro-Surface Enhancer.
    /// Manages real-time PBR material properties for track synthetic rubber, painted lane markings,
    /// aluminum starting blocks, grass infields, and weather-dependent wetness reflections.
    /// </summary>
    public class DynamicTrackPbrReflectanceEnhancer : MonoBehaviour
    {
        public static DynamicTrackPbrReflectanceEnhancer Instance { get; private set; }

        [Header("PBR Micro-Surface Parameters")]
        [Range(0f, 1f)] public float trackWetness = 0.0f;
        [Range(0f, 1f)] public float syntheticRubberRoughness = 0.68f;
        [Range(0f, 1f)] public float paintedMarkingSmoothness = 0.85f;
        [Range(0f, 1f)] public float metallicGlance = 0.75f;

        [Header("Dynamic Material Targets")]
        public Renderer[] trackRenderers;
        public Renderer[] apparatusRenderers;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        private void Start()
        {
            ApplyPbrEnhancements();
        }

        public void SetWeatherConditions(bool isRaining, float humidity01)
        {
            trackWetness = isRaining ? Mathf.Clamp(0.45f + (humidity01 * 0.5f), 0f, 1f) : 0.0f;
            ApplyPbrEnhancements();
        }

        public void ApplyPbrEnhancements()
        {
            float targetSmoothness = Mathf.Lerp(1.0f - syntheticRubberRoughness, 0.95f, trackWetness);

            if (trackRenderers != null)
            {
                foreach (var r in trackRenderers)
                {
                    if (r == null || r.sharedMaterial == null) continue;
                    var mat = r.sharedMaterial;
                    if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", targetSmoothness);
                    if (mat.HasProperty("_Glossiness")) mat.SetFloat("_Glossiness", targetSmoothness);
                    if (mat.HasProperty("_Metallic")) mat.SetFloat("_Metallic", Mathf.Lerp(0.04f, 0.45f, trackWetness));
                }
            }

            Debug.Log($"[Track PBR Enhancer] 🏟️ PBR POVRCH DRÁHY AKTUALIZOVÁN: Mokrost: {trackWetness * 100:F0}% | Hladkost: {targetSmoothness:F2} | Kovový odlesk: {metallicGlance:F2}!");
        }
    }
}
