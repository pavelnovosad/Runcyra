using System.Collections.Generic;
using NUnit.Framework;

/// <summary>Tests for AI rival generation and live standings in combined events.</summary>
public class CombinedEventAiTests
{
    [Test]
    public void GenerateField_IsDeterministicForASeed()
    {
        var a = CombinedEventAiService.GenerateField(false, 7, 8000, seed: 42);
        var b = CombinedEventAiService.GenerateField(false, 7, 8000, seed: 42);

        Assert.AreEqual(a.Count, b.Count);
        for (int i = 0; i < a.Count; i++)
        {
            Assert.AreEqual(a[i].Total, b[i].Total);
            CollectionAssert.AreEqual(a[i].eventPoints, b[i].eventPoints);
        }
    }

    [Test]
    public void GenerateField_HasCorrectShapeAndPlausibleTotals()
    {
        var field = CombinedEventAiService.GenerateField(heptathlon: false, count: 9, targetAverageScore: 8000, seed: 1);
        Assert.AreEqual(9, field.Count);
        foreach (var ai in field)
        {
            Assert.AreEqual(10, ai.eventPoints.Length);          // decathlon = 10 events
            Assert.That(ai.Total, Is.EqualTo(8000).Within(900)); // clustered around the tier average
        }
    }

    [Test]
    public void GenerateField_Heptathlon_HasSevenEvents()
    {
        var field = CombinedEventAiService.GenerateField(heptathlon: true, count: 5, targetAverageScore: 6200, seed: 3);
        foreach (var ai in field)
        {
            Assert.AreEqual(7, ai.eventPoints.Length);
        }
    }

    [Test]
    public void Standings_AreRankedAndIncludeThePlayer()
    {
        var field = CombinedEventAiService.GenerateField(false, 5, 7000, seed: 9);
        var session = CombinedEventService.Start(false);
        // Player posts a very strong opening event so they should lead after event 1.
        CombinedEventService.RecordResult(session, 10.2f); // ~1080 on the 100 m

        var standings = CombinedEventAiService.BuildStandings(session, field, "Hero");

        Assert.AreEqual(6, standings.Count);                 // player + 5 rivals
        Assert.AreEqual(1, standings[0].rank);
        // Ranks are non-decreasing and points sorted descending.
        for (int i = 1; i < standings.Count; i++)
        {
            Assert.GreaterOrEqual(standings[i - 1].points, standings[i].points);
            Assert.GreaterOrEqual(standings[i].rank, standings[i - 1].rank);
        }
        Assert.IsTrue(standings.Exists(s => s.isPlayer && s.name == "Hero"));
    }

    [Test]
    public void Standings_OnlyCountCompletedEvents()
    {
        var field = CombinedEventAiService.GenerateField(false, 4, 8000, seed: 7);
        var session = CombinedEventService.Start(false);

        // No events done yet → every AI shows 0 points so far, player shows 0.
        var atStart = CombinedEventAiService.BuildStandings(session, field, "Hero");
        foreach (var s in atStart)
        {
            Assert.AreEqual(0, s.points);
        }

        // After one event, AI totals reflect only their first event's points.
        CombinedEventService.RecordResult(session, 11.0f);
        var after = CombinedEventAiService.BuildStandings(session, field, "Hero");
        foreach (var s in after)
        {
            if (!s.isPlayer)
            {
                Assert.Greater(s.points, 0);
                Assert.Less(s.points, 1101); // a single event's points, not the full total
            }
        }
    }

    [Test]
    public void PlayerRank_ReflectsStandingPosition()
    {
        var field = CombinedEventAiService.GenerateField(false, 5, 7000, seed: 2);
        var session = CombinedEventService.Start(false);
        CombinedEventService.RecordResult(session, 10.2f); // strong → likely rank 1

        int rank = CombinedEventAiService.PlayerRank(session, field, "Hero");
        Assert.GreaterOrEqual(rank, 1);
        Assert.LessOrEqual(rank, 6);
    }
}
