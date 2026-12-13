using NUnit.Framework;
using UnityEngine;
using RunCyra.Race;

/// <summary>Tests for the live race telemetry HUD formatting helpers.</summary>
public class RaceTelemetryTests
{
    [Test]
    public void Cadence_MatchesBiomechanicalGaitTable()
    {
        // Cadence now comes from the gait table, so these assert real step rates
        // rather than the numbers a second hand-written table happened to hold.
        Assert.AreEqual(0f, RaceTelemetryService.EstimateCadenceSpm(0f), 0.01f, "standing still");
        Assert.AreEqual(0f, RaceTelemetryService.EstimateCadenceSpm(-3f), 0.01f, "negative clamps to zero");

        // A step rate is only meaningful next to the step length it implies, so
        // check the pair: speed / cadence must be a stride a human actually takes.
        foreach (var (speed, minStep, maxStep) in new[]
                 {
                     (3.2f, 1.05f, 1.35f),   // jog
                     (7.5f, 1.90f, 2.15f),   // tempo
                     (9.8f, 2.10f, 2.35f),   // 10.2 s hundred, average pace
                     (12.5f, 2.45f, 2.75f),  // world-record pace
                 })
        {
            float stepsPerSecond = RaceTelemetryService.EstimateCadenceSpm(speed) / 60f;
            Assert.Greater(stepsPerSecond, 0f, $"cadence at {speed} m/s");
            float stepLength = speed / stepsPerSecond;
            Assert.That(stepLength, Is.InRange(minStep, maxStep),
                $"step length at {speed} m/s is {stepLength:F2} m");
        }

        // No human sustains more than about five steps a second.
        Assert.Less(RaceTelemetryService.EstimateCadenceSpm(15f) / 60f, 5.0f,
            "cadence clamps below the human ceiling");
    }

    [Test]
    public void Cadence_InterpolatesBetweenAnchors()
    {
        // Halfway between 9 m/s (4.4 sps) and 11 m/s (5.0 sps) → 4.7 sps = 282 spm
        // 10 m/s sits between the 9.5 and 11.2 m/s anchors (4.32 and 4.71 steps/s).
        float expected = Mathf.Lerp(4.32f, 4.71f, Mathf.InverseLerp(9.5f, 11.2f, 10f)) * 60f;
        Assert.AreEqual(expected, RaceTelemetryService.EstimateCadenceSpm(10f), 1f);
    }

    [Test]
    public void FormatGap_SignsAndLevel()
    {
        Assert.AreEqual("+1.2 m", RaceTelemetryService.FormatGap(1.2f), "ahead is positive");
        Assert.AreEqual("-0.8 m", RaceTelemetryService.FormatGap(-0.8f), "behind is negative");
        Assert.AreEqual("LEVEL", RaceTelemetryService.FormatGap(0.02f), "tiny gaps read LEVEL");
        Assert.AreEqual("LEVEL", RaceTelemetryService.FormatGap(-0.04f), "tiny negative gap reads LEVEL");
    }

    [Test]
    public void MetricsBlock_ContainsAllTelemetry()
    {
        var block = RaceTelemetryService.BuildMetricsBlock(
            displayDistance: 47.3f, targetDistance: 100f, speedMs: 10f,
            combo: 12, cue: "Drive phase", gapMeters: 1.2f, hasGap: true);

        StringAssert.Contains("47.3/100 m", block);
        StringAssert.Contains("Gap +1.2 m", block);
        StringAssert.Contains("10.0 m/s", block);
        StringAssert.Contains("36.0 km/h", block);
        // 266 spm is 4.43 steps/s, which at 10 m/s is a 2.26 m stride — a real
        // sprinter's. Asserting the string keeps the HUD honest about the cadence
        // the legs are actually running at.
        StringAssert.Contains("266 spm", block);
        StringAssert.Contains("Cue Drive phase | Combo 12", block);
        Assert.AreEqual(3, block.Split('\n').Length, "three HUD lines");
    }

    [Test]
    public void StandingsLine_SortsByDistanceWithGaps()
    {
        var line = RaceTelemetryService.BuildStandingsLine(
            playerDistance: 50f,
            rivalDistances: new[] { 52.4f, 47.9f },
            rivalNames: new[] { "Rivera", "Stone" });

        Assert.AreEqual("1 Rivera · 2 YOU −2.4 · 3 Stone −4.5", line);
    }

    [Test]
    public void StandingsLine_PlayerLeadingShowsNoGapOnLeader()
    {
        var line = RaceTelemetryService.BuildStandingsLine(
            playerDistance: 60f,
            rivalDistances: new[] { 58.5f },
            rivalNames: new[] { "Rivera" });

        StringAssert.StartsWith("1 YOU · 2 Rivera −1.5", line);
    }

    [Test]
    public void StandingsLine_HandlesMissingNamesAndLongNames()
    {
        var line = RaceTelemetryService.BuildStandingsLine(
            playerDistance: 10f,
            rivalDistances: new[] { 12f, 11f },
            rivalNames: new[] { null, "Wolfgangenstein" });

        StringAssert.Contains("R1", line, "missing name falls back to lane tag");
        StringAssert.Contains("Wolfgang", line, "long names truncate to 8 chars");
        StringAssert.DoesNotContain("Wolfgangenstein", line);
    }

    [Test]
    public void StandingsLine_EmptyWithoutRivals()
    {
        Assert.AreEqual(string.Empty, RaceTelemetryService.BuildStandingsLine(10f, new float[0], new string[0]));
        Assert.AreEqual(string.Empty, RaceTelemetryService.BuildStandingsLine(10f, null, null));
    }

    [Test]
    public void MetricsBlock_AppendsStandingsAsFourthLine()
    {
        var block = RaceTelemetryService.BuildMetricsBlock(
            displayDistance: 50f, targetDistance: 100f, speedMs: 10f,
            combo: 3, cue: "Hold form", gapMeters: -2.4f, hasGap: true,
            standingsLine: "1 Rivera · 2 YOU −2.4");

        var lines = block.Split('\n');
        Assert.AreEqual(4, lines.Length, "standings adds a fourth HUD line");
        Assert.AreEqual("1 Rivera · 2 YOU −2.4", lines[3]);
    }

    [Test]
    public void MetricsBlock_OmitsGapWhenNoRivalData()
    {
        var block = RaceTelemetryService.BuildMetricsBlock(
            displayDistance: 0f, targetDistance: 100f, speedMs: 0f,
            combo: 0, cue: "Ready lane", gapMeters: 0f, hasGap: false);

        StringAssert.DoesNotContain("Gap", block);
        StringAssert.Contains("Dist 0.0/100 m", block);
    }
}
