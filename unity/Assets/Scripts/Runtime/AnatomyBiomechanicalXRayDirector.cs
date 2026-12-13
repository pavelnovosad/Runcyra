using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Sub-Surface Anatomical Biomechanics X-Ray & Bone Stress Director.
    /// Drives real-time procedural muscular strain shaders (Quadriceps, Hamstrings, Gastrocnemius, Gluteus),
    /// skeleton transparency, and pulsing ground-reaction bone stress load lines (up to 3200 N).
    /// </summary>
    public class AnatomyBiomechanicalXRayDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct AnatomicalMuscleStressState
        {
            public float quadricepsStrainWeight01; // Rectus femoris
            public float hamstringsStrainWeight01;// Biceps femoris
            public float calfGastrocnemiusWeight01;// Calves
            public float gluteusMaximusWeight01;  // Glutes
            public float peakBoneReactionForceN;  // Ground reaction force (e.g. 2750 N)
            public Color boneStressHeatmapColor;  // Cyan (resting) -> Orange -> Crimson (peak impact)
            public float xRayBodyOpacity01;       // 0.25 (transparent holographic xray)
            public string xRayDiagnosticText;
        }

        /// <summary>
        /// Pure static calculation of anatomical muscular strain and bone stress load.
        /// </summary>
        public static AnatomicalMuscleStressState EvaluateAnatomicalStress(
            float stridePhase01,
            bool isGroundContact,
            float athleteMassKg = 78f,
            float velocityMps = 11.5f)
        {
            float quad = 0.2f;
            float ham = 0.2f;
            float calf = 0.2f;
            float glute = 0.2f;
            float force = 0f;

            if (isGroundContact)
            {
                // Peak impact & drive off the track: massive quad, calf, and glute activation
                force = athleteMassKg * 9.81f * Mathf.Lerp(3.2f, 4.4f, velocityMps / 12f);
                quad = 0.95f;
                calf = 0.98f;
                glute = 0.90f;
                ham = 0.65f;
            }
            else
            {
                // Flight phase: high hamstring activation for leg recovery whip
                force = 0f;
                ham = 0.88f;
                quad = 0.35f;
                calf = 0.30f;
                glute = 0.40f;
            }

            // Bone load heatmap
            Color heatmap;
            if (force > 2400f)
            {
                heatmap = new Color(1.0f, 0.20f, 0.15f, 1.0f); // Crimson Peak Shock
            }
            else if (force > 1200f)
            {
                heatmap = new Color(1.0f, 0.65f, 0.10f, 1.0f); // Orange Heavy Load
            }
            else
            {
                heatmap = new Color(0.0f, 0.85f, 1.0f, 1.0f);  // Cyan Fluid Movement
            }

            string diag = isGroundContact
                ? $"X-RAY GROUND CONTACT: Force {force:F0} N | Quad {quad * 100:F0}% | Calf {calf * 100:F0}% | Bone Crimson Load"
                : $"X-RAY RECOVERY FLIGHT: Hamstring Whip {ham * 100:F0}% | Cyan Fluidity";

            return new AnatomicalMuscleStressState
            {
                quadricepsStrainWeight01 = quad,
                hamstringsStrainWeight01 = ham,
                calfGastrocnemiusWeight01 = calf,
                gluteusMaximusWeight01 = glute,
                peakBoneReactionForceN = force,
                boneStressHeatmapColor = heatmap,
                xRayBodyOpacity01 = 0.28f,
                xRayDiagnosticText = diag
            };
        }
    }
}
