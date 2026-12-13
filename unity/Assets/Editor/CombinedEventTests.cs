using NUnit.Framework;
using Dec = CombinedEventScoringService.DecathlonEvent;
using Hep = CombinedEventScoringService.HeptathlonEvent;

/// <summary>
/// Tests for the combined-events (decathlon / heptathlon) scoring and session systems.
/// Reference performances are the canonical World Athletics ~1000-point marks.
/// </summary>
public class CombinedEventTests
{
    // ── Scoring table accuracy (≈1000-point reference performances) ─────────────────────────

    [Test]
    public void Decathlon_KnownThousandPointMarks_ScoreNear1000()
    {
        // 100 m in 10.395 s, Long Jump 7.76 m (776 cm), Shot Put 18.40 m, 400 m 46.17 s.
        Assert.That(CombinedEventScoringService.ScoreDecathlon(Dec.M100, 10.395f), Is.EqualTo(1000).Within(3));
        Assert.That(CombinedEventScoringService.ScoreDecathlon(Dec.LongJump, 776f), Is.EqualTo(1000).Within(3));
        Assert.That(CombinedEventScoringService.ScoreDecathlon(Dec.ShotPut, 18.40f), Is.EqualTo(1000).Within(3));
        Assert.That(CombinedEventScoringService.ScoreDecathlon(Dec.M400, 46.17f), Is.EqualTo(1000).Within(3));
    }

    [Test]
    public void Score_BelowBaseline_ReturnsZero_NotNegative()
    {
        // A 100 m slower than the 18 s baseline, and a long jump under the 2.20 m baseline.
        Assert.AreEqual(0, CombinedEventScoringService.ScoreDecathlon(Dec.M100, 20.0f));
        Assert.AreEqual(0, CombinedEventScoringService.ScoreDecathlon(Dec.LongJump, 200f));
    }

    [Test]
    public void Score_FasterTime_ScoresMoreThanSlowerTime()
    {
        int fast = CombinedEventScoringService.ScoreDecathlon(Dec.M100, 10.5f);
        int slow = CombinedEventScoringService.ScoreDecathlon(Dec.M100, 11.5f);
        Assert.Greater(fast, slow);
    }

    [Test]
    public void Score_LongerThrow_ScoresMoreThanShorterThrow()
    {
        int far = CombinedEventScoringService.ScoreDecathlon(Dec.Discus, 50f);
        int near = CombinedEventScoringService.ScoreDecathlon(Dec.Discus, 40f);
        Assert.Greater(far, near);
    }

    [Test]
    public void Heptathlon_KnownMarks_ScoreNear1000()
    {
        // 200 m in 23.80 s and Long Jump 6.48 m (648 cm) are close to 1000-point marks.
        Assert.That(CombinedEventScoringService.ScoreHeptathlon(Hep.M200, 23.80f), Is.EqualTo(1000).Within(6));
        Assert.That(CombinedEventScoringService.ScoreHeptathlon(Hep.LongJump, 648f), Is.EqualTo(1000).Within(6));
    }

    // ── Session flow ────────────────────────────────────────────────────────────────────────

    [Test]
    public void Decathlon_Session_RunsTenEvents_AndAccumulates()
    {
        var s = CombinedEventService.Start(heptathlon: false);
        Assert.AreEqual(10, CombinedEventService.EventCount(s));
        Assert.AreEqual(1, CombinedEventService.CurrentDay(s));
        Assert.AreEqual("100 m", CombinedEventService.CurrentEventLabel(s));

        // Feed a plausible performance into each event (units differ per event — we just need
        // monotonic accumulation and correct sequencing here).
        float[] perf = { 10.8f, 760f, 16.0f, 205f, 47.5f, 14.2f, 45f, 500f, 62f, 270f };
        int running = 0;
        for (int i = 0; i < perf.Length; i++)
        {
            int pts = CombinedEventService.RecordResult(s, perf[i]);
            running += pts;
            Assert.AreEqual(running, CombinedEventService.TotalPoints(s));
        }

        Assert.IsTrue(CombinedEventService.IsComplete(s));
        Assert.AreEqual(10, s.entries.Count);
        Assert.Greater(CombinedEventService.TotalPoints(s), 0);

        // Recording past the end is a safe no-op.
        Assert.AreEqual(0, CombinedEventService.RecordResult(s, 10f));
        Assert.AreEqual(10, s.entries.Count);
    }

    [Test]
    public void Decathlon_DaySplit_FirstFiveDayOne_RestDayTwo()
    {
        var s = CombinedEventService.Start(false);
        for (int i = 0; i < 5; i++)
        {
            Assert.AreEqual(1, CombinedEventService.CurrentDay(s));
            CombinedEventService.RecordResult(s, 50f);
        }
        Assert.AreEqual(2, CombinedEventService.CurrentDay(s));
    }

    [Test]
    public void Heptathlon_Session_HasSevenEvents_AndDaySplitAtFour()
    {
        var s = CombinedEventService.Start(heptathlon: true);
        Assert.AreEqual(7, CombinedEventService.EventCount(s));
        Assert.AreEqual("100 m Hurdles", CombinedEventService.CurrentEventLabel(s));

        for (int i = 0; i < 4; i++)
        {
            Assert.AreEqual(1, CombinedEventService.CurrentDay(s));
            CombinedEventService.RecordResult(s, 30f);
        }
        Assert.AreEqual(2, CombinedEventService.CurrentDay(s));
    }

    [Test]
    public void ProjectedFinalScore_ScalesFromCompletedEvents()
    {
        var s = CombinedEventService.Start(false);
        // One 900-point-ish event → projection ≈ 900 × 10.
        CombinedEventService.RecordResult(s, 10.6f); // ~950 pts on the 100 m
        int projection = CombinedEventService.ProjectedFinalScore(s);
        int single = CombinedEventService.TotalPoints(s);
        Assert.That(projection, Is.EqualTo(single * 10).Within(2));
    }
}
