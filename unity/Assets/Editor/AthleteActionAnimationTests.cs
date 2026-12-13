using System;
using System.Collections.Generic;
using System.Reflection;
using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;

/// <summary>
/// Covers the ambient/warm-up/ceremony animation layer: the
/// <see cref="AthleteActionPoseLibrary"/> pose maths (finite human-range angles, loop
/// continuity, mirrored symmetry, neutral one-shot entry), the
/// <see cref="AthleteActionAnimator"/> layering behaviour on a real built rig (fade in,
/// upper-body masking, fade out back to the locomotion layer), and the deterministic
/// warm-up routine planner.
/// </summary>
public class AthleteActionAnimationTests
{
    [SetUp]
    public void ResetRigAppearance()
    {
        // Build a bare rig: the wardrobe selection is static, so without
        // this a fixture inherits whatever kit an earlier test chose.
        RunCyra.Athlete.AthleteRigBuilder.ResetAppearanceState();
    }

    private static IEnumerable<AthleteAction> AllActions()
    {
        foreach (AthleteAction action in Enum.GetValues(typeof(AthleteAction)))
        {
            if (action != AthleteAction.None)
            {
                yield return action;
            }
        }
    }

    private static IEnumerable<Vector3> Channels(AthleteActionPoseLibrary.ActionPose p)
    {
        yield return p.hipEuler; yield return p.torsoEuler; yield return p.chestEuler; yield return p.headEuler;
        yield return p.thighL; yield return p.thighR; yield return p.shinL; yield return p.shinR;
        yield return p.footL; yield return p.footR;
        yield return p.upperArmL; yield return p.upperArmR; yield return p.foreArmL; yield return p.foreArmR;
    }

    // ── Pose library ──────────────────────────────────────────────────────────

    [Test]
    public void NoActionBendsAJointTheWrongWay()
    {
        // The 200-degree ceiling the range test uses is a sanity bound, not
        // anatomy: it passes a knee bent backwards through the shin and an elbow
        // folded the wrong way, both of which are visible instantly and neither
        // of which is anywhere near 200 degrees.
        //
        // Conventions on this rig, taken from the running gait and the block pose:
        // thigh +X is hip flexion, shin -X is knee flexion, foreArm -X is elbow
        // flexion. Shoulders are left out — they really do have that range.
        foreach (var action in AllActions())
        {
            for (var i = 0; i <= 20; i++)
            {
                var t = i / 20f;
                var pose = AthleteActionPoseLibrary.Evaluate(action, t);

                AssertJoint(action, t, "left knee", pose.shinL.x, -155f, 6f);
                AssertJoint(action, t, "right knee", pose.shinR.x, -155f, 6f);
                AssertJoint(action, t, "left elbow", pose.foreArmL.x, -155f, 12f);
                AssertJoint(action, t, "right elbow", pose.foreArmR.x, -155f, 12f);
                AssertJoint(action, t, "left hip", pose.thighL.x, -35f, 130f);
                AssertJoint(action, t, "right hip", pose.thighR.x, -35f, 130f);
                AssertJoint(action, t, "left ankle", pose.footL.x, -60f, 30f);
                AssertJoint(action, t, "right ankle", pose.footR.x, -60f, 30f);
            }
        }
    }

    private static void AssertJoint(AthleteAction action, float t, string joint,
                                    float angle, float low, float high)
    {
        Assert.That(angle, Is.InRange(low, high),
            $"{action} at t={t:0.00}: {joint} at {angle:0.0}° is outside {low:0}..{high:0}, " +
            "which is a joint bending a way it does not bend");
    }

    [Test]
    public void EveryActionActuallyMovesSomething()
    {
        // AllActions_ProduceFiniteHumanRangeAngles passes on a library that
        // returns nothing: zero is not NaN, is under 200 degrees, and detaches no
        // pelvis. Twenty-seven actions that do not move a joint would be reported
        // as twenty-seven healthy actions.
        //
        // So: every action has to put some joint somewhere over its run, and the
        // fourteen channels and the action list itself have to be there to check.
        int actions = 0;
        foreach (var action in AllActions())
        {
            actions++;

            float furthest = 0f;
            string movedJoint = "nothing";
            for (var i = 0; i <= 10; i++)
            {
                var pose = AthleteActionPoseLibrary.Evaluate(action, i / 10f);
                int channel = 0;
                foreach (var euler in Channels(pose))
                {
                    channel++;
                    float away = Mathf.Max(Mathf.Abs(euler.x), Mathf.Abs(euler.y), Mathf.Abs(euler.z));
                    if (away > furthest) { furthest = away; movedJoint = $"channel {channel}"; }
                }
                Assert.AreEqual(14, channel, "joints compared per pose");
            }

            Assert.Greater(furthest, 3f,
                $"{action} never moves a joint more than {furthest:F1}° from neutral " +
                $"({movedJoint}) — it is an action that does nothing");
        }

        Assert.GreaterOrEqual(actions, 20, "actions in the library");
    }

    [Test]
    public void AllActions_ProduceFiniteHumanRangeAngles()
    {
        foreach (var action in AllActions())
        {
            for (var i = 0; i <= 10; i++)
            {
                var t = i / 10f;
                var pose = AthleteActionPoseLibrary.Evaluate(action, t);
                foreach (var euler in Channels(pose))
                {
                    Assert.IsFalse(float.IsNaN(euler.x) || float.IsNaN(euler.y) || float.IsNaN(euler.z),
                        $"{action} t={t}: NaN angle");
                    Assert.LessOrEqual(Mathf.Max(Mathf.Abs(euler.x), Mathf.Abs(euler.y), Mathf.Abs(euler.z)), 200f,
                        $"{action} t={t}: joint angle beyond a human range ({euler})");
                }
                Assert.LessOrEqual(pose.hipOffset.magnitude, 0.6f,
                    $"{action} t={t}: hip offset {pose.hipOffset} would detach the pelvis");
            }
        }
    }

    [Test]
    public void AllActions_HavepositiveDuration()
    {
        foreach (var action in AllActions())
        {
            Assert.Greater(AthleteActionPoseLibrary.Duration(action), 0f, action.ToString());
        }
    }

    [Test]
    public void LoopableActions_StartAndEndPosesMatch()
    {
        foreach (var action in AllActions())
        {
            if (!AthleteActionPoseLibrary.IsLoopable(action))
            {
                continue;
            }
            var start = AthleteActionPoseLibrary.Evaluate(action, 0f);
            var end = AthleteActionPoseLibrary.Evaluate(action, 1f);

            var s = new List<Vector3>(Channels(start));
            var e = new List<Vector3>(Channels(end));
            for (var c = 0; c < s.Count; c++)
            {
                Assert.LessOrEqual(Vector3.Distance(s[c], e[c]), 2.5f,
                    $"{action}: loop pops between phase 1 and 0 on channel {c} ({s[c]} vs {e[c]})");
            }
            Assert.LessOrEqual(Vector3.Distance(start.hipOffset, end.hipOffset), 0.02f,
                $"{action}: hip offset pops across the loop seam");
        }
    }

    [Test]
    public void OneShotActions_BeginNearTheNeutralStance()
    {
        foreach (var action in AllActions())
        {
            if (AthleteActionPoseLibrary.IsLoopable(action))
            {
                continue;
            }
            var pose = AthleteActionPoseLibrary.Evaluate(action, 0f);
            var neutralArmZ = 6f;
            Assert.LessOrEqual(Mathf.Abs(pose.torsoEuler.x), 12f, $"{action}: torso not neutral at t=0");
            Assert.LessOrEqual(Mathf.Abs(pose.upperArmR.x), 15f, $"{action}: arm already raised at t=0");
            Assert.LessOrEqual(Mathf.Abs(Mathf.Abs(pose.upperArmL.z) - neutralArmZ), 10f,
                $"{action}: arm abducted at t=0");
        }
    }

    [Test]
    public void JumpingJacks_IsLeftRightMirrored()
    {
        for (var i = 0; i <= 8; i++)
        {
            var pose = AthleteActionPoseLibrary.Evaluate(AthleteAction.JumpingJacks, i / 8f);
            Assert.AreEqual(pose.thighL.z, -pose.thighR.z, 1e-3f, "legs must abduct symmetrically");
            Assert.AreEqual(pose.upperArmL.z, -pose.upperArmR.z, 1e-3f, "arms must sweep symmetrically");
            Assert.AreEqual(pose.thighL.x, pose.thighR.x, 1e-3f, "no forward split in a star jump");
        }
    }

    [Test]
    public void HighKnees_AlternatesLegsWithinOneCycle()
    {
        var quarter = AthleteActionPoseLibrary.Evaluate(AthleteAction.HighKnees, 0.25f);
        var threeQuarter = AthleteActionPoseLibrary.Evaluate(AthleteAction.HighKnees, 0.75f);
        Assert.Greater(quarter.thighL.x, 55f, "left knee should punch up in the first half");
        Assert.Less(quarter.thighR.x, 5f, "right leg grounded while the left drives");
        Assert.Greater(threeQuarter.thighR.x, 55f, "right knee should punch up in the second half");
        Assert.Less(threeQuarter.thighL.x, 5f, "left leg grounded while the right drives");
    }

    [Test]
    public void SitBench_LowersTheHipsToBenchHeight()
    {
        var pose = AthleteActionPoseLibrary.Evaluate(AthleteAction.SitBench, 0.3f);
        Assert.Less(pose.hipOffset.y, -0.3f, "sitting must drop the pelvis");
        Assert.Greater(pose.thighL.x, 60f, "thighs must come up to horizontal when seated");
        Assert.Less(pose.shinL.x, -60f, "knees must be bent when seated");
    }

    [Test]
    public void UpperBodyOnlyActions_AreFlaggedForLocomotionCompatibility()
    {
        // The victory-lap wave and podium applause must not fight the legs of the
        // running/celebration base layer.
        Assert.IsTrue(AthleteActionPoseLibrary.IsUpperBodyOnly(AthleteAction.WaveToCrowd));
        Assert.IsTrue(AthleteActionPoseLibrary.IsUpperBodyOnly(AthleteAction.Applaud));
        // Full-body drills must claim the legs.
        Assert.IsFalse(AthleteActionPoseLibrary.IsUpperBodyOnly(AthleteAction.HighKnees));
        Assert.IsFalse(AthleteActionPoseLibrary.IsUpperBodyOnly(AthleteAction.AirSquat));
    }

    // ── Animator layering on a real rig ───────────────────────────────────────

    private static readonly MethodInfo _lateUpdate = typeof(AthleteActionAnimator)
        .GetMethod("LateUpdate", BindingFlags.Instance | BindingFlags.NonPublic);

    private Transform _runner;
    private AthleteActionAnimator _layer;

    private AthleteActionAnimator BuildRiggedLayer()
    {
        _runner = new GameObject("ActionTestRunner").transform;
        var apa = AthleteRigBuilder.Build(_runner);
        _layer = apa.gameObject.AddComponent<AthleteActionAnimator>();
        _layer.BindFrom(apa);
        return _layer;
    }

    [TearDown]
    public void TearDown()
    {
        if (_runner != null)
        {
            UnityEngine.Object.DestroyImmediate(_runner.gameObject);
        }
    }

    private void Tick(int count = 1)
    {
        for (var i = 0; i < count; i++)
        {
            _lateUpdate.Invoke(_layer, null);
        }
    }

    [Test]
    public void Animator_FadesIntoAFullBodyAction()
    {
        var layer = BuildRiggedLayer();
        layer.Play(AthleteAction.AirSquat, loop: true);
        Tick(40); // ~0.8 s of EditMode ticks: fade complete, mid-squat

        Assert.IsTrue(layer.IsPlaying);
        Assert.Greater(layer.Weight, 0.95f, "layer should fade fully in");
        Assert.Greater(Quaternion.Angle(layer.thighL.localRotation, Quaternion.identity), 8f,
            "a full-body drill must move the legs off the rest pose");
        Assert.Less(layer.hip.localPosition.y, -0.05f, "the squat must sink the hips");
    }

    [Test]
    public void Animator_UpperBodyActionLeavesLegsToTheLocomotionLayer()
    {
        var layer = BuildRiggedLayer();
        layer.Play(AthleteAction.WaveToCrowd, loop: true);
        Tick(40);

        Assert.Greater(Quaternion.Angle(layer.upperArmR.localRotation, Quaternion.identity), 60f,
            "the waving arm must be overhead");
        Assert.Less(Quaternion.Angle(layer.thighL.localRotation, Quaternion.identity), 0.5f,
            "an upper-body action must never touch the legs");
        Assert.AreEqual(0f, layer.hip.localPosition.y, 1e-4f,
            "an upper-body action must never move the hip");
    }

    [Test]
    public void Animator_StopFadesBackOutToTheBaseLayer()
    {
        var layer = BuildRiggedLayer();
        layer.Play(AthleteAction.HighKnees, loop: true);
        Tick(40);
        layer.Stop();
        Tick(60);

        Assert.IsFalse(layer.IsPlaying, "stop must release the layer once the fade completes");
        Assert.AreEqual(0f, layer.Weight, 1e-3f);
    }

    [Test]
    public void Animator_OneShotCompletesAndFiresCallback()
    {
        var layer = BuildRiggedLayer();
        var completed = false;
        layer.Play(AthleteAction.BowThanks, onComplete: () => completed = true);
        Tick(260); // 3.4 s bow + fade at 50 ticks/s

        Assert.IsFalse(layer.IsPlaying, "a one-shot must end on its own");
        Assert.IsTrue(completed, "onComplete must fire after the fade-out");
    }

    [Test]
    public void Animator_DelayHoldsTheLayerSilent()
    {
        var layer = BuildRiggedLayer();
        layer.Play(AthleteAction.WaveToCrowd, loop: true, delaySeconds: 10f);
        Tick(20);

        Assert.AreEqual(0f, layer.Weight, 1e-4f, "the layer must stay silent through the delay");
        Assert.Less(Quaternion.Angle(layer.upperArmR.localRotation, Quaternion.identity), 0.5f);
    }

    // ── Routine planner ───────────────────────────────────────────────────────

    [Test]
    public void RoutinePlan_IsDeterministicPerSeed()
    {
        var a = AthleteWarmupRoutineController.BuildRoutinePlan(42, 16);
        var b = AthleteWarmupRoutineController.BuildRoutinePlan(42, 16);
        Assert.AreEqual(a.Count, b.Count);
        for (var i = 0; i < a.Count; i++)
        {
            Assert.AreEqual(a[i].action, b[i].action, $"step {i} differs for the same seed");
            Assert.AreEqual(a[i].holdSeconds, b[i].holdSeconds, 1e-5f);
        }
    }

    [Test]
    public void RoutinePlan_AvoidsImmediateRepeatsAndRespectsHoldBounds()
    {
        var plan = AthleteWarmupRoutineController.BuildRoutinePlan(7, 40, minHold: 3f, maxHold: 9f);
        Assert.AreEqual(40, plan.Count);
        for (var i = 0; i < plan.Count; i++)
        {
            Assert.AreNotEqual(AthleteAction.None, plan[i].action);
            Assert.GreaterOrEqual(plan[i].holdSeconds, 3f);
            Assert.LessOrEqual(plan[i].holdSeconds, 9f);
            if (i > 0)
            {
                Assert.AreNotEqual(plan[i - 1].action, plan[i].action, $"steps {i - 1}/{i} repeat");
            }
        }
    }

    [Test]
    public void RoutinePlans_DifferAcrossSeeds()
    {
        var a = AthleteWarmupRoutineController.BuildRoutinePlan(1, 12);
        var b = AthleteWarmupRoutineController.BuildRoutinePlan(2, 12);
        var differs = false;
        for (var i = 0; i < a.Count; i++)
        {
            if (a[i].action != b[i].action)
            {
                differs = true;
                break;
            }
        }
        Assert.IsTrue(differs, "different seeds should produce different routines");
    }
}
