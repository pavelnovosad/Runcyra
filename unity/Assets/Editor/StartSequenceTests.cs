using NUnit.Framework;
using SS = StartSequenceService;

/// <summary>Tests for the starter's-sequence / reaction model.</summary>
public class StartSequenceTests
{
    [Test]
    public void SetHold_IsDeterministic_AndWithinRange()
    {
        Assert.AreEqual(SS.SetHoldSeconds(7), SS.SetHoldSeconds(7), 0.0001f);
        for (int seed = 0; seed < 30; seed++)
        {
            float hold = SS.SetHoldSeconds(seed);
            Assert.That(hold, Is.InRange(SS.MinSetHoldSeconds, SS.MaxSetHoldSeconds));
        }
    }

    [Test]
    public void MovingBeforeTheGun_IsAnticipation_AndDisqualified()
    {
        var r = SS.Evaluate(-0.05f);
        Assert.IsTrue(r.anticipated);
        Assert.IsTrue(r.disqualified);
        Assert.AreEqual(SS.Grade.Anticipated, r.grade);
    }

    [Test]
    public void ReactionUnder100ms_IsFalseStart()
    {
        var r = SS.Evaluate(0.080f);
        Assert.IsTrue(r.falseStart);
        Assert.IsTrue(r.disqualified);
        Assert.AreEqual(SS.Grade.FalseStart, r.grade);
    }

    [Test]
    public void LegalReactions_AreGradedBySpeed()
    {
        Assert.AreEqual(SS.Grade.Elite, SS.Evaluate(0.110f).grade);
        Assert.AreEqual(SS.Grade.Excellent, SS.Evaluate(0.140f).grade);
        Assert.AreEqual(SS.Grade.Good, SS.Evaluate(0.180f).grade);
        Assert.AreEqual(SS.Grade.SlowLegal, SS.Evaluate(0.250f).grade);
    }

    [Test]
    public void LegalReaction_IsNotDisqualified()
    {
        var r = SS.Evaluate(0.135f);
        Assert.IsFalse(r.disqualified);
        Assert.IsFalse(r.falseStart);
        Assert.IsFalse(r.anticipated);
    }
}
