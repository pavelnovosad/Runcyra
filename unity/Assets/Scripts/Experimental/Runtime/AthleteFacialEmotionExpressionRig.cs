using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Athlete Facial Muscle Strain, Emotion & Expression Rig.
    /// Drives procedural blend-shapes and muscle strain weights for:
    /// Pre-race focus (steely gaze, narrowed eyelids, clenched jaw),
    /// Mid-sprint exertion (grimace, flared nostrils, neck tendon tension),
    /// and Finish-line exultation / exhaustion collapse.
    /// </summary>
    public class AthleteFacialEmotionExpressionRig : MonoBehaviour
    {
        public enum FacialExpressionState
        {
            PreRaceFocus,
            DrivePhaseExertion,
            TopSpeedGrimace,
            FinishLineBurst,
            VictoryExultation,
            ExhaustionGasp
        }

        [System.Serializable]
        public struct FacialMuscleBlendWeights
        {
            public FacialExpressionState state;
            public float jawClenchWeight01;       // Masseter muscle tension
            public float browFurrowWeight01;      // Corrugator supercilii
            public float eyeSquintWeight01;       // Orbicularis oculi
            public float mouthOpenGaspWeight01;   // Airway intake dilation
            public float neckTendonStrainWeight01;// Sternocleidomastoid cord tension
            public float nostrilFlareWeight01;    // Dilator naris
            public string expressionSummary;
        }

        /// <summary>
        /// Pure static calculation of facial muscle blend weights based on race phase and exertion.
        /// </summary>
        public static FacialMuscleBlendWeights CalculateFacialExpression(
            float raceProgress01,
            float heartRateBpm,
            bool isCrossedFinishLine,
            bool isWinner)
        {
            FacialExpressionState state;
            float jaw = 0f;
            float brow = 0f;
            float squint = 0f;
            float mouth = 0f;
            float neck = 0f;
            float nostril = 0f;

            if (isCrossedFinishLine)
            {
                if (isWinner)
                {
                    state = FacialExpressionState.VictoryExultation;
                    mouth = 0.85f; // Screaming/yelling in joy
                    neck = 0.70f;
                    squint = 0.40f;
                    brow = 0.15f;
                    nostril = 0.60f;
                }
                else
                {
                    state = FacialExpressionState.ExhaustionGasp;
                    mouth = 0.95f; // Gasping for air
                    neck = 0.80f;
                    squint = 0.60f;
                    brow = 0.70f;
                    jaw = 0.20f;
                    nostril = 0.90f;
                }
            }
            else if (raceProgress01 < 0.10f)
            {
                // In starting blocks / gun reaction
                state = FacialExpressionState.PreRaceFocus;
                jaw = 0.75f;
                brow = 0.65f;
                squint = 0.50f;
                neck = 0.30f;
                nostril = 0.40f;
            }
            else if (raceProgress01 < 0.40f)
            {
                // Acceleration drive phase
                state = FacialExpressionState.DrivePhaseExertion;
                jaw = 0.90f;
                brow = 0.85f;
                squint = 0.70f;
                neck = 0.85f;
                nostril = 0.75f;
                mouth = 0.35f;
            }
            else if (raceProgress01 < 0.85f)
            {
                // Upright top speed cruising
                state = FacialExpressionState.TopSpeedGrimace;
                jaw = 0.60f;
                brow = 0.50f;
                squint = 0.65f;
                neck = 0.60f;
                nostril = 0.80f;
                mouth = 0.45f;
            }
            else
            {
                // Final 15m chest dip push
                state = FacialExpressionState.FinishLineBurst;
                jaw = 0.95f;
                brow = 0.95f;
                squint = 0.85f;
                neck = 0.95f;
                nostril = 0.95f;
                mouth = 0.65f;
            }

            return new FacialMuscleBlendWeights
            {
                state = state,
                jawClenchWeight01 = jaw,
                browFurrowWeight01 = brow,
                eyeSquintWeight01 = squint,
                mouthOpenGaspWeight01 = mouth,
                neckTendonStrainWeight01 = neck,
                nostrilFlareWeight01 = nostril,
                expressionSummary = $"Facial Rig [{state}]: Neck={neck:F2} | Brow={brow:F2} | Jaw={jaw:F2}"
            };
        }
    }
}
