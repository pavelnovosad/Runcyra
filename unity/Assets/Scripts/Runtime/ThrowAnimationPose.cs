using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Deterministic pose maths for a throwing action, parameterised by a single phase value
    /// 0 → 1: wind-up (coil back) → drive (explosive uncoil) → release → follow-through. Returns
    /// joint angles the <c>AthleteThrowAnimator</c> applies to the rig. Kept separate from the
    /// animator so the motion curve is unit-testable without a scene.
    /// </summary>
    public static class ThrowAnimationPose
    {
        public enum Style { Overarm, ShotPutt, DiscusSling }

        /// <summary>Phase at which the implement leaves the hand.</summary>
        public const float ReleasePhase = 0.62f;

        public struct Pose
        {
            public float shoulderPitchDeg; // throwing-arm elevation: negative = drawn back/up, positive = driven forward
            public float elbowFlexDeg;     // 0 = straight, larger = bent
            public float torsoTwistDeg;    // coil away from the throw direction (positive), uncoils through the drive
            public float torsoLeanDeg;     // negative = leaning back (load), positive = driving forward over the front leg
            public bool released;          // implement has left the hand
        }

        /// <summary>Evaluates the throwing pose at phase <paramref name="t01"/> for a given style.</summary>
        public static Pose Evaluate(float t01, Style style = Style.Overarm)
        {
            float t = Mathf.Clamp01(t01);

            // Style scales how much the torso coils (the discus is almost pure rotation).
            float coilScale = style switch
            {
                Style.DiscusSling => 1.5f,
                Style.ShotPutt => 0.7f,
                _ => 1.0f,
            };

            float windUpEnd = 0.35f;
            float maxCoil = 70f * coilScale;

            float torsoTwist, torsoLean, shoulderPitch, elbowFlex;

            if (t <= windUpEnd)
            {
                // Coil away and load back.
                float k = Mathf.SmoothStep(0f, 1f, t / windUpEnd);
                torsoTwist = Mathf.Lerp(0f, maxCoil, k);
                torsoLean = Mathf.Lerp(0f, -18f, k);
                shoulderPitch = Mathf.Lerp(0f, -120f, k); // arm drawn back/up
                elbowFlex = Mathf.Lerp(10f, 60f, k);
            }
            else
            {
                // Drive and follow-through: uncoil explosively, swing the arm through.
                float k = Mathf.SmoothStep(0f, 1f, (t - windUpEnd) / (1f - windUpEnd));
                torsoTwist = Mathf.Lerp(maxCoil, -25f, k);  // uncoils past neutral
                torsoLean = Mathf.Lerp(-18f, 22f, k);       // drives forward
                shoulderPitch = Mathf.Lerp(-120f, 55f, k);  // arm whips forward
                elbowFlex = Mathf.Lerp(60f, 5f, k);         // extends at release
            }

            return new Pose
            {
                shoulderPitchDeg = shoulderPitch,
                elbowFlexDeg = elbowFlex,
                torsoTwistDeg = torsoTwist,
                torsoLeanDeg = torsoLean,
                released = t >= ReleasePhase,
            };
        }
    }
}
