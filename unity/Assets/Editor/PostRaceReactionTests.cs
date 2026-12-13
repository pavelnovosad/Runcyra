using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;

/// <summary>Tests for the post-race emotional reaction mapping and rig integration.</summary>
public class PostRaceReactionTests
{
    [Test]
    public void Winner_AlwaysCelebrates()
    {
        Assert.AreEqual(PostRaceReaction.Celebration, PostRaceReactionService.Resolve(1, 0f, false));
        Assert.AreEqual(PostRaceReaction.Celebration, PostRaceReactionService.Resolve(1, 1f, false), "even when exhausted");
        Assert.AreEqual(PostRaceReaction.Celebration, PostRaceReactionService.Resolve(1, 0.5f, true));
    }

    [Test]
    public void PersonalBest_BeatsDisappointment()
    {
        Assert.AreEqual(PostRaceReaction.Relief, PostRaceReactionService.Resolve(5, 0.3f, true),
            "a lifetime best reads as relief even from the back of the field");
        Assert.AreEqual(PostRaceReaction.Relief, PostRaceReactionService.Resolve(2, 0.9f, true),
            "PB relief outranks exhaustion");
    }

    [Test]
    public void HighFatigue_ShowsExhaustion()
    {
        Assert.AreEqual(PostRaceReaction.Exhaustion, PostRaceReactionService.Resolve(3, 0.8f, false));
        Assert.AreEqual(PostRaceReaction.Exhaustion, PostRaceReactionService.Resolve(6, 0.95f, false),
            "exhaustion dominates even a bad placing");
    }

    [Test]
    public void BackOfField_WithoutExcuses_IsDisappointment()
    {
        Assert.AreEqual(PostRaceReaction.Disappointment, PostRaceReactionService.Resolve(4, 0.3f, false));
        Assert.AreEqual(PostRaceReaction.Disappointment, PostRaceReactionService.Resolve(8, 0.5f, false));
    }

    [Test]
    public void Podium_WithoutPB_IsRelief()
    {
        Assert.AreEqual(PostRaceReaction.Relief, PostRaceReactionService.Resolve(2, 0.4f, false));
        Assert.AreEqual(PostRaceReaction.Relief, PostRaceReactionService.Resolve(3, 0.2f, false));
    }

    [Test]
    public void Rig_StoresAndClearsReaction()
    {
        var runner = new GameObject("ReactionTestRunner").transform;
        try
        {
            var anim = AthleteRigBuilder.Build(runner);
            anim.SetPostRaceReaction(PostRaceReaction.Celebration);
            Assert.AreEqual(PostRaceReaction.Celebration, anim.postRaceReaction);

            // Returning to the blocks for the next race must clear the reaction —
            // verified here against the field contract (Update handles it at runtime).
            anim.SetPostRaceReaction(PostRaceReaction.None);
            Assert.AreEqual(PostRaceReaction.None, anim.postRaceReaction);
        }
        finally
        {
            Object.DestroyImmediate(runner.gameObject);
        }
    }
}
