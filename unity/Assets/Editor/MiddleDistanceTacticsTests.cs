using NUnit.Framework;
using UnityEngine;
using MD = MiddleDistanceTacticsService;

/// <summary>Tests for the 800/1500 m pacing &amp; anaerobic-reserve tactics model.</summary>
public class MiddleDistanceTacticsTests
{
    private static MD.Athlete Mid => new MD.Athlete { enduranceAbility01 = 0.6f, speedAbility01 = 0.6f };

    [Test]
    public void RecklessFrontRunning_BlowsUp_AndIsSlowerThanEven()
    {
        var even = MD.Simulate(Mid, 800, new[] { 1f, 1f, 1f, 1f });
        var reckless = MD.Simulate(Mid, 800, new[] { 1.25f, 1.2f, 1.1f, 0.9f });

        Assert.IsFalse(even.blewUp);
        Assert.IsTrue(reckless.blewUp, "Going out far too hard must blow the reserve.");
        Assert.Less(even.totalTime, reckless.totalTime, "Blowing up should cost more than the early surge saved.");
    }

    [Test]
    public void FinishingKick_WithinReserve_IsFasterThanDeadEven()
    {
        var even = MD.Simulate(Mid, 800, new[] { 1f, 1f, 1f, 1f });
        var kick = MD.Simulate(Mid, 800, new[] { 1f, 1f, 1f, 1.05f });

        Assert.IsFalse(kick.blewUp);
        Assert.Less(kick.totalTime, even.totalTime);
    }

    [Test]
    public void NegativeSplit_DoesNotBlowUp_AndBeatsReckless()
    {
        var neg = MD.Simulate(Mid, 800, new[] { 0.96f, 1.0f, 1.04f, 1.06f });
        var reckless = MD.Simulate(Mid, 800, new[] { 1.25f, 1.2f, 1.1f, 0.9f });

        Assert.IsFalse(neg.blewUp);
        Assert.Less(neg.totalTime, reckless.totalTime);
    }

    [Test]
    public void HigherEndurance_RunsFasterOnAnEvenPace()
    {
        var plan = new[] { 1f, 1f, 1f, 1f, 1f, 1f, 1f };
        var weak = MD.Simulate(new MD.Athlete { enduranceAbility01 = 0.3f, speedAbility01 = 0.5f }, 1500, plan);
        var strong = MD.Simulate(new MD.Athlete { enduranceAbility01 = 0.9f, speedAbility01 = 0.5f }, 1500, plan);
        Assert.Less(strong.totalTime, weak.totalTime);
    }

    [Test]
    public void EvenPace_PreservesFullReserve()
    {
        var even = MD.Simulate(Mid, 800, new[] { 1f, 1f, 1f, 1f });
        float reserveMax = Mathf.Lerp(30f, 70f, 0.6f);   // mirrors the service's mapping
        Assert.AreEqual(reserveMax, even.reserveRemaining, 0.001f);
    }

    [Test]
    public void Simulate_IsDeterministic()
    {
        var a = MD.Simulate(Mid, 800, new[] { 1.1f, 0.95f, 1.0f, 1.05f });
        var b = MD.Simulate(Mid, 800, new[] { 1.1f, 0.95f, 1.0f, 1.05f });
        Assert.AreEqual(a.totalTime, b.totalTime, 0.0001f);
        Assert.IsFalse(a.blewUp);
    }

    [Test]
    public void EmptyPlan_IsHandledSafely()
    {
        var r = MD.Simulate(Mid, 800, new float[0]);
        Assert.AreEqual(0f, r.totalTime);
        Assert.AreEqual(0, r.segmentTimes.Length);
    }
}
