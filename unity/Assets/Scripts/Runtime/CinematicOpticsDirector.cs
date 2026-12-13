using System;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace RunCyra.Rendering
{
    /// <summary>
    /// Master Cinematic Optics & Post-Processing Director.
    /// Controls physical camera focus pull (DoF), anamorphic floodlight streaks,
    /// dynamic motion blur during high-speed sprint tracking, and chromatic aberration.
    /// </summary>
    public class CinematicOpticsDirector : MonoBehaviour
    {
        [Header("Volume Reference")]
        public Volume postProcessVolume;

        private DepthOfField _depthOfField;
        private MotionBlur _motionBlur;
        private ChromaticAberration _chromaticAberration;
        private Bloom _bloom;

        private void Start()
        {
            if (postProcessVolume != null && postProcessVolume.profile != null)
            {
                postProcessVolume.profile.TryGet(out _depthOfField);
                postProcessVolume.profile.TryGet(out _motionBlur);
                postProcessVolume.profile.TryGet(out _chromaticAberration);
                postProcessVolume.profile.TryGet(out _bloom);
            }

            SetStartingBlocksFocus();
        }

        public void SetStartingBlocksFocus()
        {
            if (_depthOfField != null)
            {
                _depthOfField.focusDistance.value = 4.2f; // Sharp focus on sprinter in blocks
                _depthOfField.focalLength.value = 85f;
            }
            if (_motionBlur != null)
            {
                _motionBlur.intensity.value = 0.15f;
            }
        }

        public void SetSprintTrackingFocus(float targetDistance)
        {
            if (_depthOfField != null)
            {
                _depthOfField.focusDistance.value = Mathf.Lerp(_depthOfField.focusDistance.value, targetDistance, Time.deltaTime * 6f);
                _depthOfField.focalLength.value = 50f;
            }
            if (_motionBlur != null)
            {
                _motionBlur.intensity.value = 0.55f; // High cinematic speed blur
            }
        }

        public void SetFinishCelebrationOptics()
        {
            if (_depthOfField != null)
            {
                _depthOfField.focusDistance.value = 6.5f;
                _depthOfField.focalLength.value = 70f;
            }
            if (_bloom != null)
            {
                _bloom.intensity.value = 0.65f; // Celebratory bloom glow
            }
        }
    }
}
