using System;
using UnityEngine;

namespace RunCyra.Visuals
{
    /// <summary>
    /// Master Athlete Photorealism & Material Director.
    /// Manages high-fidelity Subsurface Scattering (SSS) human skin shaders,
    /// dynamic physiological sweat sheen accumulation, aerodynamic Kevlar suit fabric sheen,
    /// and iridescent carbon fiber sprint spike plates across all competitors on the track.
    /// </summary>
    public class AthletePhotorealismDirector : MonoBehaviour
    {
        [Header("Athlete Skin Parameters")]
        public Shader skinSssShader;
        public Color subdermalBloodGlow = new Color(0.85f, 0.28f, 0.18f, 1.0f);
        [Range(0f, 1f)] public float liveSweatSheen = 0.15f;

        [Header("Race Suit Fabric Parameters")]
        public Shader fabricKevlarShader;
        public Color fabricSheenColor = new Color(0.72f, 0.78f, 0.95f, 1.0f);

        [Header("Carbon Spikes Parameters")]
        public Shader carbonSpikesShader;
        public Color goldSpikePinTint = new Color(1.0f, 0.82f, 0.28f, 1.0f);

        private Material _skinMaterialInstance;
        private Material _fabricMaterialInstance;
        private Material _carbonSpikesMaterialInstance;

        private void Awake()
        {
            InitializePhotorealMaterials();
        }

        public void InitializePhotorealMaterials()
        {
            if (skinSssShader == null) skinSssShader = Shader.Find("RunCyra/PhotorealHumanSkinSSS") ?? Shader.Find("Universal Render Pipeline/Lit");
            if (fabricKevlarShader == null) fabricKevlarShader = Shader.Find("RunCyra/AerodynamicFabricKevlar") ?? Shader.Find("Universal Render Pipeline/Lit");
            if (carbonSpikesShader == null) carbonSpikesShader = Shader.Find("RunCyra/CarbonSpikesPlate") ?? Shader.Find("Universal Render Pipeline/Lit");

            if (skinSssShader != null)
            {
                _skinMaterialInstance = new Material(skinSssShader);
                _skinMaterialInstance.name = "M_AthleteSkin_Photoreal_SSS";
                _skinMaterialInstance.SetColor("_SubsurfaceColor", subdermalBloodGlow);
                _skinMaterialInstance.SetFloat("_SubsurfaceRadius", 2.2f);
                _skinMaterialInstance.SetFloat("_EpidermalRoughness", 0.48f);
                _skinMaterialInstance.SetFloat("_SebaceousOilyRoughness", 0.16f);
            }

            if (fabricKevlarShader != null)
            {
                _fabricMaterialInstance = new Material(fabricKevlarShader);
                _fabricMaterialInstance.name = "M_OlympicRaceSuit_AeroFabric";
                _fabricMaterialInstance.SetColor("_SheenColor", fabricSheenColor);
                _fabricMaterialInstance.SetFloat("_SheenIntensity", 1.25f);
                _fabricMaterialInstance.SetFloat("_AeroRidgeHeight", 0.42f);
            }

            if (carbonSpikesShader != null)
            {
                _carbonSpikesMaterialInstance = new Material(carbonSpikesShader);
                _carbonSpikesMaterialInstance.name = "M_SprintSpikes_CarbonPlate";
                _carbonSpikesMaterialInstance.SetColor("_SpikeMetalTint", goldSpikePinTint);
                _carbonSpikesMaterialInstance.SetFloat("_AnisotropyStrength", 0.90f);
                _carbonSpikesMaterialInstance.SetFloat("_IridescenceIntensity", 0.70f);
            }

            ApplyPhotorealMaterialsToSceneAthletes();
        }

        public void ApplyPhotorealMaterialsToSceneAthletes()
        {
            var renderers = FindObjectsByType<Renderer>();
            foreach (var r in renderers)
            {
                if (r == null || r.gameObject == null) continue;
                string objName = r.gameObject.name.ToLower();

                if (objName.Contains("body") || objName.Contains("head") || objName.Contains("athlete") || objName.Contains("skin"))
                {
                    if (_skinMaterialInstance != null) r.sharedMaterial = _skinMaterialInstance;
                }
                else if (objName.Contains("cloth") || objName.Contains("suit") || objName.Contains("jersey") || objName.Contains("short"))
                {
                    if (_fabricMaterialInstance != null) r.sharedMaterial = _fabricMaterialInstance;
                }
                else if (objName.Contains("shoe") || objName.Contains("spike") || objName.Contains("plate"))
                {
                    if (_carbonSpikesMaterialInstance != null) r.sharedMaterial = _carbonSpikesMaterialInstance;
                }
            }
        }

        public void SetLiveSweatExertion(float exertionProgress01)
        {
            liveSweatSheen = Mathf.Clamp01(exertionProgress01);
            if (_skinMaterialInstance != null && _skinMaterialInstance.HasProperty("_SweatIntensity"))
            {
                _skinMaterialInstance.SetFloat("_SweatIntensity", liveSweatSheen);
            }
        }
    }
}
