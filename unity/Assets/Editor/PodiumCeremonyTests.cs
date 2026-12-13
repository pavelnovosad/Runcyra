using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;
using RunCyra.Stadium;

/// <summary>Tests for the post-race victory podium ceremony.</summary>
public class PodiumCeremonyTests
{
    private Transform _parent;

    [SetUp]
    public void SetUp()
    {
        _parent = new GameObject("PodiumTestParent").transform;
    }

    [TearDown]
    public void TearDown()
    {
        if (_parent != null)
        {
            Object.DestroyImmediate(_parent.gameObject);
        }
    }

    [Test]
    public void Build_CreatesThreeSteppedPodiumWithRiggedAthletes()
    {
        var root = PodiumCeremonyBuilder.Build(_parent, Vector3.zero, 1, Color.cyan, new[] { Color.red, Color.yellow });

        Assert.IsNotNull(root);
        for (var place = 1; place <= 3; place++)
        {
            var step = root.Find($"PodiumStep_{place}");
            Assert.IsNotNull(step, $"step {place} exists");
            var athlete = step.Find($"PodiumAthlete_{place}");
            Assert.IsNotNull(athlete, $"athlete {place} exists");
            Assert.IsNotNull(athlete.GetComponentInChildren<AthleteProceduralAnimation>(true),
                $"athlete {place} carries the skeletal rig");
            Assert.AreEqual(PodiumCeremonyBuilder.StepHeights[place - 1], athlete.localPosition.y, 1e-4f,
                $"athlete {place} stands on top of the step");
        }

        Assert.Greater(PodiumCeremonyBuilder.StepHeights[0], PodiumCeremonyBuilder.StepHeights[1], "P1 above P2");
        Assert.Greater(PodiumCeremonyBuilder.StepHeights[1], PodiumCeremonyBuilder.StepHeights[2], "P2 above P3");
    }

    [Test]
    public void Build_WinnerCelebratesOthersStandAtEase()
    {
        var root = PodiumCeremonyBuilder.Build(_parent, Vector3.zero, 2, Color.cyan, new[] { Color.red });

        var winner = root.Find("PodiumStep_1/PodiumAthlete_1").GetComponentInChildren<AthleteProceduralAnimation>(true);
        var second = root.Find("PodiumStep_2/PodiumAthlete_2").GetComponentInChildren<AthleteProceduralAnimation>(true);
        Assert.AreEqual(PostRaceReaction.Celebration, winner.postRaceReaction);
        Assert.AreEqual(PostRaceReaction.Relief, second.postRaceReaction);
    }

    [Test]
    public void Build_PlayerStepWearsPlayerKitColor()
    {
        var playerKit = new Color(0.1f, 0.5f, 0.9f, 1f);
        var root = PodiumCeremonyBuilder.Build(_parent, Vector3.zero, 2, playerKit, new[] { Color.red });

        var playerAthlete = root.Find("PodiumStep_2/PodiumAthlete_2");
        Renderer torso = null;
        foreach (var r in playerAthlete.GetComponentsInChildren<Renderer>(true))
        {
            if (r.name == "Torso") { torso = r; break; }
        }
        Assert.IsNotNull(torso, "player athlete torso renderer found");
        AssertColorsEqual(playerKit, torso.sharedMaterial.color, "player place wears the player kit");

        // Find the torso first and assert it exists, the way the player's half
        // does. Checking the colour inside the loop instead means an athlete
        // built without a torso — or without renderers at all — passes this test
        // by never entering the body: nothing to look at reads as nothing wrong.
        var winnerAthlete = root.Find("PodiumStep_1/PodiumAthlete_1");
        Renderer winnerTorso = null;
        foreach (var r in winnerAthlete.GetComponentsInChildren<Renderer>(true))
        {
            if (r.name == "Torso") { winnerTorso = r; break; }
        }
        Assert.IsNotNull(winnerTorso, "rival athlete torso renderer found");
        AssertColorsEqual(Color.red, winnerTorso.sharedMaterial.color,
            "rival on the top step wears a rival kit");
    }

    private static void AssertColorsEqual(Color expected, Color actual, string message)
    {
        Assert.AreEqual(expected.r, actual.r, 1e-3f, message + " (r)");
        Assert.AreEqual(expected.g, actual.g, 1e-3f, message + " (g)");
        Assert.AreEqual(expected.b, actual.b, 1e-3f, message + " (b)");
    }

    [Test]
    public void Build_IncludesConfettiSystem()
    {
        var root = PodiumCeremonyBuilder.Build(_parent, Vector3.zero, 1, Color.cyan, null);
        var confetti = root.Find("PodiumConfetti");
        Assert.IsNotNull(confetti, "ceremony has confetti");
        Assert.IsNotNull(confetti.GetComponent<ParticleSystem>(), "confetti is a particle system");
    }

    [Test]
    public void Build_IsIdempotent()
    {
        var first = PodiumCeremonyBuilder.Build(_parent, Vector3.zero, 1, Color.cyan, null);
        var second = PodiumCeremonyBuilder.Build(_parent, Vector3.zero, 1, Color.cyan, null);
        Assert.AreSame(first.gameObject, second.gameObject, "second build returns the existing podium");
    }
}
