using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;

/// <summary>
/// The numbers behind what the athletes look like: the cadence the legs are
/// driven at, and the way each rival paces their race.
/// </summary>
public class GaitAndFieldBehaviourTests
{
    [Test]
    public void CadenceRisesWithSpeedAllTheWayUp()
    {
        // Nobody takes fewer steps per second as they speed up. The table is
        // interpolated, so this walks between the anchors as well as across them.
        float previous = -1f;
        for (float v = 0.5f; v <= 13f; v += 0.1f)
        {
            float sps = AthleteProceduralAnimation.StepsPerSecondAt(v);
            Assert.GreaterOrEqual(sps, previous - 0.0001f,
                $"cadence fell from {previous:F3} to {sps:F3} between {v - 0.1f:F1} and {v:F1} m/s");
            previous = sps;
        }
    }

    [Test]
    public void StrideLengthIsHumanAtEverySpeed()
    {
        // Step length = speed / cadence. A walk is about 0.75 m, a jog 1.2, and
        // the longest stride ever measured in a 100 m is about 2.7. A table that
        // drifts from the speeds it is indexed by shows up here as a runner
        // gliding — legs turning over at a rate that does not carry them along.
        for (float v = 1.4f; v <= 12.5f; v += 0.1f)
        {
            float sps = AthleteProceduralAnimation.StepsPerSecondAt(v);
            Assert.Greater(sps, 0f, $"no cadence at {v:F1} m/s");

            float step = v / sps;
            Assert.That(step, Is.InRange(0.6f, 2.8f),
                $"{v:F1} m/s at {sps:F2} steps/s is a {step:F2} m stride");
        }
    }

    [Test]
    public void StrideLengthGrowsWithSpeed()
    {
        // Runners go faster by lengthening the stride as well as quickening it.
        float slow = 4f / AthleteProceduralAnimation.StepsPerSecondAt(4f);
        float mid  = 8f / AthleteProceduralAnimation.StepsPerSecondAt(8f);
        float fast = 12f / AthleteProceduralAnimation.StepsPerSecondAt(12f);

        Assert.Less(slow, mid, "stride at 4 m/s should be shorter than at 8");
        Assert.Less(mid, fast, "stride at 8 m/s should be shorter than at 12");
    }

    [Test]
    public void StandingStillIsNotAGait()
    {
        Assert.AreEqual(0f, AthleteProceduralAnimation.StepsPerSecondAt(0f), 0.0001f);
        Assert.AreEqual(0f, AthleteProceduralAnimation.StepsPerSecondAt(-1f), 0.0001f);
    }

    [Test]
    public void AFinishDipIsTheLastStrideAndNotTheLastLap()
    {
        // The dip is a distance because it is a stride: the chest goes across the
        // line, once. It used to be the last 3 % of the race, which is right for a
        // 100 m by luck and means the last 45 m of a 1500 m — nearly a lap run
        // bent forward at 25 degrees.
        float dip = AthleteProceduralAnimation.FinishDipMetres;
        Assert.That(dip, Is.InRange(1.5f, 5f), $"a dip of {dip:F1} m is not a stride");

        // Being a distance rather than a fraction is the whole point, and it shows
        // up as the share of the race shrinking the longer the race gets. A rule
        // written as a percentage cannot do that.
        float previousShare = float.MaxValue;
        foreach (float distance in new[] { 60f, 100f, 400f, 800f, 1500f })
        {
            float share = dip / distance;
            Assert.Less(share, previousShare,
                $"over {distance} m the dip still covers {share:P2} of the race");
            previousShare = share;
        }

        // And over the longest track event it is a rounding error.
        Assert.Less(dip / 1500f, 0.005f, "the dip is a stride, not a lap");
    }

    [Test]
    public void RivalsRaceDifferentlyFromOneAnother()
    {
        // A field in which everyone runs the same shape of race is one opponent
        // drawn seven times.
        float FastStarterAt(float t)  => RaceAIBehaviorService.GetPaceMultiplierForBehavior(
                                             RaceAIBehaviorService.AiBehaviorType.FastStarter, t);
        float FinisherAt(float t)     => RaceAIBehaviorService.GetPaceMultiplierForBehavior(
                                             RaceAIBehaviorService.AiBehaviorType.StrongFinisher, t);

        // Early on the fast starter is ahead of the strong finisher's pace.
        Assert.Greater(FastStarterAt(0.15f), FinisherAt(0.15f),
            "the fast starter should be quicker than the finisher at 15 %");

        // By the line it is the other way round.
        Assert.Less(FastStarterAt(0.95f), FinisherAt(0.95f),
            "the strong finisher should be quicker than the fast starter at 95 %");

        // And each is true to their own name across their own race.
        Assert.Greater(FastStarterAt(0.2f), FastStarterAt(0.95f), "the fast starter fades");
        Assert.Greater(FinisherAt(0.95f), FinisherAt(0.3f), "the strong finisher surges");
    }

    [Test]
    public void NoRivalPacesThemselvesOutOfTheHumanRange()
    {
        // The multiplier scales an already-realistic target speed. Anything far
        // from 1 is a rival running a different sport.
        string[] behaviours =
        {
            RaceAIBehaviorService.AiBehaviorType.FastStarter, RaceAIBehaviorService.AiBehaviorType.StrongFinisher,
            RaceAIBehaviorService.AiBehaviorType.Pressure,    RaceAIBehaviorService.AiBehaviorType.Consistent,
            RaceAIBehaviorService.AiBehaviorType.PoorReactionHighSpeed, RaceAIBehaviorService.AiBehaviorType.HurdleRhythm,
            RaceAIBehaviorService.AiBehaviorType.LongRace,    RaceAIBehaviorService.AiBehaviorType.FalseStartRisk,
        };

        foreach (var behaviour in behaviours)
        {
            for (float t = 0f; t <= 1f; t += 0.05f)
            {
                float m = RaceAIBehaviorService.GetPaceMultiplierForBehavior(behaviour, t);
                Assert.That(m, Is.InRange(0.85f, 1.15f),
                    $"{behaviour} at {t:P0} paces at x{m:F3}");
            }
        }
    }
}
