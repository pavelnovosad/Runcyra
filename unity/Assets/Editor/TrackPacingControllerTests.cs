using NUnit.Framework;
using UnityEngine;
using FuturisticStadium.Gameplay;

[TestFixture]
public class TrackPacingControllerTests
{
    private GameObject _go;
    private TrackPacingController _controller;
    private Material _testMaterial;

    [SetUp]
    public void SetUp()
    {
        _go = new GameObject("TrackPacingControllerTest");
        _controller = _go.AddComponent<TrackPacingController>();
        _testMaterial = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
        _controller.trackMaterial = _testMaterial;
    }

    [TearDown]
    public void TearDown()
    {
        if (_go != null)
        {
            Object.DestroyImmediate(_go);
        }
        if (_testMaterial != null)
        {
            Object.DestroyImmediate(_testMaterial);
        }
    }

    [Test]
    public void DefaultPacingSettings_MatchWorldAthleticsStandard()
    {
        Assert.AreEqual(400.0f, _controller.lapDistanceMeters, 0.01f, "Default lap distance must be 400.0m");
        Assert.AreEqual(9.296f, _controller.targetSpeedMetersPerSec, 0.01f, "Default target speed matches 400m WR pace");
        Assert.AreEqual(3.5f, _controller.beamWidthMeters, 0.01f, "Default Gaussian beam width is 3.5m");
        Assert.AreEqual(12.0f, _controller.cometTailLengthMeters, 0.01f, "Default comet tail length is 12.0m");
        Assert.AreEqual(1.5f, _controller.baseAmbientIntensity, 0.01f, "Default base ambient intensity is 1.5");
        Assert.AreEqual(TrackPacingController.PacingMode.WorldRecordGhost, _controller.currentMode, "Initial mode is WorldRecordGhost");
    }

    [Test]
    public void AdvancePacerPosition_CalculatesDistanceAndWrapsCorrectly()
    {
        _controller.SetTargetPace(10.0f);
        _controller.ResetLap();

        Assert.AreEqual(0.0f, _controller.CurrentLapDistance, 0.001f);
        Assert.AreEqual(0.0f, _controller.CurrentLapProgress, 0.001f);

        _controller.AdvancePacerPosition(5.0f); // 10 m/s * 5s = 50m
        Assert.AreEqual(50.0f, _controller.CurrentLapDistance, 0.01f);
        Assert.AreEqual(50.0f / 400.0f, _controller.CurrentLapProgress, 0.001f);

        _controller.AdvancePacerPosition(36.0f); // +360m -> 410m % 400m = 10m
        Assert.AreEqual(10.0f, _controller.CurrentLapDistance, 0.01f);
        Assert.AreEqual(10.0f / 400.0f, _controller.CurrentLapProgress, 0.001f);
    }

    [Test]
    public void SplitCheckpoints_TriggerSplitFlash()
    {
        _controller.SetTargetPace(10.0f);
        _controller.ResetLap();

        // Advance past 100m checkpoint
        _controller.AdvancePacerPosition(10.5f); // 105m
        Assert.GreaterOrEqual(_controller.CurrentLapDistance, 100.0f);

        _controller.UpdateMaterialUniforms();
        Assert.IsTrue(_testMaterial.HasProperty("_SplitFlashIntensity"));
        Assert.Greater(_testMaterial.GetFloat("_SplitFlashIntensity"), 0.0f, "Split flash triggered at 100m");
    }

    [Test]
    public void ApplyModePreset_SetsCorrectOpticsAndColors()
    {
        // 1. WorldRecordGhost
        _controller.ApplyModePreset(TrackPacingController.PacingMode.WorldRecordGhost);
        Assert.AreEqual(3.5f, _controller.beamWidthMeters, 0.01f);
        Assert.AreEqual(12.0f, _controller.cometTailLengthMeters, 0.01f);
        Assert.AreEqual(_controller.worldRecordCyan, _controller.GetActiveColor());

        // 2. TargetSplitMarker
        _controller.ApplyModePreset(TrackPacingController.PacingMode.TargetSplitMarker);
        Assert.AreEqual(1.22f, _controller.beamWidthMeters, 0.01f);
        Assert.AreEqual(2.0f, _controller.cometTailLengthMeters, 0.01f);
        Assert.AreEqual(_controller.targetSplitEmerald, _controller.GetActiveColor());

        // 3. RelayExchangeWindow
        _controller.ApplyModePreset(TrackPacingController.PacingMode.RelayExchangeWindow);
        Assert.AreEqual(15.0f, _controller.beamWidthMeters, 0.01f);
        Assert.AreEqual(30.0f, _controller.cometTailLengthMeters, 0.01f);
        Assert.AreEqual(_controller.relayExchangeGold, _controller.GetActiveColor());

        // 4. FalseStartAlert
        _controller.ApplyModePreset(TrackPacingController.PacingMode.FalseStartAlert);
        Assert.AreEqual(50.0f, _controller.beamWidthMeters, 0.01f);
        Assert.AreEqual(0.0f, _controller.cometTailLengthMeters, 0.01f);
        Assert.AreEqual(_controller.alertCrimson, _controller.GetActiveColor());

        // 5. VictoryLapWave
        _controller.ApplyModePreset(TrackPacingController.PacingMode.VictoryLapWave);
        Assert.AreEqual(8.0f, _controller.beamWidthMeters, 0.01f);
        Assert.AreEqual(25.0f, _controller.cometTailLengthMeters, 0.01f);
    }

    [Test]
    public void SetPaceByTargetTime_CalculatesExactVelocity()
    {
        // 400m in 43.03s (Wayde van Niekerk WR)
        _controller.SetPaceByTargetTime(43.03f);
        Assert.AreEqual(400.0f / 43.03f, _controller.targetSpeedMetersPerSec, 0.001f);

        // 100m in 9.58s (Usain Bolt WR)
        _controller.lapDistanceMeters = 100.0f;
        _controller.SetPaceByTargetTime(9.58f);
        Assert.AreEqual(100.0f / 9.58f, _controller.targetSpeedMetersPerSec, 0.001f);
    }

    [Test]
    public void SetTargetPace_ClampsWithinPhysiologicalBounds()
    {
        _controller.SetTargetPace(-5.0f);
        Assert.AreEqual(0.1f, _controller.targetSpeedMetersPerSec, 0.001f);

        _controller.SetTargetPace(25.0f);
        Assert.AreEqual(15.0f, _controller.targetSpeedMetersPerSec, 0.001f);

        _controller.SetTargetPace(10.44f);
        Assert.AreEqual(10.44f, _controller.targetSpeedMetersPerSec, 0.001f);
    }

    [Test]
    public void UpdateMaterialUniforms_TransfersAllPropertiesToMaterial()
    {
        _controller.ApplyModePreset(TrackPacingController.PacingMode.WorldRecordGhost);
        _controller.SetTargetPace(10.0f);
        _controller.AdvancePacerPosition(25.0f); // 250m
        _controller.TriggerSplitFlash(2);
        _controller.UpdateMaterialUniforms();

        Assert.AreEqual(250.0f, _testMaterial.GetFloat("_PacerPositionS"), 0.01f);
        Assert.AreEqual(3.5f, _testMaterial.GetFloat("_PacerBeamWidth"), 0.01f);
        Assert.AreEqual(12.0f, _testMaterial.GetFloat("_CometTailLength"), 0.01f);
        Assert.AreEqual(1.5f, _testMaterial.GetFloat("_BaseIntensity"), 0.01f);
        Assert.AreEqual(400.0f, _testMaterial.GetFloat("_TrackCircumference"), 0.01f);
        Assert.AreEqual(_controller.worldRecordCyan, _testMaterial.GetColor("_GlowColor"));
        Assert.AreEqual(3.5f, _testMaterial.GetFloat("_SplitFlashIntensity"), 0.01f);
    }
}
