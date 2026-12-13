using NUnit.Framework;
using UnityEngine;

/// <summary>
/// Tests for relay rewards / team record bookkeeping and the JsonUtility
/// null-session persistence fix shared by relays and combined events.
/// </summary>
public class RelayRewardAndPersistenceTests
{
    private static WorldGameState NewState() => new WorldGameState { athleteName = "Cyra" };

    // ── Relay rewards ─────────────────────────────────────────────────────────

    private static RelayRaceOutcome Outcome(int place, float totalTime, bool dq = false, float timeSaved = 2.0f)
        => new RelayRaceOutcome
        {
            disqualified = dq,
            place = dq ? 0 : place,
            teamCount = 4,
            totalTime = totalTime,
            timeSavedVsFlatSum = timeSaved,
        };

    [Test]
    public void Win_PaysTopCoinsFansAndSetsTeamRecord()
    {
        var state = NewState();
        var reward = RelayRewardService.Apply(state, Outcome(1, 39.42f));

        Assert.AreEqual(120, reward.coins);
        Assert.AreEqual(48, reward.fans, "4 teams, P1 → (4-1+1)*12");
        Assert.Greater(reward.xp, 0);
        Assert.IsTrue(reward.isTeamRecord, "first relay always sets the record");
        Assert.AreEqual(120, state.coins);
        Assert.AreEqual(48, state.fans);
    }

    [Test]
    public void FasterRelay_BreaksExistingRecord_SlowerDoesNot()
    {
        var state = NewState();
        RelayRewardService.Apply(state, Outcome(2, 40.10f));

        var slower = RelayRewardService.Apply(state, Outcome(1, 41.00f));
        Assert.IsFalse(slower.isTeamRecord);
        Assert.AreEqual(40.10f, slower.previousBest, 1e-3f);

        var faster = RelayRewardService.Apply(state, Outcome(1, 39.80f));
        Assert.IsTrue(faster.isTeamRecord);

        foreach (var record in state.personalRecords)
        {
            if (record.eventName == RelayRewardService.RelayEventName)
            {
                Assert.AreEqual(39.80f, record.bestTime, 1e-3f, "record stores the fastest time");
                return;
            }
        }
        Assert.Fail("relay record entry missing");
    }

    [Test]
    public void SharpExchanges_EarnTechniqueBonus()
    {
        var state = NewState();
        var reward = RelayRewardService.Apply(state, Outcome(3, 40.5f, timeSaved: 2.7f));
        Assert.AreEqual(40 + 15, reward.coins, "P3 base + exchange bonus");
    }

    [Test]
    public void Disqualification_PaysConsolationOnly()
    {
        var state = NewState();
        var reward = RelayRewardService.Apply(state, Outcome(0, 0f, dq: true));

        Assert.AreEqual(5, reward.coins);
        Assert.AreEqual(0, reward.fans);
        Assert.IsFalse(reward.isTeamRecord);
        foreach (var record in state.personalRecords)
        {
            Assert.AreNotEqual(RelayRewardService.RelayEventName, record.eventName,
                "a DQ never creates a record entry");
        }
    }

    [Test]
    public void SuperhumanRelay_FlagsWorldRecord_NormalDoesNot()
    {
        var state = NewState();
        var normal = RelayRewardService.Apply(state, Outcome(1, 39.90f));
        Assert.IsFalse(normal.isWorldRecord, "a normal winning time is no WR");

        var state2 = NewState();
        var wr = RelayRewardService.Apply(state2, Outcome(1, 36.50f));
        Assert.IsTrue(wr.isWorldRecord, "36.50 beats the 36.84 men's baseline");

        var state3 = NewState();
        state3.runnerGender = "female";
        var wrF = RelayRewardService.Apply(state3, Outcome(1, 40.00f));
        Assert.IsTrue(wrF.isWorldRecord, "40.00 beats the 40.82 women's baseline");
    }

    [Test]
    public void BatonMesh_IsValidAndHandSized()
    {
        var mesh = FieldImplementMeshFactory.BuildBaton();
        Assert.IsNotNull(mesh);
        Assert.Greater(mesh.vertexCount, 0);
        // A baton with vertices and no triangles draws nothing, and the index
        // check below passes over an empty list without looking at anything.
        Assert.Greater(mesh.triangles.Length, 0, "baton has triangles to draw");
        foreach (var index in mesh.triangles)
        {
            Assert.Less(index, mesh.vertexCount, "triangle indices must reference real vertices");
        }
        var size = mesh.bounds.size;
        Assert.AreEqual(0.30f, size.y, 0.02f, "WA baton length ≈ 30 cm");
        Assert.AreEqual(0.038f, size.x, 0.006f, "WA baton diameter ≈ 38 mm");
    }

    [Test]
    public void AttachBaton_PutsBatonInRightHandAndRemovesIt()
    {
        var runner = new GameObject("BatonRunner").transform;
        try
        {
            RunCyra.Athlete.AthleteRigBuilder.Build(runner);
            var baton = RunCyra.Athlete.AthleteRigBuilder.AttachBaton(runner);
            Assert.IsNotNull(baton);
            Assert.AreEqual("Rig_HandR", baton.transform.parent.name, "baton sits in the right hand");

            var again = RunCyra.Athlete.AthleteRigBuilder.AttachBaton(runner);
            Assert.AreSame(baton, again, "attaching twice reuses the baton");

            RunCyra.Athlete.AthleteRigBuilder.AttachBaton(runner, attached: false);
            Assert.IsNull(RunCyra.Athlete.AthleteRigBuilder.FindDeep(runner, "RelayBaton"),
                "detaching removes the baton");
        }
        finally
        {
            Object.DestroyImmediate(runner.gameObject);
        }
    }

    // ── JsonUtility null-session persistence fix ─────────────────────────────

    [Test]
    public void FreshState_RoundTrip_HasNoActiveCombinedEvent()
    {
        var restored = JsonUtility.FromJson<WorldGameState>(JsonUtility.ToJson(NewState()));
        Assert.IsFalse(CombinedEventOrchestrator.IsActive(restored),
            "an empty deserialized session must not read as an active decathlon");
    }

    [Test]
    public void StartedCombinedEvent_RoundTrip_StaysActive()
    {
        var state = NewState();
        CombinedEventOrchestrator.Start(state, heptathlon: false, seed: 1);

        var restored = JsonUtility.FromJson<WorldGameState>(JsonUtility.ToJson(state));
        Assert.IsTrue(CombinedEventOrchestrator.IsActive(restored));
    }

    [Test]
    public void LegacySaveMidEvent_StillReadsActive()
    {
        // Saves written before the `started` flag existed: flag false, but real progress.
        var state = NewState();
        state.combinedEventSession = new CombinedEventSession { currentIndex = 3 };
        Assert.IsTrue(CombinedEventOrchestrator.IsActive(state),
            "recorded progress marks a legacy session active");
    }
}
