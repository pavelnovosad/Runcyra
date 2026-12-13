using NUnit.Framework;
using UnityEngine;
using FuturisticStadium.Gameplay;

[TestFixture]
public class HologramGlitchControllerTests
{
    private GameObject _go;
    private HologramGlitchController _controller;
    private Material _testMaterial;

    [SetUp]
    public void SetUp()
    {
        _go = new GameObject("HologramGlitchControllerTest");
        _controller = _go.AddComponent<HologramGlitchController>();
        _testMaterial = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
        _controller.hologramMaterial = _testMaterial;
        _controller.enableAudioReactivity = false; // deterministic unit testing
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
    public void DefaultSettings_ConformToSpecification()
    {
        Assert.AreEqual(150.0f, _controller.baseScanlineDensity, 0.01f, "Default scanline density is 150.0");
        Assert.AreEqual(4.0f, _controller.baseScanlineSpeed, 0.01f, "Default scanline speed is 4.0");
        Assert.AreEqual(0.12f, _controller.peakDisplacement, 0.01f, "Default peak vertex displacement is 0.12m");
        Assert.AreEqual(0.015f, _controller.peakChromaticAberration, 0.001f, "Default peak chromatic aberration is 0.015");
        Assert.AreEqual(HologramGlitchController.HologramState.Stable, _controller.CurrentState, "Initial state is Stable");
    }

    [Test]
    public void TriggerGlitch_EntersGlitchingStateAndRecovers()
    {
        _controller.TriggerGlitch();
        Assert.AreEqual(HologramGlitchController.HologramState.Glitching, _controller.CurrentState);

        // Advance past glitch duration (0.15s)
        _controller.UpdateGlitchStateMachine(0.16f);
        Assert.AreEqual(HologramGlitchController.HologramState.Stable, _controller.CurrentState, "Recovers to Stable after duration");
    }

    [Test]
    public void AlertMode_TogglesCorrectly()
    {
        _controller.SetAlertMode(true);
        Assert.AreEqual(HologramGlitchController.HologramState.AlertMode, _controller.CurrentState);

        _controller.ApplyMaterialProperties();
        // Check that glitch displacement is active during alert mode
        Assert.IsTrue(_testMaterial.HasProperty("_GlitchIntensity"));

        _controller.SetAlertMode(false);
        Assert.AreEqual(HologramGlitchController.HologramState.Stable, _controller.CurrentState);
    }

    [Test]
    public void TelemetryProfiles_CycleSequentially()
    {
        Assert.IsNotNull(_controller.telemetryProfiles);
        Assert.AreEqual(4, _controller.telemetryProfiles.Length);

        // First profile: Noah Lyles
        var p0 = _controller.ActiveTelemetry;
        Assert.AreEqual("NOAH LYLES", p0.athleteName);
        Assert.AreEqual("USA", p0.countryCode);
        Assert.AreEqual(11.85f, p0.velocityMps, 0.01f);

        // Advance past interval (6.0s)
        _controller.UpdateTelemetryCycle(6.1f);
        Assert.AreEqual(HologramGlitchController.HologramState.TelemetryTransition, _controller.CurrentState);

        // Second profile: Kishane Thompson
        var p1 = _controller.ActiveTelemetry;
        Assert.AreEqual("KISHANE THOMPSON", p1.athleteName);
        Assert.AreEqual("JAM", p1.countryCode);

        // Cycle 2 more times -> Wayde van Niekerk -> Femke Bol -> Noah Lyles
        _controller.UpdateTelemetryCycle(6.1f);
        Assert.AreEqual("WAYDE VAN NIEKERK", _controller.ActiveTelemetry.athleteName);

        _controller.UpdateTelemetryCycle(6.1f);
        Assert.AreEqual("FEMKE BOL", _controller.ActiveTelemetry.athleteName);

        _controller.UpdateTelemetryCycle(6.1f);
        Assert.AreEqual("NOAH LYLES", _controller.ActiveTelemetry.athleteName, "Cycles back to first athlete");
    }

    [Test]
    public void MaterialUniforms_TransferredCorrectly()
    {
        _controller.ApplyInitialUniforms();
        Assert.AreEqual(150.0f, _testMaterial.GetFloat("_ScanlineDensity"), 0.01f);
        Assert.AreEqual(4.0f, _testMaterial.GetFloat("_ScanlineSpeed"), 0.01f);
        Assert.AreEqual(0.0f, _testMaterial.GetFloat("_GlitchIntensity"), 0.001f);
        Assert.AreEqual(0.0f, _testMaterial.GetFloat("_ChromaticAberration"), 0.001f);

        // Trigger glitch and apply
        _controller.TriggerGlitch();
        _controller.UpdateGlitchStateMachine(0.075f); // halfway through glitch envelope
        _controller.ApplyMaterialProperties();

        Assert.Greater(_testMaterial.GetFloat("_GlitchIntensity"), 0.0f, "Glitch intensity active during glitch");
        Assert.Greater(_testMaterial.GetFloat("_ChromaticAberration"), 0.0f, "Chromatic aberration active during glitch");
    }
}
