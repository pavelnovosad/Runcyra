using NUnit.Framework;
using UnityEngine;
using RunCyra.Track;

/// <summary>
/// Verifies the 400 m oval against the published World Athletics figures. These
/// are the numbers a track is certified against, so every assertion here is a
/// real-world fact rather than a snapshot of our own maths.
/// </summary>
public class TrackGeometryTests
{
    private const float Cm = 0.01f;

    // ── Official lane table ──────────────────────────────────────────────────

    [Test]
    public void Lane1_LapIsExactly400Metres()
    {
        Assert.AreEqual(400.00f, TrackGeometry.LapLength(1), Cm);
    }

    [Test]
    public void LaneLaps_MatchTheOfficialTable()
    {
        // WA Track and Field Facilities Manual, theoretical lane distances.
        float[] official = { 400.00f, 407.67f, 415.33f, 423.00f, 430.66f, 438.33f, 446.00f, 453.66f };
        for (int lane = 1; lane <= 8; lane++)
        {
            Assert.AreEqual(official[lane - 1], TrackGeometry.LapLength(lane), Cm,
                $"lane {lane} lap length");
        }
    }

    [Test]
    public void HalfLap_IsExactly200MetresInLane1()
    {
        Assert.AreEqual(200.00f, TrackGeometry.HalfLapLength(1), Cm);
    }

    [Test]
    public void LaneRadii_StepByOneLaneWidth()
    {
        Assert.AreEqual(36.80f, TrackGeometry.LaneRadius(1), Cm);
        for (int lane = 2; lane <= 8; lane++)
        {
            Assert.AreEqual(TrackGeometry.LaneWidth,
                TrackGeometry.LaneRadius(lane) - TrackGeometry.LaneRadius(lane - 1), Cm);
        }
    }

    [Test]
    public void FullLapStagger_IsSevenPointSixSixMetresPerLane()
    {
        // Two turns of stagger over a 400 m race.
        for (int lane = 2; lane <= 8; lane++)
        {
            float expected = (lane - 1) * 7.6655f;
            Assert.AreEqual(expected, TrackGeometry.Stagger(lane, 2), Cm, $"lane {lane}");
            Assert.AreEqual(expected, TrackGeometry.LapLength(lane) - TrackGeometry.LapLength(1), Cm,
                $"lane {lane} stagger must equal the lap-length difference");
        }
    }

    // ── Path continuity and shape ────────────────────────────────────────────

    [Test]
    public void Path_IsContinuousAcrossEveryBendStraightJoin()
    {
        for (int lane = 1; lane <= 8; lane++)
        {
            float lap = TrackGeometry.LapLength(lane);
            float step = 0.001f;
            for (float s = 0f; s < lap; s += lap / 977f)   // prime-ish stride, hits all four joins
            {
                TrackGeometry.SampleOval(lane, s, out var a, out _);
                TrackGeometry.SampleOval(lane, s + step, out var b, out _);
                float moved = Vector3.Distance(a, b);
                Assert.AreEqual(step, moved, 0.0005f,
                    $"lane {lane} at s={s}: path must advance by arc length");
            }
        }
    }

    [Test]
    public void Heading_IsAlwaysUnitLengthAndTangentToTheMotion()
    {
        for (int lane = 1; lane <= 8; lane += 7)
        {
            float lap = TrackGeometry.LapLength(lane);
            for (float s = 0f; s < lap; s += lap / 401f)
            {
                TrackGeometry.SampleOval(lane, s, out var p0, out var f);
                TrackGeometry.SampleOval(lane, s + 0.05f, out var p1, out _);
                Assert.AreEqual(1f, f.magnitude, 1e-3f, $"heading unit length at s={s}");
                var motion = (p1 - p0).normalized;
                Assert.Greater(Vector3.Dot(motion, f), 0.999f,
                    $"lane {lane} at s={s}: heading must point along the motion");
            }
        }
    }

    [Test]
    public void PathWraps_SoOneLapReturnsToTheFinishLine()
    {
        for (int lane = 1; lane <= 8; lane++)
        {
            TrackGeometry.SampleOval(lane, 0f, out var finish, out _);
            TrackGeometry.SampleOval(lane, TrackGeometry.LapLength(lane), out var wrapped, out _);
            Assert.AreEqual(0f, Vector3.Distance(finish, wrapped), Cm, $"lane {lane}");
        }
    }

    [Test]
    public void EveryLaneStaysBetweenTheKerbAndTheOuterEdge()
    {
        var centre = new Vector3(TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ);
        for (int lane = 1; lane <= 8; lane++)
        {
            float lap = TrackGeometry.LapLength(lane);
            for (float s = 0f; s < lap; s += 0.5f)
            {
                TrackGeometry.SampleOval(lane, s, out var p, out _);
                var local = p - centre;
                // Distance from the oval's spine: on the straights measure across,
                // on the bends measure from the bend centre.
                float half = TrackGeometry.StraightLength * 0.5f;
                float dz = Mathf.Max(0f, Mathf.Abs(local.z) - half);
                float dist = Mathf.Sqrt(local.x * local.x + dz * dz);
                Assert.GreaterOrEqual(dist, TrackGeometry.KerbRadius - Cm,
                    $"lane {lane} at s={s} crossed inside the kerb");
                Assert.LessOrEqual(dist, TrackGeometry.OuterEdgeRadius + Cm,
                    $"lane {lane} at s={s} ran off the outer edge");
            }
        }
    }

    [Test]
    public void Curvature_IsZeroOnStraightsAndOneOverRadiusOnBends()
    {
        int lane = 4;
        float r = TrackGeometry.LaneRadius(lane);
        float bend = Mathf.PI * r;

        // Mid-bend.
        Assert.AreEqual(1f / r, TrackGeometry.Curvature(lane, bend * 0.5f, false), 1e-5f);
        // Mid back straight.
        Assert.AreEqual(0f, TrackGeometry.Curvature(lane, bend + TrackGeometry.StraightLength * 0.5f, false), 1e-5f);
        // A sprint never curves.
        Assert.AreEqual(0f, TrackGeometry.Curvature(lane, -50f, true), 1e-5f);
    }

    // ── World placement ──────────────────────────────────────────────────────

    [Test]
    public void FinishLine_LandsOnTheAuthoredSceneCoordinates()
    {
        for (int lane = 1; lane <= 8; lane++)
        {
            TrackGeometry.SampleOval(lane, 0f, out var p, out var f);
            Assert.AreEqual(92.6f, p.z, Cm, $"lane {lane} finish z");
            Assert.AreEqual(1f, f.z, 1e-4f, "runners cross the line heading +Z");
        }

        // Lane centres span the authored ±4.27 m band.
        TrackGeometry.SampleOval(1, 0f, out var inner, out _);
        TrackGeometry.SampleOval(8, 0f, out var outer, out _);
        Assert.AreEqual(-4.27f, inner.x, Cm);
        Assert.AreEqual(4.27f, outer.x, Cm);
    }

    [Test]
    public void Sprint100m_StartsExactly100MetresBeforeTheFinishOnTheStraight()
    {
        for (int lane = 1; lane <= 8; lane++)
        {
            var start = TrackGeometry.StartPosition(100f, lane);
            TrackGeometry.SampleOval(lane, 0f, out var finish, out _);
            Assert.AreEqual(100f, Vector3.Distance(start, finish), Cm, $"lane {lane}");
            Assert.AreEqual(-7.4f, start.z, Cm, $"lane {lane} start z");
            // No stagger on the straight: every lane starts on the same line.
            Assert.AreEqual(start.z, TrackGeometry.StartPosition(100f, 1).z, Cm);
        }
    }

    [Test]
    public void HundredAndTenHurdles_StillFitsOnTheSprintStraightSurface()
    {
        var start = TrackGeometry.StartPosition(110f, 1);
        float straightStartZ = TrackGeometry.WorldOriginZ - TrackGeometry.StraightLength * 0.5f
                             - TrackGeometry.SprintStraightExtension;
        Assert.GreaterOrEqual(start.z, straightStartZ,
            "the 110 mH start must sit on the paved straight extension");
    }

    [Test]
    public void OneLapRaces_AreStaggeredByTheLaneTable()
    {
        // 400 m: lane 1 starts on the finish line, each outer lane 7.67 m further on.
        var l1 = TrackGeometry.StartPosition(400f, 1);
        TrackGeometry.SampleOval(1, 0f, out var finish, out _);
        Assert.AreEqual(0f, Vector3.Distance(l1, finish), Cm,
            "lane 1's 400 m start is the finish line itself");

        for (int lane = 2; lane <= 8; lane++)
        {
            float startS = TrackGeometry.StartS(400f, lane) + TrackGeometry.LapLength(lane);
            Assert.AreEqual((lane - 1) * 7.6655f, startS, Cm,
                $"lane {lane} must start {(lane - 1) * 7.6655f:F2} m along the first bend");
        }
    }

    [Test]
    public void TwoHundredMetres_StartsWhereTheBackStraightMeetsTheFinalBend()
    {
        // Backwards from the finish: 84.39 m of home straight + 115.61 m of bend
        // = exactly 200 m, so lane 1's 200 m start sits on that junction and the
        // runner is on the curve from the first stride.
        var start = TrackGeometry.StartPosition(200f, 1);
        TrackGeometry.SampleOval(1, TrackGeometry.BendArc(1) + TrackGeometry.StraightLength, out var junction, out _);
        Assert.AreEqual(0f, Vector3.Distance(start, junction), Cm);

        Assert.AreEqual(0f, TrackGeometry.Curvature(1, -200f - 0.5f, false), 1e-5f,
            "half a metre behind the 200 m start is still back straight");
        Assert.AreEqual(1f / TrackGeometry.LaneRadius(1), TrackGeometry.Curvature(1, -200f + 0.5f, false), 1e-5f,
            "the 200 m field is on the bend immediately after the gun");
    }

    [Test]
    public void FifteenHundredMetres_StartsOnTheFirstBendJustPastTheFinish()
    {
        // 1500 = 3 laps + 300 m. Walking 300 m back from the finish uses the home
        // straight (84.39) + bend 2 (115.61) + the whole back straight (84.39) =
        // 284.39 m, leaving 15.61 m that reach back into the first bend from its
        // far end — so the waterfall line is painted just before the bend feeds
        // onto the back straight, which is where real tracks paint it.
        var start = TrackGeometry.StartPosition(1500f, 1);
        TrackGeometry.SampleOval(1, TrackGeometry.BendArc(1) - 15.61f, out var expected, out _);
        Assert.AreEqual(0f, Vector3.Distance(start, expected), 0.02f);
        Assert.AreEqual(1f / TrackGeometry.LaneRadius(1), TrackGeometry.Curvature(1, -1500f, false), 1e-5f,
            "the 1500 m start line is a curve, not a straight");
    }

    // ── Running a bend ───────────────────────────────────────────────────────

    [Test]
    public void BendLean_MatchesTheCentripetalAngle()
    {
        // tan θ = v² / (g r). A sprinter at 10 m/s on lane 2's 37.9 m radius
        // leans about 15°; the same runner on a straight leans none at all.
        float r = TrackGeometry.LaneRadius(2);
        float expected = Mathf.Atan2(100f, TrackGeometry.Gravity * r) * Mathf.Rad2Deg;
        Assert.AreEqual(expected, TrackGeometry.BendLeanDegrees(10f, r), 0.01f);
        Assert.That(TrackGeometry.BendLeanDegrees(10f, r), Is.InRange(14f, 16f),
            "10 m/s in lane 2 is a 15° lean");

        // Slower runners and wider lanes lean less; standing still leans none.
        Assert.Less(TrackGeometry.BendLeanDegrees(6f, r), TrackGeometry.BendLeanDegrees(10f, r));
        Assert.Less(TrackGeometry.BendLeanDegrees(10f, TrackGeometry.LaneRadius(8)),
                    TrackGeometry.BendLeanDegrees(10f, TrackGeometry.LaneRadius(1)));
        Assert.AreEqual(0f, TrackGeometry.BendLeanDegrees(0f, r), 1e-4f);
    }

    [Test]
    public void BendLean_IsZeroOnTheStraightsAndFullOnTheBends()
    {
        int lane = 4;
        float bend = TrackGeometry.BendArc(lane);

        Assert.Greater(TrackGeometry.BendLeanAt(lane, bend * 0.5f, false, 10f), 10f,
            "mid-bend the athlete is leaning");
        Assert.AreEqual(0f, TrackGeometry.BendLeanAt(
            lane, bend + TrackGeometry.StraightLength * 0.5f, false, 10f), 1e-4f,
            "mid-straight the athlete is upright");
        Assert.AreEqual(0f, TrackGeometry.BendLeanAt(lane, -50f, true, 10f), 1e-4f,
            "a sprint on the home straight never leans");
    }

    [Test]
    public void RunningAthlete_LeansTowardTheInsideOfTheBend()
    {
        // The direction is the part that is easy to get backwards and impossible
        // to spot in a still: take the athlete's head, and check it sits closer to
        // the track's centre than their feet do.
        int lane = 6;
        float s = TrackGeometry.BendArc(lane) * 0.5f;

        var rotation = TrackGeometry.RunningRotation(lane, s, false, 10f, 0f, 0f);
        var feet = TrackGeometry.Position(lane, s, false);
        var head = feet + rotation * (Vector3.up * 1.8f);

        float feetOut = TrackGeometry.DistanceFromSpine(feet);
        float headOut = TrackGeometry.DistanceFromSpine(head);
        Assert.Less(headOut, feetOut - 0.2f,
            $"the head must lean inward: feet {feetOut:F2} m from the spine, head {headOut:F2} m");

        // And an upright athlete's head is directly above their feet.
        var upright = TrackGeometry.RunningRotation(lane, s, false, 0f, 0f, 0f);
        var uprightHead = feet + upright * (Vector3.up * 1.8f);
        Assert.AreEqual(feetOut, TrackGeometry.DistanceFromSpine(uprightHead), 0.02f);
    }

    [Test]
    public void RunningRotation_FacesDownTheLane()
    {
        for (int lane = 1; lane <= 8; lane += 7)
        {
            float lap = TrackGeometry.LapLength(lane);
            for (float s = 0f; s < lap; s += lap / 53f)
            {
                var rotation = TrackGeometry.RunningRotation(lane, s, false, 9f, 0f, 0f);
                var facing = rotation * Vector3.forward;
                var path = TrackGeometry.Forward(lane, s, false);
                // The bank tilts the athlete but must not turn them off their lane.
                Assert.Greater(Vector3.Dot(facing.normalized, path), 0.90f,
                    $"lane {lane} at s={s:F0}: the athlete has turned off the line");
            }
        }
    }

    // ── Event layouts ────────────────────────────────────────────────────────

    [Test]
    public void HurdleLayouts_CloseTheirRaceDistance()
    {
        // The check that a hurdle layout is right: the approach, the flights and
        // the run-in must add up to the race. 13.72 + 9 × 9.14 + 14.02 = 110.00.
        var expectedRunIn = new System.Collections.Generic.Dictionary<float, float>
        {
            { 110f, 14.02f },   // men's high hurdles
            { 100f, 10.50f },   // women's
            { 400f, 40.00f },   // long hurdles
            { 300f, 10.00f },
        };

        foreach (var layout in TrackGeometry.HurdleLayouts)
        {
            float covered = layout.DistanceToHurdle(layout.Count - 1) + layout.RunIn;
            Assert.AreEqual(layout.Distance, covered, Cm,
                $"{layout.Distance} m hurdles must close: first {layout.First} + " +
                $"{layout.Count - 1} × {layout.Spacing} + run-in {layout.RunIn}");
            Assert.AreEqual(expectedRunIn[layout.Distance], layout.RunIn, Cm,
                $"{layout.Distance} m hurdles run-in");
        }
    }

    [Test]
    public void HurdleFlights_StandOnTheTrackInEveryLane()
    {
        foreach (var layout in TrackGeometry.HurdleLayouts)
        {
            bool straight = TrackGeometry.IsStraightEvent(layout.Distance);
            for (int i = 0; i < layout.Count; i++)
            {
                float toFinish = layout.Distance - layout.DistanceToHurdle(i);
                for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
                {
                    var p = TrackGeometry.Position(lane, -toFinish, straight);
                    Assert.IsTrue(TrackGeometry.IsOnRunningSurface(p),
                        $"{layout.Distance} m hurdle {i + 1} in lane {lane} stands off the paved " +
                        $"surface at ({p.x:F1}, {p.z:F1})");
                }
            }
        }
    }

    [Test]
    public void RunningSurface_CoversTheOvalAndTheSprintExtensionAndNothingElse()
    {
        // Every lane's 110 mH start is on the paved extension...
        for (int lane = 1; lane <= 8; lane++)
        {
            Assert.IsTrue(TrackGeometry.IsOnRunningSurface(TrackGeometry.StartPosition(110f, lane)),
                $"lane {lane}'s 110 mH start must be on tartan");
        }
        // ...the infield is not paved...
        var centre = new Vector3(TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ);
        Assert.IsFalse(TrackGeometry.IsOnRunningSurface(centre), "the middle of the infield is grass");
        // ...and neither is the ground beyond the stands.
        Assert.IsFalse(TrackGeometry.IsOnRunningSurface(centre + new Vector3(120f, 0f, 0f)));
        Assert.IsFalse(TrackGeometry.IsOnRunningSurface(centre + new Vector3(0f, 0f, 200f)));
        // The extension is a strip, not a field. Note that a few metres inward
        // from it is still tartan — the extension runs alongside the second bend,
        // so it has track on both sides for much of its length. Twenty metres in
        // clears the bend and reaches grass.
        var startL1 = TrackGeometry.StartPosition(110f, 1);
        Assert.IsTrue(TrackGeometry.IsOnRunningSurface(startL1 + new Vector3(-8f, 0f, 0f)),
            "eight metres inward from the 110 mH start is still on the bend's tartan");
        Assert.IsFalse(TrackGeometry.IsOnRunningSurface(startL1 + new Vector3(-24f, 0f, 0f)),
            "far enough inward clears the bend and reaches grass");
    }

    [Test]
    public void HurdleEventLookup_MatchesTheRightLayout()
    {
        Assert.IsTrue(TrackGeometry.TryGetHurdleLayout("110m Hurdles", out var mens));
        Assert.AreEqual(9.14f, mens.Spacing, Cm);
        Assert.AreEqual(1.067f, mens.Height, Cm, "men's high hurdle is 1.067 m");

        Assert.IsTrue(TrackGeometry.TryGetHurdleLayout("100m Hurdles", out var womens));
        Assert.AreEqual(8.50f, womens.Spacing, Cm);
        Assert.AreEqual(0.838f, womens.Height, Cm, "women's hurdle is 0.838 m");

        Assert.IsFalse(TrackGeometry.TryGetHurdleLayout("100m", out _), "a flat sprint has no hurdles");
        Assert.IsFalse(TrackGeometry.TryGetHurdleLayout("Long Jump", out _));
    }

    [Test]
    public void RelayExchangeZones_SitOnTheTrackAtEachStage()
    {
        // Three 30 m take-over zones, one at each stage line of a 4×100 m.
        foreach (float stage in TrackGeometry.Relay4x100Stages)
        {
            float toFinish = 400f - stage;
            foreach (float edge in new[] { toFinish - TrackGeometry.RelayZoneLength * 0.5f,
                                           toFinish + TrackGeometry.RelayZoneLength * 0.5f })
            {
                for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
                {
                    var p = TrackGeometry.Position(lane, -edge, false);
                    Assert.IsTrue(TrackGeometry.IsOnRunningSurface(p),
                        $"relay zone edge at stage {stage} m, lane {lane} is off the track");
                }
            }
        }

        // And the three zones do not run into one another.
        Assert.Less(TrackGeometry.RelayZoneLength, 100f,
            "consecutive 100 m stages must leave clear track between their zones");
    }

    [Test]
    public void StraightEventClassification_SplitsSprintsFromLapRaces()
    {
        Assert.IsTrue(TrackGeometry.IsStraightEvent(60f));
        Assert.IsTrue(TrackGeometry.IsStraightEvent(100f));
        Assert.IsTrue(TrackGeometry.IsStraightEvent(110f));
        Assert.IsFalse(TrackGeometry.IsStraightEvent(200f));
        Assert.IsFalse(TrackGeometry.IsStraightEvent(400f));
        Assert.IsFalse(TrackGeometry.IsStraightEvent(1500f));
    }

    [Test]
    public void SprintStraightAndOval_AgreeWhereTheySharePavement()
    {
        // Inside the home straight the two parametrisations must coincide,
        // otherwise a sprinter and a 400 m runner would occupy different lanes.
        for (int lane = 1; lane <= 8; lane++)
        {
            for (float s = -80f; s <= 0f; s += 5f)
            {
                TrackGeometry.SampleSprintStraight(lane, s, out var a, out _);
                TrackGeometry.SampleOval(lane, s, out var b, out _);
                Assert.AreEqual(0f, Vector3.Distance(a, b), Cm, $"lane {lane} at s={s}");
            }
        }
    }
}
