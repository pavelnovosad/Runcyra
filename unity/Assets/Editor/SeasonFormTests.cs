using NUnit.Framework;
using SF = SeasonFormService;

/// <summary>Tests for season periodisation / form peaking.</summary>
public class SeasonFormTests
{
    private static SF.SeasonPlan Plan(int peakWeek, float fitness, float taper) =>
        new SF.SeasonPlan { peakWeek = peakWeek, baseFitness = fitness, taperQuality = taper };

    [Test]
    public void FormPeaksAtTheTargetWeek()
    {
        var plan = Plan(peakWeek: 20, fitness: 0.8f, taper: 0.9f);
        float atPeak = SF.FormAtWeek(plan, 20);
        float wellBefore = SF.FormAtWeek(plan, 10);
        float after = SF.FormAtWeek(plan, 24);
        Assert.Greater(atPeak, wellBefore);
        Assert.Greater(atPeak, after);
    }

    [Test]
    public void BetterTaper_RaisesPeakForm()
    {
        float good = SF.PeakForm(Plan(20, 0.8f, 0.95f));
        float poor = SF.PeakForm(Plan(20, 0.8f, 0.2f));
        Assert.Greater(good, poor);
    }

    [Test]
    public void PeakAlignedToChampionship_BeatsAMistimedPeak()
    {
        int champ = 20;
        float aligned = SF.FormAtWeek(Plan(peakWeek: 20, fitness: 0.8f, taper: 0.9f), champ);
        float early = SF.FormAtWeek(Plan(peakWeek: 12, fitness: 0.8f, taper: 0.9f), champ);
        Assert.Greater(aligned, early, "Peaking on the championship week beats peaking too early");
    }

    [Test]
    public void FormDecaysFasterAfterThePeakThanBefore()
    {
        var plan = Plan(20, 0.8f, 0.9f);
        float threeBefore = SF.FormAtWeek(plan, 17);
        float threeAfter = SF.FormAtWeek(plan, 23);
        Assert.Less(threeAfter, threeBefore, "Post-peak let-down is steeper than the build-up");
    }

    [Test]
    public void FormStaysWithinBounds()
    {
        var plan = Plan(20, 0.8f, 1.0f);
        for (int w = 1; w <= 30; w++)
        {
            float f = SF.FormAtWeek(plan, w);
            Assert.That(f, Is.InRange(0f, 0.8f * (1f + SF.PeakBonus) + 0.0001f));
            Assert.GreaterOrEqual(f, 0.8f - 0.0001f); // never below base fitness
        }
    }

    [Test]
    public void PeakAlignment_IsHighOnTarget_LowWhenMistimed()
    {
        Assert.Greater(SF.PeakAlignment(Plan(20, 0.8f, 0.9f), 20), 0.95f);
        Assert.Less(SF.PeakAlignment(Plan(8, 0.8f, 0.9f), 20), 0.95f);
    }
}
