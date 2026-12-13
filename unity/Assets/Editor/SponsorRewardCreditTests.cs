using NUnit.Framework;

/// <summary>
/// The sponsor reward arrives as a running daily total, and the bridge
/// bootstraps several times per world entry plus on every app resume. Without a
/// watermark the same run was paid again on each of those, so a single session
/// was worth several times its intended value.
/// </summary>
public class SponsorRewardCreditTests
{
    private const string Today = "2026-08-26";
    private const string Tomorrow = "2026-08-27";

    private static WorldGameState NewAthlete()
    {
        return new WorldGameState { coins = 0 };
    }

    [Test]
    public void FirstCreditOfTheDayGrantsTheWholeTotal()
    {
        var state = NewAthlete();

        var result = SponsorRewardCredit.Apply(state, 60, 40, Today);

        Assert.AreEqual(60, result.Coins);
        Assert.AreEqual(40, result.Energy);
        Assert.AreEqual(60, state.coins);
    }

    [Test]
    public void RepeatedBootstrapsWithTheSameTotalGrantNothingMore()
    {
        var state = NewAthlete();
        SponsorRewardCredit.Apply(state, 60, 40, Today);

        // The 700 ms retry loop fires four more times, then the app resumes.
        for (int i = 0; i < 5; i++)
        {
            var repeat = SponsorRewardCredit.Apply(state, 60, 40, Today);
            Assert.AreEqual(0, repeat.Coins, "repeat " + i + " paid again");
            Assert.AreEqual(0, repeat.Energy, "repeat " + i + " paid again");
        }

        Assert.AreEqual(60, state.coins, "wallet inflated across bootstraps");
    }

    [Test]
    public void ASecondWorkoutTheSameDayPaysOnlyTheDifference()
    {
        var state = NewAthlete();
        SponsorRewardCredit.Apply(state, 60, 40, Today);

        var second = SponsorRewardCredit.Apply(state, 95, 62, Today);

        Assert.AreEqual(35, second.Coins);
        Assert.AreEqual(22, second.Energy);
        Assert.AreEqual(95, state.coins);
    }

    [Test]
    public void ANewDayStartsFromZeroAgain()
    {
        var state = NewAthlete();
        SponsorRewardCredit.Apply(state, 60, 40, Today);

        var nextDay = SponsorRewardCredit.Apply(state, 25, 10, Tomorrow);

        Assert.AreEqual(25, nextDay.Coins);
        Assert.AreEqual(85, state.coins, "yesterday's coins must survive the rollover");
        Assert.AreEqual(Tomorrow, state.sponsorCreditedDayKey);
    }

    [Test]
    public void AStaleBootstrapNeverClawsBackAPaidReward()
    {
        var state = NewAthlete();
        SponsorRewardCredit.Apply(state, 95, 62, Today);

        // An out-of-order message carrying an older, smaller total.
        var stale = SponsorRewardCredit.Apply(state, 60, 40, Today);

        Assert.AreEqual(0, stale.Coins);
        Assert.AreEqual(95, state.coins);
        Assert.AreEqual(95, state.sponsorCreditedCoins, "watermark went backwards");
    }

    [Test]
    public void AZeroRewardIsHarmless()
    {
        var state = NewAthlete();

        var result = SponsorRewardCredit.Apply(state, 0, 0, Today);

        Assert.AreEqual(0, result.Coins);
        Assert.AreEqual(0, state.coins);
    }

    [Test]
    public void DayKeyIsTakenFromTheIsoTimestamp()
    {
        Assert.AreEqual("2026-08-26", SponsorRewardCredit.DayKeyOf("2026-08-26T00:00:00.000"));
        Assert.AreEqual(string.Empty, SponsorRewardCredit.DayKeyOf(null));
        Assert.AreEqual(string.Empty, SponsorRewardCredit.DayKeyOf(""));
        Assert.AreEqual("2026", SponsorRewardCredit.DayKeyOf("2026"), "must not overrun a short string");
    }

    [Test]
    public void ANullStateIsIgnoredRatherThanThrowing()
    {
        var result = SponsorRewardCredit.Apply(null, 60, 40, Today);

        Assert.AreEqual(0, result.Coins);
        Assert.AreEqual(0, result.Energy);
    }
}
