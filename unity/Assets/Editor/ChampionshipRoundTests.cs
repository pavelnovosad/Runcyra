using NUnit.Framework;
using CR = ChampionshipRoundService;

/// <summary>Tests for the championship round-to-round fatigue / effort model.</summary>
public class ChampionshipRoundTests
{
    private static CR.RoundAthlete Athlete => new CR.RoundAthlete { baseTime = 10.0f, recoveryAbility01 = 0.5f };

    [Test]
    public void HigherEffort_PostsFasterTime_WhenFresh()
    {
        var hard = CR.RunRound(Athlete, CR.Round.Heat, 1.0f, 0f);
        var cruise = CR.RunRound(Athlete, CR.Round.Heat, 0.9f, 0f);
        Assert.Less(hard.time, cruise.time);
    }

    [Test]
    public void HigherEffort_AccumulatesMoreFatigue()
    {
        var hard = CR.RunRound(Athlete, CR.Round.Heat, 1.0f, 0f);
        var cruise = CR.RunRound(Athlete, CR.Round.Heat, 0.9f, 0f);
        Assert.Greater(hard.fatigueAfter, cruise.fatigueAfter);
    }

    [Test]
    public void CarriedFatigue_SlowsTheTime()
    {
        var fresh = CR.RunRound(Athlete, CR.Round.Final, 1.0f, 0f);
        var tired = CR.RunRound(Athlete, CR.Round.Final, 1.0f, 2.0f);
        Assert.Greater(tired.time, fresh.time);
    }

    [Test]
    public void BetterRecovery_ShedsMoreFatigueBetweenRounds()
    {
        var quick = new CR.RoundAthlete { baseTime = 10f, recoveryAbility01 = 0.9f };
        var slow = new CR.RoundAthlete { baseTime = 10f, recoveryAbility01 = 0.1f };
        Assert.Less(CR.Recover(quick, 2.0f, 1.0f), CR.Recover(slow, 2.0f, 1.0f));
    }

    [Test]
    public void CruisingTheEarlyRounds_LeavesAFresherFinal()
    {
        var rounds = new[] { CR.Round.Heat, CR.Round.Semifinal, CR.Round.Final };
        var rest = new[] { 1.0f, 1.0f };

        var cruiser = CR.SimulateProgression(Athlete, rounds, new[] { 0.9f, 0.9f, 1.0f }, rest);
        var burner = CR.SimulateProgression(Athlete, rounds, new[] { 1.0f, 1.0f, 1.0f }, rest);

        Assert.AreEqual(3, cruiser.Count);
        // Burner is quicker in the heat but the cruiser arrives fresher and wins the final.
        Assert.Less(burner[0].time, cruiser[0].time);
        Assert.Less(cruiser[2].time, burner[2].time);
    }

    [Test]
    public void SimulateProgression_IsDeterministic()
    {
        var rounds = new[] { CR.Round.Heat, CR.Round.Semifinal, CR.Round.Final };
        var a = CR.SimulateProgression(Athlete, rounds, new[] { 0.95f, 0.95f, 1.0f }, new[] { 1.0f, 1.0f });
        var b = CR.SimulateProgression(Athlete, rounds, new[] { 0.95f, 0.95f, 1.0f }, new[] { 1.0f, 1.0f });
        Assert.AreEqual(a[2].time, b[2].time, 0.0001f);
    }
}
