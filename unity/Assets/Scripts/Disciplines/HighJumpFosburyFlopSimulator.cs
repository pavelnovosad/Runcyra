using System;
using UnityEngine;

namespace RunCyra.Disciplines
{
    public enum HighJumpPhase
    {
        StraightApproach, // First 4-5 linear strides to build speed (7.2 - 8.2 m/s)
        JCurveTransition, // Inward curve running, establishing centripetal lean (~20° - 25°)
        PenultimatePlant, // Lowering COM, explosive plant step
        VerticalTakeoff,  // Knee drive, double arm swing, upward projection
        FosburyArchOver,  // Head and shoulders drop, hips arch above bar (COM passes below bar)
        BarClearanceKick, // Hips pass bar, rapid knee extension/kick to clear calves
        MatLanding        // Upper back impact on landing foam mat
    }

    /// <summary>
    /// Biomechanical Fosbury Flop High Jump Simulator.
    /// Simulates J-curve approach centripetal acceleration, takeoff vertical impulse conversion,
    /// and segmental body arching (enabling center of mass to pass beneath the crossbar).
    /// </summary>
    [Serializable]
    public class HighJumpFosburyFlopSimulator
    {
        [Header("Jumper Anthropometry")]
        public float jumperMassKg = 74.0f;
        public float jumperHeightMeters = 1.95f;
        public float standingComHeightMeters = 1.12f; // ~57% of height

        [Header("J-Curve Approach Dynamics")]
        public float approachSpeedMps = 7.85f;
        public float jCurveRadiusMeters = 7.50f;
        public float centripetalInwardLeanDeg = 22.0f;

        [Header("Takeoff & Clearance Parameters")]
        public float verticalTakeoffVelocityMps = 4.65f;
        public float targetBarHeightMeters = 2.40f;
        public float hipArchEfficiency01 = 0.94f; // Elite arching can lower COM relative to bar by 4-6cm
        public bool isBarCleared = false;

        private const float Gravity = 9.80665f;

        /// <summary>
        /// Simulates complete Fosbury Flop jump and returns maximum cleared bar height.
        /// </summary>
        /// <param name="curveSpeedMps">Speed entering the J-curve</param>
        /// <param name="plantImpulseNewtons">Vertical foot plant force</param>
        /// <param name="archFlexibility01">Hip extension arching quality (0.0 to 1.0)</param>
        public float SimulateHighJump(float curveSpeedMps, float plantImpulseNewtons, float archFlexibility01)
        {
            approachSpeedMps = curveSpeedMps;

            // 1. Centripetal Inward Lean: theta = arctan( v^2 / (g * R) )
            float vSq = Mathf.Pow(curveSpeedMps, 2.0f);
            centripetalInwardLeanDeg = Mathf.Atan(vSq / (Gravity * jCurveRadiusMeters)) * Mathf.Rad2Deg;

            // 2. Vertical Takeoff Velocity Conversion from Plant Step (converting inward lean kinetic energy)
            float contactTimeSec = 0.145f;
            float netVerticalImpulse = (plantImpulseNewtons - (jumperMassKg * Gravity)) * contactTimeSec;
            verticalTakeoffVelocityMps = Mathf.Clamp(netVerticalImpulse / jumperMassKg, 3.6f, 4.95f);

            // Initial center of mass height at plant (~1.20m)
            float h_takeoff_com = standingComHeightMeters + 0.08f;

            // 3. Peak Center of Mass Height (Apex): h_apex = h_takeoff + (vy^2 / 2g)
            float comApexHeightMeters = h_takeoff_com + (Mathf.Pow(verticalTakeoffVelocityMps, 2.0f) / (2.0f * Gravity));

            // 4. Fosbury Flop Arching Advantage:
            // Elite jumpers can drape their head, shoulders, and legs on opposite sides of the bar,
            // placing their Center of Mass up to 5-8cm BELOW the physical crossbar!
            float fosburyArchAdvantageMeters = Mathf.Lerp(0.01f, 0.075f, Mathf.Clamp01(archFlexibility01));

            // Effective maximum clearable crossbar height
            float maxClearedBarHeight = comApexHeightMeters + fosburyArchAdvantageMeters;

            isBarCleared = maxClearedBarHeight >= targetBarHeightMeters;

            return maxClearedBarHeight;
        }
    }
}
