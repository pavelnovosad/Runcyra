using NUnit.Framework;
using FE = FieldEventPerformanceService.FieldEvent;
using Dec = CombinedEventScoringService.DecathlonEvent;

/// <summary>
/// Tests for the stat-driven field-event performance model and its end-to-end integration with
/// the combined-event scoring system (a full simulated decathlon).
/// </summary>
public class FieldEventPerformanceTests
{
    private static WorldGameState Athlete(int strength, int technique, int speed)
        => new WorldGameState { strength = strength, technique = technique, speed = speed, acceleration = speed };

    [Test]
    public void LowInput_IsFoul_WithNoMark()
    {
        var r = FieldEventPerformanceService.Compute(FE.ShotPut, Athlete(70, 70, 50), inputQuality: 0.0f);
        Assert.IsTrue(r.foul);
        Assert.AreEqual(0f, r.result);
    }

    [Test]
    public void StrongerAthlete_ThrowsFarther()
    {
        var strong = FieldEventPerformanceService.Compute(FE.ShotPut, Athlete(90, 50, 50), 0.7f);
        var weak = FieldEventPerformanceService.Compute(FE.ShotPut, Athlete(30, 50, 50), 0.7f);
        Assert.Greater(strong.result, weak.result);
        Assert.IsFalse(strong.foul);
    }

    [Test]
    public void BetterExecution_ScoresHigher()
    {
        var good = FieldEventPerformanceService.Compute(FE.Javelin, Athlete(70, 70, 70), 0.9f);
        var poor = FieldEventPerformanceService.Compute(FE.Javelin, Athlete(70, 70, 70), 0.3f);
        Assert.Greater(good.result, poor.result);
    }

    [Test]
    public void Results_StayWithinRealisticBands()
    {
        var shot = FieldEventPerformanceService.Compute(FE.ShotPut, Athlete(99, 99, 99), 1.0f);
        Assert.LessOrEqual(shot.result, 23.5f);   // band max ≈ 23 m
        Assert.GreaterOrEqual(shot.result, 8.0f);

        var hj = FieldEventPerformanceService.Compute(FE.HighJump, Athlete(50, 50, 50), 0.5f);
        Assert.LessOrEqual(hj.result, 2.45f);
        Assert.GreaterOrEqual(hj.result, 1.50f);
    }

    [Test]
    public void Compute_IsDeterministic()
    {
        var a = FieldEventPerformanceService.Compute(FE.Discus, Athlete(60, 65, 55), 0.6f);
        var b = FieldEventPerformanceService.Compute(FE.Discus, Athlete(60, 65, 55), 0.6f);
        Assert.AreEqual(a.result, b.result);
    }

    [Test]
    public void ToScoringUnit_ConvertsBarsToCentimetres_LeavesThrowsInMetres()
    {
        Assert.AreEqual(230f, FieldEventPerformanceService.ToScoringUnit(FE.HighJump, 2.30f), 0.001f);
        Assert.AreEqual(580f, FieldEventPerformanceService.ToScoringUnit(FE.PoleVault, 5.80f), 0.001f);
        Assert.AreEqual(20.5f, FieldEventPerformanceService.ToScoringUnit(FE.ShotPut, 20.5f), 0.001f);
    }

    [Test]
    public void FullDecathlon_EliteAthlete_ScoresLikeACompetentDecathlete()
    {
        var state = Athlete(85, 85, 85);
        var s = CombinedEventService.Start(heptathlon: false);

        // Plausible elite-decathlete marks for the track + long jump events (the ones not driven
        // by FieldEventPerformanceService).
        float TrackOrLongJump(Dec ev) => ev switch
        {
            Dec.M100 => 10.7f,        // seconds
            Dec.LongJump => 740f,     // centimetres
            Dec.M400 => 48.0f,        // seconds
            Dec.M110H => 14.6f,       // seconds
            Dec.M1500 => 270f,        // seconds (4:30)
            _ => 0f,
        };

        foreach (var ev in CombinedEventScoringService.DecathlonOrder)
        {
            float performance;
            var field = FieldEventPerformanceService.FromDecathlon(ev);
            if (field.HasValue)
            {
                var fr = FieldEventPerformanceService.Compute(field.Value, state, inputQuality: 0.85f);
                performance = FieldEventPerformanceService.ToScoringUnit(field.Value, fr.result);
            }
            else
            {
                performance = TrackOrLongJump(ev);
            }

            CombinedEventService.RecordResult(s, performance);
        }

        Assert.IsTrue(CombinedEventService.IsComplete(s));
        Assert.AreEqual(10, s.entries.Count);
        // A strong all-round athlete should land a competitive multi-thousand-point total.
        Assert.Greater(CombinedEventService.TotalPoints(s), 6000);
    }
}
