using NUnit.Framework;

public class VenueRaceBriefingServiceTests
{
    [Test]
    public void StableSeed_IsRepeatableAndMeetSpecific()
    {
        var first = VenueRaceBriefingService.StableSeed("national_championship", 2, 6);
        Assert.AreEqual(first, VenueRaceBriefingService.StableSeed("national_championship", 2, 6));
        Assert.AreNotEqual(first, VenueRaceBriefingService.StableSeed("world_championship", 2, 6));
    }

    [Test]
    public void Build_IsDeterministicAndExposesConditions()
    {
        var a = VenueRaceBriefingService.Build("local_opener", "local", "100m", 1, 1);
        var b = VenueRaceBriefingService.Build("local_opener", "local", "100m", 1, 1);
        Assert.AreEqual(a.conditions.windMps, b.conditions.windMps);
        Assert.AreEqual(a.conditions.weather, b.conditions.weather);
        Assert.IsNotEmpty(a.headline);
        Assert.IsNotEmpty(a.tacticalCue);
        Assert.IsNotEmpty(a.visualPreset);
    }

    [Test]
    public void LongDistanceWind_IsAlwaysRecordLegal()
    {
        Assert.IsFalse(VenueRaceBriefingService.IsRecordWindLegal("100m", 2.1f));
        Assert.IsTrue(VenueRaceBriefingService.IsRecordWindLegal("800m", 2.1f));
        Assert.IsTrue(VenueRaceBriefingService.IsRecordWindLegal("1500m", 3f));
    }
}
