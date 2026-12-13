using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Starting Block Piezoelectric Force Sensor Matrix & Microsecond Reaction Solver.
    /// Simulates official Olympic starting block force plates (Omega / Seiko SIS):
    /// Front/Rear pedal pressure distribution (65% : 35%), peak impulse force (800N to 1400N),
    /// and World Athletics TR16.8 microsecond false-start cutoff (< 0.100s).
    /// </summary>
    public class StartingBlockReactionSensorsMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct StartingBlockTelemetryResult
        {
            public float reactionTimeSeconds;     // e.g. 0.124s
            public float frontPedalForceNewtons;   // e.g. 820 N
            public float rearPedalForceNewtons;    // e.g. 480 N
            public float totalTakeoffImpulseNs;    // e.g. 340 N*s
            public bool isFalseStartDisqualification; // True if RT < 0.100s
            public string officialBlockTelemetryReport;
        }

        /// <summary>
        /// Pure static calculation of starting block sensor forces and reaction time legality.
        /// </summary>
        public static StartingBlockTelemetryResult ProcessBlockTakeoff(
            float rawReactionTimeSec,
            float athleteMassKg = 76.0f,
            float explosivePowerRating = 92.0f)
        {
            // False start limit is 0.100s (100ms)
            bool falseStart = rawReactionTimeSec < 0.100f;

            // Front pedal delivers ~65% of total thrust, rear delivers ~35%
            float totalPeakForce = (athleteMassKg * 9.81f * 1.5f) + (explosivePowerRating * 4.5f);
            float frontForce = totalPeakForce * 0.65f;
            float rearForce = totalPeakForce * 0.35f;

            // Block clearance impulse (~0.35s duration)
            float impulse = totalPeakForce * 0.34f;

            string report = falseStart
                ? $"RED CARD (FALSE START): Reaction time of {rawReactionTimeSec * 1000:F0} ms is below the 100 ms limit!"
                : $"LEGAL START: Reaction Time: {rawReactionTimeSec * 1000:F0} ms | Peak Force: {totalPeakForce:F0} N (Front: {frontForce:F0}N / Rear: {rearForce:F0}N)";

            return new StartingBlockTelemetryResult
            {
                reactionTimeSeconds = rawReactionTimeSec,
                frontPedalForceNewtons = frontForce,
                rearPedalForceNewtons = rearForce,
                totalTakeoffImpulseNs = impulse,
                isFalseStartDisqualification = falseStart,
                officialBlockTelemetryReport = report
            };
        }
    }
}
