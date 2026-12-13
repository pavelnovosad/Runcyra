using System;
using UnityEngine;

namespace RunCyra.Disciplines
{
    public enum LongJumpFlightStyle
    {
        SailTechnique,     // Beginner upright forward glide
        HangTechnique,     // Arching torso extension with trailing arms
        HitchKickTechnique // 2.5 or 3.5 continuous running strides in mid-air (elite style)
    }

    /// <summary>
    /// Biomechanical Long Jump & Triple Jump Simulator.
    /// Simulates takeoff impulse conversion, angular momentum conservation,
    /// in-flight hitch-kick rotation control, and landing pit foot extension.
    /// </summary>
    [Serializable]
    public class LongJumpBiomechanicsSimulator
    {
        [Header("Athlete Parameters")]
        public float athleteMassKg = 78.0f;
        public float athleteHeightMeters = 1.86f;
        public LongJumpFlightStyle flightStyle = LongJumpFlightStyle.HitchKickTechnique;

        [Header("Approach & Takeoff Dynamics")]
        public float approachRunSpeedMps = 10.65f;   // Elite approach speed (10.2 - 11.1 m/s)
        public float boardTakeoffAngleDeg = 21.5f;   // Optimal takeoff projection angle (19° - 23°)
        public float verticalTakeoffVelocityMps = 3.65f;
        public float boardFoulMarginCm = -2.4f;      // Negative = legal behind board, Positive = red foul

        [Header("Flight & Landing Output")]
        public float flightDistanceMeters = 0.0f;
        public float effectiveLandingMarkMeters = 0.0f;
        public float inAirRotationControl01 = 0.92f;
        public bool isFoulJump = false;

        private const float Gravity = 9.80665f;

        /// <summary>
        /// Simulates long jump flight trajectory and computes official measured mark.
        /// </summary>
        /// <param name="runwaySpeedMps">Speed at the 1st takeoff step</param>
        /// <param name="boardAccuracyOffsetCm">Distance relative to takeoff line (cm)</param>
        /// <param name="plantImpulseForceNewtons">Vertical impulse force at plant (N)</param>
        /// <param name="landingExtension01">Timing of legs shooting forward into the sand (0.0 to 1.0)</param>
        public float SimulateJump(float runwaySpeedMps, float boardAccuracyOffsetCm, float plantImpulseForceNewtons, float landingExtension01)
        {
            approachRunSpeedMps = runwaySpeedMps;
            boardFoulMarginCm = boardAccuracyOffsetCm;
            isFoulJump = boardFoulMarginCm > 0.0f;

            // 1. Takeoff Vertical Velocity from Plant Impulse: vy = Impulse / mass
            float contactTimeSec = 0.125f; // ~125ms takeoff foot contact
            float netVerticalImpulse = (plantImpulseForceNewtons - (athleteMassKg * Gravity)) * contactTimeSec;
            verticalTakeoffVelocityMps = Mathf.Clamp(netVerticalImpulse / athleteMassKg, 2.8f, 4.4f);

            // Horizontal velocity loss at plant (~8-12% velocity converted to vertical)
            float horizontalVelocity = runwaySpeedMps * 0.90f;

            // Initial center of mass height at takeoff (~1.25m)
            float h0 = 1.25f;

            // 2. Flight Duration in Air: t_flight from ballistic trajectory
            // y(t) = h0 + vy*t - 0.5*g*t^2 = 0.45m (landing COM height)
            float h_land = 0.45f;
            float disc = Mathf.Pow(verticalTakeoffVelocityMps, 2.0f) + (2.0f * Gravity * (h0 - h_land));
            float flightTimeSec = (verticalTakeoffVelocityMps + Mathf.Sqrt(disc)) / Gravity;

            // 3. Center of Mass Flight Distance
            float comDistance = horizontalVelocity * flightTimeSec;

            // 4. In-Flight Style Angular Momentum Compensation
            // Forward somersault torque at takeoff must be neutralized by hitch-kick or hang
            float styleEfficiency = 0.85f;
            switch (flightStyle)
            {
                case LongJumpFlightStyle.SailTechnique:
                    styleEfficiency = 0.82f;
                    break;
                case LongJumpFlightStyle.HangTechnique:
                    styleEfficiency = 0.91f;
                    break;
                case LongJumpFlightStyle.HitchKickTechnique:
                    styleEfficiency = 0.98f;
                    break;
            }

            // 5. Landing Extension (Legs forward reach delta into sand pit, +0.45m to +0.85m)
            float landingReachBonusMeters = Mathf.Lerp(0.40f, 0.85f, Mathf.Clamp01(landingExtension01)) * styleEfficiency;

            // Total distance from board takeoff line
            flightDistanceMeters = comDistance + landingReachBonusMeters;

            // Deduct wasted distance if athlete took off before the board
            float boardWasteMeters = isFoulJump ? 0.0f : Mathf.Abs(Mathf.Min(0.0f, boardFoulMarginCm / 100.0f));
            effectiveLandingMarkMeters = isFoulJump ? 0.0f : (flightDistanceMeters - boardWasteMeters);

            return effectiveLandingMarkMeters;
        }
    }
}
