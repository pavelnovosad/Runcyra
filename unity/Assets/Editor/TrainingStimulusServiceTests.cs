using NUnit.Framework;

/// <summary>
/// Unit tests for the real-world-training → athlete-development loop
/// (<see cref="TrainingStimulusService"/>). Pure state logic, no save store involved.
/// </summary>
public class TrainingStimulusServiceTests
{
    private static WorldGameState NewAthlete()
    {
        // Defaults: recovery 50, endurance 50 → sustainable ≈ 25 + 20 + 12.5 = 57.5 km/week.
        return new WorldGameState { focusEvent = "100m" };
    }

    private static int TotalTrainingXp(WorldGameState state)
    {
        int sum = 0;
        foreach (var e in state.inventory)
        {
            if (e != null && e.itemId != null && e.itemId.StartsWith("xp_"))
            {
                sum += e.quantity;
            }
        }
        return sum;
    }

    [Test]
    public void HealthyWeek_GrantsXp_AndFormBoost_WithoutOverreach()
    {
        var s = NewAthlete();
        s.weeklyAccumulatedKm = 30f;     // below the ~57.5 sustainable limit
        s.todayDistanceKm = 10f;
        s.todayCalories = 700f;          // 70 kcal/km → moderate intensity

        int formBefore = s.form;
        var r = TrainingStimulusService.ApplyRealWorldTraining(s);

        Assert.IsTrue(r.applied);
        Assert.Greater(r.xpAwarded, 0);
        Assert.Greater(TotalTrainingXp(s), 0);
        Assert.IsFalse(r.overReached);
        Assert.AreEqual(0, r.injuryRiskDelta, "Healthy volume must not add injury risk.");
        Assert.GreaterOrEqual(s.form, formBefore, "Healthy training should not reduce form.");
        Assert.AreEqual(30f, s.trainingProcessedWeeklyKm, 0.001f);
    }

    [Test]
    public void RepeatedSync_SameWeek_DoesNotDoubleReward()
    {
        var s = NewAthlete();
        s.weeklyAccumulatedKm = 30f;
        s.todayDistanceKm = 10f;
        s.todayCalories = 700f;

        TrainingStimulusService.ApplyRealWorldTraining(s);
        int xpAfterFirst = TotalTrainingXp(s);

        // Same weekly total synced again — nothing new to process.
        var second = TrainingStimulusService.ApplyRealWorldTraining(s);

        Assert.IsFalse(second.applied);
        Assert.AreEqual(0, second.xpAwarded);
        Assert.AreEqual(xpAfterFirst, TotalTrainingXp(s), "A repeat sync must not grant XP again.");
    }

    [Test]
    public void WeekRollover_ProcessesNewDistanceAgain()
    {
        var s = NewAthlete();
        s.weeklyAccumulatedKm = 30f;
        s.todayDistanceKm = 10f;
        s.todayCalories = 700f;
        TrainingStimulusService.ApplyRealWorldTraining(s);

        // New week on the app side: weekly counter dropped below what we'd processed.
        s.weeklyAccumulatedKm = 6f;
        var r = TrainingStimulusService.ApplyRealWorldTraining(s);

        Assert.IsTrue(r.applied, "A fresh week's distance should process even if smaller.");
        Assert.AreEqual(6f, s.trainingProcessedWeeklyKm, 0.001f);
    }

    [Test]
    public void OverReaching_RaisesInjuryRisk_AndDentsForm()
    {
        var s = NewAthlete();
        s.weeklyAccumulatedKm = 120f;    // far above sustainable
        s.todayDistanceKm = 20f;
        s.todayCalories = 2000f;         // 100 kcal/km → high intensity

        int riskBefore = s.injuryRisk;
        int formBefore = s.form;
        var r = TrainingStimulusService.ApplyRealWorldTraining(s);

        Assert.IsTrue(r.applied);
        Assert.IsTrue(r.overReached);
        Assert.Greater(r.injuryRiskDelta, 0);
        Assert.Greater(s.injuryRisk, riskBefore);
        Assert.Less(r.formDelta, 0);
        Assert.Less(s.form, formBefore);
    }

    [Test]
    public void IntensityClassification_HardEffortBuildsSpeed_EasyLongBuildsEndurance()
    {
        var hard = NewAthlete();
        hard.weeklyAccumulatedKm = 8f;
        hard.todayDistanceKm = 8f;
        hard.todayCalories = 1200f;      // 150 kcal/km → intensity clamps to 1.0
        var hardResult = TrainingStimulusService.ApplyRealWorldTraining(hard);
        Assert.AreEqual("speed", hardResult.trainingType);

        var easy = NewAthlete();
        easy.weeklyAccumulatedKm = 12f;
        easy.todayDistanceKm = 12f;
        easy.todayCalories = 480f;       // 40 kcal/km → intensity 0 (easy)
        var easyResult = TrainingStimulusService.ApplyRealWorldTraining(easy);
        Assert.AreEqual("endurance", easyResult.trainingType);
    }

    [Test]
    public void BelowMinimumDistance_IsNoOp_ButSyncsMarker()
    {
        var s = NewAthlete();
        s.weeklyAccumulatedKm = 0.1f;    // under the processable threshold
        var r = TrainingStimulusService.ApplyRealWorldTraining(s);

        Assert.IsFalse(r.applied);
        Assert.AreEqual(0.1f, s.trainingProcessedWeeklyKm, 0.001f);
    }
}
