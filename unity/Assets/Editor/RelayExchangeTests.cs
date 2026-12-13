using NUnit.Framework;

/// <summary>Tests for the 4×100 m relay baton-exchange simulation.</summary>
public class RelayExchangeTests
{
    private static RelayExchangeService.RelayLeg[] FourEqualRunners(float flat)
    {
        var legs = new RelayExchangeService.RelayLeg[4];
        for (int i = 0; i < 4; i++)
        {
            legs[i] = new RelayExchangeService.RelayLeg { runnerName = "R" + i, flatHundredTime = flat };
        }
        return legs;
    }

    [Test]
    public void PerfectRelay_BeatsTheSumOfFlatHundreds()
    {
        var r = RelayExchangeService.Simulate(FourEqualRunners(10.0f), new[] { 1f, 1f, 1f });
        Assert.IsFalse(r.disqualified);
        Assert.Less(r.totalTime, 40.0f, "Flying starts must make the relay faster than 4×10.0.");
        Assert.Greater(r.timeSavedVsFlatSum, 0f);
    }

    [Test]
    public void Leg1IsStanding_Legs2To4AreFlying()
    {
        var r = RelayExchangeService.Simulate(FourEqualRunners(10.0f), new[] { 0.5f, 0.5f, 0.5f });
        Assert.AreEqual(10.0f, r.legTimes[0], 0.001f);
        Assert.AreEqual(10.0f - RelayExchangeService.FlyingStartBonus, r.legTimes[1], 0.001f);
        Assert.Less(r.legTimes[3], r.legTimes[0]);
    }

    [Test]
    public void BetterExchanges_AreFasterThanPoorOnes()
    {
        var good = RelayExchangeService.Simulate(FourEqualRunners(10.0f), new[] { 1f, 1f, 1f });
        var poor = RelayExchangeService.Simulate(FourEqualRunners(10.0f), new[] { 0.3f, 0.3f, 0.3f });
        Assert.IsFalse(good.disqualified);
        Assert.IsFalse(poor.disqualified);
        Assert.Less(good.totalTime, poor.totalTime);
    }

    [Test]
    public void ExchangeBelowThreshold_Disqualifies()
    {
        var r = RelayExchangeService.Simulate(FourEqualRunners(10.0f), new[] { 1f, 0.05f, 1f });
        Assert.IsTrue(r.disqualified);
        StringAssert.Contains("Exchange 2", r.dqReason);
    }

    [Test]
    public void InvalidLineup_IsRejected()
    {
        var legs = new RelayExchangeService.RelayLeg[3];
        var r = RelayExchangeService.Simulate(legs, new[] { 1f, 1f, 1f });
        Assert.IsTrue(r.disqualified);
        StringAssert.Contains("Invalid", r.dqReason);
    }

    [Test]
    public void ExchangeDelta_IsMonotonic_GainAboveHalf_LossBelow()
    {
        float gain = RelayExchangeService.ExchangeDelta(1.0f);
        float neutral = RelayExchangeService.ExchangeDelta(0.5f);
        float loss = RelayExchangeService.ExchangeDelta(0.2f);
        Assert.Less(gain, neutral);
        Assert.AreEqual(0f, neutral, 0.0001f);
        Assert.Greater(loss, neutral);
    }

    [Test]
    public void Simulate_IsDeterministic()
    {
        var a = RelayExchangeService.Simulate(FourEqualRunners(10.2f), new[] { 0.7f, 0.6f, 0.8f });
        var b = RelayExchangeService.Simulate(FourEqualRunners(10.2f), new[] { 0.7f, 0.6f, 0.8f });
        Assert.AreEqual(a.totalTime, b.totalTime, 0.0001f);
    }
}
