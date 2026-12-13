using NUnit.Framework;
using OP = OpponentPacingService;
using MD = MiddleDistanceTacticsService;

/// <summary>Tests for AI distance-race tactics (pace-plan generation + integration with the
/// pacing model).</summary>
public class OpponentPacingTests
{
    [Test]
    public void FrontRunner_StartsFastEndsSlow()
    {
        var plan = OP.GeneratePacePlan(OP.DistanceTactic.FrontRunner, 6);
        Assert.Greater(plan[0], plan[plan.Length - 1]);
        Assert.Greater(plan[0], 1.0f, "Goes out above even pace");
    }

    [Test]
    public void SitAndKick_FinishesWithTheFastestSegment()
    {
        var plan = OP.GeneratePacePlan(OP.DistanceTactic.SitAndKick, 6);
        float last = plan[plan.Length - 1];
        Assert.Greater(last, plan[0], "The kick is faster than the early pace");
        foreach (var seg in plan)
        {
            Assert.LessOrEqual(seg, last + 0.0001f, "The final kick is the fastest segment");
        }
    }

    [Test]
    public void EvenPace_IsFlat()
    {
        var plan = OP.GeneratePacePlan(OP.DistanceTactic.EvenPace, 5);
        foreach (var seg in plan)
        {
            Assert.AreEqual(1.0f, seg, 0.001f);
        }
    }

    [Test]
    public void NegativeSplit_EasesEarly_BuildsThrough()
    {
        var plan = OP.GeneratePacePlan(OP.DistanceTactic.NegativeSplit, 6);
        Assert.Less(plan[0], 1.0f, "Eases below even pace early");
        Assert.Greater(plan[plan.Length - 1], plan[0]);
    }

    [Test]
    public void PickTactic_IsDeterministic()
    {
        Assert.AreEqual(OP.PickTactic(0.8f, 42), OP.PickTactic(0.8f, 42));
    }

    [Test]
    public void EveryTactic_FeedsThePacingModelCleanly()
    {
        var athlete = new MD.Athlete { enduranceAbility01 = 0.6f, speedAbility01 = 0.6f };
        foreach (OP.DistanceTactic tactic in System.Enum.GetValues(typeof(OP.DistanceTactic)))
        {
            var plan = OP.GeneratePacePlan(tactic, 4);
            var result = MD.Simulate(athlete, 800, plan);
            Assert.Greater(result.totalTime, 0f, $"{tactic} should produce a valid race time");
        }
    }
}
