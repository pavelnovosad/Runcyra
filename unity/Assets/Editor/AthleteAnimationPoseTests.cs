using System.Reflection;
using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;

/// <summary>
/// Executes the biomechanical animator's Update through reflection and asserts
/// the skeleton actually moves into the documented poses — the headless
/// equivalent of watching the athlete in the editor. (Time.deltaTime is 0 in
/// EditMode, so these cover the absolute pose paths: blocks, hurdle clearance,
/// jump phases and post-race reactions.) Rotations are compared as quaternions
/// because Euler readback flips representation beyond ±90°.
/// </summary>
public class AthleteAnimationPoseTests
{
    private Transform _runner;
    private AthleteProceduralAnimation _anim;

    private static readonly MethodInfo _update = typeof(AthleteProceduralAnimation)
        .GetMethod("Update", BindingFlags.Instance | BindingFlags.NonPublic);
    private static readonly MethodInfo _start = typeof(AthleteProceduralAnimation)
        .GetMethod("Start", BindingFlags.Instance | BindingFlags.NonPublic);

    [SetUp]
    public void SetUp()
    {
        // Build a bare rig: the wardrobe selection is static, so without this
        // a fixture inherits whatever kit an earlier test chose.
        AthleteRigBuilder.ResetAppearanceState();
        _runner = new GameObject("PoseTestRunner").transform;
        _anim = AthleteRigBuilder.Build(_runner);
        _start.Invoke(_anim, null);   // captures the rest pose like play mode would
    }

    [TearDown]
    public void TearDown()
    {
        if (_runner != null)
        {
            Object.DestroyImmediate(_runner.gameObject);
        }
    }

    private void Tick() => _update.Invoke(_anim, null);

    private static void AssertPose(Transform bone, Vector3 expectedEuler, float toleranceDeg, string message)
    {
        var angle = Quaternion.Angle(bone.localRotation, Quaternion.Euler(expectedEuler));
        Assert.LessOrEqual(angle, toleranceDeg, $"{message} (off by {angle:0.0}°)");
    }

    [Test]
    public void Blinking_NeverInflatesEyesBeyondAuthoredSize()
    {
        var authored = _anim.eyeL.localScale;

        // Tick repeatedly — the first EditMode tick schedules a blink (timer
        // starts at 0), so both blink and open states get exercised.
        for (var i = 0; i < 5; i++)
        {
            Tick();
            Assert.LessOrEqual(_anim.eyeL.localScale.x, authored.x + 1e-4f,
                "blink must squash the authored eye scale, not replace it with a metre-sized absolute");
            Assert.LessOrEqual(_anim.eyeR.localScale.x, authored.x + 1e-4f,
                "right eye too");
        }
    }

    [Test]
    public void BlocksPose_CrouchesHipsAndLeansTorso()
    {
        _anim.inBlocks = true;
        _anim.blockSetBlend = 1f;
        Tick();

        // Assert the SHAPE of a set position, not the joint angles that happen to
        // produce it. Pinning the angles made this test a snapshot: it passed on a
        // pose that had the athlete standing almost upright with their hands by
        // their knees, and it would have failed on any correction.
        Assert.Less(_anim.hip.localPosition.y, -0.2f, "hips drop into the crouch");

        float hips = _anim.hip.position.y;
        float shoulders = _anim.chest.position.y;
        Assert.Less(shoulders, hips,
            $"in set the hips are the highest point: hips {hips:F2}, shoulders {shoulders:F2}");

        // Hands on the track, carrying the upper body — well below the shoulders.
        float handDrop = shoulders - _anim.handL.position.y;
        Assert.Greater(handDrop, 0.35f,
            $"the hands reach down to the line; they are only {handDrop:F2} m below the shoulders");

        // The back slopes down from the hips toward the shoulders.
        var spine = (_anim.chest.position - _anim.torso.position).normalized;
        float spinePitch = Mathf.Asin(Mathf.Clamp(spine.y, -1f, 1f)) * Mathf.Rad2Deg;
        Assert.That(spinePitch, Is.InRange(-30f, 2f),
            $"the back is close to horizontal in set; measured {spinePitch:F0}°");

        // Front knee near a right angle, rear leg more open behind it.
        float kneeL = Vector3.Angle(_anim.thighL.position - _anim.shinL.position,
                                    _anim.footL.position - _anim.shinL.position);
        float kneeR = Vector3.Angle(_anim.thighR.position - _anim.shinR.position,
                                    _anim.footR.position - _anim.shinR.position);
        Assert.That(kneeL, Is.InRange(80f, 105f), $"front knee is {kneeL:F0}°");
        Assert.That(kneeR, Is.InRange(110f, 145f), $"rear knee is {kneeR:F0}°");
        Assert.Greater(kneeR, kneeL, "the rear leg is the more extended of the two");
    }

    [Test]
    public void CelebrationPose_RaisesArmsOverhead()
    {
        _anim.inBlocks = false;
        _anim.SetSpeed(0f);
        _anim.SetPostRaceReaction(PostRaceReaction.Celebration);
        Tick();

        AssertPose(_anim.upperArmL, new Vector3(-152f, 0f, 32f), 3f, "left arm thrown overhead");
        AssertPose(_anim.upperArmR, new Vector3(-152f, 0f, -32f), 3f, "right arm thrown overhead");
        AssertPose(_anim.head, new Vector3(9f, 0f, 0f), 2f, "head tips back");
    }

    [Test]
    public void ExhaustionPose_BendsDoubleWithHandsTowardKnees()
    {
        _anim.SetSpeed(0f);
        _anim.SetPostRaceReaction(PostRaceReaction.Exhaustion);
        Tick();

        AssertPose(_anim.torso, new Vector3(-55f, 0f, 0f), 5f, "torso folds toward horizontal");
        AssertPose(_anim.upperArmL, new Vector3(58f, 0f, 10f), 3f, "arms brace toward the knees");
        Assert.Less(_anim.hip.localPosition.y, -0.02f, "weight sinks");
    }

    [Test]
    public void ReturningToBlocks_ClearsPostRaceReaction()
    {
        _anim.SetPostRaceReaction(PostRaceReaction.Disappointment);
        _anim.inBlocks = true;
        Tick();

        Assert.AreEqual(PostRaceReaction.None, _anim.postRaceReaction,
            "lining up for the next race resets the body language");
    }

    [Test]
    public void HurdleClearance_LeadLegDrivesOverTheBarrier()
    {
        _anim.inBlocks = false;
        _anim.isClearingHurdle = true;
        _anim.hurdleClearancePhase = 0.5f;
        Tick();

        AssertPose(_anim.thighL, new Vector3(85f, 0f, 0f), 3f, "lead thigh at peak hip flexion over the bar");
        AssertPose(_anim.torso, new Vector3(-38f, 0f, 0f), 3f, "chest compresses over the lead thigh");
    }

    [Test]
    public void JumpFlightPose_SpreadsArmsForTheHang()
    {
        _anim.inBlocks = false;
        _anim.jumpFlightPose = true;
        Tick();

        AssertPose(_anim.upperArmL, new Vector3(-60f, -80f, 0f), 3f, "left arm sweeps wide");
        AssertPose(_anim.upperArmR, new Vector3(-60f, 80f, 0f), 3f, "right arm sweeps wide");
        AssertPose(_anim.torso, new Vector3(8f, 0f, 0f), 2f, "torso arches to extend the parabola");
    }

    [Test]
    public void TheRunningGaitKeepsEveryJointInsideItsRange()
    {
        // Measured on the segments, not on the euler angles.
        //
        // A bone's local X is not the angle the joint is at: the rig's rest
        // orientation sits in between, so the thigh's euler reaches -38 while the
        // leg itself trails 31 degrees behind the hip. Checking the euler against
        // an anatomical bound compares two different quantities and fails or
        // passes for reasons that have nothing to do with the athlete — the same
        // mistake as reading arm splay off an angle that also carries the swing.
        _anim.inBlocks = false;
        _anim.finishLineDip = false;
        _anim.fixedDeltaTimeOverride = 1f / 120f;

        foreach (float speed in new[] { 1.4f, 3.2f, 5.5f, 7.5f, 9.5f, 11.2f, 12.5f })
        {
            _anim.SetSpeed(speed);
            for (var i = 0; i < 40; i++) Tick();   // settle the smoothing

            for (var i = 0; i < 120; i++)
            {
                Tick();

                // Knees and elbows: the angle between the two segments they join.
                // Zero is straight; a body does not go past it the other way.
                AssertFlexion(speed, "left knee", _anim.thighL, _anim.shinL, _anim.footL, -6f, 155f);
                AssertFlexion(speed, "right knee", _anim.thighR, _anim.shinR, _anim.footR, -6f, 155f);
                AssertFlexion(speed, "left elbow", _anim.upperArmL, _anim.foreArmL, _anim.handL, -12f, 155f);
                AssertFlexion(speed, "right elbow", _anim.upperArmR, _anim.foreArmR, _anim.handR, -12f, 155f);

                // Hips: how far the thigh swings in front of and behind the pelvis.
                AssertSwing(speed, "left hip", _anim.hip, _anim.thighL, _anim.shinL, -40f, 130f);
                AssertSwing(speed, "right hip", _anim.hip, _anim.thighR, _anim.shinR, -40f, 130f);
            }
        }
    }

    /// <summary>Flexion at the joint between two segments: 0 straight, positive bent.</summary>
    private static void AssertFlexion(float speed, string joint, Transform upper,
                                      Transform mid, Transform lower, float low, float high)
    {
        if (upper == null || mid == null || lower == null) return;
        var a = mid.position - upper.position;
        var b = lower.position - mid.position;
        if (a.sqrMagnitude < 1e-8f || b.sqrMagnitude < 1e-8f) return;

        float flexion = Vector3.Angle(a, b);
        Assert.That(flexion, Is.InRange(low, high),
            $"at {speed:0.0} m/s the {joint} is at {flexion:0.0}° of flexion, outside " +
            $"{low:0}..{high:0} — a joint bending a way it does not bend");
    }

    /// <summary>How far a limb swings in front of (+) or behind (-) its root.</summary>
    private static void AssertSwing(float speed, string joint, Transform root,
                                    Transform upper, Transform lower, float low, float high)
    {
        if (root == null || upper == null || lower == null) return;
        var dir = lower.position - upper.position;
        if (dir.sqrMagnitude < 1e-8f) return;

        var local = root.InverseTransformDirection(dir.normalized);
        float swing = -Mathf.Atan2(local.z, -local.y) * Mathf.Rad2Deg;
        Assert.That(swing, Is.InRange(low, high),
            $"at {speed:0.0} m/s the {joint} swings to {swing:0.0}°, outside {low:0}..{high:0}");
    }

    [Test]
    public void GaitAtZeroSpeed_RunsWithoutErrorsAndStaysNeutral()
    {
        _anim.inBlocks = false;
        _anim.SetSpeed(0f);
        Assert.DoesNotThrow(Tick, "the full gait path must run headless without a scene");
        AssertPose(_anim.thighL, Vector3.zero, 3f, "standing athlete keeps legs under the body");
    }

    [Test]
    public void FullRacePoseSequence_NeverThrows()
    {
        // Walk the animator through a complete race's worth of states.
        _anim.inBlocks = true;
        Assert.DoesNotThrow(Tick);

        _anim.inBlocks = false;
        _anim.SetSpeed(11.5f);
        _anim.SetFatigue(0.4f);
        _anim.curveLean = 6f;
        Assert.DoesNotThrow(Tick);

        _anim.isClearingHurdle = true;
        _anim.hurdleClearancePhase = 0.8f;
        Assert.DoesNotThrow(Tick);
        _anim.isClearingHurdle = false;

        _anim.finishLineDip = true;
        _anim.SetFatigue(0.95f);
        Assert.DoesNotThrow(Tick);

        _anim.finishLineDip = false;
        _anim.SetSpeed(0f);
        _anim.SetPostRaceReaction(PostRaceReaction.Relief);
        Assert.DoesNotThrow(Tick);
    }
}
