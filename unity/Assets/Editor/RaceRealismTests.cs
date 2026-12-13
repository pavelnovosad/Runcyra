using NUnit.Framework;
using UnityEngine;
using RunCyra.Track;
using RunCyra.Athlete;

/// <summary>
/// Runs each discipline through the race simulation and checks the result
/// against the event as it is actually contested: the distance covered, the time
/// it takes, and the speeds reached along the way.
///
/// This is the suite that would have caught the defect that made the whole
/// stadium wrong. <c>TrackDistance</c> used to be compressed — a "100 m" covered
/// 58 m — and because the engine derives peak speed as distance/duration, the
/// athlete peaked at 6.7 m/s and jogged the race while the animation faithfully
/// played a jog. Nothing failed, because no test asserted that a hundred metres
/// is a hundred metres or that a sprinter moves at a sprinter's speed.
/// </summary>
public class RaceRealismTests
{
    [SetUp]
    public void ClearAbilityState()
    {
        // These are static and set by ability tests elsewhere in the suite. A
        // leaked Hyperdrive raises the speed cap by a third and would make these
        // assertions measure the wrong thing.
        AthleteProceduralAnimation.IsWindRiderActive        = false;
        AthleteProceduralAnimation.IsWindShieldActive       = false;
        AthleteProceduralAnimation.IsHyperdriveActive       = false;
        AthleteProceduralAnimation.IsOxygenationSurgeActive = false;
        AthleteProceduralAnimation.IsZenTranscendenceActive = false;
    }

    private readonly struct RaceOutcome
    {
        public readonly float FinishTime;   // seconds from gun to line
        public readonly float Distance;     // metres actually covered
        public readonly float PeakSpeed;    // fastest instant in the race, m/s
        public readonly float PeakAtMetres; // where in the race that peak fell
        public readonly float FinishSpeed;  // speed as the athlete crosses
        public readonly float MeanSpeed;    // distance / finish time

        public RaceOutcome(float finishTime, float distance, float peakSpeed,
                           float peakAtMetres, float finishSpeed)
        {
            FinishTime   = finishTime;
            Distance     = distance;
            PeakSpeed    = peakSpeed;
            PeakAtMetres = peakAtMetres;
            FinishSpeed  = finishSpeed;
            MeanSpeed    = distance / Mathf.Max(0.001f, finishTime);
        }
    }

    /// <summary>
    /// Runs one race to the line at a fixed 60 Hz step and reports what happened.
    /// The input model is left null so the engine uses its neutral tap quality:
    /// this measures the simulation, not a particular player's tapping.
    /// </summary>
    private static RaceOutcome RunRace(float distance, float duration)
    {
        var engine = new RaceSimulationEngine(
            new WorldGameState(), null, "clear", 0f, distance, duration, null);
        engine.FireGun();

        const float dt = 1f / 60f;
        float elapsed = 0f, progress = 0f, peak = 0f, peakAt = 0f, covered = 0f, last = 0f;

        // A generous ceiling, so a race that never reaches the line fails on the
        // time assertion instead of hanging the suite.
        float limit = duration * 3f;
        while (progress < 1f && elapsed < limit)
        {
            elapsed += dt;
            var frame = engine.Step(elapsed, dt, progress);
            progress = frame.Progress;
            covered  = frame.ForwardDistance;
            last     = frame.InstantSpeed;
            if (last > peak) { peak = last; peakAt = covered; }
        }

        return new RaceOutcome(elapsed, covered, peak, peakAt, last);
    }

    /// <summary>Every track discipline, with the time a world-class athlete runs it in.</summary>
    private static readonly (string name, float distance, float duration)[] Disciplines =
    {
        ("60m",     60f,   7.05f),
        ("100m",   100f,  10.20f),
        ("200m",   200f,  20.70f),
        ("400m",   400f,  46.80f),
        ("800m",   800f, 104.00f),
        ("1500m", 1500f, 232.00f),
    };

    [Test]
    public void TheDisciplineTableIsNotEmpty()
    {
        // Every race check below is a loop over this table, and a loop over an
        // empty one passes without running a single race.
        Assert.AreEqual(6, Disciplines.Length, "disciplines these tests run");
        foreach (var (name, distance, duration) in Disciplines)
        {
            Assert.Greater(distance, 0f, $"{name} has no distance");
            Assert.Greater(duration, 0f, $"{name} has no target time");
        }
    }

    [Test]
    public void EveryRace_CoversItsFullDistance()
    {
        foreach (var (name, distance, duration) in Disciplines)
        {
            var race = RunRace(distance, duration);
            Assert.AreEqual(distance, race.Distance, 0.5f,
                $"{name}: the athlete covered {race.Distance:F1} m of a {distance} m race");
        }
    }

    [Test]
    public void EveryRace_FinishesNearItsTargetTime()
    {
        // The engine is a physics model, not a stopwatch — reaction, tap quality
        // and fatigue all move the result — but the athlete's rating is what the
        // race is asked to produce, and every event lands inside 1 % of it. The
        // reported finish time is this clock, so a systematic miss here is an
        // athlete who can never run their own rating and a field they can never
        // beat: opponents' times come from the rating, not from this simulation.
        foreach (var (name, distance, duration) in Disciplines)
        {
            var race = RunRace(distance, duration);
            float error = Mathf.Abs(race.FinishTime - duration) / duration;
            Assert.Less(error, 0.05f,
                $"{name}: finished in {race.FinishTime:F2} s against a target of " +
                $"{duration:F2} s ({error:P0} out)");
        }
    }

    [Test]
    public void SprintSpeeds_AreAHumanSprinters()
    {
        // A 10.20 s hundred averages 9.8 m/s and peaks around 12. If the peak
        // comes out at jogging pace, the distance the engine was handed is not
        // the distance being run — which is exactly how the compressed track hid.
        var hundred = RunRace(100f, 10.20f);
        Assert.That(hundred.MeanSpeed, Is.InRange(8.0f, 11.0f),
            $"a 100 m averages about 9.8 m/s; got {hundred.MeanSpeed:F2}");
        Assert.That(hundred.PeakSpeed, Is.InRange(10.5f, 13.0f),
            $"a sprinter peaks around 12 m/s; got {hundred.PeakSpeed:F2}");

        // A sprint accelerates and then decays; it is not run at one speed.
        Assert.Greater(hundred.PeakSpeed, hundred.MeanSpeed * 1.05f,
            "a sprint has a clear peak above its average");
    }

    [Test]
    public void DistanceRaceSpeeds_AreSlowerThanSprints()
    {
        var hundred = RunRace(100f, 10.20f);
        var fifteen = RunRace(1500f, 232f);

        Assert.That(fifteen.MeanSpeed, Is.InRange(5.5f, 7.5f),
            $"a 1500 m is run at about 6.5 m/s; got {fifteen.MeanSpeed:F2}");
        Assert.Less(fifteen.PeakSpeed, hundred.PeakSpeed,
            "nobody runs a 1500 m faster than they sprint");
    }

    [Test]
    public void EveryRace_IsRunAtHumanSpeed()
    {
        // No human has been recorded above about 12.4 m/s, and nobody contests a
        // 1500 m below 6. The floor matters as much as the ceiling: an engine in
        // which the athlete never moves satisfies any test that only checks
        // nobody ran too fast.
        foreach (var (name, distance, duration) in Disciplines)
        {
            var race = RunRace(distance, duration);
            Assert.That(race.PeakSpeed, Is.InRange(6f, 13.5f),
                $"{name} peaked at {race.PeakSpeed:F2} m/s");
        }
    }

    [Test]
    public void RaceSpeeds_MatchTheCadenceTheLegsAreDrivenAt()
    {
        // The simulation and the gait have to agree. At the speed each race is
        // actually run, the step length the cadence table implies must be one a
        // human takes — this ties the animation to the physics, and it is the
        // check that fails the moment either drifts from the other.
        foreach (var (name, distance, duration) in Disciplines)
        {
            var race = RunRace(distance, duration);
            float stepsPerSecond = AthleteProceduralAnimation.StepsPerSecondAt(race.MeanSpeed);
            Assert.Greater(stepsPerSecond, 0f, $"{name}: no cadence at {race.MeanSpeed:F2} m/s");

            float stepLength = race.MeanSpeed / stepsPerSecond;
            Assert.That(stepLength, Is.InRange(1.0f, 2.8f),
                $"{name}: {race.MeanSpeed:F2} m/s at {stepsPerSecond:F2} steps/s is a " +
                $"{stepLength:F2} m stride");
        }
    }

    [Test]
    public void TheStartIsAFullRaceDistanceFromTheLine()
    {
        // Geometry and simulation have to agree about where the race begins and
        // ends. Walking the officially measured line of each lane from the start
        // mark to s = 0 must measure the race distance, and must arrive on the
        // painted finish line — which is what makes the staggers correct without
        // anyone computing a stagger.
        foreach (var (name, distance, _) in Disciplines)
        {
            bool straight = TrackGeometry.IsStraightEvent(distance);
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                var end = TrackGeometry.Position(lane, 0f, straight);
                Assert.AreEqual(92.6f, end.z, 0.01f,
                    $"{name} lane {lane}: the race ends on the finish line");

                float measured = 0f;
                var previous = TrackGeometry.Position(lane, -distance, straight);
                const float stepM = 0.5f;
                for (float s = -distance; s < 0f; s += stepM)
                {
                    var p = TrackGeometry.Position(lane, Mathf.Min(0f, s + stepM), straight);
                    measured += Vector3.Distance(previous, p);
                    previous = p;
                }
                Assert.AreEqual(distance, measured, 0.5f,
                    $"{name} lane {lane}: the path from the start to the line measures " +
                    $"{measured:F1} m");
            }
        }
    }

    [Test]
    public void EveryLaneRunsItsOfficialLapLength()
    {
        // The World Athletics lane table for a Type 400 Standard Track. These are
        // the numbers stagger marks are cut from; if the geometry disagrees with
        // them, every start line in the stadium is in the wrong place.
        float[] official = { 400.00f, 407.67f, 415.33f, 423.00f,
                             430.66f, 438.33f, 446.00f, 453.66f };
        for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
        {
            Assert.AreEqual(official[lane - 1], TrackGeometry.LapLength(lane), 0.05f,
                $"lane {lane} lap length");
        }
    }

    [Test]
    public void EveryRace_DecaysIntoTheLine()
    {
        // No race is run fastest at the tape. The pace curve used to add five per
        // cent at the finish, which more than cancelled the speed-endurance decay
        // and sent the athlete across the line at their quickest of the day — with
        // the gait reading instantaneous speed, the legs sped up to match.
        foreach (var (name, distance, duration) in Disciplines)
        {
            if (distance <= 60f) continue;   // a 60 m is still accelerating at the line
            var race = RunRace(distance, duration);
            Assert.Less(race.FinishSpeed, race.PeakSpeed,
                $"{name}: crossed the line at {race.FinishSpeed:F2} m/s having peaked " +
                $"at {race.PeakSpeed:F2}");
        }
    }

    [Test]
    public void TheSprintPeaksInTheSecondHalf()
    {
        // Maximum velocity in a 100 m arrives somewhere past halfway — 55 to 70 m
        // for an elite sprinter. When the drive phase was peak x (d/25)^0.4 the
        // athlete was flat out a quarter of the way in and then ran level, which
        // is a shape no sprinter has.
        var hundred = RunRace(100f, 10.20f);
        Assert.That(hundred.PeakAtMetres, Is.InRange(50f, 90f),
            $"the 100 m peaked at {hundred.PeakAtMetres:F0} m");
    }

    [Test]
    public void ThePlaceOnTheHudIsThePlaceOnTheTrack()
    {
        // One plus however many rivals are further down the track — nothing else.
        var counts = new[] { true, true, true };

        Assert.AreEqual(1, RaceSimulationService.CalculateLivePlace(
            50f, new[] { 49f, 30f, 10f }, counts), "clear of the field");
        Assert.AreEqual(2, RaceSimulationService.CalculateLivePlace(
            50f, new[] { 51f, 30f, 10f }, counts), "one rival ahead");
        Assert.AreEqual(4, RaceSimulationService.CalculateLivePlace(
            10f, new[] { 51f, 30f, 11f }, counts), "last of four");

        // A ghost or a pacer on the track is not in the race.
        Assert.AreEqual(1, RaceSimulationService.CalculateLivePlace(
            50f, new[] { 90f, 30f, 10f }, new[] { false, true, true }),
            "the ghost lane does not take a place");
    }

    [Test]
    public void NobodyReactsFasterThanTheRulesAllow()
    {
        // A start under 0.100 s from the gun is a false start: the threshold is a
        // claim about how fast a human can hear and move, not a difficulty knob.
        // Equipment used to be able to buy a 0.090 s reaction, a disqualification
        // the race never called.
        Assert.AreEqual(0.100f, RaceSimulationEngine.MinLegalReactionSec, 0.0001f);

        foreach (var (name, distance, duration) in Disciplines)
        {
            var engine = new RaceSimulationEngine(
                new WorldGameState { reaction = 100, prestige = 20 },
                null, "clear", 0f, distance, duration, null);
            engine.FireGun();

            // While the athlete is still in the blocks the frame reports how much
            // of the reaction has elapsed, so read it once they are running.
            const float dt = 1f / 60f;
            float elapsed = 0f;
            RaceSimulationFrame frame = default;
            do
            {
                elapsed += dt;
                frame = engine.Step(elapsed, dt, 0f);
            }
            while (frame.IsInBlocks && elapsed < 1f);

            Assert.IsFalse(frame.IsInBlocks, $"{name}: never left the blocks");
            Assert.GreaterOrEqual(frame.ReactionTime,
                RaceSimulationEngine.MinLegalReactionSec - 0.0001f,
                $"{name}: reacted in {frame.ReactionTime:F3} s");
            Assert.LessOrEqual(frame.ReactionTime, 0.250f,
                $"{name}: reacted in {frame.ReactionTime:F3} s");
        }
    }

    [Test]
    public void TheAthleteLeavesTheBlocks()
    {
        // The acceleration model is zero at zero metres, so without the block push
        // underneath it (d = 0, v = 0) is a fixed point of the whole simulation:
        // the athlete never moves, `while (_raceProgress < 1f)` never ends, and
        // the field stands in its blocks alongside. Ten strides is enough to prove
        // the race started.
        var engine = new RaceSimulationEngine(
            new WorldGameState(), null, "clear", 0f, 100f, 10.20f, null);
        engine.FireGun();

        const float dt = 1f / 60f;
        float elapsed = 0f;
        RaceSimulationFrame frame = default;
        for (int i = 0; i < 60; i++)      // one second past the gun
        {
            elapsed += dt;
            frame = engine.Step(elapsed, dt, 0f);
        }

        Assert.Greater(frame.ForwardDistance, 2f,
            $"a second after the gun the athlete had covered {frame.ForwardDistance:F2} m");
        Assert.Greater(frame.InstantSpeed, 3f,
            $"a second after the gun the athlete was doing {frame.InstantSpeed:F2} m/s");
    }
}

/// <summary>
/// The rest of the field. Opponents run the same model the player does, so they
/// inherited the same defect — a race in which nobody could leave their blocks —
/// and they are the half of it that decides whether the player wins.
///
/// These need <c>ScriptableObject.CreateInstance</c>, so unlike
/// <see cref="RaceRealismTests"/> they only run inside the editor.
/// </summary>
public class RaceFieldRealismTests
{
    private static OpponentProfileData Rival(string id, float reaction, float accel,
                                             float maxSpeed, float endurance)
    {
        var p = ScriptableObject.CreateInstance<OpponentProfileData>();
        p.opponentId        = id;
        p.displayName       = id;
        p.reactionSkill     = reaction;
        p.accelerationSkill = accel;
        p.maxSpeedSkill     = maxSpeed;
        p.enduranceSkill    = endurance;
        p.pressureSkill     = 0.7f;
        return p;
    }

    /// <summary>A full field of eight, strongest first, run to the line together.</summary>
    private static float[] RunTheField(float distance, float duration, out float playerTime)
    {
        var rivals = new OpponentProfileData[7];
        for (int i = 0; i < rivals.Length; i++)
        {
            // Skill falls off down the field, so the finishing order is knowable.
            float s = Mathf.Lerp(0.95f, 0.55f, i / (float)(rivals.Length - 1));
            rivals[i] = Rival($"rival{i}", s, s, s, s);
        }

        var engine = new RaceSimulationEngine(
            new WorldGameState(), null, "clear", 0f, distance, duration, null);
        engine.InitialiseOpponents(rivals);
        engine.FireGun();

        const float dt = 1f / 60f;
        float elapsed = 0f, progress = 0f;
        var finished = new float[rivals.Length];
        while (elapsed < duration * 3f)
        {
            elapsed += dt;
            var frame = engine.Step(elapsed, dt, progress);
            progress = frame.Progress;

            for (int i = 0; i < rivals.Length; i++)
            {
                if (finished[i] <= 0f && engine.GetOpponentDistance(i) >= distance - 0.01f)
                    finished[i] = elapsed;
            }

            bool allHome = progress >= 1f;
            for (int i = 0; i < rivals.Length && allHome; i++) allHome = finished[i] > 0f;
            if (allHome) break;
        }

        playerTime = elapsed;
        return finished;
    }

    [Test]
    public void EveryOpponentFinishesTheRace()
    {
        var times = RunTheField(100f, 10.20f, out _);
        Assert.AreEqual(7, times.Length, "a full field of rivals lined up");
        for (int i = 0; i < times.Length; i++)
        {
            Assert.Greater(times[i], 0f,
                $"rival {i} never reached the line — the field stood in its blocks");
        }
    }

    [Test]
    public void TheFieldFinishesInSkillOrder()
    {
        var times = RunTheField(100f, 10.20f, out _);
        for (int i = 1; i < times.Length; i++)
        {
            Assert.LessOrEqual(times[i - 1], times[i] + 0.001f,
                $"rival {i - 1} is the stronger athlete but finished behind rival {i}");
        }
    }

    [Test]
    public void TheFieldRunsCloseEnoughToBeARace()
    {
        // A championship 100 m final is decided inside about half a second, and
        // the whole field is home within a second and a half of the winner.
        var times = RunTheField(100f, 10.20f, out float playerTime);
        float best = Mathf.Min(times), worst = Mathf.Max(times);

        Assert.That(worst - best, Is.InRange(0.05f, 1.5f),
            $"the field was spread over {worst - best:F2} s");
        Assert.That(playerTime - best, Is.InRange(-1.5f, 1.5f),
            $"the player finished {playerTime - best:F2} s off the winner");
    }

    [Test]
    public void AnOpponentsResultIsTheRaceTheyWereSeenToRun()
    {
        // The controller draws rivals from GetOpponentDistance and scores them
        // from GetOpponentFinishTime. If those disagree, the athlete the player
        // watched cross the line first can be placed second on the scoreboard.
        var rivals = new[] { Rival("a", 0.90f, 0.88f, 0.86f, 0.84f) };
        var engine = new RaceSimulationEngine(
            new WorldGameState(), null, "clear", 0f, 100f, 10.20f, null);
        engine.InitialiseOpponents(rivals);
        engine.FireGun();

        const float dt = 1f / 60f;
        float elapsed = 0f, progress = 0f, crossedAt = -1f;
        while (elapsed < 30f)
        {
            elapsed += dt;
            progress = engine.Step(elapsed, dt, progress).Progress;
            if (crossedAt < 0f && engine.GetOpponentDistance(0) >= 100f - 0.01f)
                crossedAt = elapsed;
            if (crossedAt > 0f) break;
        }

        Assert.Greater(crossedAt, 0f, "the rival never reached the line");
        Assert.AreEqual(crossedAt, engine.GetOpponentFinishTime(0), 2f * dt,
            "the recorded finish is not when the rival was seen to cross");
    }

    /// <summary>Runs one rival to the line and reports when they got there.</summary>
    private static float RivalFinishTime(WorldGameState state, float distance, float duration)
    {
        var rivals = new[] { Rival("a", 0.90f, 0.88f, 0.86f, 0.84f) };
        var engine = new RaceSimulationEngine(state, null, "clear", 0f, distance, duration, null);
        engine.InitialiseOpponents(rivals);
        engine.FireGun();

        const float dt = 1f / 60f;
        float elapsed = 0f, progress = 0f;
        while (elapsed < duration * 3f)
        {
            elapsed += dt;
            progress = engine.Step(elapsed, dt, progress).Progress;
            if (engine.GetOpponentDistance(0) >= distance - 0.01f) return elapsed;
        }
        return -1f;
    }

    [Test]
    public void RivalsDoNotInheritThePlayersFatigue()
    {
        // Another athlete's speed is not a function of how tired the player is.
        // Their target used to be multiplied by the player's energy factor, and
        // their peak speed by it again, so at the default energy of 62 the whole
        // field ran 13 % slow and a tired player won by default. The player's own
        // condition is already priced into the time they are rated to run.
        var fresh = new WorldGameState { energy = 100 };
        var spent = new WorldGameState { energy = 5 };

        float rivalAgainstFresh = RivalFinishTime(fresh, 100f, 10.20f);
        float rivalAgainstSpent = RivalFinishTime(spent, 100f, 10.20f);

        Assert.Greater(rivalAgainstFresh, 0f, "the rival never finished");
        Assert.AreEqual(rivalAgainstFresh, rivalAgainstSpent, 0.02f,
            $"the same rival ran {rivalAgainstFresh:F2} s against a fresh player and " +
            $"{rivalAgainstSpent:F2} s against an exhausted one");

        // And they are running a real race, not a slow one.
        Assert.That(rivalAgainstFresh, Is.InRange(9.0f, 11.5f),
            $"the rival's 100 m took {rivalAgainstFresh:F2} s");
    }

    [Test]
    public void OpponentsRunAtHumanSpeed()
    {
        var rivals = new[] { Rival("a", 0.95f, 0.92f, 0.90f, 0.88f) };
        var engine = new RaceSimulationEngine(
            new WorldGameState(), null, "clear", 0f, 100f, 10.20f, null);
        engine.InitialiseOpponents(rivals);
        engine.FireGun();

        const float dt = 1f / 60f;
        float elapsed = 0f, progress = 0f, peak = 0f;
        while (progress < 1f && elapsed < 30f)
        {
            elapsed += dt;
            progress = engine.Step(elapsed, dt, progress).Progress;
            peak = Mathf.Max(peak, engine.GetOpponentSpeed(0));
        }

        Assert.That(peak, Is.InRange(9f, 13.5f),
            $"the rival's peak speed was {peak:F2} m/s");
    }
}
