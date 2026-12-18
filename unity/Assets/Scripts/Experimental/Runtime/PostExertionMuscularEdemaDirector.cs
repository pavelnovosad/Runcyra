using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Exertion Muscular Edema & Pneumatic Compression Therapy Director.
    /// Simulates acute post-race myofibrillar micro-swelling (+4.5% to 8.0% limb circumference volume expansion) from extreme eccentric impact:
    /// Rapid interstitial fluid clearance via 120 mmHg pneumatic sequential compression boots.
    /// </summary>
    public class PostExertionMuscularEdemaDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct MuscularEdemaState
        {
            public float limbCircumferenceSwellingPct;// 0.0% to +8.2%
            public float interstitialFluidAccumulationMl;// 50 to 380 ml
            public bool isPneumaticCompressionActive;
            public float recoveryTimeMinutesRemaining;// 0 to 25 mins
            public string edemaClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of muscular edema swelling and compression flushing.
        /// </summary>
        public static MuscularEdemaState EvaluateMuscularEdema(
            float raceIntensity01,
            bool isPneumaticBootWorn = false)
        {
            if (isPneumaticBootWorn)
            {
                return new MuscularEdemaState
                {
                    limbCircumferenceSwellingPct = 0.8f,
                    interstitialFluidAccumulationMl = 35f,
                    isPneumaticCompressionActive = true,
                    recoveryTimeMinutesRemaining = 5.0f,
                    edemaClinicalReport = "PNEUMATIC COMPRESSION BOOTS ACTIVE (120 mmHg): 85% of interstitial swelling flushed."
                };
            }

            float swelling = Mathf.Clamp(raceIntensity01 * 8.2f, 1.2f, 8.2f);
            float fluid = swelling * 45.0f; // ml

            string report = $"POST-RACE MUSCLE EDEMA: +{swelling:F1}% Limb Swelling ({fluid:F0}ml Interstitial Fluid Accumulation)";

            return new MuscularEdemaState
            {
                limbCircumferenceSwellingPct = swelling,
                interstitialFluidAccumulationMl = fluid,
                isPneumaticCompressionActive = false,
                recoveryTimeMinutesRemaining = 25.0f,
                edemaClinicalReport = report
            };
        }
    }
}
