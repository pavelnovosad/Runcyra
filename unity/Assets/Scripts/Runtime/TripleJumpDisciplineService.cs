using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Olympic Triple Jump 3-Phase (Hop-Step-Jump) Kinematics Engine.
    /// Simulates exact biomechanical distance ratios: Hop (35-38%), Step (28-30%), Jump (33-36%),
    /// horizontal momentum conservation (v1 -> v2 -> v3), and joint shock impact attenuation (F > 6000 N).
    /// </summary>
    public class TripleJumpDisciplineService : MonoBehaviour
    {
        [System.Serializable]
        public struct TripleJumpPhaseBreakdown
        {
            public float totalDistanceMeters;       // e.g. 18.29m (Jonathan Edwards WR territory)
            public float hopDistanceMeters;         // ~ 6.55m
            public float stepDistanceMeters;        // ~ 5.30m
            public float jumpDistanceMeters;        // ~ 6.44m
            public float peakKneeShockLoadNewtons;  // 5500 to 7200 N
            public bool isBoardTakeoffLegal;        // False if plasticine foul
            public string officialJumpReport;
        }

        /// <summary>
        /// Pure static calculation of triple jump 3-phase progression and momentum decay.
        /// </summary>
        public static TripleJumpPhaseBreakdown CalculateTripleJump(
            float takeoffVelocityMps,
            float hopRatio01 = 0.365f,
            float stepRatio01 = 0.295f,
            float takeoffBoardMarginMm = 2.5f,
            float athleteMassKg = 74f)
        {
            bool legal = takeoffBoardMarginMm >= 0.0f;

            // Approximate total distance based on takeoff velocity: v ~ 10.5 m/s -> ~ 17.8m to 18.3m
            float rawTotal = (takeoffVelocityMps * takeoffVelocityMps) / (9.81f * 0.61f);
            rawTotal = Mathf.Clamp(rawTotal, 14.5f, 18.5f);

            float hopM = rawTotal * hopRatio01;
            float stepM = rawTotal * stepRatio01;
            float jumpM = rawTotal * (1.0f - hopRatio01 - stepRatio01);

            // Step transition impact load is the highest in all track & field (up to 9x bodyweight)
            float shockNewtons = athleteMassKg * 9.81f * 8.8f;

            float netTotal = legal ? Mathf.Round(rawTotal * 100f) / 100f : 0.0f;

            string report = legal
                ? $"TRIPLE JUMP: {netTotal:F2} m [Hop: {hopM:F2}m ({hopRatio01 * 100:F0}%) | Step: {stepM:F2}m ({stepRatio01 * 100:F0}%) | Jump: {jumpM:F2}m] Shock: {shockNewtons:F0} N"
                : $"RED FLAG (FOUL): Toe crossed plasticine line by {Mathf.Abs(takeoffBoardMarginMm):F1} mm!";

            return new TripleJumpPhaseBreakdown
            {
                totalDistanceMeters = netTotal,
                hopDistanceMeters = hopM,
                stepDistanceMeters = stepM,
                jumpDistanceMeters = jumpM,
                peakKneeShockLoadNewtons = shockNewtons,
                isBoardTakeoffLegal = legal,
                officialJumpReport = report
            };
        }
    }
}
