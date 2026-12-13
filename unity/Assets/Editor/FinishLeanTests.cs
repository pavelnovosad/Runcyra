using NUnit.Framework;
using UnityEngine;

/// <summary>Tests for the finish-line dip (lean) timing model.</summary>
public class FinishLeanTests
{
    [Test]
    public void OptimalLean_GainsTime_WithoutUnbalancing()
    {
        // Optimal lean point at 10 m/s is one lean-duration out (1.5 m).
        var r = FinishLeanService.Evaluate(1.5f, 10f);
        Assert.Less(r.timeDelta, 0f, "A well-timed lean must save time.");
        Assert.IsFalse(r.overBalanced);
    }

    [Test]
    public void NoLean_IsNeutral()
    {
        var r = FinishLeanService.Evaluate(0f, 10f);
        Assert.AreEqual(0f, r.timeDelta, 0.0001f);
        Assert.IsFalse(r.overBalanced);
    }

    [Test]
    public void LeaningWayTooEarly_LosesTime_AndUnbalances()
    {
        var r = FinishLeanService.Evaluate(5f, 10f);
        Assert.Greater(r.timeDelta, 0f, "Leaning metres too early should cost time.");
        Assert.IsTrue(r.overBalanced);
    }

    [Test]
    public void OptimalTiming_BeatsTooEarlyAndTooLate()
    {
        float optimal = FinishLeanService.Evaluate(1.5f, 10f).timeDelta;
        float tooLate = FinishLeanService.Evaluate(0.5f, 10f).timeDelta;
        float tooEarly = FinishLeanService.Evaluate(2.5f, 10f).timeDelta;
        Assert.Less(optimal, tooLate);
        Assert.Less(optimal, tooEarly);
    }

    [Test]
    public void LeaningTooLate_StillSmallGain_NeverALoss()
    {
        var r = FinishLeanService.Evaluate(0.5f, 10f);
        Assert.LessOrEqual(r.timeDelta, 0f);
        Assert.IsFalse(r.overBalanced);
    }

    [Test]
    public void HigherSpeed_HasSmallerMaxGain()
    {
        // Gain scales with torsoReach/speed, so faster runners save slightly less from the dip.
        float slow = FinishLeanService.Evaluate(1.5f, 10f).timeDelta;   // optimal for 10 m/s
        float fast = FinishLeanService.Evaluate(1.8f, 12f).timeDelta;   // optimal for 12 m/s
        Assert.Less(Mathf.Abs(fast), Mathf.Abs(slow));
    }

    [Test]
    public void OverAggressiveLean_Unbalances()
    {
        var r = FinishLeanService.Evaluate(1.5f, 10f, aggression: 1.8f);
        Assert.IsTrue(r.overBalanced);
    }

    [Test]
    public void Evaluate_IsDeterministic()
    {
        var a = FinishLeanService.Evaluate(1.3f, 10.5f);
        var b = FinishLeanService.Evaluate(1.3f, 10.5f);
        Assert.AreEqual(a.timeDelta, b.timeDelta, 0.0001f);
    }
}
