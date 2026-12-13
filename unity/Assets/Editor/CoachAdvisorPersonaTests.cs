using NUnit.Framework;
using UnityEngine;

public class CoachAdvisorPersonaTests
{
    [Test]
    public void CoachAdvisor_ParsesPersonasCorrectly()
    {
        var state = new WorldGameState();

        state.coachPersona = "Zen";
        Assert.AreEqual(CoachAdvisorService.CoachPersona.Zen, CoachAdvisorService.GetPersona(state));

        state.coachPersona = "Sergeant";
        Assert.AreEqual(CoachAdvisorService.CoachPersona.Sergeant, CoachAdvisorService.GetPersona(state));

        state.coachPersona = "Cheerleader";
        Assert.AreEqual(CoachAdvisorService.CoachPersona.Cheerleader, CoachAdvisorService.GetPersona(state));

        state.coachPersona = "DataNerd";
        Assert.AreEqual(CoachAdvisorService.CoachPersona.DataNerd, CoachAdvisorService.GetPersona(state));

        state.coachPersona = "InvalidPersona";
        Assert.AreEqual(CoachAdvisorService.CoachPersona.DataNerd, CoachAdvisorService.GetPersona(state), 
            "Should fallback to DataNerd for invalid personas.");
    }

    [Test]
    public void CoachAdvisor_GeneratesPersonaSpecificLoadWarnings()
    {
        var state = new WorldGameState();
        state.trainingLoad = 95;
        state.energy = 10; // Overreaching triggers

        state.coachPersona = "Sergeant";
        string sergeantWarning = CoachAdvisorService.GetLoadManagementWarning(state);
        Assert.IsTrue(sergeantWarning.Contains("CRITICAL DANGER") && sergeantWarning.Contains("That is an order"));

        state.coachPersona = "Zen";
        string zenWarning = CoachAdvisorService.GetLoadManagementWarning(state);
        Assert.IsTrue(zenWarning.Contains("longevity requires immediate stillness"));

        state.coachPersona = "Cheerleader";
        string cheerleaderWarning = CoachAdvisorService.GetLoadManagementWarning(state);
        Assert.IsTrue(cheerleaderWarning.Contains("red zone") && cheerleaderWarning.Contains("safe"));
    }

    [Test]
    public void CoachAdvisor_GeneratesPersonaSpecificAdaptationFeedback()
    {
        var state = new WorldGameState();
        // Setup stats close to targets for local tier to simulate "on track" (progress > 0.70)
        state.speed = 44;
        state.acceleration = 44;
        state.endurance = 39;
        state.technique = 39;
        state.reaction = 39;
        state.mental = 39;
        state.recovery = 44;
        state.strength = 39;

        state.inventory = new System.Collections.Generic.List<WorldInventoryEntry>
        {
            new WorldInventoryEntry { itemId = "xp_speed", quantity = 189200 },
            new WorldInventoryEntry { itemId = "xp_endurance", quantity = 148200 },
            new WorldInventoryEntry { itemId = "xp_strength", quantity = 148200 },
            new WorldInventoryEntry { itemId = "xp_technique", quantity = 148200 },
            new WorldInventoryEntry { itemId = "xp_mental", quantity = 148200 }
        };

        state.coachPersona = "Sergeant";
        var feedback = CoachAdvisorService.GetAdaptationFeedback(state);
        Assert.IsTrue(feedback.headline.Contains("standards"));

        state.coachPersona = "Zen";
        feedback = CoachAdvisorService.GetAdaptationFeedback(state);
        Assert.IsTrue(feedback.headline.Contains("alignment"));

        state.coachPersona = "Cheerleader";
        feedback = CoachAdvisorService.GetAdaptationFeedback(state);
        Assert.IsTrue(feedback.headline.Contains("adapting so beautifully"));
    }

    [Test]
    public void CoachAdvisor_PrescribesPersonaSpecificHardBlocks()
    {
        var state = new WorldGameState();
        state.energy = 5; // Triggers hard block

        state.coachPersona = "Sergeant";
        var prescription = CoachAdvisorService.PrescribeNextSession(state, CoachAdvisorService.PeriodizationPhase.Base);
        Assert.IsTrue(prescription.reasoning.Contains("redlining") && prescription.coachQuote.Contains("weapons"));

        state.coachPersona = "Zen";
        prescription = CoachAdvisorService.PrescribeNextSession(state, CoachAdvisorService.PeriodizationPhase.Base);
        Assert.IsTrue(prescription.reasoning.Contains("silence") && prescription.coachQuote.Contains("Stillness"));
    }
}
