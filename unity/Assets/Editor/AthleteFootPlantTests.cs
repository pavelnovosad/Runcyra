using System.Collections.Generic;
using System.Reflection;
using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;

/// <summary>
/// Measures how the athlete's feet meet the ground while running.
///
/// These are not snapshot tests of our own maths — they simulate a rig moving
/// forward at a real speed and check two physical facts: the shoes touch the
/// track, and they do not pass through it. The numbers they print are the ones
/// to look at when judging whether the gait reads as running or skating.
/// </summary>
public class AthleteFootPlantTests
{
    [SetUp]
    public void ResetRigAppearance()
    {
        // Build a bare rig: the wardrobe selection is static, so without
        // this a fixture inherits whatever kit an earlier test chose.
        RunCyra.Athlete.AthleteRigBuilder.ResetAppearanceState();
    }

    private const float GroundY = 0.072f;
    private const float Step = 1f / 60f;

    private readonly List<GameObject> _spawned = new List<GameObject>();

    [TearDown]
    public void TearDown()
    {
        foreach (var go in _spawned)
        {
            if (go != null) Object.DestroyImmediate(go);
        }
        _spawned.Clear();
    }

    private (Transform runner, AthleteProceduralAnimation gait, AthleteFootPlantIK plant) BuildAthlete()
    {
        var go = new GameObject("FootPlantSubject");
        _spawned.Add(go);
        var runner = go.transform;
        runner.position = new Vector3(0f, 0.5f, 0f);

        AthleteRigBuilder.Build(runner);
        var gait = runner.GetComponentInChildren<AthleteProceduralAnimation>(true);
        Assert.IsNotNull(gait, "rig must carry the gait engine");
        var plant = gait.GetComponent<AthleteFootPlantIK>();
        Assert.IsNotNull(plant, "rig must carry the foot plant solver");
        plant.groundY = GroundY;

        AthleteRigBuilder.SeatOnGround(runner, GroundY);
        Invoke(gait, "Start");
        // Pin the gait's time step. Outside play mode Time.deltaTime is whatever
        // the editor last measured, so without this the cycle advances at a rate
        // that depends on machine load and a foot-strike count is not repeatable.
        gait.fixedDeltaTimeOverride = Step;
        return (runner, gait, plant);
    }

    private static void Invoke(object target, string method)
    {
        var m = target.GetType().GetMethod(method, BindingFlags.Instance | BindingFlags.NonPublic);
        m?.Invoke(target, null);
    }

    /// <summary>
    /// Runs the athlete forward for a while, returning the lowest and highest the
    /// lower shoe ever gets relative to the track.
    /// </summary>
    private (float lowest, float highest) RunGait(
        Transform runner, AthleteProceduralAnimation gait, AthleteFootPlantIK plant,
        float speed, int frames = 240, float dt = Step, bool solve = true)
    {
        gait.SetSpeed(speed);
        plant.enableSolve = solve;

        float lowest = float.MaxValue, highest = float.MinValue;
        for (int i = 0; i < frames; i++)
        {
            runner.position += Vector3.forward * (speed * dt);
            Invoke(gait, "Update");
            plant.Solve(dt);

            // Settle before measuring: the first frames include the pose easing out
            // of the bind stance.
            if (i < 60) continue;

            float sole = plant.LowerSoleHeight;
            lowest = Mathf.Min(lowest, sole);
            highest = Mathf.Max(highest, sole);
        }
        return (lowest, highest);
    }

    [Test]
    public void SprintingAthlete_NeverPutsAShoeThroughTheTrack()
    {
        var (runner, gait, plant) = BuildAthlete();
        var (lowest, _) = RunGait(runner, gait, plant, 10.5f);

        Assert.That(GroundY - lowest, Is.LessThan(0.01f),
            $"the athlete sinks: lower shoe reaches {(GroundY - lowest) * 100f:F1} cm below the track");
    }

    [Test]
    public void SprintingAthlete_TouchesDownEveryStep()
    {
        // Flight is allowed, permanent hovering is not: over a couple of seconds
        // of sprinting the shoe has to reach the track repeatedly.
        var (runner, gait, plant) = BuildAthlete();
        gait.SetSpeed(10.5f);

        int contacts = 0;
        bool wasAirborne = true;
        for (int i = 0; i < 240; i++)
        {
            runner.position += Vector3.forward * (10.5f * Step);
            Invoke(gait, "Update");
            plant.Solve(Step);
            if (i < 60) continue;
            bool grounded = plant.LowerSoleHeight - GroundY < 0.02f;
            if (grounded && wasAirborne) contacts++;
            wasAirborne = !grounded;
        }

        // Three seconds of sprinting is a dozen or more foot strikes.
        Assert.That(contacts, Is.GreaterThan(6), $"only {contacts} foot strikes in 3 s of sprinting");
    }

    [Test]
    public void SprintingAthlete_LeavesTheGroundBetweenSteps()
    {
        // The defining feature of running rather than walking: both feet are off
        // the track for part of every step.
        var (runner, gait, plant) = BuildAthlete();
        gait.SetSpeed(10.5f);

        int airborneFrames = 0, measured = 0;
        for (int i = 0; i < 240; i++)
        {
            runner.position += Vector3.forward * (10.5f * Step);
            Invoke(gait, "Update");
            plant.Solve(Step);
            if (i < 60) continue;
            measured++;
            if (plant.IsAirborne) airborneFrames++;
        }

        // A sprinter's shoe is on the track for roughly 0.09 s of a 0.21 s step,
        // so the body is airborne a little over half the time. Well outside that
        // band means either skimming the surface or barely touching it.
        float flightFraction = airborneFrames / (float)measured;
        Assert.That(flightFraction, Is.InRange(0.25f, 0.80f),
            $"airborne {flightFraction:P0} of the time — a sprinter is airborne " +
            "for a little over half of each step");
    }

    [Test]
    public void JoggingAthlete_NeverPutsAShoeThroughTheTrack()
    {
        var (runner, gait, plant) = BuildAthlete();
        var (lowest, _) = RunGait(runner, gait, plant, 3.2f);

        Assert.That(GroundY - lowest, Is.LessThan(0.01f), "jogging athlete sinks");
    }

    [Test]
    public void WithoutTheSolver_TheGaitDoesNotHoldTheGround()
    {
        // The guard on the guard: if this ever passes, the solver is no longer the
        // thing keeping the feet down and these tests have stopped meaning anything.
        var (runner, gait, plant) = BuildAthlete();
        var (lowest, highest) = RunGait(runner, gait, plant, 10.5f, solve: false);

        float worst = Mathf.Max(Mathf.Abs(highest - GroundY), Mathf.Abs(GroundY - lowest));
        Assert.That(worst, Is.GreaterThan(0.05f),
            "the raw gait is expected to leave the ground by more than 5 cm; " +
            "if it no longer does, this suite is testing nothing");
    }

    [Test]
    public void Solver_LeavesTheSwingLegAlone()
    {
        // A foot plant that grabs the airborne leg produces a dragging, stilted
        // stride. At any instant one foot should be clearly higher than the other.
        var (runner, gait, plant) = BuildAthlete();
        gait.SetSpeed(10.5f);

        float maxSplit = 0f;
        for (int i = 0; i < 240; i++)
        {
            runner.position += Vector3.forward * (10.5f * Step);
            Invoke(gait, "Update");
            plant.Solve(Step);
            if (i < 60) continue;
            maxSplit = Mathf.Max(maxSplit, plant.SoleSeparation);
        }

        Assert.That(maxSplit, Is.GreaterThan(0.20f),
            $"the swing leg must lift clear of the track; largest split was {maxSplit * 100f:F0} cm");
    }

    [Test]
    public void BodyRisesAndFallsByAStridesWorthEachStep()
    {
        // A sprinter's centre of mass oscillates vertically by roughly 6-12 cm per
        // step. The absolute size of the solver's correction is meaningless — it
        // includes a constant offset for wherever the gait happens to sit — but
        // how much it VARIES is the athlete's bounce, and that has to be human.
        var (runner, gait, plant) = BuildAthlete();
        gait.SetSpeed(10.5f);

        float low = float.MaxValue, high = float.MinValue;
        float hipLow = float.MaxValue, hipHigh = float.MinValue;
        for (int i = 0; i < 240; i++)
        {
            runner.position += Vector3.forward * (10.5f * Step);
            Invoke(gait, "Update");
            plant.Solve(Step);
            if (i < 60) continue;
            low = Mathf.Min(low, plant.AppliedCorrection);
            high = Mathf.Max(high, plant.AppliedCorrection);
            hipLow = Mathf.Min(hipLow, gait.hip.position.y - GroundY);
            hipHigh = Mathf.Max(hipHigh, gait.hip.position.y - GroundY);
        }

        float bounce = high - low;
        Assert.That(bounce, Is.InRange(0.02f, 0.20f),
            $"vertical oscillation of {bounce * 100f:F1} cm per step is not a running stride");

        // And the hip must stay at a runner's height above the track throughout.
        Assert.That(hipLow, Is.GreaterThan(0.60f),
            $"hip drops to {hipLow:F2} m — the athlete is running in a crouch");
        Assert.That(hipHigh, Is.LessThan(1.15f),
            $"hip rises to {hipHigh:F2} m — the athlete is bounding, not sprinting");
    }
}
