using NUnit.Framework;
using TMPro;
using UnityEngine;

/// <summary>Tests for the combined-event scoreboard formatter and the procedural UI build.</summary>
public class CombinedEventScoreboardTests
{
    private static WorldGameState ActiveDecathlon(out string playerName)
    {
        playerName = "Hero";
        var s = new WorldGameState { athleteName = "Hero", strength = 60, technique = 60, speed = 60, acceleration = 60 };
        CombinedEventOrchestrator.Start(s, heptathlon: false, seed: 1, rivalCount: 5);
        return s;
    }

    [Test]
    public void Title_DescribesTheCurrentEvent()
    {
        var s = ActiveDecathlon(out _);
        string title = CombinedEventScoreboardFormatter.FormatTitle(s);
        StringAssert.Contains("DECATHLON", title);
        StringAssert.Contains("Event 1/10", title);
        StringAssert.Contains("100 m", title);
        StringAssert.Contains("Day 1", title);
    }

    [Test]
    public void Title_WhenNoEvent_SaysSo()
    {
        var s = new WorldGameState();
        StringAssert.Contains("No combined event", CombinedEventScoreboardFormatter.FormatTitle(s));
    }

    [Test]
    public void Standings_ListThePlayerWithAMarker()
    {
        var s = ActiveDecathlon(out var name);
        string standings = CombinedEventScoreboardFormatter.FormatStandings(s, name);
        StringAssert.Contains("Hero", standings);
        StringAssert.Contains("▶", standings);
        StringAssert.Contains("pts", standings);
    }

    [Test]
    public void Footer_ShowsTotalProjectionAndWorldRecord()
    {
        var s = ActiveDecathlon(out var name);
        string footer = CombinedEventScoreboardFormatter.FormatFooter(s, name);
        StringAssert.Contains("Total", footer);
        StringAssert.Contains("Projected", footer);
        StringAssert.Contains("Rank", footer);
        StringAssert.Contains("9126", footer); // decathlon WR points
    }

    [Test]
    public void Title_WhenComplete_SaysFinal()
    {
        var s = ActiveDecathlon(out _);
        for (int i = 0; i < 10; i++)
        {
            CombinedEventOrchestrator.SubmitScoringPerformance(s, 50f);
        }
        StringAssert.Contains("FINAL", CombinedEventScoreboardFormatter.FormatTitle(s));
    }

    [Test]
    public void ScoreboardUI_BuildsAndRenders()
    {
        var canvasGo = new GameObject("Canvas");
        try
        {
            var ui = canvasGo.AddComponent<CombinedEventScoreboardUI>();
            ui.Build(canvasGo.transform);
            Assert.IsTrue(ui.IsBuilt);

            var s = ActiveDecathlon(out var name);
            ui.Render(s, name);

            var title = canvasGo.transform.Find("CombinedEventScoreboard/Title").GetComponent<TMP_Text>();
            Assert.IsFalse(string.IsNullOrEmpty(title.text), "Title should be populated after Render");
        }
        finally
        {
            Object.DestroyImmediate(canvasGo);
        }
    }
}
