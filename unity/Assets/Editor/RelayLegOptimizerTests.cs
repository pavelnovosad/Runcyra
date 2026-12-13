using NUnit.Framework;
using RO = RelayLegOptimizer;

/// <summary>Tests for the relay leg-order optimizer.</summary>
public class RelayLegOptimizerTests
{
    private static RO.RelayRunner R(string name, float speed, float bend, float start, float nerve) =>
        new RO.RelayRunner { name = name, speed = speed, bendAbility = bend, startAbility = start, anchorNerve = nerve };

    // Four clear specialists: a starter, a flat-speed sprinter, a bend specialist and a nervy anchor.
    private static RO.RelayRunner[] Specialists() => new[]
    {
        R("Starter",  0.3f, 0.3f, 1.0f, 0.3f),
        R("Sprinter", 1.0f, 0.3f, 0.3f, 0.3f),
        R("Bender",   0.3f, 1.0f, 0.3f, 0.3f),
        R("Anchor",   0.9f, 0.3f, 0.3f, 1.0f),
    };

    [Test]
    public void Optimize_PlacesEachSpecialistOnTheirLeg()
    {
        var lineup = RO.Optimize(Specialists());
        Assert.AreEqual("Starter", lineup.byLeg[0].name, "Best starter leads off");
        Assert.AreEqual("Sprinter", lineup.byLeg[1].name, "Flat speed on the back straight");
        Assert.AreEqual("Bender", lineup.byLeg[2].name, "Bend specialist on the curve");
        Assert.AreEqual("Anchor", lineup.byLeg[3].name, "Nervy closer anchors");
    }

    [Test]
    public void Optimize_ScoreIsTheMaximum_BeatsTheInputOrder()
    {
        var runners = Specialists();
        var optimized = RO.Optimize(runners);
        // The input order happens to be exactly the optimum here, so >=; any reshuffle scores lower.
        Assert.GreaterOrEqual(optimized.fitScore, RO.ScoreOrder(runners) - 0.0001f);

        var reversed = new[] { runners[3], runners[2], runners[1], runners[0] };
        Assert.Greater(optimized.fitScore, RO.ScoreOrder(reversed));
    }

    [Test]
    public void AnchorWithSpeedAndNerve_GetsTheAnchorLeg()
    {
        // Two fast runners; only one has the closing nerve — they should anchor.
        var lineup = RO.Optimize(new[]
        {
            R("FastCalm", 0.95f, 0.5f, 0.5f, 0.95f),
            R("FastNervy", 0.95f, 0.5f, 0.5f, 0.2f),
            R("Average1", 0.5f, 0.5f, 0.5f, 0.5f),
            R("Average2", 0.5f, 0.5f, 0.5f, 0.5f),
        });
        Assert.AreEqual("FastCalm", lineup.byLeg[3].name);
    }

    [Test]
    public void Optimize_RequiresExactlyFourRunners()
    {
        var three = new[] { R("A", 1, 1, 1, 1), R("B", 1, 1, 1, 1), R("C", 1, 1, 1, 1) };
        var lineup = RO.Optimize(three);
        Assert.AreEqual(0, lineup.byLeg.Length);
    }

    [Test]
    public void Optimize_IsDeterministic()
    {
        var a = RO.Optimize(Specialists());
        var b = RO.Optimize(Specialists());
        Assert.AreEqual(a.fitScore, b.fitScore, 0.0001f);
        Assert.AreEqual(a.byLeg[0].name, b.byLeg[0].name);
    }
}
