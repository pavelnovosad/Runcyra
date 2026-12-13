using NUnit.Framework;
using MC = MeetConditionsService;

/// <summary>Tests for the deterministic meet-conditions generator and its competitive effects.</summary>
public class MeetConditionsTests
{
    private static MC.MeetConditions Make(float wind, float temp, float altitude = 0f, string weather = "clear")
        => new MC.MeetConditions { windMps = wind, temperatureC = temp, altitudeMetres = altitude, weather = weather };

    [Test]
    public void Generate_IsDeterministicForASeed()
    {
        var a = MC.Generate("world", 5);
        var b = MC.Generate("world", 5);
        Assert.AreEqual(a.windMps, b.windMps);
        Assert.AreEqual(a.temperatureC, b.temperatureC);
        Assert.AreEqual(a.weather, b.weather);
        Assert.AreEqual(a.altitudeMetres, b.altitudeMetres);
    }

    [Test]
    public void Generate_ProducesPlausibleRanges()
    {
        for (int seed = 0; seed < 50; seed++)
        {
            var c = MC.Generate("national", seed);
            Assert.That(c.windMps, Is.InRange(-3.05f, 3.05f));
            Assert.That(c.temperatureC, Is.InRange(10f, 40f));
            Assert.GreaterOrEqual(c.altitudeMetres, 0f);
            Assert.IsFalse(string.IsNullOrEmpty(c.weather));
        }
    }

    [Test]
    public void WindLegality_RespectsTwoMetreLimit()
    {
        Assert.IsTrue(MC.IsSprintWindLegal(Make(2.0f, 22f)));
        Assert.IsFalse(MC.IsSprintWindLegal(Make(2.1f, 22f)));
        Assert.IsTrue(MC.IsSprintWindLegal(Make(-3f, 22f)), "A headwind is always legal.");
    }

    [Test]
    public void Tailwind_IsFasterThanHeadwind()
    {
        float tail = MC.SprintTimeMultiplier(Make(2f, 22f));
        float head = MC.SprintTimeMultiplier(Make(-2f, 22f));
        Assert.Less(tail, head);
        Assert.Less(tail, 1f, "A tailwind should make the time faster than neutral.");
        Assert.Greater(head, 1f, "A headwind should make the time slower than neutral.");
    }

    [Test]
    public void ColdExtreme_IsSlowerThanIdealTemperature()
    {
        float cold = MC.SprintTimeMultiplier(Make(0f, 5f));
        float ideal = MC.SprintTimeMultiplier(Make(0f, 22f));
        Assert.Greater(cold, ideal);
    }

    [Test]
    public void Altitude_MakesSprintsFaster()
    {
        float highAltitude = MC.SprintTimeMultiplier(Make(0f, 22f, 2000f));
        float seaLevel = MC.SprintTimeMultiplier(Make(0f, 22f, 0f));
        Assert.Less(highAltitude, seaLevel);
    }

    [Test]
    public void Describe_FlagsWindLegality()
    {
        StringAssert.Contains("wind-aided", MC.Describe(Make(3f, 22f)));
        StringAssert.Contains("legal", MC.Describe(Make(1f, 22f)));
    }
}
