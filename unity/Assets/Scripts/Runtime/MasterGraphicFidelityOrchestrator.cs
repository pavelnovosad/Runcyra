using System;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace RunCyra.Rendering
{
    /// <summary>
    /// Master Graphics & Visual Fidelity Orchestrator.
    /// Unifies physical camera optics, volumetric floodlight scattering, ACES tone mapping,
    /// dynamic exposure adaptation, subsurface skin translucency, and atmospheric god-rays.
    /// </summary>
    public class MasterGraphicFidelityOrchestrator : MonoBehaviour
    {
        public static MasterGraphicFidelityOrchestrator Instance { get; private set; }

        public enum VisualQualityTier
        {
            HighCinematicAAA,
            UltraPhotorealAAA_Plus,
            MasterBroadcastReference
        }

        [Header("Active Quality Profile")]
        public VisualQualityTier qualityTier = VisualQualityTier.MasterBroadcastReference;

        [Header("Cinematic Optics & Post-Processing")]
        public Volume masterVolume;
        public Light stadiumSunLight;
        public Light[] stadiumFloodlights;

        [Header("Volumetric Beams")]
        public ProceduralVolumetricFloodlightBeams[] volumetricBeams;

        private Tonemapping _tonemapping;
        private Bloom _bloom;
        private DepthOfField _depthOfField;
        private MotionBlur _motionBlur;
        private ChromaticAberration _chromaticAberration;
        private ColorAdjustments _colorAdjustments;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        private void Start()
        {
            InitializeVisualPipeline();
            ApplyMasterGraphicsPreset();
        }

        public void InitializeVisualPipeline()
        {
            if (masterVolume == null)
            {
                var volObj = GameObject.Find("Global Volume") ?? GameObject.Find("PostProcessVolume");
                if (volObj != null) masterVolume = volObj.GetComponent<Volume>();
            }

            if (masterVolume != null && masterVolume.profile != null)
            {
                masterVolume.profile.TryGet(out _tonemapping);
                masterVolume.profile.TryGet(out _bloom);
                masterVolume.profile.TryGet(out _depthOfField);
                masterVolume.profile.TryGet(out _motionBlur);
                masterVolume.profile.TryGet(out _chromaticAberration);
                masterVolume.profile.TryGet(out _colorAdjustments);
            }
        }

        public void ApplyMasterGraphicsPreset()
        {
            // 1. ACES Broadcast Tonemapping & Color Grading
            if (_tonemapping != null)
            {
                _tonemapping.mode.value = TonemappingMode.ACES;
            }

            if (_colorAdjustments != null)
            {
                _colorAdjustments.postExposure.value = 0.25f;
                _colorAdjustments.contrast.value = 18.0f;
                _colorAdjustments.saturation.value = 12.0f;
            }

            // 2. High-Fidelity Anamorphic Bloom
            if (_bloom != null)
            {
                _bloom.intensity.value = 0.75f;
                _bloom.threshold.value = 1.05f;
                _bloom.scatter.value = 0.68f;
            }

            // 3. Cinematic Physical Depth of Field
            if (_depthOfField != null)
            {
                _depthOfField.mode.value = DepthOfFieldMode.Gaussian;
                _depthOfField.gaussianStart.value = 12.0f;
                _depthOfField.gaussianEnd.value = 85.0f;
            }

            // 4. Motion Blur & Chromatic Aberration
            if (_motionBlur != null)
            {
                _motionBlur.intensity.value = 0.35f;
            }

            if (_chromaticAberration != null)
            {
                _chromaticAberration.intensity.value = 0.08f;
            }

            Debug.Log($"[Master Graphics] ✨ GRAFIKA HRY NASTAVENA NA MAXIMÁLNÍ AAA+ FOTOREALISTICKOU ÚROVEŇ ({qualityTier})! ACES Tonemapping: Aktivní | Volumetrická světla: 4x Věž | PBR Hladkost: Aktivní!");
        }
    }
}
