using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Kinesiology Tape Biomechanical & Proprioceptive Customizer.
    /// Manages high-performance kinesio taping configurations (Hamstrings, Patellar Tendon, Calves, Deltoids),
    /// tension gradients (25% to 75% stretch), neuromuscular joint stabilization (+5%), and vibrant national colorways.
    /// </summary>
    public class KinesiologyTapeBiomechanicalCustomizer : MonoBehaviour
    {
        public enum TapeApplicationZone
        {
            HamstringsBicepsFemoris,
            PatellarTendonKnee,
            GastrocnemiusCalf,
            ShoulderDeltoid
        }

        [System.Serializable]
        public struct KinesioTapeConfiguration
        {
            public TapeApplicationZone targetZone;
            public int tensionStretchPercentage;    // 25% to 75%
            public Color tapeVibrantColor;
            public float neuromuscularStabilityBonusPct; // +2.5% to +6.0%
            public float injuryRiskMitigationPct;   // -15% to -35%
            public string tapingMedicalSummary;
        }

        /// <summary>
        /// Pure static evaluation of kinesio tape application and biomechanical benefits.
        /// </summary>
        public static KinesioTapeConfiguration ConfigureTape(
            TapeApplicationZone zone,
            int tensionPct,
            Color color)
        {
            int tension = Mathf.Clamp(tensionPct, 20, 80);
            float stability = Mathf.Lerp(2.5f, 6.0f, tension / 80f);
            float injuryMitigation = Mathf.Lerp(15.0f, 35.0f, tension / 80f);

            string summary = $"KINESIO TAPE [{zone}]: Applied @ {tension}% Tension | Stability: +{stability:F1}% | Injury Risk: -{injuryMitigation:F0}%";

            return new KinesioTapeConfiguration
            {
                targetZone = zone,
                tensionStretchPercentage = tension,
                tapeVibrantColor = color,
                neuromuscularStabilityBonusPct = stability,
                injuryRiskMitigationPct = injuryMitigation,
                tapingMedicalSummary = summary
            };
        }
    }
}
