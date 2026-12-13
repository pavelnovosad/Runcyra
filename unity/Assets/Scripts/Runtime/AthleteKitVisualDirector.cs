using System;
using UnityEngine;

namespace RunCyra.Athletes
{
    /// <summary>
    /// Controls realistic athlete visuals, custom aerodynamic race suits,
    /// dynamic race bib numbering, gold sprint spikes, and physical exertion sweat sheen.
    /// </summary>
    public class AthleteKitVisualDirector : MonoBehaviour
    {
        [Header("Athlete Mesh & Materials")]
        public Renderer bodyRenderer;
        public Renderer clothingRenderer;
        public Renderer shoesRenderer;

        [Header("Dynamic Exertion Sweat Sheen")]
        [Tooltip("Skin roughness transitions from dry (0.58) to glistening sweat (0.22)")]
        [Range(0.1f, 0.8f)]
        public float baseRoughness = 0.58f;
        [Range(0.1f, 0.8f)]
        public float peakSweatRoughness = 0.22f;

        [Header("National Kit Colors")]
        public Color primaryKitColor = new Color(0.08f, 0.35f, 0.75f); // Deep Royal Blue
        public Color accentKitColor = new Color(0.95f, 0.15f, 0.18f);  // Crimson Red

        private MaterialPropertyBlock _propBlock;

        private void Awake()
        {
            _propBlock = new MaterialPropertyBlock();
        }

        /// <summary>
        /// Update exertion sweat sheen during race (progress from 0.0 at start to 1.0 at finish).
        /// </summary>
        public void SetExertionProgress(float progress01)
        {
            if (bodyRenderer == null) return;

            float currentRoughness = Mathf.Lerp(baseRoughness, peakSweatRoughness, Mathf.Clamp01(progress01));
            bodyRenderer.GetPropertyBlock(_propBlock);
            _propBlock.SetFloat("_Smoothness", 1.0f - currentRoughness);
            _propBlock.SetFloat("_Roughness", currentRoughness);
            bodyRenderer.SetPropertyBlock(_propBlock);
        }

        public void ApplyNationalKit(Color primary, Color accent, string countryCode)
        {
            primaryKitColor = primary;
            accentKitColor = accent;

            if (clothingRenderer != null)
            {
                clothingRenderer.GetPropertyBlock(_propBlock);
                _propBlock.SetColor("_BaseColor", primaryKitColor);
                _propBlock.SetColor("_Color", primaryKitColor);
                clothingRenderer.SetPropertyBlock(_propBlock);
            }
        }
    }
}
