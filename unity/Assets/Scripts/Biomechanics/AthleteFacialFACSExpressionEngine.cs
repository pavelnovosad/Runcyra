using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    public enum AthleteEmotionalState
    {
        PreRaceFocus,     // V blocích (zúžené zorničky, zaťaté rty)
        MaxVelocityGrit,  // V plném sprintu (vyceněné zuby, zaťaté čelisti, zvednuté obočí)
        ExhaustionPanting // V cíli (lapání po dechu, kmitající nozdry, hluboké dýchání hrudníku)
    }

    /// <summary>
    /// Master Athlete Facial FACS Action Units & Biometric Micro-Expression Engine.
    /// Simulates facial nerve motor unit activations: AU4 (Brow Lowerer), AU9 (Nose Wrinkler),
    /// AU10 (Upper Lip Raiser), AU25 (Lips Part), pupil dilation under stadium floodlights,
    /// and deep rhythmic chest-heaving respiration.
    /// </summary>
    public class AthleteFacialFACSExpressionEngine : MonoBehaviour
    {
        public static AthleteFacialFACSExpressionEngine Instance { get; private set; }

        [Header("Current Biometric State")]
        public AthleteEmotionalState emotionalState = AthleteEmotionalState.PreRaceFocus;
        public float fatigueLevel01 = 0.0f; // 0.0 resting -> 1.0 peak exhaustion

        [Header("FACS Action Units Weights (0.0 to 1.0)")]
        public float au4_browLowerer = 0.65f; // Intense focus
        public float au9_noseWrinkler = 0.0f;
        public float au10_upperLipRaiser = 0.0f;
        public float au25_lipsPart = 0.15f;
        public float pupilDiameterMm = 3.2f; // Dilation 2.5 - 6.5 mm

        [Header("Chest Heaving Respiration")]
        public Transform chestSpineBone;
        public float breathingFrequencyBreathsPerMin = 18.0f; // Max 62 bpm after 400m
        public float chestExpansionAmplitude = 0.045f;

        private float _breathTimer = 0.0f;
        private Vector3 _baseChestScale = Vector3.one;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            if (chestSpineBone != null) _baseChestScale = chestSpineBone.localScale;
        }

        private void Update()
        {
            UpdateFACSWeights();
            ApplyChestRespiration();
        }

        public void SetSprintPhase(float raceProgress01, float velocityMps)
        {
            if (raceProgress01 < 0.05f)
            {
                emotionalState = AthleteEmotionalState.PreRaceFocus;
                fatigueLevel01 = 0.05f;
                breathingFrequencyBreathsPerMin = 22.0f;
                au4_browLowerer = 0.85f;
                au9_noseWrinkler = 0.05f;
                au10_upperLipRaiser = 0.0f;
                au25_lipsPart = 0.10f;
                pupilDiameterMm = 2.8f;
            }
            else if (raceProgress01 < 0.95f)
            {
                emotionalState = AthleteEmotionalState.MaxVelocityGrit;
                fatigueLevel01 = Mathf.Clamp01(raceProgress01);
                breathingFrequencyBreathsPerMin = 48.0f;
                au4_browLowerer = 1.0f;
                au9_noseWrinkler = 0.80f;
                au10_upperLipRaiser = 0.92f;
                au25_lipsPart = 0.75f;
                pupilDiameterMm = 4.8f;
            }
            else
            {
                emotionalState = AthleteEmotionalState.ExhaustionPanting;
                fatigueLevel01 = 1.0f;
                breathingFrequencyBreathsPerMin = 64.0f;
                au4_browLowerer = 0.40f;
                au9_noseWrinkler = 0.20f;
                au10_upperLipRaiser = 0.45f;
                au25_lipsPart = 0.95f;
                pupilDiameterMm = 5.6f;
            }
        }

        private void UpdateFACSWeights()
        {
            switch (emotionalState)
            {
                case AthleteEmotionalState.PreRaceFocus:
                    au4_browLowerer = Mathf.Lerp(au4_browLowerer, 0.85f, Time.deltaTime * 3f);
                    au9_noseWrinkler = Mathf.Lerp(au9_noseWrinkler, 0.05f, Time.deltaTime * 3f);
                    au10_upperLipRaiser = Mathf.Lerp(au10_upperLipRaiser, 0.0f, Time.deltaTime * 3f);
                    au25_lipsPart = Mathf.Lerp(au25_lipsPart, 0.10f, Time.deltaTime * 3f);
                    pupilDiameterMm = 2.8f; // Constricted under starter focus
                    break;
                case AthleteEmotionalState.MaxVelocityGrit:
                    au4_browLowerer = Mathf.Lerp(au4_browLowerer, 1.0f, Time.deltaTime * 5f);
                    au9_noseWrinkler = Mathf.Lerp(au9_noseWrinkler, 0.80f, Time.deltaTime * 5f);
                    au10_upperLipRaiser = Mathf.Lerp(au10_upperLipRaiser, 0.92f, Time.deltaTime * 5f);
                    au25_lipsPart = Mathf.Lerp(au25_lipsPart, 0.75f, Time.deltaTime * 5f);
                    pupilDiameterMm = 4.8f; // Sympathetic surge
                    break;
                case AthleteEmotionalState.ExhaustionPanting:
                    au4_browLowerer = Mathf.Lerp(au4_browLowerer, 0.40f, Time.deltaTime * 2f);
                    au9_noseWrinkler = Mathf.Lerp(au9_noseWrinkler, 0.20f, Time.deltaTime * 2f);
                    au10_upperLipRaiser = Mathf.Lerp(au10_upperLipRaiser, 0.45f, Time.deltaTime * 2f);
                    au25_lipsPart = Mathf.Lerp(au25_lipsPart, 0.95f, Time.deltaTime * 2f);
                    pupilDiameterMm = 5.6f;
                    break;
            }
        }

        private void ApplyChestRespiration()
        {
            float breathSpeed = (breathingFrequencyBreathsPerMin / 60.0f) * Mathf.PI * 2f;
            _breathTimer += Time.deltaTime * breathSpeed;

            float respirationExpansion = (Mathf.Sin(_breathTimer) * 0.5f + 0.5f) * chestExpansionAmplitude * (0.4f + 0.6f * fatigueLevel01);

            if (chestSpineBone != null)
            {
                chestSpineBone.localScale = new Vector3(
                    _baseChestScale.x * (1.0f + respirationExpansion * 0.5f),
                    _baseChestScale.y * (1.0f + respirationExpansion * 0.3f),
                    _baseChestScale.z * (1.0f + respirationExpansion) // Deep chest forward expansion
                );
            }
        }
    }
}
