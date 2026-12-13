using NUnit.Framework;
using FE = FieldEventPerformanceService.FieldEvent;

/// <summary>
/// Tests for the combined-event orchestrator (the integration layer the scene/bridge calls) and
/// for persistence of an in-progress decathlon through the save store.
/// </summary>
public class CombinedEventOrchestratorTests
{
    [SetUp]
    public void SetUp() => SaveStoreTestUtil.ResetStore();

    [TearDown]
    public void TearDown() => SaveStoreTestUtil.ResetStore();

    private static WorldGameState Athlete() => new WorldGameState
    {
        athleteName = "Hero", strength = 70, technique = 65, speed = 68, acceleration = 68,
    };

    [Test]
    public void Start_ActivatesEvent_WithRivalField()
    {
        var s = Athlete();
        CombinedEventOrchestrator.Start(s, heptathlon: false, seed: 1, rivalCount: 7);
        Assert.IsTrue(CombinedEventOrchestrator.IsActive(s));
        Assert.IsFalse(CombinedEventOrchestrator.IsComplete(s));
        Assert.AreEqual("100 m", CombinedEventOrchestrator.CurrentEventLabel(s));
        Assert.AreEqual(7, s.combinedEventRivals.Count);
    }

    [Test]
    public void SubmitTrackResult_AwardsPointsAndAdvances()
    {
        var s = Athlete();
        CombinedEventOrchestrator.Start(s, false, 1);
        int pts = CombinedEventOrchestrator.SubmitScoringPerformance(s, 10.8f); // 100 m time
        Assert.Greater(pts, 0);
        Assert.AreEqual(pts, CombinedEventOrchestrator.TotalPoints(s));
        Assert.AreEqual("Long Jump", CombinedEventOrchestrator.CurrentEventLabel(s));
    }

    [Test]
    public void SubmitFieldAttempt_ComputesMarkAndScores()
    {
        var s = Athlete();
        CombinedEventOrchestrator.Start(s, false, 1);
        CombinedEventOrchestrator.SubmitScoringPerformance(s, 10.8f);  // 100 m
        CombinedEventOrchestrator.SubmitScoringPerformance(s, 720f);   // Long Jump (cm)

        int before = CombinedEventOrchestrator.TotalPoints(s);
        var mark = CombinedEventOrchestrator.SubmitFieldAttempt(s, FE.ShotPut, inputQuality: 0.8f);

        Assert.IsFalse(mark.foul);
        Assert.Greater(mark.result, 8f);   // a real shot-put distance in metres
        Assert.Greater(CombinedEventOrchestrator.TotalPoints(s), before);
    }

    [Test]
    public void Standings_IncludePlayerAndRivals()
    {
        var s = Athlete();
        CombinedEventOrchestrator.Start(s, false, 3, rivalCount: 5);
        CombinedEventOrchestrator.SubmitScoringPerformance(s, 10.4f);
        var standings = CombinedEventOrchestrator.Standings(s, "Hero");
        Assert.AreEqual(6, standings.Count); // player + 5 rivals
        Assert.IsTrue(standings.Exists(x => x.isPlayer));
    }

    [Test]
    public void Finish_ClearsTheEvent()
    {
        var s = Athlete();
        CombinedEventOrchestrator.Start(s, false, 1);
        CombinedEventOrchestrator.Finish(s);
        Assert.IsFalse(CombinedEventOrchestrator.IsActive(s));
        Assert.IsNull(s.combinedEventSession);
    }

    [Test]
    public void InProgressEvent_SurvivesA_SaveLoadRoundTrip()
    {
        // Drive a couple of events, persist, drop the cache, reload — the session + rivals must
        // come back intact (proves the new WorldGameState fields serialize).
        var s = WorldGameStateStore.Load();
        s.athleteName = "Hero";
        CombinedEventOrchestrator.Start(s, heptathlon: false, seed: 9, rivalCount: 6);
        CombinedEventOrchestrator.SubmitScoringPerformance(s, 10.9f);
        CombinedEventOrchestrator.SubmitScoringPerformance(s, 700f);
        int expectedTotal = CombinedEventOrchestrator.TotalPoints(s);
        int rivalPoints0 = s.combinedEventRivals[0].eventPoints[0];
        WorldGameStateStore.Save(s);

        SaveStoreTestUtil.ClearCache();
        var reloaded = WorldGameStateStore.Load();

        Assert.IsTrue(CombinedEventOrchestrator.IsActive(reloaded), "Active event must persist");
        Assert.AreEqual(2, reloaded.combinedEventSession.entries.Count);
        Assert.AreEqual(expectedTotal, CombinedEventOrchestrator.TotalPoints(reloaded));
        Assert.AreEqual(6, reloaded.combinedEventRivals.Count, "Rival field must persist");
        Assert.AreEqual(rivalPoints0, reloaded.combinedEventRivals[0].eventPoints[0]);
        Assert.AreEqual("Shot Put", CombinedEventOrchestrator.CurrentEventLabel(reloaded));
    }
}
