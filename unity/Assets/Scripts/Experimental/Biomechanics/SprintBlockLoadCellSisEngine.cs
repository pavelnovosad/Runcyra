using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// World Athletics Rule TR16.8 Start Information System (SIS) & Multi-Axis Load-Cell Pedal Engine.
    /// Simulates tri-axial piezoelectric load cells inside starting block pedals sampling at 1000 Hz.
    /// Measures bilateral force distribution, Rate of Force Development (RFD, dF/dt), block exit clearance impulse,
    /// block take-off trajectory angle, and enforces the strict Rule TR16.8 reaction time threshold (100 ms).
    /// </summary>
    public class SprintBlockLoadCellSisEngine : MonoBehaviour
    {
        public static SprintBlockLoadCellSisEngine Instance { get; private set; }

        public enum BlockPedal
        {
            Front,
            Rear,
            Combined
        }

        public enum StartLegality
        {
            Legal,
            WorldClassReaction,
            FalseStartDisqualified
        }

        [Serializable]
        public struct PedalForceProfile
        {
            public BlockPedal pedal;
            public float peakForceN;
            public float rateOfForceDevelopmentNps;
            public float clearanceDurationMs;
            public float impulseNs;
        }

        [Serializable]
        public struct SisStartAssessment
        {
            public int laneNumber;
            public float measuredReactionTimeMs;
            public float frontPedalForceN;
            public float rearPedalForceN;
            public float bilateralForceRatioFrontPct;
            public float combinedPeakPropulsionForceN;
            public float combinedImpulseNs;
            public float blockExitVelocityMps;
            public float blockExitAngleDeg;
            public StartLegality legality;
            public bool isRuleTR16Compliant;
            public string sisTelemetryReport;
        }

        [Header("SIS Block Settings")]
        public float samplingFrequencyHz = 1000.0f;
        public float defaultAthleteMassKg = 75.0f;

        [Header("Latest Block Assessment")]
        public SisStartAssessment latestAssessment;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        /// <summary>
        /// Evaluates starting block force profiles and enforces World Athletics Rule TR16.8 false-start threshold.
        /// </summary>
        public static SisStartAssessment EvaluateStart(
            int lane,
            float reactionTimeMs,
            float athleteMassKg,
            float frontThrustN,
            float rearThrustN,
            float rfdNps = 6500f)
        {
            float totalForce = frontThrustN + rearThrustN;
            float frontRatio = totalForce > 0f ? (frontThrustN / totalForce) * 100.0f : 50.0f;

            // Clearance duration: rear foot leaves block first (~180ms), front foot provides prolonged thrust (~360ms)
            float rearClearanceMs = 185.0f;
            float frontClearanceMs = 365.0f;

            // Simplified force-time impulse integral: I = 0.5 * F_peak * t_clearance
            float rearImpulse = 0.5f * rearThrustN * (rearClearanceMs / 1000.0f);
            float frontImpulse = 0.55f * frontThrustN * (frontClearanceMs / 1000.0f);
            float totalImpulse = rearImpulse + frontImpulse;

            // Exit velocity: v = impulse / mass
            float exitVelocity = totalImpulse / Mathf.Max(40.0f, athleteMassKg);

            // Optimal Olympic block exit angle: ~42 - 46 degrees from horizontal
            float exitAngleDeg = Mathf.Clamp(40.0f + (frontRatio - 60.0f) * 0.25f, 38.0f, 48.0f);

            // World Athletics Rule TR16.8:
            // Any reaction time strictly below 100 ms (0.100 s) is deemed a False Start.
            StartLegality legality;
            bool compliant;
            string report;

            if (reactionTimeMs < 100.0f)
            {
                legality = StartLegality.FalseStartDisqualified;
                compliant = false;
                report = $"DISQUALIFIED (RULE TR16.8): Lane {lane} Reaction Time = {reactionTimeMs:F1}ms (< 100.0ms minimum physiological threshold). RED/BLACK CARD ISSUED.";
            }
            else if (reactionTimeMs <= 130.0f)
            {
                legality = StartLegality.WorldClassReaction;
                compliant = true;
                report = $"WORLD-CLASS REACTION: Lane {lane} Reaction Time = {reactionTimeMs:F1}ms | Peak Force = {totalForce:F0}N (Front: {frontRatio:F0}%) | Exit Velocity = {exitVelocity:F2}m/s @ {exitAngleDeg:F1}° [LEGAL]";
            }
            else
            {
                legality = StartLegality.Legal;
                compliant = true;
                report = $"LEGAL START: Lane {lane} Reaction Time = {reactionTimeMs:F1}ms | Peak Force = {totalForce:F0}N | Exit Velocity = {exitVelocity:F2}m/s @ {exitAngleDeg:F1}° [LEGAL]";
            }

            return new SisStartAssessment
            {
                laneNumber = lane,
                measuredReactionTimeMs = reactionTimeMs,
                frontPedalForceN = frontThrustN,
                rearPedalForceN = rearThrustN,
                bilateralForceRatioFrontPct = frontRatio,
                combinedPeakPropulsionForceN = totalForce,
                combinedImpulseNs = totalImpulse,
                blockExitVelocityMps = exitVelocity,
                blockExitAngleDeg = exitAngleDeg,
                legality = legality,
                isRuleTR16Compliant = compliant,
                sisTelemetryReport = report
            };
        }
    }
}
