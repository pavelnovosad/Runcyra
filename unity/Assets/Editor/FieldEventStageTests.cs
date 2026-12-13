using NUnit.Framework;
using UnityEngine;
using FE = FieldEventPerformanceService.FieldEvent;

/// <summary>Smoke tests that the field-event stage controller wires the systems into a working
/// sequence (apparatus/implement build + mark computation + immediate resolution for jumps).</summary>
public class FieldEventStageTests
{
    private static WorldGameState Athlete() =>
        new WorldGameState { strength = 70, technique = 65, speed = 68, acceleration = 68 };

    [Test]
    public void ThrowEvent_BuildsAFlyableImplement_AndComputesAMark()
    {
        var go = new GameObject("stage");
        try
        {
            var stage = go.AddComponent<FieldEventStageController>();
            stage.fieldEvent = FE.Javelin;
            stage.BuildStage();

            Assert.IsTrue(stage.IsBuilt);
            Assert.IsTrue(stage.HasImplement);
            Assert.IsNotNull(go.transform.Find("Implement"));

            var mark = stage.PlayAttempt(Athlete(), inputQuality: 0.8f);
            Assert.IsFalse(mark.foul);
            Assert.Greater(mark.result, 35f); // a real javelin distance in metres
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void BarJump_BuildsApparatus_AndResolvesImmediately()
    {
        var go = new GameObject("stage");
        try
        {
            var stage = go.AddComponent<FieldEventStageController>();
            stage.fieldEvent = FE.HighJump;
            stage.BuildStage();

            Assert.IsNotNull(stage.Apparatus, "High Jump should build a rig");
            Assert.IsFalse(stage.HasImplement);

            bool landed = false;
            FieldEventPerformanceService.FieldResult result = default;
            stage.PlayAttempt(Athlete(), 0.7f, r => { landed = true; result = r; });

            Assert.IsTrue(landed, "Bar jumps resolve synchronously");
            Assert.That(result.result, Is.InRange(1.5f, 2.45f));
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void EventClassification_IsCorrect()
    {
        Assert.IsTrue(FieldEventStageController.IsThrow(FE.ShotPut));
        Assert.IsTrue(FieldEventStageController.IsThrow(FE.Discus));
        Assert.IsTrue(FieldEventStageController.IsThrow(FE.Javelin));
        Assert.IsTrue(FieldEventStageController.IsBarJump(FE.HighJump));
        Assert.IsTrue(FieldEventStageController.IsBarJump(FE.PoleVault));
        Assert.IsFalse(FieldEventStageController.IsThrow(FE.HighJump));
    }
}
