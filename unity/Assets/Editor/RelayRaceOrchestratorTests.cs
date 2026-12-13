using NUnit.Framework;
using UnityEngine;

/// <summary>Tests for the playable 4×100 m relay orchestration flow.</summary>
public class RelayRaceOrchestratorTests
{
    private static WorldGameState NewState() => new WorldGameState { athleteName = "Cyra" };

    [Test]
    public void Start_BuildsFourLegTeamIncludingPlayer()
    {
        var state = NewState();
        RelayRaceOrchestrator.Start(state, seed: 42);

        Assert.IsTrue(RelayRaceOrchestrator.IsActive(state));
        var session = state.relaySession;
        Assert.AreEqual(RelayRaceOrchestrator.LegCount, session.legRunnerNames.Length);
        Assert.AreEqual(RelayRaceOrchestrator.LegCount, session.legFlatTimes.Length);
        Assert.Contains("Cyra", session.legRunnerNames, "player runs one of the legs");
        Assert.AreEqual("Cyra", session.legRunnerNames[session.playerLegIndex], "playerLegIndex points at the player");
        foreach (var time in session.legFlatTimes)
        {
            Assert.That(time, Is.InRange(9.5f, 13.5f), "all flat times are plausible 100 m times");
        }
    }

    [Test]
    public void Start_IsDeterministicPerSeed()
    {
        var a = NewState();
        var b = NewState();
        RelayRaceOrchestrator.Start(a, seed: 7);
        RelayRaceOrchestrator.Start(b, seed: 7);

        CollectionAssert.AreEqual(a.relaySession.legRunnerNames, b.relaySession.legRunnerNames);
        CollectionAssert.AreEqual(a.relaySession.rivalTeamTimes, b.relaySession.rivalTeamTimes);
    }

    [Test]
    public void FullFlow_GoodExchangesBeatFlatSum()
    {
        var state = NewState();
        RelayRaceOrchestrator.Start(state, seed: 11);

        Assert.IsTrue(RelayRaceOrchestrator.SubmitExchange(state, 0.9f));
        Assert.IsTrue(RelayRaceOrchestrator.SubmitExchange(state, 0.85f));
        Assert.IsFalse(RelayRaceOrchestrator.IsReadyToResolve(state), "two exchanges are not enough");
        Assert.IsTrue(RelayRaceOrchestrator.SubmitExchange(state, 0.95f));
        Assert.IsTrue(RelayRaceOrchestrator.IsReadyToResolve(state));
        Assert.IsFalse(RelayRaceOrchestrator.SubmitExchange(state, 0.5f), "fourth exchange is rejected");

        var outcome = RelayRaceOrchestrator.Resolve(state);
        Assert.IsNotNull(outcome);
        Assert.IsFalse(outcome.disqualified);

        float flatSum = 0f;
        foreach (var t in state.relaySession.legFlatTimes) flatSum += t;
        Assert.Less(outcome.totalTime, flatSum, "flying starts make the relay faster than the flat sum");
        Assert.That(outcome.place, Is.InRange(1, outcome.teamCount));
        Assert.AreEqual(4, outcome.teamCount, "player team + 3 rival teams");
    }

    [Test]
    public void BotchedExchange_Disqualifies()
    {
        var state = NewState();
        RelayRaceOrchestrator.Start(state, seed: 3);
        RelayRaceOrchestrator.SubmitExchange(state, 0.9f);
        RelayRaceOrchestrator.SubmitExchange(state, 0.02f);   // dropped baton
        RelayRaceOrchestrator.SubmitExchange(state, 0.9f);

        var outcome = RelayRaceOrchestrator.Resolve(state);
        Assert.IsTrue(outcome.disqualified);
        Assert.AreEqual(0, outcome.place, "a DQ has no placing");
        Assert.IsNotEmpty(outcome.dqReason);
    }

    [Test]
    public void Resolve_RequiresAllExchanges()
    {
        var state = NewState();
        RelayRaceOrchestrator.Start(state, seed: 5);
        RelayRaceOrchestrator.SubmitExchange(state, 0.8f);

        Assert.IsNull(RelayRaceOrchestrator.Resolve(state), "cannot resolve mid-race");
    }

    [Test]
    public void Finish_ClearsSession()
    {
        var state = NewState();
        RelayRaceOrchestrator.Start(state, seed: 9);
        RelayRaceOrchestrator.Finish(state);

        Assert.IsFalse(RelayRaceOrchestrator.IsActive(state));
        Assert.IsNull(state.relaySession);
    }

    [Test]
    public void PlayerFlatHundred_UsesPRWhenAvailable()
    {
        var state = NewState();
        state.personalRecords.Add(new WorldPersonalRecordEntry { eventName = "100m", bestTime = 10.42f });
        Assert.AreEqual(10.42f, RelayRaceOrchestrator.PlayerFlatHundred(state), 1e-4f);
    }

    [Test]
    public void PlayerFlatHundred_FallsBackToSpeedStat()
    {
        var state = NewState();
        var derived = RelayRaceOrchestrator.PlayerFlatHundred(state);
        Assert.That(derived, Is.InRange(9.8f, 12.4f), "stat-derived time stays in the human range");
    }

    [Test]
    public void FinishedSession_StaysInactiveAfterSaveRoundTrip()
    {
        // JsonUtility deserializes a null session as an empty instance —
        // IsActive must not be fooled by it.
        var state = NewState();
        RelayRaceOrchestrator.Start(state, seed: 13);
        RelayRaceOrchestrator.Finish(state);

        var restored = JsonUtility.FromJson<WorldGameState>(JsonUtility.ToJson(state));
        Assert.IsFalse(RelayRaceOrchestrator.IsActive(restored),
            "a cleared relay must stay inactive across save/load");
    }

    [Test]
    public void Session_SurvivesSaveRoundTrip()
    {
        var state = NewState();
        RelayRaceOrchestrator.Start(state, seed: 21);
        RelayRaceOrchestrator.SubmitExchange(state, 0.7f);

        var json = JsonUtility.ToJson(state);
        var restored = JsonUtility.FromJson<WorldGameState>(json);

        Assert.IsTrue(RelayRaceOrchestrator.IsActive(restored), "relay survives serialization");
        Assert.AreEqual(1, RelayRaceOrchestrator.ExchangesSubmitted(restored));
        CollectionAssert.AreEqual(state.relaySession.legRunnerNames, restored.relaySession.legRunnerNames);
    }
}
