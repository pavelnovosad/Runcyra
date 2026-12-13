using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;
using Pose = RunCyra.Athlete.ThrowAnimationPose;

/// <summary>Tests for the throwing-action pose maths and the throw animator's callback wiring.</summary>
public class ThrowAnimationTests
{
    [Test]
    public void WindUp_CoilsTheTorsoFromNeutral()
    {
        Assert.AreEqual(0f, Pose.Evaluate(0f).torsoTwistDeg, 0.5f);
        Assert.Greater(Pose.Evaluate(0.35f).torsoTwistDeg, Pose.Evaluate(0f).torsoTwistDeg);
    }

    [Test]
    public void Drive_UncoilsThroughNeutral()
    {
        float coiled = Pose.Evaluate(0.35f).torsoTwistDeg;
        float finished = Pose.Evaluate(1f).torsoTwistDeg;
        Assert.Less(finished, coiled, "Torso must uncoil through the drive.");
        Assert.Less(finished, 0f, "Follow-through rotates past neutral.");
    }

    [Test]
    public void ThrowingArm_DrawsBackThenWhipsForward()
    {
        Assert.Less(Pose.Evaluate(0.35f).shoulderPitchDeg, 0f, "Arm is drawn back at the top of the wind-up.");
        Assert.Greater(Pose.Evaluate(1f).shoulderPitchDeg, 0f, "Arm finishes driven forward.");
        Assert.Greater(Pose.Evaluate(Pose.ReleasePhase).shoulderPitchDeg, Pose.Evaluate(0.35f).shoulderPitchDeg);
    }

    [Test]
    public void Elbow_ExtendsByTheFinish()
    {
        Assert.Less(Pose.Evaluate(1f).elbowFlexDeg, Pose.Evaluate(0.35f).elbowFlexDeg);
    }

    [Test]
    public void ReleaseFlag_FlipsAtReleasePhase()
    {
        Assert.IsFalse(Pose.Evaluate(0.5f).released);
        Assert.IsTrue(Pose.Evaluate(0.7f).released);
        Assert.IsTrue(Pose.Evaluate(Pose.ReleasePhase).released);
    }

    [Test]
    public void Discus_CoilsMoreThanShotPut()
    {
        float discus = Pose.Evaluate(0.35f, Pose.Style.DiscusSling).torsoTwistDeg;
        float shot = Pose.Evaluate(0.35f, Pose.Style.ShotPutt).torsoTwistDeg;
        Assert.Greater(discus, shot);
    }

    [Test]
    public void Pose_IsDeterministic()
    {
        Assert.AreEqual(Pose.Evaluate(0.48f).shoulderPitchDeg, Pose.Evaluate(0.48f).shoulderPitchDeg, 0.0001f);
    }

    [Test]
    public void ThrowAnimator_FiresReleaseThenComplete()
    {
        var go = new GameObject("thrower");
        try
        {
            var anim = go.AddComponent<AthleteThrowAnimator>();
            go.SetActive(false); // forces the synchronous callback path (no play-mode coroutine)

            int order = 0, releaseOrder = -1, completeOrder = -1;
            anim.Throw(() => releaseOrder = order++, () => completeOrder = order++);

            Assert.AreEqual(0, releaseOrder, "Release fires first");
            Assert.AreEqual(1, completeOrder, "Complete fires after release");
            Assert.IsFalse(anim.IsThrowing);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }
}
