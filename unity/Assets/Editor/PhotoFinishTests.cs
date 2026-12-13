using System.Collections.Generic;
using NUnit.Framework;
using PF = PhotoFinishService;

/// <summary>Tests for the photo-finish resolution (effective time = run time + finish dip).</summary>
public class PhotoFinishTests
{
    private static PF.Entry E(int lane, string name, float raw, float lean) =>
        new PF.Entry { lane = lane, name = name, rawTime = raw, leanDelta = lean };

    [Test]
    public void Resolve_OrdersByEffectiveTime()
    {
        var results = PF.Resolve(new List<PF.Entry>
        {
            E(4, "A", 10.05f, 0f),
            E(5, "B", 10.02f, 0f),
            E(6, "C", 10.10f, 0f),
        });

        Assert.AreEqual("B", results[0].name);
        Assert.AreEqual(1, results[0].place);
        Assert.AreEqual("A", results[1].name);
        Assert.AreEqual("C", results[2].name);
    }

    [Test]
    public void AWellTimedDip_BeatsAFasterRunner()
    {
        // B is 0.03 s faster on the clock, but A's dip gains 0.04 s and steals it.
        var results = PF.Resolve(new List<PF.Entry>
        {
            E(4, "A", 10.01f, -0.04f),
            E(5, "B", 9.98f, 0f),
        });

        Assert.AreEqual("A", results[0].name, "The dip should win it");
        Assert.Less(results[0].finalTime, results[1].finalTime);
    }

    [Test]
    public void Margins_AreComputedFromTheWinner()
    {
        var results = PF.Resolve(new List<PF.Entry>
        {
            E(4, "A", 10.00f, 0f),
            E(5, "B", 10.07f, 0f),
            E(6, "C", 10.20f, 0f),
        });

        Assert.AreEqual(0f, results[0].marginToWinner, 0.0001f);
        Assert.AreEqual(0.07f, results[1].marginToWinner, 0.001f);
        Assert.AreEqual(0.20f, results[2].marginToWinner, 0.001f);
        Assert.AreEqual(0.13f, results[2].marginToAhead, 0.001f);
    }

    [Test]
    public void CloseFinish_IsFlaggedAsPhotoFinish()
    {
        var close = PF.Resolve(new List<PF.Entry> { E(4, "A", 10.000f, 0f), E(5, "B", 10.004f, 0f) });
        Assert.IsTrue(PF.IsPhotoFinish(close));
        StringAssert.Contains("photo finish", PF.DescribeMargin(close));

        var clear = PF.Resolve(new List<PF.Entry> { E(4, "A", 10.00f, 0f), E(5, "B", 10.15f, 0f) });
        Assert.IsFalse(PF.IsPhotoFinish(clear));
        StringAssert.Contains("won by", PF.DescribeMargin(clear));
    }

    [Test]
    public void DeadHeat_SharesThePlace()
    {
        var results = PF.Resolve(new List<PF.Entry> { E(4, "A", 10.00f, 0f), E(5, "B", 10.00f, 0f) });
        Assert.AreEqual(1, results[0].place);
        Assert.AreEqual(1, results[1].place, "Identical times share first place");
        StringAssert.Contains("dead heat", PF.DescribeMargin(results));
    }

    [Test]
    public void EmptyField_IsHandled()
    {
        Assert.AreEqual(0, PF.Resolve(new List<PF.Entry>()).Count);
        Assert.IsFalse(PF.IsPhotoFinish(PF.Resolve(new List<PF.Entry>())));
    }
}
