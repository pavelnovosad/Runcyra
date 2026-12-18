using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Muscular Fasciculation & Involuntary Motor Unit Twitch Director.
    /// Simulates acute post-race neuromuscular exhaustion in sprinters (following 400m / 800m finishes):
    /// Spontaneous sub-surface fasciculation twitches in quadriceps and gastrocnemius calves,
    /// ripple displacement vertex waves (2.0 to 8.0 Hz), and cryo recovery damping.
    /// </summary>
    public class PostRaceMuscularFasciculationDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct MuscularFasciculationState
        {
            public float neuromuscularFatigue01;  // 0.0 to 1.0
            public float fasciculationFrequencyHz; // 2.0 to 8.0 Hz
            public float twitchRippleAmplitudeMm;  // 0.2 to 2.8 mm
            public bool isFasciculationActive;
            public string physiologicalDiagnosis;
        }

        /// <summary>
        /// Pure static calculation of post-race muscle twitch frequency and ripple amplitude.
        /// </summary>
        public static MuscularFasciculationState EvaluateFasciculations(
            float currentFatiguePct,
            float bloodLactateMmol = 22.0f,
            bool isRestingInIceBath = false)
        {
            if (isRestingInIceBath)
            {
                return new MuscularFasciculationState
                {
                    neuromuscularFatigue01 = 0.25f,
                    fasciculationFrequencyHz = 0.0f,
                    twitchRippleAmplitudeMm = 0.0f,
                    isFasciculationActive = false,
                    physiologicalDiagnosis = "ICE BATH IMMERSION: Neural motor unit firing suppressed by cryo vasoconstriction."
                };
            }

            bool active = currentFatiguePct > 70.0f || bloodLactateMmol > 15.0f;
            float severity = Mathf.Clamp01((currentFatiguePct - 70f) / 30f);

            float freq = active ? 3.0f + severity * 4.5f : 0.0f;
            float amp = active ? 0.4f + severity * 2.2f : 0.0f;

            string diag = active
                ? $"ACUTE MUSCLE FASCICULATION: Motor units firing @ {freq:F1} Hz ({amp:F1}mm surface ripple) under {bloodLactateMmol:F1} mmol/L lactate."
                : "STABLE NEUROMUSCULAR TONE: Zero fasciculations.";

            return new MuscularFasciculationState
            {
                neuromuscularFatigue01 = currentFatiguePct / 100f,
                fasciculationFrequencyHz = freq,
                twitchRippleAmplitudeMm = amp,
                isFasciculationActive = active,
                physiologicalDiagnosis = diag
            };
        }
    }
}
