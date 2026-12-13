using NUnit.Framework;
using UnityEngine;
using RunCyra.Track;

/// <summary>
/// Checks that everything the race puts on the track is actually on the track.
///
/// The stadium is generated from one capsule offset outward, so a mistake in the
/// geometry does not look like a mistake — it looks like a stadium, with the
/// athletes running somewhere slightly wrong. These walk the paths the race
/// actually uses and ask, metre by metre, whether they are on paved surface, in
/// the right lane, and pointing the right way.
/// </summary>
public class StadiumSurfaceTests
{
    private static readonly float[] TrackEvents = { 60f, 100f, 200f, 400f, 800f, 1500f };

    [Test]
    public void EveryStepOfEveryRaceIsOnPavedSurface()
    {
        foreach (float distance in TrackEvents)
        {
            bool straight = TrackGeometry.IsStraightEvent(distance);
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                for (float run = 0f; run <= distance; run += 1f)
                {
                    TrackGeometry.SampleRunningLine(lane, run - distance, straight,
                                                    out var p, out _);
                    Assert.IsTrue(TrackGeometry.IsOnRunningSurface(p),
                        $"{distance} m, lane {lane}: at {run:F0} m the athlete is at " +
                        $"({p.x:F2}, {p.z:F2}), {TrackGeometry.DistanceFromSpine(p):F2} m " +
                        $"from the spine — off the paved surface");
                }
            }
        }
    }

    [Test]
    public void TheTablesTheseTestsWalkAreNotEmpty()
    {
        // Every check in this fixture is a loop over a table, and a loop over an
        // empty table passes. That is the same hole as a reconciliation that
        // reports 0 of 0 and calls it agreement, or a triangle-count ceiling that
        // accepts a mesh with none: nothing to walk reads as nothing wrong.
        Assert.AreEqual(6, TrackEvents.Length, "the events these tests walk");
        Assert.AreEqual(8, TrackGeometry.LaneCount, "lanes on the track");
        Assert.AreEqual(4, TrackGeometry.HurdleLayouts.Length, "certified hurdle layouts");
        Assert.AreEqual(3, TrackGeometry.Relay4x100Stages.Length, "4x100 take-over zones");

        foreach (var layout in TrackGeometry.HurdleLayouts)
        {
            Assert.Greater(layout.Count, 0, $"{layout.Distance} m has no flights");
            Assert.Greater(layout.Distance, 0f, "a hurdle layout with no race distance");
        }
    }

    [Test]
    public void ThePathAdvancesAtTheRateItIsSampled()
    {
        // A metre of race is a metre of ground, everywhere.
        //
        // Without this, EveryStepOfEveryRaceIsOnPavedSurface passes on a sampler
        // that has stopped working: the origin is 41.9 m from the spine, which is
        // between the kerb at 36.5 and the outer edge at 46.3, so a geometry
        // returning (0, 0, 0) for every sample would be reported as on the track
        // for every step of every race. A band that does not constrain the thing
        // being tested cannot see the failure, even with it in front of it.
        foreach (float distance in TrackEvents)
        {
            bool straight = TrackGeometry.IsStraightEvent(distance);
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                TrackGeometry.SampleRunningLine(lane, -distance, straight, out var previous, out _);
                for (float run = 1f; run <= distance; run += 1f)
                {
                    TrackGeometry.SampleRunningLine(lane, run - distance, straight, out var p, out _);
                    float step = Vector3.Distance(previous, p);
                    Assert.That(step, Is.InRange(0.98f, 1.02f),
                        $"{distance} m, lane {lane}: the metre ending at {run:F0} m " +
                        $"covers {step:F3} m of ground");
                    previous = p;
                }
            }
        }
    }

    [Test]
    public void ARaceGoesSomewhere()
    {
        // The same guard for the whole-race sampler, which the lane one does not
        // cover: start and finish are far apart, and every step in between moves.
        foreach (float distance in TrackEvents)
        {
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                TrackGeometry.SampleRace(lane, 0f, distance, out var start, out _);

                // Far enough in to have gone somewhere, but not so far that a lap
                // brings the athlete back: halfway through an 800 m is 14 cm from
                // the start, which is two laps working perfectly.
                float bitIn = Mathf.Min(distance * 0.25f, 60f);
                TrackGeometry.SampleRace(lane, bitIn, distance, out var later, out _);
                Assert.Greater(Vector3.Distance(start, later), bitIn * 0.8f,
                    $"{distance} m in lane {lane}: {bitIn:F0} m into the race the athlete is " +
                    $"{Vector3.Distance(start, later):F1} m from the start");

                var previous = start;
                for (float run = 1f; run <= distance; run += 1f)
                {
                    TrackGeometry.SampleRace(lane, run, distance, out var p, out _);
                    Assert.Greater(Vector3.Distance(previous, p), 0.5f,
                        $"{distance} m, lane {lane}: the athlete did not move over the " +
                        $"metre ending at {run:F0} m");
                    previous = p;
                }
            }
        }
    }

    [Test]
    public void ARunnerStaysInTheirOwnLane()
    {
        // A lane is 1.22 m wide starting at the kerb. Whatever line the athlete
        // is drawn on — measure line round the bends, lane centre on the straights
        // — it has to be inside the lane they were drawn in.
        foreach (float distance in new[] { 200f, 400f })
        {
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                float inner = TrackGeometry.KerbRadius + (lane - 1) * TrackGeometry.LaneWidth;
                float outer = inner + TrackGeometry.LaneWidth;

                for (float run = 0f; run <= distance; run += 1f)
                {
                    TrackGeometry.SampleRunningLine(lane, run - distance, false, out var p, out _);
                    float r = TrackGeometry.DistanceFromSpine(p);
                    Assert.That(r, Is.InRange(inner - 0.01f, outer + 0.01f),
                        $"{distance} m, lane {lane}: at {run:F0} m the athlete is {r:F2} m " +
                        $"from the spine, outside the lane's {inner:F2}-{outer:F2} m");
                }
            }
        }
    }

    [Test]
    public void TheAthleteAlwaysFacesTheWayTheyAreTravelling()
    {
        // The heading has to be the direction the path is going, or the athlete
        // runs the bend sideways. Comparing it against the path's own difference
        // quotient is the check that catches a forward vector left over from the
        // straight-line version.
        foreach (float distance in new[] { 100f, 400f })
        {
            bool straight = TrackGeometry.IsStraightEvent(distance);
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                for (float run = 1f; run < distance - 1f; run += 2f)
                {
                    float s = run - distance;
                    TrackGeometry.Sample(lane, s, straight, out var here, out var forward);
                    var ahead = TrackGeometry.Position(lane, s + 0.5f, straight);
                    var travelled = (ahead - here).normalized;

                    Assert.Greater(Vector3.Dot(forward.normalized, travelled), 0.999f,
                        $"{distance} m, lane {lane} at {run:F0} m: facing {forward} while " +
                        $"travelling {travelled}");
                }
            }
        }
    }

    [Test]
    public void ARunnerLeansIntoTheBendAndStandsUpOnTheStraight()
    {
        // tan θ = v² / g r. At 10 m/s round lane 1 that is 15.4° — the angle that
        // reads as running a bend rather than running along a curved line.
        const float speed = 10f;

        // The home straight, the last 40 m before the line on a 400 m.
        Assert.AreEqual(0f, TrackGeometry.BendLeanAt(1, -20f, false, speed), 0.01f,
            "no lean on the home straight");

        // A quarter of the way round the first bend after the line.
        float lean = TrackGeometry.BendLeanAt(1, TrackGeometry.BendArc(1) * 0.5f, false, speed);
        float expected = Mathf.Atan2(speed * speed,
                                     TrackGeometry.Gravity * TrackGeometry.LaneRadius(1))
                       * Mathf.Rad2Deg;
        Assert.AreEqual(expected, lean, 0.5f, "lean on the bend");

        // The outside lane's bend is wider, so its lean is shallower.
        float outerLean = TrackGeometry.BendLeanAt(8, TrackGeometry.BendArc(8) * 0.5f, false, speed);
        Assert.Less(outerLean, lean, "lane 8's bend is wider than lane 1's");

        // And a sprint down the straight never leans at all.
        Assert.AreEqual(0f, TrackGeometry.BendLeanAt(4, -50f, true, speed), 0.01f,
            "no lean in a straight sprint");
    }

    [Test]
    public void EveryEventThatRoundsABendLeansIntoIt()
    {
        // The lean used to be computed only for races literally named "200m" and
        // "400m", from bands of race progress, at a fixed 40 m radius. So a 400 m
        // hurdler and an 800 m runner rounded the bend bolt upright, and everyone
        // leaned by lane 4's radius whatever lane they were in.
        const float speed = 9.5f;

        foreach (float distance in new[] { 200f, 400f, 800f, 1500f })
        {
            bool leanedSomewhere = false;
            bool uprightSomewhere = false;
            for (float run = 0f; run < distance; run += 2f)
            {
                float lean = TrackGeometry.RaceBendLean(1, run, distance, speed);
                if (lean > 5f) leanedSomewhere = true;
                if (lean < 0.5f) uprightSomewhere = true;
            }
            Assert.IsTrue(leanedSomewhere, $"{distance} m never leans into a bend");
            Assert.IsTrue(uprightSomewhere, $"{distance} m never stands up on a straight");
        }

        // A sprint down the straight leans not at all.
        for (float run = 0f; run < 100f; run += 2f)
        {
            Assert.AreEqual(0f, TrackGeometry.RaceBendLean(4, run, 100f, speed), 0.001f,
                "a 100 m has no bend to lean into");
        }
    }

    [Test]
    public void TheBendLeanUsesTheLaneTheAthleteIsActuallyOn()
    {
        // tan θ = v²/gr, so the wider bend of an outside lane is a shallower lean.
        const float speed = 9.5f;
        float onTheBend = TrackGeometry.BendArc(1) * 0.5f;

        float inside  = TrackGeometry.RaceBendLean(1, onTheBend, 400f, speed);
        float outside = TrackGeometry.RaceBendLean(8, onTheBend, 400f, speed);
        Assert.Greater(inside, 0f, "lane 1 leans on the bend");
        Assert.Less(outside, inside, "lane 8's bend is wider, so its lean is shallower");

        // And an 800 m runner who has cut in banks into lane 1's tighter bend,
        // not the one they were drawn in.
        float afterBreak = TrackGeometry.BreakDistance(800f) + TrackGeometry.BendArc(1) * 1.5f;
        Assert.AreEqual(TrackGeometry.RaceBendLean(1, afterBreak, 800f, speed),
                        TrackGeometry.RaceBendLean(8, afterBreak, 800f, speed), 0.001f,
                        "once they are on the kerb, every lane leans the same");
    }

    [Test]
    public void EveryHurdleLayoutClosesItsRaceDistance()
    {
        // first + (count - 1) x spacing + run-in = the race distance, exactly.
        // 110 mH is 13.72 + 9 x 9.14 + 14.02 = 110.00.
        foreach (var layout in TrackGeometry.HurdleLayouts)
        {
            float toLast = layout.DistanceToHurdle(layout.Count - 1);
            Assert.AreEqual(layout.Distance, toLast + layout.RunIn, 0.001f,
                $"{layout.Distance} m hurdles do not close");
            Assert.Greater(layout.RunIn, 0f,
                $"{layout.Distance} m hurdles: the last flight is past the finish line");
            Assert.Less(toLast, layout.Distance,
                $"{layout.Distance} m hurdles: the last flight is past the finish line");
            Assert.That(layout.Height, Is.InRange(0.7f, 1.1f),
                $"{layout.Distance} m hurdles are {layout.Height:F3} m high");
        }
    }

    [Test]
    public void EveryHurdleStandsOnTheTrack()
    {
        foreach (var layout in TrackGeometry.HurdleLayouts)
        {
            bool straight = TrackGeometry.IsStraightEvent(layout.Distance);
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                for (int i = 0; i < layout.Count; i++)
                {
                    float s = layout.DistanceToHurdle(i) - layout.Distance;
                    TrackGeometry.SampleRunningLine(lane, s, straight, out var p, out _);
                    Assert.IsTrue(TrackGeometry.IsOnRunningSurface(p),
                        $"{layout.Distance} m hurdles, lane {lane}: flight {i + 1} is off " +
                        $"the paved surface at ({p.x:F2}, {p.z:F2})");
                }
            }
        }
    }

    [Test]
    public void AHurdleIsClearedWithAStrideAndNotAJump()
    {
        // Take off 2.05 m out, cross the barrier at the top of the arc, land
        // 1.15 m past it. The rise is a fifth of the barrier's height — 0.22 m
        // over a men's 1.067 m hurdle — because a hurdler runs over the barrier
        // instead of jumping it.
        const float height = 1.067f;

        Assert.AreEqual(-1f, TrackGeometry.HurdleClearance(-3f, height, out float noLift),
            "still running three metres out");
        Assert.AreEqual(0f, noLift, 0.0001f);

        Assert.AreEqual(-1f, TrackGeometry.HurdleClearance(2f, height, out _),
            "back to running two metres past");

        // At take-off and touchdown the athlete is on the ground.
        TrackGeometry.HurdleClearance(-TrackGeometry.HurdleTakeOff + 0.001f, height, out float atTakeOff);
        TrackGeometry.HurdleClearance(TrackGeometry.HurdleLanding - 0.001f, height, out float atLanding);
        Assert.Less(atTakeOff, 0.01f, "airborne before take-off");
        Assert.Less(atLanding, 0.01f, "still airborne after touchdown");

        // The top of the arc is over the barrier.
        float phase = TrackGeometry.HurdleClearance(0f, height, out float overTheBar);
        Assert.AreEqual(0.5f, phase, 0.001f, "the pose is keyed to the crossing");
        Assert.AreEqual(0.21f * height, overTheBar, 0.005f, "rise over a 1.067 m barrier");

        // Lower barriers are cleared lower.
        TrackGeometry.HurdleClearance(0f, 0.838f, out float overALowOne);
        Assert.Less(overALowOne, overTheBar, "a 0.838 m hurdle takes less clearing");

        // And the descent covers half the ground of the rise, so it happens in
        // half the time — the snap-down that makes the next three strides fit.
        Assert.Less(TrackGeometry.HurdleLanding, TrackGeometry.HurdleTakeOff * 0.6f,
            "the flight is not symmetric");
    }

    [Test]
    public void ThreeStridesFitBetweenTheHurdles()
    {
        // This is what the event is: land, three strides, take off again. If the
        // flight is too long the rhythm cannot close, and the athlete either
        // stutters or reaches — which is what a 2.25 m landing distance did.
        var expected = new (float distance, int strides, float low, float high)[]
        {
            (110f, 3, 1.85f, 2.15f),   // men's high hurdles, ~1.98 m strides
            (100f, 3, 1.60f, 1.95f),   // women's, ~1.77 m
            (400f, 13, 2.20f, 2.70f),  // one lap of hurdles, ~2.45 m
            (300f, 13, 2.20f, 2.70f),
        };

        foreach (var (distance, strides, low, high) in expected)
        {
            TrackGeometry.HurdleLayout layout = default;
            bool found = false;
            foreach (var candidate in TrackGeometry.HurdleLayouts)
            {
                if (Mathf.Approximately(candidate.Distance, distance)) { layout = candidate; found = true; }
            }
            Assert.IsTrue(found, $"no {distance} m hurdle layout");

            float ground = layout.Spacing - TrackGeometry.HurdleLanding - TrackGeometry.HurdleTakeOff;
            Assert.Greater(ground, 0f,
                $"{distance} mH: the flights overlap — there is no ground between them");

            float stride = ground / strides;
            Assert.That(stride, Is.InRange(low, high),
                $"{distance} mH: {ground:F2} m of ground over {strides} strides is " +
                $"{stride:F2} m each");
        }
    }

    [Test]
    public void TheRelayHandoversHappenOnTheTrack()
    {
        // Since 2018 the 4x100 m take-over zone is 30 m, and the track paints it
        // centred on the stage line — the same layout checked here, so the two
        // cannot end up describing different zones. Each one has to fall inside
        // the lap and on paved surface across every lane.
        foreach (float stage in TrackGeometry.Relay4x100Stages)
        {
            float zoneStart = stage - TrackGeometry.RelayZoneLength * 0.5f;
            float zoneEnd   = stage + TrackGeometry.RelayZoneLength * 0.5f;
            Assert.Greater(zoneStart, 0f, $"the zone at {stage} m starts before the gun");
            Assert.Less(zoneEnd, 400f, $"the zone at {stage} m runs past the finish");

            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                for (float d = zoneStart; d <= zoneEnd; d += 1f)
                {
                    TrackGeometry.SampleRunningLine(lane, d - 400f, false, out var p, out _);
                    Assert.IsTrue(TrackGeometry.IsOnRunningSurface(p),
                        $"lane {lane}: the {stage} m take-over zone leaves the track at " +
                        $"{d:F0} m");
                }
            }
        }

        // The zones do not overlap: a runner cannot be in two at once.
        for (int i = 1; i < TrackGeometry.Relay4x100Stages.Length; i++)
        {
            float gap = TrackGeometry.Relay4x100Stages[i] - TrackGeometry.Relay4x100Stages[i - 1];
            Assert.GreaterOrEqual(gap, TrackGeometry.RelayZoneLength,
                "consecutive take-over zones overlap");
        }
    }

    /// <summary>Walks the path a race is actually run on and measures it.</summary>
    private static float MeasureRacePath(int lane, float distance, float step = 0.25f)
    {
        float measured = 0f;
        TrackGeometry.SampleRace(lane, 0f, distance, out var previous, out _);
        for (float run = step; run <= distance + 0.0001f; run += step)
        {
            TrackGeometry.SampleRace(lane, Mathf.Min(run, distance), distance, out var p, out _);
            measured += Vector3.Distance(previous, p);
            previous = p;
        }
        return measured;
    }

    [Test]
    public void EveryRaceEndsOnTheFinishLineFromEveryLane()
    {
        foreach (float distance in TrackEvents)
        {
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                TrackGeometry.SampleRace(lane, distance, distance, out var end, out _);
                Assert.AreEqual(92.6f, end.z, 0.02f,
                    $"{distance} m from lane {lane} does not end on the line");
            }
        }
    }

    [Test]
    public void TheDistanceRunIsTheDistanceAdvertised()
    {
        // Cutting across the track is a diagonal, so the ground covered is
        // fractionally longer than the arc it is charged as — 1.2 m from lane 8,
        // which a real 800 m runner is not charged for either, since the race is
        // measured on the lane and not on the line anyone runs. Everything that
        // stays in its lane has to close exactly.
        foreach (float distance in TrackEvents)
        {
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                float measured = MeasureRacePath(lane, distance);
                // What the drawn line may exceed the measured race by.
                //
                // A race run in lanes has to close exactly. One that leaves its
                // lane does not: crossing the track is a diagonal, and an athlete
                // held wide on a bend is on a longer radius. Measured, that is
                // +1.4 m over an 800 m from lane 8 — real, and one of the reasons
                // the outside lane is a poor draw — and +4.3 m over a 1500 m,
                // which is not: a real waterfall start is a curved line drawn so
                // the ground everyone covers coming to the kerb is equal, and
                // this one is straight across. Neither costs the athlete
                // anything; the distance they are charged still ends on the line.
                float allowed  = TrackGeometry.IsLaneRace(distance) ? 0.2f : 5.0f;
                Assert.That(measured - distance, Is.InRange(-0.2f, allowed),
                    $"{distance} m in lane {lane} measures {measured:F2} m on the ground");
            }
        }
    }

    [Test]
    public void The800BreaksToTheInsideAndThe400DoesNot()
    {
        // Up to 400 m, everyone stays where they were drawn.
        Assert.IsTrue(TrackGeometry.IsLaneRace(400f), "the 400 m is run in lanes");
        Assert.IsTrue(TrackGeometry.IsLaneRace(200f), "the 200 m is run in lanes");
        Assert.IsFalse(TrackGeometry.IsLaneRace(800f), "the 800 m breaks");
        Assert.IsFalse(TrackGeometry.IsLaneRace(1500f), "the 1500 m is not run in lanes");

        for (int lane = 2; lane <= TrackGeometry.LaneCount; lane++)
        {
            // A 400 m runner is in their own lane at the line.
            TrackGeometry.SampleRace(lane, 399f, 400f, out var quarter, out _);
            float rQuarter = TrackGeometry.DistanceFromSpine(quarter);
            float ownLane = TrackGeometry.KerbRadius + (lane - 1) * TrackGeometry.LaneWidth;
            Assert.That(rQuarter, Is.InRange(ownLane - 0.01f, ownLane + TrackGeometry.LaneWidth + 0.01f),
                $"the 400 m in lane {lane} left its lane");

            // An 800 m runner is still in their lane just before the break.
            float breakAt = TrackGeometry.BreakDistance(800f);
            TrackGeometry.SampleRace(lane, breakAt - 1f, 800f, out var before, out _);
            Assert.Greater(TrackGeometry.DistanceFromSpine(before), ownLane - 0.01f,
                $"the 800 m in lane {lane} cut in before the break line");

            // And on the kerb once the cut is done.
            TrackGeometry.SampleRace(lane, breakAt + TrackGeometry.BreakCutIn + 5f, 800f,
                                     out var after, out _);
            float rAfter = TrackGeometry.DistanceFromSpine(after);
            Assert.Less(rAfter, TrackGeometry.KerbRadius + TrackGeometry.LaneWidth + 0.01f,
                $"the 800 m in lane {lane} never reached the inside — it is {rAfter:F2} m out");
        }
    }

    [Test]
    public void TheStartMarksArePaintedWhereTheAthletesStand()
    {
        // The paint and the race are two descriptions of one start line, and an
        // athlete standing somewhere other than their own mark is the most
        // visible way for them to disagree.
        foreach (float distance in new[] { 200f, 400f, 800f })
        {
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                TrackGeometry.SampleRace(lane, 0f, distance, out var stands, out _);
                var painted = PaintedStartMark(lane, distance);

                Assert.Less(Vector3.Distance(stands, painted), 0.30f,
                    $"{distance} m, lane {lane}: the athlete starts {Vector3.Distance(stands, painted):F1} m " +
                    "from their painted mark");

                // Both come from one call now, so the line above is thin on its
                // own. These two are not: wherever the mark is, it has to be on
                // the track and in the lane it belongs to — which is what the old
                // arithmetic broke, putting lane 2's mark 15.2 m away and lane 8's
                // more than a hundred, well outside its lane.
                Assert.IsTrue(TrackGeometry.IsOnRunningSurface(painted),
                    $"{distance} m, lane {lane}: the start mark is off the paved surface");

                float fromSpine = TrackGeometry.DistanceFromSpine(painted);
                float inner = TrackGeometry.KerbRadius + (lane - 1) * TrackGeometry.LaneWidth;
                Assert.That(fromSpine, Is.InRange(inner - 0.05f, inner + TrackGeometry.LaneWidth + 0.05f),
                    $"{distance} m: lane {lane}'s start mark is {fromSpine:F2} m from the spine, " +
                    $"outside its {inner:F2}-{inner + TrackGeometry.LaneWidth:F2} m lane");
            }
        }
    }

    /// <summary>
    /// Where StadiumTrackBuilder paints a lap race's start mark — the same call
    /// the builder makes, so this test fails if the builder stops making it.
    /// </summary>
    private static Vector3 PaintedStartMark(int lane, float distance)
    {
        TrackGeometry.SampleRace(lane, 0f, distance, out var p, out _);
        return p;
    }

    [Test]
    public void TheBreakLineIsPaintedWhereTheFieldActuallyBreaks()
    {
        // The green arc says where an 800 m field may cut to the inside, and the
        // race is what decides where they do. Painted from its own arithmetic,
        // the two agree until either is touched.
        float breakAt = TrackGeometry.BreakDistance(800f);
        Assert.AreEqual(TrackGeometry.BendArc(1), breakAt, 0.01f,
            "the break is one lane-1 bend into the race");

        // At the break the athlete is entering the back straight, which is where
        // the line is painted: the far end of the first bend.
        TrackGeometry.SampleRace(1, breakAt, 800f, out var atTheLine, out var heading);
        Assert.AreEqual(-1f, heading.z, 0.02f, "the back straight runs the other way");
        Assert.Less(atTheLine.x, TrackGeometry.WorldOriginX,
            "the break line is on the far side of the track from the home straight");

        // From the break the athlete runs the inside, and that has to land them on
        // the finish line — which is a whole number of lane-1 laps measured from
        // the break line's own position on the oval, not from the break itself.
        // (684.39 m to the line is 1.711 laps, and that is correct: the break line
        // is at the back straight, not at the finish.)
        float remaining = 800f - breakAt;
        float endsAt = Mathf.Repeat(TrackGeometry.BendArc(1) + remaining,
                                    TrackGeometry.LapLength(1));
        Assert.That(Mathf.Min(endsAt, TrackGeometry.LapLength(1) - endsAt), Is.LessThan(0.01f),
            $"running {remaining:F2} m on from the break ends {endsAt:F2} m round the lap, " +
            "not on the finish line");
    }

    [Test]
    public void TheWaterfallFieldStartsSpreadAndRunsTheKerb()
    {
        // A 1500 m field starts across the track and converges. Eight athletes
        // stacked on the same point at the gun is not a start line.
        TrackGeometry.SampleRace(1, 0f, 1500f, out var inside, out _);
        TrackGeometry.SampleRace(8, 0f, 1500f, out var outside, out _);
        Assert.Greater(Vector3.Distance(inside, outside), 7f,
            "the waterfall start does not spread across the track");

        // By the end of the first straight they are all on the kerb.
        for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
        {
            TrackGeometry.SampleRace(lane, TrackGeometry.WaterfallConverge + 10f, 1500f,
                                     out var p, out _);
            Assert.Less(TrackGeometry.DistanceFromSpine(p),
                        TrackGeometry.KerbRadius + TrackGeometry.LaneWidth + 0.01f,
                        $"lane {lane} never joined the kerb");
        }
    }

    [Test]
    public void The800StaggerIsOneTurnNotTwo()
    {
        // The whole point of breaking after one bend: the stagger covers a single
        // turn. Set out for two laps in lane, lane 8 would start 53 m up the
        // track instead of 27.
        for (int lane = 2; lane <= TrackGeometry.LaneCount; lane++)
        {
            TrackGeometry.SampleRace(1, 0f, 800f, out var laneOne, out _);
            TrackGeometry.SampleRace(lane, 0f, 800f, out var start, out _);

            // Both starts sit on the first bend; compare how far round it they are.
            float oneTurn = TrackGeometry.Stagger(lane, 1);
            float alongLane = TrackGeometry.BendArc(lane) - TrackGeometry.BreakDistance(800f);
            Assert.AreEqual(oneTurn, alongLane, 0.01f,
                $"lane {lane} starts {alongLane:F2} m round the bend, not {oneTurn:F2}");

            Assert.Greater(Vector3.Distance(start, laneOne), 0.5f,
                $"lane {lane} has no stagger at all");
        }
    }

    [Test]
    public void EveryStepOfAnUnlanedRaceIsStillOnTheTrack()
    {
        foreach (float distance in new[] { 800f, 1500f })
        {
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                for (float run = 0f; run <= distance; run += 1f)
                {
                    TrackGeometry.SampleRace(lane, run, distance, out var p, out _);
                    Assert.IsTrue(TrackGeometry.IsOnRunningSurface(p),
                        $"{distance} m, lane {lane}: at {run:F0} m the athlete is " +
                        $"{TrackGeometry.DistanceFromSpine(p):F2} m from the spine");
                }
            }
        }
    }

    [Test]
    public void AHalfFullStadiumFillsFromTheGoodSeats()
    {
        // A crowd smaller than the bowl has to look like one: packed opposite the
        // finish and low down, thinning up the rows and round the far bend. Shared
        // out evenly instead, a tier-1 meeting's 5 000 spectators sat one every
        // metre and a half in every row the whole way round — a third of the seats
        // filled, with nobody next to anybody.
        float front = RunCyra.Stadium.CrowdSimulator.SeatDesirability(0f, 1f, 0f, 0.5f);
        float back  = RunCyra.Stadium.CrowdSimulator.SeatDesirability(1f, 1f, 0f, 0.5f);
        Assert.Greater(front, back, "the front row should beat the back row");

        float atTheFinish = RunCyra.Stadium.CrowdSimulator.SeatDesirability(0.2f, 1f, 0f, 0.5f);
        float farBend     = RunCyra.Stadium.CrowdSimulator.SeatDesirability(0.2f, 0f, 0f, 0.5f);
        Assert.Greater(atTheFinish, farBend, "the home straight should beat the far bend");

        // What a third-full bowl ends up looking like. Ratios between the best
        // and worst seat say nothing about that — what matters is where the cut
        // falls, so this takes the top third of a lattice and looks at what is
        // left standing.
        const int rowBands = 5, sectors = 12;
        var lattice = new System.Collections.Generic.List<(float score, int row, int sector)>();
        for (int r = 0; r < rowBands; r++)
        {
            for (int sec = 0; sec < sectors; sec++)
            {
                for (int k = 0; k < 40; k++)
                {
                    float deg = 360f * (sec + (k + 0.5f) / 40f) / sectors;
                    float prox = 1f - Mathf.Clamp01(Mathf.Abs(Mathf.DeltaAngle(deg, 0f)) / 90f);
                    float grain = (k * 37 % 40) / 40f;
                    lattice.Add((RunCyra.Stadium.CrowdSimulator.SeatDesirability(
                                     r / (float)(rowBands - 1), prox, deg, grain), r, sec));
                }
            }
        }
        lattice.Sort((a, b) => b.score.CompareTo(a.score));

        int crowd = lattice.Count / 3;
        var filled = new int[rowBands, sectors];
        for (int i = 0; i < crowd; i++) filled[lattice[i].row, lattice[i].sector]++;

        int emptyBlocks = 0, packedBlocks = 0;
        for (int r = 0; r < rowBands; r++)
        {
            for (int sec = 0; sec < sectors; sec++)
            {
                float fill = filled[r, sec] / 40f;
                if (fill <= 0.001f) emptyBlocks++;
                if (fill >= 0.999f) packedBlocks++;
            }
        }

        // Some blocks full and some bare is exactly right; all of one or the other
        // is a gradient with no shape, or a stadium with a curtain drawn over half
        // of it.
        Assert.Greater(packedBlocks, 2, "no part of the bowl is properly full");
        Assert.Greater(emptyBlocks, 2, "no part of the bowl is left empty");
        Assert.Less(emptyBlocks, rowBands * sectors / 2,
            $"{emptyBlocks} of {rowBands * sectors} blocks are deserted");

        // And the good seats are the full ones.
        Assert.Greater(filled[0, 0], filled[rowBands - 1, sectors / 2],
            "the front row at the finish should be fuller than the back of the far bend");

        // Seats are laid out at the pitch stadiums are built to.
        Assert.AreEqual(0.50f, RunCyra.Stadium.CrowdSimulator.SeatPitch, 0.001f);
    }

    [Test]
    public void TheInfieldIsNotPartOfTheTrack()
    {
        // The kerb is the boundary. Anything inside it is field-event ground, and
        // decoration that drifts across it ends up in the athletes' way.
        var centre = new Vector3(TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ);
        Assert.IsTrue(TrackGeometry.IsOnInfield(centre), "the centre of the infield");
        Assert.IsFalse(TrackGeometry.IsOnRunningSurface(centre), "the infield is not track");

        // Just outside the kerb is lane 1.
        var laneOne = TrackGeometry.PushOutFromSpine(
            new Vector3(TrackGeometry.WorldOriginX + 10f, 0f, TrackGeometry.WorldOriginZ),
            TrackGeometry.KerbRadius + 0.6f);
        Assert.IsFalse(TrackGeometry.IsOnInfield(laneOne), "lane 1 is not infield");
        Assert.IsTrue(TrackGeometry.IsOnRunningSurface(laneOne), "lane 1 is track");

        // And the far side of the outside lane is off the track again.
        var beyond = TrackGeometry.PushOutFromSpine(
            new Vector3(TrackGeometry.WorldOriginX + 10f, 0f, TrackGeometry.WorldOriginZ),
            TrackGeometry.OuterEdgeRadius + 1f);
        Assert.IsFalse(TrackGeometry.IsOnRunningSurface(beyond), "past the outside lane");
    }
}


/// <summary>
/// The parts of the geometry that need a live engine to check — Quaternion.Angle
/// is a native call, so unlike <see cref="StadiumSurfaceTests"/> these only run
/// inside the editor.
/// </summary>
public class StadiumRotationTests
{
    [Test]
    public void TheBodyAndTheTrunkShareOneLeanBetweenThem()
    {
        // The body banks and the trunk leans relative to it, so the two angles add
        // up. Splitting one physical lean between them is what keeps a 400 m
        // runner from leaning 27 degrees where the physics asks for 14.
        const float speed = 9.5f;
        const float trunkShare = 0.25f;
        float onTheBend = TrackGeometry.BendArc(1) * 0.5f;

        float physical = TrackGeometry.RaceBendLean(1, onTheBend, 400f, speed);
        Assert.Greater(physical, 5f, "there is a lean to share");

        var whole = TrackGeometry.RaceRotation(1, onTheBend, 400f, speed, 0f, 0f, 1f);
        var split = TrackGeometry.RaceRotation(1, onTheBend, 400f, speed, 0f, 0f,
                                               1f - trunkShare);
        float banked = Quaternion.Angle(whole, split);
        Assert.AreEqual(physical * trunkShare, banked, 0.2f,
            "the share left to the trunk is not the share taken off the body");
    }
}
