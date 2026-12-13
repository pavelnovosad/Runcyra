using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Ambient / warm-up / ceremony actions an athlete can perform outside of racing.
    /// </summary>
    public enum AthleteAction
    {
        None = 0,

        // ── Stretch & mobility ────────────────────────────────────────────
        QuadStretch,          // standing quad pull, heel to glute
        HamstringReach,       // forward fold reaching for the toes
        ForwardLunge,         // deep lunge with a gentle pulse
        SideLunge,            // lateral cossack-style lunge
        CalfStretch,          // wall-push calf stretch, rear leg straight
        TorsoTwistStretch,    // standing trunk rotations, arms out
        ShoulderCrossStretch, // arm across the chest, pressed by the other
        ArmCircles,           // straight arms sweeping circles

        // ── Track drills ──────────────────────────────────────────────────
        HighKnees,            // rapid alternating knee drive on the spot
        ButtKicks,            // rapid alternating heel flicks
        JumpingJacks,         // star jumps
        AirSquat,             // slow bodyweight squats
        AnkleHops,            // low stiff-ankle pogo hops
        ASkip,                // classic A-skip drill rhythm

        // ── Ambient life ──────────────────────────────────────────────────
        SitBench,             // seated rest with idle head movement
        DrinkBottle,          // raise a bottle and drink
        TowelWipe,            // wipe the brow with the forearm
        PhoneCheck,           // both hands up, head down at the screen
        LookAround,           // relaxed stand, scanning the surroundings
        CoachPoint,           // one hand on hip, other pointing downfield
        StopwatchCheck,       // studying a stopwatch on the raised wrist

        // ── Ceremony & crowd play ─────────────────────────────────────────
        Applaud,              // clapping in front of the chest
        WaveToCrowd,          // arm overhead waving
        BowThanks,            // bow forward in thanks
        AnthemHandOnHeart,    // still, hand on the heart
        FlexPose,             // double-biceps flex
        PointToSky,           // both arms straight up
        HighFiveReach,        // reach out for a high five
    }

    /// <summary>
    /// Deterministic pose maths for every <see cref="AthleteAction"/>, parameterised by a
    /// normalized cycle phase 0 → 1. Kept separate from the <c>AthleteActionAnimator</c> so each
    /// motion curve is unit-testable without a scene.
    ///
    /// <para>Joint conventions (render-probe verified on the skinned body): torso/head X − =
    /// forward bend; thigh X + = hip flexion (knee forward); <b>upperArm X + = swings forward</b>
    /// (negative sweeps behind the back — several legacy poses got this wrong); shin X − = knee
    /// flexion; foreArm X − = elbow flexion; upperArm Z is abduction, mirrored (+ left / − right);
    /// hip offset Y − = crouch. Every looping action evaluates to the same pose at phase 0
    /// and 1.</para>
    /// </summary>
    public static class AthleteActionPoseLibrary
    {
        /// <summary>Full-body target pose for one animation frame (localEulerAngles in degrees).</summary>
        public struct ActionPose
        {
            public Vector3 hipOffset;                                  // hip localPosition (rest = zero)
            public Vector3 hipEuler, torsoEuler, chestEuler, headEuler;
            public Vector3 thighL, thighR, shinL, shinR, footL, footR;
            public Vector3 upperArmL, upperArmR, foreArmL, foreArmR;
        }

        // ── Metadata ──────────────────────────────────────────────────────────────

        /// <summary>Seconds of one full cycle at the action's natural tempo.</summary>
        public static float Duration(AthleteAction action) => action switch
        {
            AthleteAction.QuadStretch => 5.0f,
            AthleteAction.HamstringReach => 5.5f,
            AthleteAction.ForwardLunge => 4.5f,
            AthleteAction.SideLunge => 5.0f,
            AthleteAction.CalfStretch => 5.5f,
            AthleteAction.TorsoTwistStretch => 4.0f,
            AthleteAction.ShoulderCrossStretch => 6.0f,
            AthleteAction.ArmCircles => 2.6f,
            AthleteAction.HighKnees => 0.72f,
            AthleteAction.ButtKicks => 0.66f,
            AthleteAction.JumpingJacks => 1.05f,
            AthleteAction.AirSquat => 2.4f,
            AthleteAction.AnkleHops => 0.52f,
            AthleteAction.ASkip => 0.92f,
            AthleteAction.SitBench => 6.5f,
            AthleteAction.DrinkBottle => 3.2f,
            AthleteAction.TowelWipe => 2.8f,
            AthleteAction.PhoneCheck => 8.0f,
            AthleteAction.LookAround => 7.0f,
            AthleteAction.CoachPoint => 4.2f,
            AthleteAction.StopwatchCheck => 5.0f,
            AthleteAction.Applaud => 0.62f,
            AthleteAction.WaveToCrowd => 1.6f,
            AthleteAction.BowThanks => 3.4f,
            AthleteAction.AnthemHandOnHeart => 8.0f,
            AthleteAction.FlexPose => 3.0f,
            AthleteAction.PointToSky => 2.6f,
            AthleteAction.HighFiveReach => 1.2f,
            _ => 1.0f,
        };

        /// <summary>
        /// True when the action only claims the upper body (torso, chest, head, arms) so the
        /// locomotion layer keeps driving legs and hip — e.g. waving while jogging a victory lap.
        /// </summary>
        public static bool IsUpperBodyOnly(AthleteAction action) => action switch
        {
            AthleteAction.TorsoTwistStretch => true,
            AthleteAction.ShoulderCrossStretch => true,
            AthleteAction.ArmCircles => true,
            AthleteAction.DrinkBottle => true,
            AthleteAction.TowelWipe => true,
            AthleteAction.PhoneCheck => true,
            AthleteAction.LookAround => true,
            AthleteAction.CoachPoint => true,
            AthleteAction.StopwatchCheck => true,
            AthleteAction.Applaud => true,
            AthleteAction.WaveToCrowd => true,
            AthleteAction.AnthemHandOnHeart => true,
            AthleteAction.FlexPose => true,
            AthleteAction.PointToSky => true,
            AthleteAction.HighFiveReach => true,
            _ => false,
        };

        /// <summary>True when the action naturally repeats (drills, stretches, ambient idles).</summary>
        public static bool IsLoopable(AthleteAction action) => action switch
        {
            AthleteAction.DrinkBottle => false,
            AthleteAction.TowelWipe => false,
            AthleteAction.BowThanks => false,
            AthleteAction.HighFiveReach => false,
            _ => action != AthleteAction.None,
        };

        // ── Cycle helpers (all loop-continuous: identical value at t = 0 and t = 1) ──
        private static float S(float t) => Mathf.Sin(t * Mathf.PI * 2f);          // −1…1, zero at ends
        private static float C(float t) => Mathf.Cos(t * Mathf.PI * 2f);          // 1 at both ends
        private static float P(float t) => Mathf.Sin(Mathf.Clamp01(t) * Mathf.PI); // 0→1→0 envelope
        private static float Bounce(float t) => Mathf.Abs(Mathf.Sin(t * Mathf.PI * 2f)); // 0 at ends

        // ── Evaluation ────────────────────────────────────────────────────────────

        /// <summary>Evaluates the pose for <paramref name="action"/> at cycle phase <paramref name="t01"/>.</summary>
        public static ActionPose Evaluate(AthleteAction action, float t01)
        {
            float t = Mathf.Clamp01(t01);
            var pose = Neutral();

            switch (action)
            {
                case AthleteAction.QuadStretch:
                {
                    // Balance on the left leg, right heel pulled to the glute by the right hand.
                    float wobble = S(t) * 2.2f;
                    pose.hipOffset = new Vector3(-0.03f, -0.02f, 0f);
                    pose.torsoEuler = new Vector3(-6f, 0f, wobble * 0.6f);
                    pose.thighR = new Vector3(-18f, 0f, -4f);
                    pose.shinR = new Vector3(-128f, 0f, 0f);
                    pose.footR = new Vector3(18f, 0f, 0f);
                    pose.shinL = new Vector3(-6f, 0f, 0f);
                    pose.upperArmR = new Vector3(-38f, 0f, -14f);  // reaches down-back to the heel
                    pose.foreArmR = new Vector3(-64f, 0f, 0f);
                    pose.upperArmL = new Vector3(20f, 0f, 42f + wobble); // counter-balance out wide
                    pose.foreArmL = new Vector3(-8f, 0f, 0f);
                    pose.headEuler = new Vector3(2f, wobble, 0f);
                    break;
                }
                case AthleteAction.HamstringReach:
                {
                    // Slow forward fold toward the toes and back up.
                    float k = P(t);
                    pose.torsoEuler = new Vector3(Mathf.Lerp(0f, -74f, k), 0f, 0f);
                    pose.headEuler = new Vector3(Mathf.Lerp(0f, -8f, k), 0f, 0f);
                    pose.hipOffset = new Vector3(0f, Mathf.Lerp(0f, -0.05f, k), Mathf.Lerp(0f, 0.05f, k));
                    pose.upperArmL = new Vector3(Mathf.Lerp(0f, 64f, k), 0f, 6f);
                    pose.upperArmR = new Vector3(Mathf.Lerp(0f, 64f, k), 0f, -6f);
                    pose.foreArmL = new Vector3(-8f, 0f, 0f);
                    pose.foreArmR = new Vector3(-8f, 0f, 0f);
                    pose.shinL = new Vector3(-4f, 0f, 0f);
                    pose.shinR = new Vector3(-4f, 0f, 0f);
                    break;
                }
                case AthleteAction.ForwardLunge:
                {
                    // Left leg forward, deep hold with a gentle vertical pulse.
                    float pulse = Bounce(t) * 0.045f;
                    pose.hipOffset = new Vector3(0f, -0.27f + pulse, 0f);
                    pose.torsoEuler = new Vector3(-4f, 0f, 0f);
                    pose.thighL = new Vector3(52f, 0f, 2f);
                    pose.shinL = new Vector3(-64f, 0f, 0f);
                    pose.footL = new Vector3(14f, 0f, 0f);
                    pose.thighR = new Vector3(-34f, 0f, -2f);
                    pose.shinR = new Vector3(-16f, 0f, 0f);
                    pose.footR = new Vector3(30f, 0f, 0f);
                    pose.upperArmL = new Vector3(26f, 0f, 8f);     // hands rested toward the front knee
                    pose.upperArmR = new Vector3(26f, 0f, -8f);
                    pose.foreArmL = new Vector3(-58f, 0f, 0f);
                    pose.foreArmR = new Vector3(-58f, 0f, 0f);
                    pose.headEuler = new Vector3(-4f, 0f, 0f);
                    break;
                }
                case AthleteAction.SideLunge:
                {
                    // Weight sunk over the bent left leg, right leg straight out to the side.
                    float k = 0.7f + P(t) * 0.3f;
                    pose.hipOffset = new Vector3(-0.10f * k, -0.24f * k, 0f);
                    pose.thighL = new Vector3(48f * k, 0f, 14f);
                    pose.shinL = new Vector3(-70f * k, 0f, 0f);
                    pose.thighR = new Vector3(4f, 0f, -34f);       // abducted straight leg
                    pose.shinR = new Vector3(-4f, 0f, 0f);
                    pose.torsoEuler = new Vector3(-14f, 0f, 6f);
                    pose.upperArmL = new Vector3(38f, 0f, 10f);
                    pose.upperArmR = new Vector3(38f, 0f, -10f);
                    pose.foreArmL = new Vector3(-42f, 0f, 0f);
                    pose.foreArmR = new Vector3(-42f, 0f, 0f);
                    break;
                }
                case AthleteAction.CalfStretch:
                {
                    // Push against an imaginary wall, left leg driven straight back.
                    float breathe = S(t) * 1.6f;
                    pose.torsoEuler = new Vector3(-24f + breathe * 0.4f, 0f, 0f);
                    pose.hipOffset = new Vector3(0f, -0.06f, 0.02f);
                    pose.thighL = new Vector3(-26f, 0f, 0f);
                    pose.shinL = new Vector3(-2f, 0f, 0f);
                    pose.footL = new Vector3(-8f, 0f, 0f);         // heel pressed down
                    pose.thighR = new Vector3(22f, 0f, 0f);
                    pose.shinR = new Vector3(-24f, 0f, 0f);
                    pose.upperArmL = new Vector3(78f, 0f, 8f);     // both palms on the wall
                    pose.upperArmR = new Vector3(78f, 0f, -8f);
                    pose.foreArmL = new Vector3(-10f, 0f, 0f);
                    pose.foreArmR = new Vector3(-10f, 0f, 0f);
                    pose.headEuler = new Vector3(6f, 0f, 0f);
                    break;
                }
                case AthleteAction.TorsoTwistStretch:
                {
                    // Standing trunk rotations, arms held out.
                    float twist = S(t) * 42f;
                    pose.torsoEuler = new Vector3(0f, twist, 0f);
                    pose.chestEuler = new Vector3(0f, twist * 0.35f, 0f);
                    pose.headEuler = new Vector3(0f, twist * 0.55f, 0f);
                    pose.upperArmL = new Vector3(-18f, 0f, 64f);
                    pose.upperArmR = new Vector3(-18f, 0f, -64f);
                    pose.foreArmL = new Vector3(-24f, 0f, 0f);
                    pose.foreArmR = new Vector3(-24f, 0f, 0f);
                    break;
                }
                case AthleteAction.ShoulderCrossStretch:
                {
                    // Right arm pulled across the chest by the left hand.
                    float press = 0.85f + P(t) * 0.15f;
                    pose.upperArmR = new Vector3(68f * press, -42f * press, -6f);
                    pose.foreArmR = new Vector3(-16f, 0f, 0f);
                    pose.upperArmL = new Vector3(52f, 0f, 4f);
                    pose.foreArmL = new Vector3(-84f, 0f, 0f);
                    pose.torsoEuler = new Vector3(-2f, -5f * press, 0f);
                    pose.headEuler = new Vector3(-3f, 6f, 0f);
                    break;
                }
                case AthleteAction.ArmCircles:
                {
                    // Straight arms sweeping circles out to the sides (mirrored directions).
                    // Full shoulder circles: a strong fore/aft swing with the arm rising
                    // from waist height to well above the shoulder line.
                    float swingX = S(t) * 72f;
                    float swingZ = 70f + C(t) * 38f;
                    pose.upperArmL = new Vector3(swingX, 0f, swingZ);
                    pose.upperArmR = new Vector3(-swingX, 0f, -swingZ);
                    pose.foreArmL = new Vector3(-6f, 0f, 0f);
                    pose.foreArmR = new Vector3(-6f, 0f, 0f);
                    pose.torsoEuler = new Vector3(-2f, 0f, 0f);
                    break;
                }
                case AthleteAction.HighKnees:
                {
                    // Fast alternating knee drive with pumping arms.
                    float l = S(t);
                    float lift = Bounce(t) * 0.035f;
                    pose.hipOffset = new Vector3(0f, lift, 0f);
                    pose.torsoEuler = new Vector3(-6f, 0f, 0f);
                    pose.thighL = new Vector3(Mathf.Max(0f, l) * 82f - Mathf.Max(0f, -l) * 12f, 0f, 0f);
                    pose.thighR = new Vector3(Mathf.Max(0f, -l) * 82f - Mathf.Max(0f, l) * 12f, 0f, 0f);
                    pose.shinL = new Vector3(-24f - Mathf.Max(0f, l) * 76f, 0f, 0f);
                    pose.shinR = new Vector3(-24f - Mathf.Max(0f, -l) * 76f, 0f, 0f);
                    pose.footL = new Vector3(Mathf.Max(0f, l) * 14f, 0f, 0f);
                    pose.footR = new Vector3(Mathf.Max(0f, -l) * 14f, 0f, 0f);
                    pose.upperArmL = new Vector3(-l * 44f, 0f, 6f);
                    pose.upperArmR = new Vector3(l * 44f, 0f, -6f);
                    pose.foreArmL = new Vector3(-88f, 0f, 0f);
                    pose.foreArmR = new Vector3(-88f, 0f, 0f);
                    break;
                }
                case AthleteAction.ButtKicks:
                {
                    // Rapid heel flicks to the glutes, thighs near vertical.
                    float l = S(t);
                    pose.hipOffset = new Vector3(0f, Bounce(t) * 0.02f, 0f);
                    pose.torsoEuler = new Vector3(-4f, 0f, 0f);
                    pose.thighL = new Vector3(Mathf.Max(0f, l) * 10f, 0f, 0f);
                    pose.thighR = new Vector3(Mathf.Max(0f, -l) * 10f, 0f, 0f);
                    pose.shinL = new Vector3(-16f - Mathf.Max(0f, l) * 116f, 0f, 0f);
                    pose.shinR = new Vector3(-16f - Mathf.Max(0f, -l) * 116f, 0f, 0f);
                    pose.upperArmL = new Vector3(-l * 30f, 0f, 6f);
                    pose.upperArmR = new Vector3(l * 30f, 0f, -6f);
                    pose.foreArmL = new Vector3(-84f, 0f, 0f);
                    pose.foreArmR = new Vector3(-84f, 0f, 0f);
                    break;
                }
                case AthleteAction.JumpingJacks:
                {
                    // Star jumps: legs abduct while the arms sweep from the sides to overhead.
                    float k = P(t);
                    float hop = Bounce(t) * 0.05f;
                    pose.hipOffset = new Vector3(0f, hop, 0f);
                    pose.thighL = new Vector3(2f, 0f, 26f * k);
                    pose.thighR = new Vector3(2f, 0f, -26f * k);
                    pose.shinL = new Vector3(-8f, 0f, 0f);
                    pose.shinR = new Vector3(-8f, 0f, 0f);
                    pose.upperArmL = new Vector3(-10f * k, 0f, Mathf.Lerp(6f, 160f, k));
                    pose.upperArmR = new Vector3(-10f * k, 0f, Mathf.Lerp(-6f, -160f, k));
                    pose.foreArmL = new Vector3(-8f, 0f, 0f);
                    pose.foreArmR = new Vector3(-8f, 0f, 0f);
                    pose.headEuler = new Vector3(2f * k, 0f, 0f);
                    break;
                }
                case AthleteAction.AirSquat:
                {
                    // Controlled bodyweight squat: sink, hold, rise.
                    float k = P(t);
                    pose.hipOffset = new Vector3(0f, -0.31f * k, 0.05f * k);
                    pose.torsoEuler = new Vector3(-22f * k, 0f, 0f);
                    pose.thighL = new Vector3(72f * k, 0f, 4f);
                    pose.thighR = new Vector3(72f * k, 0f, -4f);
                    pose.shinL = new Vector3(-82f * k, 0f, 0f);
                    pose.shinR = new Vector3(-82f * k, 0f, 0f);
                    pose.footL = new Vector3(10f * k, 0f, 0f);
                    pose.footR = new Vector3(10f * k, 0f, 0f);
                    pose.upperArmL = new Vector3(66f * k, 0f, 6f);  // arms raised forward as counter-weight
                    pose.upperArmR = new Vector3(66f * k, 0f, -6f);
                    pose.foreArmL = new Vector3(-10f, 0f, 0f);
                    pose.foreArmR = new Vector3(-10f, 0f, 0f);
                    pose.headEuler = new Vector3(8f * k, 0f, 0f);
                    break;
                }
                case AthleteAction.AnkleHops:
                {
                    // Low stiff-ankle pogo hops.
                    float hop = Bounce(t);
                    pose.hipOffset = new Vector3(0f, hop * 0.075f, 0f);
                    pose.thighL = new Vector3(6f * (1f - hop), 0f, 0f);
                    pose.thighR = new Vector3(6f * (1f - hop), 0f, 0f);
                    pose.shinL = new Vector3(-10f * (1f - hop), 0f, 0f);
                    pose.shinR = new Vector3(-10f * (1f - hop), 0f, 0f);
                    pose.footL = new Vector3(hop * 16f, 0f, 0f);
                    pose.footR = new Vector3(hop * 16f, 0f, 0f);
                    pose.upperArmL = new Vector3(8f, 0f, 10f);
                    pose.upperArmR = new Vector3(8f, 0f, -10f);
                    pose.foreArmL = new Vector3(-70f, 0f, 0f);
                    pose.foreArmR = new Vector3(-70f, 0f, 0f);
                    break;
                }
                case AthleteAction.ASkip:
                {
                    // A-skip: left knee punches up with a hop, then steps through.
                    float k = P(t);
                    float hop = Bounce(t) * 0.05f;
                    pose.hipOffset = new Vector3(0f, hop, 0f);
                    pose.torsoEuler = new Vector3(-5f, 0f, 0f);
                    pose.thighL = new Vector3(76f * k, 0f, 0f);
                    pose.shinL = new Vector3(-14f - 82f * k, 0f, 0f);
                    pose.footL = new Vector3(12f * k, 0f, 0f);
                    pose.thighR = new Vector3(-6f * k, 0f, 0f);
                    pose.shinR = new Vector3(-8f, 0f, 0f);
                    pose.upperArmL = new Vector3(-34f * k, 0f, 6f);
                    pose.upperArmR = new Vector3(42f * k, 0f, -6f);
                    pose.foreArmL = new Vector3(-86f, 0f, 0f);
                    pose.foreArmR = new Vector3(-86f, 0f, 0f);
                    break;
                }
                case AthleteAction.SitBench:
                {
                    // Seated rest: hips dropped to bench height, casual scanning.
                    float breathe = S(t) * 1.8f;
                    float glance = Mathf.Sin(t * Mathf.PI * 2f) * 16f;
                    pose.hipOffset = new Vector3(0f, -0.42f, 0.10f);
                    pose.torsoEuler = new Vector3(-7f + breathe * 0.4f, 0f, 0f);
                    pose.thighL = new Vector3(82f, 0f, 5f);
                    pose.thighR = new Vector3(82f, 0f, -5f);
                    pose.shinL = new Vector3(-78f, 0f, 0f);
                    pose.shinR = new Vector3(-78f, 0f, 0f);
                    pose.footL = new Vector3(6f, 0f, 0f);
                    pose.footR = new Vector3(6f, 0f, 0f);
                    pose.upperArmL = new Vector3(18f, 0f, 8f);     // hands rested on the thighs
                    pose.upperArmR = new Vector3(18f, 0f, -8f);
                    pose.foreArmL = new Vector3(-46f, 0f, 0f);
                    pose.foreArmR = new Vector3(-46f, 0f, 0f);
                    pose.headEuler = new Vector3(-2f, glance, 0f);
                    break;
                }
                case AthleteAction.DrinkBottle:
                {
                    // Raise a bottle to the mouth, tip the head back, lower it again.
                    float k = P(t);
                    pose.upperArmR = new Vector3(58f * k, 0f, -8f);
                    pose.foreArmR = new Vector3(-12f - 112f * k, 0f, 0f);
                    pose.headEuler = new Vector3(11f * k, 0f, 0f);
                    pose.torsoEuler = new Vector3(2f * k, 0f, 0f);
                    break;
                }
                case AthleteAction.TowelWipe:
                {
                    // Forearm wiped across the brow with a small sweep.
                    float k = P(t);
                    float sweep = S(t) * 14f;
                    pose.upperArmR = new Vector3(96f * k, sweep * k, -18f * k);
                    pose.foreArmR = new Vector3(-12f - 116f * k, 0f, 0f);
                    pose.headEuler = new Vector3(-6f * k, -sweep * 0.5f * k, 0f);
                    pose.torsoEuler = new Vector3(-3f * k, 0f, 0f);
                    break;
                }
                case AthleteAction.PhoneCheck:
                {
                    // Both hands cradling a phone, head dropped to the screen.
                    float shift = S(t) * 2.2f;
                    pose.upperArmL = new Vector3(24f, 8f, 6f);
                    pose.upperArmR = new Vector3(24f, -8f, -6f);
                    pose.foreArmL = new Vector3(-98f, 0f, 0f);
                    pose.foreArmR = new Vector3(-98f, 0f, 0f);
                    pose.headEuler = new Vector3(-27f, shift, 0f);
                    pose.torsoEuler = new Vector3(-5f, 0f, 0f);
                    break;
                }
                case AthleteAction.LookAround:
                {
                    // Relaxed stand, slowly scanning left and right.
                    float scan = S(t) * 48f;
                    pose.headEuler = new Vector3(2f, scan, 0f);
                    pose.torsoEuler = new Vector3(0f, scan * 0.22f, 0f);
                    pose.upperArmL = new Vector3(2f, 0f, 7f);
                    pose.upperArmR = new Vector3(2f, 0f, -7f);
                    pose.foreArmL = new Vector3(-14f, 0f, 0f);
                    pose.foreArmR = new Vector3(-14f, 0f, 0f);
                    break;
                }
                case AthleteAction.CoachPoint:
                {
                    // Left hand on the hip, right arm pointing downfield with a sweep.
                    float sweep = S(t) * 18f;
                    pose.upperArmR = new Vector3(82f, sweep, -6f);
                    pose.foreArmR = new Vector3(-6f, 0f, 0f);
                    pose.upperArmL = new Vector3(12f, 0f, 52f);
                    pose.foreArmL = new Vector3(-94f, 0f, 0f);
                    pose.headEuler = new Vector3(0f, sweep * 0.7f, 0f);
                    pose.torsoEuler = new Vector3(-2f, sweep * 0.3f, 0f);
                    break;
                }
                case AthleteAction.StopwatchCheck:
                {
                    // Studying a stopwatch held up on the left wrist.
                    float tap = Bounce(t) * 6f;
                    pose.upperArmL = new Vector3(38f, 12f, 6f);
                    pose.foreArmL = new Vector3(-116f, 0f, 0f);
                    pose.upperArmR = new Vector3(20f, -10f, -4f);
                    pose.foreArmR = new Vector3(-88f - tap, 0f, 0f); // right finger hovers over the button
                    pose.headEuler = new Vector3(-19f, 8f, 0f);
                    pose.torsoEuler = new Vector3(-4f, 0f, 0f);
                    break;
                }
                case AthleteAction.Applaud:
                {
                    // Clapping in front of the chest: forearms meet and part.
                    float clap = Bounce(t);
                    pose.upperArmL = new Vector3(64f, 0f, 16f - clap * 10f);
                    pose.upperArmR = new Vector3(64f, 0f, -16f + clap * 10f);
                    pose.foreArmL = new Vector3(-52f - clap * 22f, 0f, 0f);
                    pose.foreArmR = new Vector3(-52f - clap * 22f, 0f, 0f);
                    pose.headEuler = new Vector3(4f, 0f, 0f);
                    pose.torsoEuler = new Vector3(1f, 0f, 0f);
                    break;
                }
                case AthleteAction.WaveToCrowd:
                {
                    // Right arm overhead, hand sweeping side to side.
                    float wave = S(t) * 16f;
                    pose.upperArmR = new Vector3(-158f, 0f, -22f + wave);
                    pose.foreArmR = new Vector3(-18f, 0f, 0f);
                    pose.upperArmL = new Vector3(4f, 0f, 8f);
                    pose.foreArmL = new Vector3(-16f, 0f, 0f);
                    pose.headEuler = new Vector3(9f, wave * 0.4f, 0f);
                    pose.torsoEuler = new Vector3(3f, 0f, 0f);
                    break;
                }
                case AthleteAction.BowThanks:
                {
                    // Deep bow of thanks and back up.
                    float k = P(t);
                    pose.torsoEuler = new Vector3(-56f * k, 0f, 0f);
                    pose.headEuler = new Vector3(-16f * k, 0f, 0f);
                    pose.hipOffset = new Vector3(0f, -0.03f * k, 0.04f * k);
                    pose.upperArmL = new Vector3(14f * k, 0f, 6f);
                    pose.upperArmR = new Vector3(14f * k, 0f, -6f);
                    pose.foreArmL = new Vector3(-10f, 0f, 0f);
                    pose.foreArmR = new Vector3(-10f, 0f, 0f);
                    break;
                }
                case AthleteAction.AnthemHandOnHeart:
                {
                    // Still and proud, right hand over the heart, slow breathing.
                    float breathe = S(t) * 1.2f;
                    pose.upperArmR = new Vector3(32f, -34f, -10f);
                    pose.foreArmR = new Vector3(-108f, 22f, 0f);
                    pose.upperArmL = new Vector3(2f, 0f, 5f);
                    pose.foreArmL = new Vector3(-10f, 0f, 0f);
                    pose.headEuler = new Vector3(6f + breathe * 0.5f, 0f, 0f);
                    pose.torsoEuler = new Vector3(3f + breathe * 0.4f, 0f, 0f);
                    pose.chestEuler = new Vector3(breathe, 0f, 0f);
                    break;
                }
                case AthleteAction.FlexPose:
                {
                    // Double-biceps flex with a confident sway.
                    float sway = S(t) * 4f;
                    pose.upperArmL = new Vector3(-42f, 0f, 88f);
                    pose.upperArmR = new Vector3(-42f, 0f, -88f);
                    pose.foreArmL = new Vector3(-118f, 0f, 0f);
                    pose.foreArmR = new Vector3(-118f, 0f, 0f);
                    pose.torsoEuler = new Vector3(4f, sway, 0f);
                    pose.headEuler = new Vector3(7f, sway * 0.8f, 0f);
                    pose.chestEuler = new Vector3(3f, 0f, 0f);
                    break;
                }
                case AthleteAction.PointToSky:
                {
                    // Both arms straight up, chin lifted to the sky.
                    float reach = 1f - Bounce(t) * 0.05f;
                    pose.upperArmL = new Vector3(-164f * reach, 0f, 14f);
                    pose.upperArmR = new Vector3(-164f * reach, 0f, -14f);
                    pose.foreArmL = new Vector3(-6f, 0f, 0f);
                    pose.foreArmR = new Vector3(-6f, 0f, 0f);
                    pose.headEuler = new Vector3(24f, 0f, 0f);
                    pose.torsoEuler = new Vector3(6f, 0f, 0f);
                    break;
                }
                case AthleteAction.HighFiveReach:
                {
                    // Reach up and out for a high five, then withdraw.
                    float k = P(t);
                    pose.upperArmR = new Vector3(122f * k, -14f * k, -18f * k);
                    pose.foreArmR = new Vector3(-12f * (1f - k) - 6f * k, 0f, 0f);
                    pose.torsoEuler = new Vector3(-3f * k, -8f * k, 0f);
                    pose.headEuler = new Vector3(6f * k, -6f * k, 0f);
                    break;
                }
            }

            return pose;
        }

        /// <summary>Relaxed standing baseline matching the idle stance of the locomotion layer.</summary>
        private static ActionPose Neutral()
        {
            return new ActionPose
            {
                hipOffset = Vector3.zero,
                upperArmL = new Vector3(0f, 0f, 6f),
                upperArmR = new Vector3(0f, 0f, -6f),
                foreArmL = new Vector3(-12f, 0f, 0f),
                foreArmR = new Vector3(-12f, 0f, 0f),
            };
        }
    }
}
