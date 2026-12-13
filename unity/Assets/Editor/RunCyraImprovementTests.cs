using System.Collections.Generic;
using NUnit.Framework;
using UnityEngine;
using RunCyra;
using RunCyra.Stadium;
using RunCyra.Biomechanics;
using RunCyra.Career;
using RunCyra.Economy;
using RunCyra.Analytics;
using RunCyra.Discipline;
using RunCyra.Equipment;
using RunCyra.Camera;

/// <summary>
/// EditMode tests covering the robustness/quality work added in the improvement pass:
/// the hardened save store (integrity + corruption recovery) and a couple of pure-logic
/// services that previously had no coverage.
/// </summary>
public class RunCyraImprovementTests
{
    [SetUp]
    public void SetUp() => SaveStoreTestUtil.ResetStore();

    [TearDown]
    public void TearDown() => SaveStoreTestUtil.ResetStore();

    // ---------------------------------------------------------------- Save store

    [Test]
    public void SaveStore_RoundTripsThroughFile()
    {
        var state = WorldGameStateStore.Load();
        state.athleteName = "Test Runner";
        state.prestige = 17;
        WorldGameStateStore.Save(state);

        // Drop the in-memory cache so Load is forced to re-read (and re-verify) the file.
        SaveStoreTestUtil.ClearCache();
        var reloaded = WorldGameStateStore.Load();

        Assert.AreEqual("Test Runner", reloaded.athleteName);
        Assert.AreEqual(17, reloaded.prestige);
    }

    [Test]
    public void SaveStore_RecoversFromCorruptPrimaryUsingBackup()
    {
        // First save becomes the eventual backup; second save rotates it into the .bak slot.
        var a = WorldGameStateStore.Load();
        a.prestige = 11;
        WorldGameStateStore.Save(a);

        SaveStoreTestUtil.ClearCache();
        var b = WorldGameStateStore.Load();
        b.prestige = 22;
        WorldGameStateStore.Save(b); // primary = 22, backup = 11

        // Corrupt the primary file with a bad integrity hash.
        SaveStoreTestUtil.WriteRawSave("not-a-valid-hash\n{\"prestige\":999}");
        SaveStoreTestUtil.ClearCache();

        var recovered = WorldGameStateStore.Load();
        Assert.AreEqual(11, recovered.prestige, "Should have fallen back to the backup save.");
    }

    [Test]
    public void SaveStore_CorruptWithNoBackup_ReturnsFreshStateWithoutThrowing()
    {
        SaveStoreTestUtil.WriteRawSave("deadbeef\n{\"prestige\":999}"); // integrity fails, no backup exists
        SaveStoreTestUtil.ClearCache();

        WorldGameState loaded = null;
        Assert.DoesNotThrow(() => loaded = WorldGameStateStore.Load());
        Assert.IsNotNull(loaded);
        Assert.AreEqual(SaveStoreTestUtil.CurrentSaveVersion, loaded.saveVersion);
        // A fresh state must not inherit the tampered value.
        Assert.AreNotEqual(999, loaded.prestige);
    }

    // ---------------------------------------------------------------- Aerodynamics

    [Test]
    public void WindTunnelDrag_AeroSynergyReducesForce_AndScalesWithWindSquared()
    {
        var go = new GameObject("aero");
        try
        {
            var solver = go.AddComponent<WindTunnelDragSolver>();

            float baseline = solver.SolveDragForce(10f, 15f, 1.0f, hasAeroSynergy: false);
            float withSynergy = solver.SolveDragForce(10f, 15f, 1.0f, hasAeroSynergy: true);
            float doubleWind = solver.SolveDragForce(20f, 15f, 1.0f, hasAeroSynergy: false);

            Assert.Greater(baseline, 0f);
            Assert.Less(withSynergy, baseline, "Aero synergy must lower drag force.");
            // Drag ∝ v² → doubling wind speed roughly quadruples the force.
            Assert.That(doubleWind, Is.EqualTo(baseline * 4f).Within(baseline * 0.05f));
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    // ---------------------------------------------------------------- Race rules

    [Test]
    public void RaceRules_ReactionUnder100msIsFalseStart()
    {
        var falseStart = RaceResultRulesServiceV2.CheckReaction(0.080f, isStartPistolFired: true);
        Assert.IsTrue(falseStart.isFalseStart);
        Assert.IsTrue(falseStart.disqualified);

        var anticipated = RaceResultRulesServiceV2.CheckReaction(0.040f, isStartPistolFired: false);
        Assert.IsTrue(anticipated.isFalseStart);

        var legal = RaceResultRulesServiceV2.CheckReaction(0.140f, isStartPistolFired: true);
        Assert.IsFalse(legal.isFalseStart);
        Assert.IsFalse(legal.disqualified);
    }

    [Test]
    public void RaceRules_WindLegalityRespectsTwoMetreLimit()
    {
        var discipline = ScriptableObject.CreateInstance<DisciplineData>();
        discipline.eventName = "100m";
        discipline.displayDistance = 100f;
        discipline.windSensitive = true;
        discipline.supportsWindRecord = true;

        Assert.IsFalse(RaceResultRulesServiceV2.CheckWindLegality(2.1f, "100m", discipline).isLegal);
        Assert.IsTrue(RaceResultRulesServiceV2.CheckWindLegality(2.0f, "100m", discipline).isLegal);
        Assert.IsTrue(RaceResultRulesServiceV2.CheckWindLegality(-3.0f, "100m", discipline).isLegal,
            "A strong headwind is always legal.");
    }

    // ---------------------------------------------------------------- Field events & Disciplines

    [Test]
    public void FieldDiscipline_DetectionIdentifiesAllFieldEvents()
    {
        // Technical Field Events
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("High Jump"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("Pole Vault"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("Javelin Throw"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("Shot Put"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("Long Jump"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("Triple Jump"));

        // Short labels
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("HJ"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("PV"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("JT"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("SP"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("LJ"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("TJ"));

        // Track events must NOT be identified as field
        Assert.IsFalse(StadiumRaceController.IsFieldDiscipline("100m"));
        Assert.IsFalse(StadiumRaceController.IsFieldDiscipline("200m"));
        Assert.IsFalse(StadiumRaceController.IsFieldDiscipline("400m"));
        Assert.IsFalse(StadiumRaceController.IsFieldDiscipline("800m"));
        Assert.IsFalse(StadiumRaceController.IsFieldDiscipline("1500m"));
        Assert.IsFalse(StadiumRaceController.IsFieldDiscipline("110m Hurdles"));
    }

    [Test]
    public void VerticalJumpAndThrow_DetectionDistinguishesSubtypes()
    {
        Assert.IsTrue(StadiumRaceController.IsVerticalJumpDiscipline("High Jump"));
        Assert.IsTrue(StadiumRaceController.IsVerticalJumpDiscipline("Pole Vault"));
        Assert.IsFalse(StadiumRaceController.IsVerticalJumpDiscipline("Long Jump"));
        Assert.IsFalse(StadiumRaceController.IsVerticalJumpDiscipline("Shot Put"));

        Assert.IsTrue(StadiumRaceController.IsThrowDiscipline("Javelin Throw"));
        Assert.IsTrue(StadiumRaceController.IsThrowDiscipline("Shot Put"));
        Assert.IsFalse(StadiumRaceController.IsThrowDiscipline("High Jump"));
        Assert.IsFalse(StadiumRaceController.IsThrowDiscipline("100m"));
    }

    [Test]
    public void DisciplineProfiles_AllCategoriesContainValidProfiles()
    {
        var profiles = StadiumRaceController.DisciplineProfiles;
        Assert.IsNotNull(profiles);
        Assert.GreaterOrEqual(profiles.Length, 15);

        bool hasSprint = false, hasHurdle = false, hasDistance = false, hasJump = false, hasThrow = false;
        foreach (var p in profiles)
        {
            if (p.Category == StadiumRaceController.DisciplineCategory.Sprints) hasSprint = true;
            if (p.Category == StadiumRaceController.DisciplineCategory.Hurdles) hasHurdle = true;
            if (p.Category == StadiumRaceController.DisciplineCategory.Distance) hasDistance = true;
            if (p.Category == StadiumRaceController.DisciplineCategory.Jumps) hasJump = true;
            if (p.Category == StadiumRaceController.DisciplineCategory.Throws) hasThrow = true;
        }

        Assert.IsTrue(hasSprint, "Must have Sprint profiles");
        Assert.IsTrue(hasHurdle, "Must have Hurdle profiles");
        Assert.IsTrue(hasDistance, "Must have Distance profiles");
        Assert.IsTrue(hasJump, "Must have Jump profiles");
        Assert.IsTrue(hasThrow, "Must have Throw profiles");
    }

    // ---------------------------------------------------------------- Procedural Apparatus & Infield Staging

    [Test]
    public void ProceduralFieldApparatus_HighJumpRigHasRequiredComponents()
    {
        var rig = ProceduralFieldApparatusBuilder.AssembleHighJump(2.20f, 4.0f);
        try
        {
            Assert.IsNotNull(rig);
            Assert.IsNotNull(rig.transform.Find("LandingMat"));
            Assert.IsTrue(rig.transform.Find("Standard_L") != null || rig.transform.Find("UprightLeft") != null);
            Assert.IsTrue(rig.transform.Find("Standard_R") != null || rig.transform.Find("UprightRight") != null);

            var crossbar = rig.transform.Find("Crossbar");
            Assert.IsNotNull(crossbar);
            Assert.That(crossbar.localPosition.y, Is.EqualTo(2.20f).Within(0.01f));

            var dislodge = crossbar.gameObject.AddComponent<CrossbarDislodgeController>();
            dislodge.fallHeight = 2.20f;
            dislodge.CaptureRest();
            Assert.IsFalse(dislodge.IsDislodged);

            dislodge.Dislodge(1.0f);
            Assert.IsTrue(dislodge.IsDislodged);
        }
        finally
        {
            Object.DestroyImmediate(rig);
        }
    }

    [Test]
    public void ProceduralFieldApparatus_PoleVaultRigIncludesVaultBoxAndMat()
    {
        var rig = ProceduralFieldApparatusBuilder.AssemblePoleVault(5.75f, 4.5f);
        try
        {
            Assert.IsNotNull(rig);
            Assert.IsNotNull(rig.transform.Find("LandingMat"));
            Assert.IsTrue(rig.transform.Find("PlantingBox") != null || rig.transform.Find("VaultBox") != null);
            Assert.IsNotNull(rig.transform.Find("Crossbar"));
            var crossbar = rig.transform.Find("Crossbar");
            Assert.That(crossbar.localPosition.y, Is.EqualTo(5.75f).Within(0.01f));
        }
        finally
        {
            Object.DestroyImmediate(rig);
        }
    }

    [Test]
    public void ProceduralFieldApparatus_TakeoffBoardHasPlasticineIndicator()
    {
        var board = ProceduralFieldApparatusBuilder.AssembleTakeoffBoard();
        try
        {
            Assert.IsNotNull(board);
            Assert.IsTrue(board.transform.Find("Board") != null || board.transform.Find("TakeoffBoard") != null);
            Assert.IsTrue(board.transform.Find("FoulLine") != null || board.transform.Find("PlasticineIndicator") != null);
        }
        finally
        {
            Object.DestroyImmediate(board);
        }
    }

    [Test]
    public void AudioEventService_FieldEventTypesExistAndSynthesizeClips()
    {
        var go = new GameObject("audio_test");
        try
        {
            var svc = go.AddComponent<AudioEventService>();
            svc.Initialize(2, "clear");

            Assert.DoesNotThrow(() => svc.PlayFieldBarClearance());
            Assert.DoesNotThrow(() => svc.PlayFieldBarDislodge());
            Assert.DoesNotThrow(() => svc.PlayFieldJavelinRelease());
            Assert.DoesNotThrow(() => svc.PlayFieldJavelinImpact());
            Assert.DoesNotThrow(() => svc.PlayFieldShotRelease());
            Assert.DoesNotThrow(() => svc.PlayFieldShotImpact());
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    // ---------------------------------------------------------------- Olympic Field Disciplines (Phase 3)

    [Test]
    public void WorldRecordRegistry_OlympicFieldEvents_RegisteredAndProperlyConverted()
    {
        // High Jump (Sotomayor 2.45m, Mahuchikh 2.10m)
        float hjMen = WorldRecordRegistry.GetBaselineWR("High Jump", false);
        Assert.That(hjMen, Is.EqualTo(2.45f).Within(0.001f));
        float hjWomen = WorldRecordRegistry.GetBaselineWR("High Jump", true);
        Assert.That(hjWomen, Is.EqualTo(2.10f).Within(0.001f));

        // Pole Vault (Duplantis 6.26m, Isinbayeva 5.06m)
        float pvMen = WorldRecordRegistry.GetBaselineWR("Pole Vault", false);
        Assert.That(pvMen, Is.EqualTo(6.26f).Within(0.001f));
        float pvWomen = WorldRecordRegistry.GetBaselineWR("Pole Vault", true);
        Assert.That(pvWomen, Is.EqualTo(5.06f).Within(0.001f));

        // Javelin Throw (Jan Železný 98.48m, Barbora Špotáková 72.28m)
        float jtMen = WorldRecordRegistry.GetBaselineWR("Javelin Throw", false);
        Assert.That(jtMen, Is.EqualTo(98.48f).Within(0.001f));
        float jtWomen = WorldRecordRegistry.GetBaselineWR("Javelin Throw", true);
        Assert.That(jtWomen, Is.EqualTo(72.28f).Within(0.001f));

        // Shot Put (Ryan Crouser 23.56m, Natalya Lisovskaya 22.63m)
        float spMen = WorldRecordRegistry.GetBaselineWR("Shot Put", false);
        Assert.That(spMen, Is.EqualTo(23.56f).Within(0.001f));
        float spWomen = WorldRecordRegistry.GetBaselineWR("Shot Put", true);
        Assert.That(spWomen, Is.EqualTo(22.63f).Within(0.001f));

        // Discus Throw (Mykolas Alekna 74.35m, Gabriele Reinsch 76.80m)
        float dtMen = WorldRecordRegistry.GetBaselineWR("Discus Throw", false);
        Assert.That(dtMen, Is.EqualTo(74.35f).Within(0.001f));
        float dtWomen = WorldRecordRegistry.GetBaselineWR("Discus Throw", true);
        Assert.That(dtWomen, Is.EqualTo(76.80f).Within(0.001f));

        // Formatting
        Assert.AreEqual("2.45m", WorldRecordRegistry.FormatRecord("High Jump", 2.45f));
        Assert.AreEqual("9.58s", WorldRecordRegistry.FormatRecord("100m", 9.58f));

        // All 7 field events recognized
        string[] fieldKeys = { "lj", "tj", "hj", "pv", "jt", "sp", "dt", "High Jump", "Pole Vault", "Javelin Throw", "Shot Put", "Discus Throw" };
        foreach (var key in fieldKeys)
        {
            Assert.IsTrue(WorldRecordRegistry.IsFieldEvent(key), $"Expected {key} to be recognized as field event.");
        }

        // Full 25-discipline World Athletics catalogue
        var state = new WorldGameState();
        Assert.AreEqual(25, WorldRecordRegistry.GetAllRecords(state, false).Count);
        Assert.AreEqual(25, WorldRecordRegistry.GetAllRecords(state, true).Count);
    }

    [Test]
    public void StadiumRaceController_FieldDisciplineBenchmarks_CalibratedAccurately()
    {
        // High Jump benchmarks
        float hjM = StadiumRaceController.GetFieldDisciplineBenchmark("High Jump", false);
        float hjW = StadiumRaceController.GetFieldDisciplineBenchmark("High Jump", true);
        Assert.That(hjM, Is.EqualTo(2.05f).Within(0.01f));
        Assert.That(hjW, Is.EqualTo(1.75f).Within(0.01f));

        // Pole Vault benchmarks
        float pvM = StadiumRaceController.GetFieldDisciplineBenchmark("Pole Vault", false);
        float pvW = StadiumRaceController.GetFieldDisciplineBenchmark("Pole Vault", true);
        Assert.That(pvM, Is.EqualTo(5.10f).Within(0.01f));
        Assert.That(pvW, Is.EqualTo(4.00f).Within(0.01f));

        // Javelin Throw benchmarks
        float jtM = StadiumRaceController.GetFieldDisciplineBenchmark("Javelin Throw", false);
        float jtW = StadiumRaceController.GetFieldDisciplineBenchmark("Javelin Throw", true);
        Assert.That(jtM, Is.EqualTo(68.0f).Within(0.1f));
        Assert.That(jtW, Is.EqualTo(48.0f).Within(0.1f));

        // Shot Put benchmarks
        float spM = StadiumRaceController.GetFieldDisciplineBenchmark("Shot Put", false);
        float spW = StadiumRaceController.GetFieldDisciplineBenchmark("Shot Put", true);
        Assert.That(spM, Is.EqualTo(16.5f).Within(0.1f));
        Assert.That(spW, Is.EqualTo(13.5f).Within(0.1f));

        // Discus Throw benchmarks
        float dtM = StadiumRaceController.GetFieldDisciplineBenchmark("Discus Throw", false);
        float dtW = StadiumRaceController.GetFieldDisciplineBenchmark("Discus Throw", true);
        Assert.That(dtM, Is.EqualTo(62.0f).Within(0.1f));
        Assert.That(dtW, Is.EqualTo(52.0f).Within(0.1f));

        // IsFieldDiscipline recognizes all 7 field events
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("High Jump"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("HJ"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("Pole Vault"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("PV"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("Javelin Throw"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("JT"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("Shot Put"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("SP"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("Discus Throw"));
        Assert.IsTrue(StadiumRaceController.IsFieldDiscipline("DT"));
        Assert.IsFalse(StadiumRaceController.IsFieldDiscipline("100m"));
        Assert.IsFalse(StadiumRaceController.IsFieldDiscipline("400m"));
    }

    [Test]
    public void BroadcastCameraController_FieldShotTypes_BuildAndSwitchWithoutErrors()
    {
        var camGo = new GameObject("test_cam");
        try
        {
            var cam = camGo.AddComponent<UnityEngine.Camera>();
            var bcc = camGo.AddComponent<RunCyra.Camera.BroadcastCameraController>();
            bcc.mainCamera = cam;

            Assert.DoesNotThrow(() => bcc.CutTo(RunCyra.Camera.BroadcastCameraController.ShotType.HighJumpBarProfile));
            Assert.DoesNotThrow(() => bcc.CutTo(RunCyra.Camera.BroadcastCameraController.ShotType.PoleVaultBoxUpward));
            Assert.DoesNotThrow(() => bcc.CutTo(RunCyra.Camera.BroadcastCameraController.ShotType.ThrowReleaseLow));
            Assert.DoesNotThrow(() => bcc.CutTo(RunCyra.Camera.BroadcastCameraController.ShotType.SectorImpactZone));
        }
        finally
        {
            Object.DestroyImmediate(camGo);
        }
    }

    [Test]
    public void AthleteProceduralAnimation_FieldDisciplineSequences_TriggerCleanly()
    {
        var go = new GameObject("apa_test");
        try
        {
            var apa = go.AddComponent<RunCyra.Athlete.AthleteProceduralAnimation>();
            Assert.IsNotNull(apa);

            Assert.DoesNotThrow(() => apa.TriggerHighJumpSequence());
            Assert.DoesNotThrow(() => apa.TriggerPoleVaultSequence());
            Assert.DoesNotThrow(() => apa.TriggerJavelinThrowSequence());
            Assert.DoesNotThrow(() => apa.TriggerShotPutSequence());
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    // ---------------------------------------------------------------- World Athletics Scorecard & Rhythmic Clapping

    [Test]
    public void FieldEventScoreboardService_WorldAthleticsSymbols_FormatAccurately()
    {
        Assert.AreEqual("O", FieldEventScoreboardService.FormatAttemptSymbol(FieldEventScoreboardService.AttemptResult.Valid));
        Assert.AreEqual("X", FieldEventScoreboardService.FormatAttemptSymbol(FieldEventScoreboardService.AttemptResult.Foul));
        Assert.AreEqual("X", FieldEventScoreboardService.FormatAttemptSymbol(FieldEventScoreboardService.AttemptResult.NoMark));
        Assert.AreEqual("-", FieldEventScoreboardService.FormatAttemptSymbol(FieldEventScoreboardService.AttemptResult.Passed));
        Assert.AreEqual("—", FieldEventScoreboardService.FormatAttemptSymbol(FieldEventScoreboardService.AttemptResult.NotTaken));

        var attemptO = new FieldEventScoreboardService.FieldAttempt { result = FieldEventScoreboardService.AttemptResult.Valid, distance = 2.40f };
        var attemptX = new FieldEventScoreboardService.FieldAttempt { result = FieldEventScoreboardService.AttemptResult.Foul };
        var attemptP = new FieldEventScoreboardService.FieldAttempt { result = FieldEventScoreboardService.AttemptResult.Passed };

        Assert.AreEqual("O", FieldEventScoreboardService.FormatAttempt(attemptO, verticalNotation: true));
        Assert.AreEqual("X", FieldEventScoreboardService.FormatAttempt(attemptX, verticalNotation: true));
        Assert.AreEqual("-", FieldEventScoreboardService.FormatAttempt(attemptP, verticalNotation: true));
    }

    [Test]
    public void FieldEventScoreboardService_VerticalJumpDetection_IdentifiesCorrectly()
    {
        Assert.IsTrue(FieldEventScoreboardService.IsVerticalJump("High Jump"));
        Assert.IsTrue(FieldEventScoreboardService.IsVerticalJump("HJ"));
        Assert.IsTrue(FieldEventScoreboardService.IsVerticalJump("Pole Vault"));
        Assert.IsTrue(FieldEventScoreboardService.IsVerticalJump("PV"));

        Assert.IsFalse(FieldEventScoreboardService.IsVerticalJump("Long Jump"));
        Assert.IsFalse(FieldEventScoreboardService.IsVerticalJump("Triple Jump"));
        Assert.IsFalse(FieldEventScoreboardService.IsVerticalJump("100m"));
        Assert.IsFalse(FieldEventScoreboardService.IsVerticalJump(null));
    }

    [Test]
    public void CrowdSimulator_RhythmicClapping_StartsAndStopsCleanly()
    {
        var go = new GameObject("crowd_test");
        try
        {
            var crowd = go.AddComponent<RunCyra.Stadium.CrowdSimulator>();
            Assert.DoesNotThrow(() => crowd.StartRhythmicFieldClap(3.0f));
            Assert.DoesNotThrow(() => crowd.StopRhythmicFieldClap());
            Assert.DoesNotThrow(() => crowd.ResetForNextFieldAttempt());
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void RunCyraCliBridge_AuditAndManifest_ExecuteWithoutErrors()
    {
        Assert.DoesNotThrow(() => RunCyra.EditorTools.RunCyraCliBridge.AuditProjectHealth());
        Assert.DoesNotThrow(() => RunCyra.EditorTools.RunCyraCliBridge.ExportDisciplineManifest());

        string auditPath = System.IO.Path.Combine(System.IO.Directory.GetCurrentDirectory(), "work", "cli_audit_report.json");
        string manifestPath = System.IO.Path.Combine(System.IO.Directory.GetCurrentDirectory(), "work", "discipline_manifest.json");

        Assert.IsTrue(System.IO.File.Exists(auditPath), "cli_audit_report.json should be created.");
        Assert.IsTrue(System.IO.File.Exists(manifestPath), "discipline_manifest.json should be created.");

        string manifestJson = System.IO.File.ReadAllText(manifestPath);
        Assert.IsTrue(manifestJson.Contains("High Jump"), "Manifest must include High Jump.");
        Assert.IsTrue(manifestJson.Contains("Pole Vault"), "Manifest must include Pole Vault.");
        Assert.IsTrue(manifestJson.Contains("Javelin Throw"), "Manifest must include Javelin Throw.");
    }

    // ---------------------------------------------------------------- Trackside Broadcast, Wavelight & Biomechanics

    [Test]
    public void TracksideBroadcastEquipment_WindGauge_LegalAndWindAidedEvaluations()
    {
        var legal = TracksideBroadcastEquipmentOrchestrator.EvaluateWindGauge(1.4f);
        Assert.IsTrue(legal.isLegalWorldRecord, "1.4 m/s must be legal.");
        Assert.AreEqual(1.4f, legal.windSpeedMps, 0.01f);
        StringAssert.Contains("LEGAL", legal.digitalLedDisplayString);
        StringAssert.Contains("+1.4 m/s", legal.digitalLedDisplayString);
        Assert.Greater(legal.ledDisplayColor.g, legal.ledDisplayColor.r, "Legal wind display should be green tint.");

        var windAided = TracksideBroadcastEquipmentOrchestrator.EvaluateWindGauge(2.1f);
        Assert.IsFalse(windAided.isLegalWorldRecord, "> 2.0 m/s must be wind-aided.");
        StringAssert.Contains("WIND-AIDED", windAided.digitalLedDisplayString);
        Assert.Greater(windAided.ledDisplayColor.r, windAided.ledDisplayColor.g, "Wind-aided display should be red tint.");

        var exactlyTwo = TracksideBroadcastEquipmentOrchestrator.EvaluateWindGauge(2.0f);
        Assert.IsTrue(exactlyTwo.isLegalWorldRecord, "Exactly 2.0 m/s is WA legal limit.");
    }

    [Test]
    public void TracksideBroadcastEquipment_StartInformationSystem_DetectsCleanAndFalseStarts()
    {
        var clean = TracksideBroadcastEquipmentOrchestrator.EvaluateBlockSensor(4, 135f, 1300f);
        Assert.IsFalse(clean.isFalseStart);
        Assert.AreEqual(4, clean.laneNumber);
        Assert.AreEqual(135f, clean.reactionTimeMs);
        StringAssert.Contains("CLEAN START", clean.diagnosticStatus);

        var falseStart = TracksideBroadcastEquipmentOrchestrator.EvaluateBlockSensor(5, 82f, 1150f);
        Assert.IsTrue(falseStart.isFalseStart, "Reaction under 100ms must be flagged as false start.");
        Assert.AreEqual(5, falseStart.laneNumber);
        StringAssert.Contains("FALSE START", falseStart.diagnosticStatus);
    }

    [Test]
    public void OlympicWavelightPacerEngine_ConfiguresAndUpdatesRunnerOffset()
    {
        var go = new GameObject("wavelight_test");
        try
        {
            var pacer = go.AddComponent<OlympicWavelightPacerEngine>();
            pacer.StartPacer(WavelightPacingMode.WorldRecordPace, 10.438f);

            Assert.IsTrue(pacer.isPacerActive);
            Assert.AreEqual(WavelightPacingMode.WorldRecordPace, pacer.pacingMode);
            Assert.AreEqual(10.438f, pacer.targetPacingVelocityMps, 0.001f);
            Assert.AreEqual(-42.0f, pacer.currentPacerTrackPositionZ, 0.001f);

            float offset = pacer.UpdateRunnerOffset(-40.0f);
            Assert.AreEqual(2.0f, offset, 0.001f, "Runner at -40m is 2m ahead of pacer at -42m.");
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void BiomechanicalReplayAnalyzerService_ComputesRealisticSprintForces()
    {
        var summary = BiomechanicalReplayAnalyzerService.AnalyzeRaceTelemetry(
            blockExitAngleDeg: 43.5f,
            topSpeedMps: 11.8f,
            totalDistanceM: 100f,
            totalStepsTaken: 44,
            athleteMassKg: 80f);

        Assert.IsTrue(summary.isOptimalBlockAngle, "43.5 deg must be optimal block clearance angle.");
        Assert.AreEqual(44, summary.strideData.Count);
        Assert.Greater(summary.peakPropulsiveForceN, 1000f, "Elite sprinters exert over 1000N horizontal thrust.");
        Assert.Greater(summary.velocityEfficiency01, 0.90f);
        StringAssert.Contains("EXCELLENT DRIVE PHASE", summary.diagnosticReport);

        var subOptimal = BiomechanicalReplayAnalyzerService.AnalyzeRaceTelemetry(
            blockExitAngleDeg: 58.0f,
            topSpeedMps: 10.2f,
            totalDistanceM: 100f,
            totalStepsTaken: 48,
            athleteMassKg: 75f);

        Assert.IsFalse(subOptimal.isOptimalBlockAngle);
        StringAssert.Contains("POOR DRIVE PHASE", subOptimal.diagnosticReport);
    }

    [Test]
    public void ProceduralFieldApparatusBuilder_AssemblesWindGaugeStationHierarchy()
    {
        var station = ProceduralFieldApparatusBuilder.AssembleWindGaugeStation(1.5f);
        try
        {
            Assert.IsNotNull(station);
            Assert.AreEqual("WindGaugeStation", station.name);
            Assert.IsNotNull(station.transform.Find("TripodBase"));
            Assert.IsNotNull(station.transform.Find("Mast"));
            Assert.IsNotNull(station.transform.Find("AnemometerHead"));
            Assert.IsNotNull(station.transform.Find("DigitalReadout"));

            var mast = station.transform.Find("Mast");
            var mf = mast.GetComponent<MeshFilter>();
            Assert.IsNotNull(mf);
            Assert.IsNotNull(mf.sharedMesh);
        }
        finally
        {
            Object.DestroyImmediate(station);
        }
    }

    // ---------------------------------------------------------------- Stadium Atmosphere, Automation & Rule TR19.2

    [Test]
    public void LaserFinishLineTorsoDipEngine_ComputesOfficialTimeToWorldAthleticsTR19()
    {
        var go = new GameObject("torso_dip_test");
        try
        {
            var engine = go.AddComponent<LaserFinishLineTorsoDipEngine>();
            var record = engine.EvaluateFinishLineCross(
                chestZPosition: 42.5f,
                rawTimeSeconds: 9.850f,
                torsoForwardLeanAngleDeg: 28.0f);

            Assert.IsTrue(record.isTorsoSternumTriggered);
            Assert.Greater(record.timeSavedByDipSeconds, 0.012f, "28 deg forward lean should save > 12ms.");
            Assert.Less(record.officialClockTimeSeconds, 9.850f, "Official clock time must reflect torso dip gain.");
            Assert.AreEqual(28.0f, record.torsoForwardLeanAngleDeg);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void ThrowingFieldEdmMeasurementEngine_ComputesSubMillimeterDistanceAndSector()
    {
        var go = new GameObject("edm_test");
        try
        {
            var edm = go.AddComponent<ThrowingFieldEdmMeasurementEngine>();
            var inSector = edm.MeasureImpactDistance(
                "JAVELIN",
                circleCenter: Vector2.zero,
                impactPrismPos: new Vector2(0f, 88.50f),
                circleRadius: 0f);

            Assert.AreEqual(88.50f, inSector.officialMeasuredDistanceMeters, 0.01f);
            Assert.IsTrue(inSector.isWithinLandingSector, "Straight throw along center line must be in sector.");

            var outOfSector = edm.MeasureImpactDistance(
                "SHOT PUT",
                circleCenter: Vector2.zero,
                impactPrismPos: new Vector2(40f, 20f),
                circleRadius: 1.0675f);

            Assert.IsFalse(outOfSector.isWithinLandingSector, "Throw far outside 34.92 deg sector must be flagged.");
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void InfieldRoboticImplementReturnEngine_DispatchesRoverTransitMission()
    {
        var go = new GameObject("rover_test");
        try
        {
            var engine = go.AddComponent<InfieldRoboticImplementReturnEngine>();
            int initialCount = engine.activeRover.implementsReturnedCount;
            var telemetry = engine.DispatchReturnMission("OŠTĚP (JAVELIN)", 84.5f);

            Assert.AreEqual(initialCount + 1, telemetry.implementsReturnedCount);
            Assert.Greater(telemetry.roverTransitSpeedKmh, 6.0f);
            Assert.LessOrEqual(telemetry.roverTransitSpeedKmh, 18.5f);
            Assert.IsTrue(telemetry.isCollisionAvoidanceActive);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void SandPitLaserGroomingPhysicsEngine_CalibratesAndComputesCycleDuration()
    {
        var go = new GameObject("sand_pit_test");
        try
        {
            var engine = go.AddComponent<SandPitLaserGroomingPhysicsEngine>();
            var dynamics = engine.ExecuteLaserGrooming(0.35f);

            Assert.IsTrue(dynamics.isLaserBeamCalibrated);
            Assert.LessOrEqual(dynamics.surfaceLaserDatumAccuracyMm, 1.0f);
            Assert.Greater(dynamics.groomingCycleDurationS, 2.5f);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void OlympicPodiumCeremonyOrchestrator_ConfiguresPodiumPresentation()
    {
        var go = new GameObject("podium_test");
        try
        {
            var engine = go.AddComponent<OlympicPodiumCeremonyOrchestrator>();
            var ceremony = engine.TriggerCeremony("Czech Champion", "100m");

            Assert.AreEqual("Czech Champion", ceremony.goldMedalistName);
            Assert.AreEqual(75.0f, ceremony.stadiumGeneralLightDimmingPercent);
            Assert.Greater(ceremony.followSpotIntensity, 2.0f);
            Assert.Greater(ceremony.coldSparkFountainHeightM, 3.0f);
            Assert.IsTrue(ceremony.isNationalAnthemPlaying);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    // ---------------------------------------------------------------- Combined Events Scoring, TR26 & TR17 Rules

    [Test]
    public void DecathlonHeptathlonScoringEngine_CalculatesAccurateWorldAthleticsPoints()
    {
        // Men's Decathlon
        int pts100m = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("100m", 10.20, isFemale: false);
        int ptsLJ   = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("Long Jump", 8.00, isFemale: false);
        int ptsHJ   = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("High Jump", 2.15, isFemale: false);
        int ptsPV   = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("Pole Vault", 5.40, isFemale: false);
        int ptsSP   = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("Shot Put", 16.50, isFemale: false);
        int ptsJT   = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("Javelin Throw", 70.00, isFemale: false);

        Assert.Greater(pts100m, 1000, "10.20s in 100m must yield > 1000 WA points.");
        Assert.Greater(ptsLJ, 1000, "8.00m in Long Jump must yield > 1000 WA points.");
        Assert.Greater(ptsHJ, 900, "2.15m in High Jump must yield > 900 WA points.");
        Assert.Greater(ptsPV, 1000, "5.40m in Pole Vault must yield > 1000 WA points.");
        Assert.Greater(ptsSP, 850, "16.50m in Shot Put must yield > 850 WA points.");
        Assert.Greater(ptsJT, 850, "70.00m in Javelin must yield > 850 WA points.");

        // Women's Heptathlon
        int ptsFem100H = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("100m Hurdles", 13.00, isFemale: true);
        int ptsFemHJ   = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("High Jump", 1.90, isFemale: true);
        int ptsFemSP   = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("Shot Put", 15.00, isFemale: true);
        int ptsFem200m = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints("200m", 23.50, isFemale: true);

        Assert.Greater(ptsFem100H, 1050, "13.00s in 100mH must yield > 1050 WA points.");
        Assert.Greater(ptsFemHJ, 1050, "1.90m in HJ must yield > 1050 WA points.");
        Assert.Greater(ptsFemSP, 800, "15.00m in SP must yield > 800 WA points.");
        Assert.Greater(ptsFem200m, 1000, "23.50s in 200m must yield > 1000 WA points.");
    }

    [Test]
    public void CrossbarElasticDeflectionEngine_ValidatesSagUnderRuleTR26()
    {
        var go = new GameObject("crossbar_sag_test");
        try
        {
            var engine = go.AddComponent<CrossbarElasticDeflectionEngine>();

            // High Jump (Max 20.0 mm sag allowed)
            var hjLegal = engine.TestCrossbarCompliance(isHighJump: true, measuredSagMm: 17.5f);
            Assert.IsTrue(hjLegal.isSagWithinRuleLimit, "17.5 mm sag in High Jump is within the 20 mm limit.");

            var hjExcessive = engine.TestCrossbarCompliance(isHighJump: true, measuredSagMm: 24.5f);
            Assert.IsFalse(hjExcessive.isSagWithinRuleLimit, "24.5 mm sag in High Jump exceeds the 20 mm limit.");

            // Pole Vault (Max 30.0 mm sag allowed)
            var pvLegal = engine.TestCrossbarCompliance(isHighJump: false, measuredSagMm: 26.0f);
            Assert.IsTrue(pvLegal.isSagWithinRuleLimit, "26.0 mm sag in Pole Vault is within the 30 mm limit.");
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void InnerKerbLaneInfringementEngine_DetectsCleanAndIllegalCurbsUnderTR17()
    {
        var go = new GameObject("kerb_test");
        try
        {
            var engine = go.AddComponent<InnerKerbLaneInfringementEngine>();

            // Clean clearance
            var clean = engine.TrackRunnerKerbClearance("Runner", proximityMm: 8.5f, touchedKerb: false);
            Assert.IsFalse(clean.isSteppingOnInnerKerb);
            Assert.IsFalse(clean.isWorldAthleticsTR17Disqualified);
            Assert.AreEqual(8.5f, clean.shoeProximityToKerbEdgeMm);

            // Stepping on kerb (instant DQ under TR17)
            var foul = engine.TrackRunnerKerbClearance("Runner", proximityMm: 0.0f, touchedKerb: true);
            Assert.IsTrue(foul.isSteppingOnInnerKerb);
            Assert.IsTrue(foul.isWorldAthleticsTR17Disqualified);
            Assert.GreaterOrEqual(foul.consecutiveIllegalStepsCount, 1);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    // ---------------------------------------------------------------- Biomechanics, FACS & Atmospheric Aerodynamics

    [Test]
    public void ThermodynamicTrackAtmosphereEngine_ComputesAltitudeAirDensityAndMondoRestitution()
    {
        var go = new GameObject("thermo_test");
        try
        {
            var engine = go.AddComponent<ThermodynamicTrackAtmosphereEngine>();

            // Sea-level (45m)
            engine.SetWeatherParameters(tempC: 24.0f, humidityPct: 50.0f, altitudeM: 45.0f, wet: false);
            float seaLevelRho = engine.calculatedAirDensityRho;
            float seaLevelCr = engine.trackRestitutionCoefficientCr;

            Assert.Greater(seaLevelRho, 1.15f);
            Assert.Greater(seaLevelCr, 0.90f, "At optimal 24 deg C Mondo track restitution is highest.");
            Assert.AreEqual(0.95f, engine.trackSurfaceDynamicFrictionMu, "Dry track friction is 0.95.");

            // High altitude (Mexico City 2240m)
            engine.SetWeatherParameters(tempC: 24.0f, humidityPct: 50.0f, altitudeM: 2240.0f, wet: false);
            float highAltitudeRho = engine.calculatedAirDensityRho;

            Assert.Less(highAltitudeRho, seaLevelRho, "Air density must decrease significantly at high altitude.");
            Assert.Less(highAltitudeRho, 1.05f);

            // Wet track
            engine.SetWeatherParameters(tempC: 16.0f, humidityPct: 95.0f, altitudeM: 45.0f, wet: true);
            Assert.AreEqual(0.72f, engine.trackSurfaceDynamicFrictionMu, "Wet track reduces friction to 0.72.");
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void AtmosphericAirDensityDragMatrix_CalculatesAeroForceAndTailwindBenefit()
    {
        var go = new GameObject("aero_matrix_test");
        try
        {
            var matrix = go.AddComponent<AtmosphericAirDensityDragMatrix>();

            // Still air (0 m/s wind)
            var stillAir = matrix.CalculateAerodynamicDrag(
                athleteSpeedMs: 11.8f,
                windTailVelocityMs: 0.0f,
                altitudeMeters: 50.0f,
                temperatureCelsius: 22.0f,
                relativeHumidity01: 0.55f);

            Assert.Greater(stillAir.aerodynamicResistanceForceN, 25.0f);
            Assert.Greater(stillAir.airDensityKgM3, 1.15f);

            // Legal tailwind (+2.0 m/s)
            var tailwind = matrix.CalculateAerodynamicDrag(
                athleteSpeedMs: 11.8f,
                windTailVelocityMs: 2.0f,
                altitudeMeters: 50.0f,
                temperatureCelsius: 22.0f,
                relativeHumidity01: 0.55f);

            Assert.Less(tailwind.aerodynamicResistanceForceN, stillAir.aerodynamicResistanceForceN,
                "Tailwind must reduce relative airspeed and aerodynamic drag force.");
            Assert.Less(tailwind.hundredMeterTimeDifferentialS, 0.0f,
                "Tailwind must yield a negative (faster) 100m time differential.");
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void AthleteFacialFACSExpressionEngine_TransitionsThroughRacePhases()
    {
        var go = new GameObject("facs_test");
        try
        {
            var facs = go.AddComponent<AthleteFacialFACSExpressionEngine>();

            // Phase 1: In blocks
            facs.SetSprintPhase(0.02f, 0f);
            Assert.AreEqual(AthleteEmotionalState.PreRaceFocus, facs.emotionalState);
            Assert.Greater(facs.au4_browLowerer, 0.5f);

            // Phase 2: Top speed sprint
            facs.SetSprintPhase(0.65f, 11.5f);
            Assert.AreEqual(AthleteEmotionalState.MaxVelocityGrit, facs.emotionalState);
            Assert.Greater(facs.au25_lipsPart, 0.5f);
            Assert.Greater(facs.breathingFrequencyBreathsPerMin, 40f);

            // Phase 3: Post-finish exhaustion
            facs.SetSprintPhase(1.00f, 0f);
            Assert.AreEqual(AthleteEmotionalState.ExhaustionPanting, facs.emotionalState);
            Assert.GreaterOrEqual(facs.breathingFrequencyBreathsPerMin, 50f);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CarbonSpikeStressTensorEngine_CalculatesStrainEnergyAndRecoilPower()
    {
        var go = new GameObject("carbon_spike_test");
        try
        {
            var spike = go.AddComponent<CarbonSpikeStressTensorEngine>();
            spike.CalculateStanceDeformation(groundReactionForceN: 1450f, footAngleDeg: 28f);

            Assert.AreEqual(28f, spike.currentBendingAngleDegrees);
            Assert.Greater(spike.storedElasticEnergyJoules, 1.0f);
            Assert.Greater(spike.maxTensileStressMpa, 50.0f);
            Assert.Greater(spike.returnedPropulsionPowerWatts, 20.0f);
            Assert.AreEqual(96.4f, spike.energyReturnEfficiencyPercent);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CarbonPlateFlexAndIaafCertManager_ValidatesRuleTR5SoleStackHeight()
    {
        var go = new GameObject("spike_cert_test");
        try
        {
            var certMgr = go.AddComponent<CarbonPlateFlexAndIaafCertManager>();

            // Legal spike (19.4 mm <= 20.0 mm)
            var legalReport = certMgr.RunHydraulicBendingTest("Nike Air Zoom Maxfly 2", 52.4f, 19.4f);
            Assert.IsTrue(legalReport.isIaafOlympicCertified);
            Assert.AreEqual("WA-CERT-2026-OLYMPIC-LEGAL", legalReport.certificationBadgeCode);
            Assert.That(legalReport.soleStackHeightMm, Is.EqualTo(19.4f).Within(0.01f));
            Assert.GreaterOrEqual(legalReport.energyReturnRatioPercent, 80f);

            // Illegal prototype (> 20.0 mm)
            var illegalReport = certMgr.RunHydraulicBendingTest("Illegal Spring Prototype", 65.0f, 24.5f);
            Assert.IsFalse(illegalReport.isIaafOlympicCertified);
            Assert.AreEqual("DISQUALIFIED_EXCEEDS_20MM", illegalReport.certificationBadgeCode);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void OlympicBiologicalPassportEngine_ConductsAntiDopingValidation()
    {
        var go = new GameObject("abp_test");
        try
        {
            var abp = go.AddComponent<OlympicBiologicalPassportEngine>();
            var initialCount = abp.testsCompletedCount;

            var passport = abp.ConductRandomAntiDopingTest(1.0f);

            Assert.AreEqual(initialCount + 1, abp.testsCompletedCount);
            Assert.GreaterOrEqual(passport.hematocritPercent, 41.0f);
            Assert.LessOrEqual(passport.hematocritPercent, 48.0f);
            Assert.GreaterOrEqual(passport.reticulocytesPercent, 0.5f);
            Assert.LessOrEqual(passport.reticulocytesPercent, 1.4f);
            Assert.Less(passport.testosteroneEpitestosteroneRatio, 4.0f);
            Assert.IsTrue(passport.isPassportCleanVerified);
            Assert.That(passport.verificationCertificate, Does.StartWith("WADA-ABP-CLEAN-TEST-"));
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void OlympicDisciplineTournamentEngine_RecordsAttemptsAndTracksPB()
    {
        var go = new GameObject("tournament_test");
        try
        {
            var tournament = go.AddComponent<OlympicDisciplineTournamentEngine>();

            // Sprint 100m: Lower mark is better PB
            tournament.StartTournamentEvent(OlympicDisciplineType.Sprint100m);
            Assert.AreEqual(1, tournament.currentRound);
            Assert.AreEqual(0.0f, tournament.personalBestMark);

            var att1 = tournament.RecordAttempt(10.45f, isFoul: false);
            Assert.AreEqual(1, att1.roundNumber);
            Assert.That(tournament.personalBestMark, Is.EqualTo(10.45f).Within(0.001f));

            var att2 = tournament.RecordAttempt(10.18f, isFoul: false);
            Assert.AreEqual(2, att2.roundNumber);
            Assert.That(tournament.personalBestMark, Is.EqualTo(10.18f).Within(0.001f));

            // Slower sprint mark shouldn't overwrite PB
            tournament.RecordAttempt(10.35f, isFoul: false);
            Assert.That(tournament.personalBestMark, Is.EqualTo(10.18f).Within(0.001f));

            // Foul attempt shouldn't overwrite PB even if faster
            tournament.RecordAttempt(9.95f, isFoul: true);
            Assert.That(tournament.personalBestMark, Is.EqualTo(10.18f).Within(0.001f));
            Assert.AreEqual(5, tournament.currentRound);

            // Field Event: Higher mark is better PB
            tournament.StartTournamentEvent(OlympicDisciplineType.LongJump);
            Assert.AreEqual(1, tournament.currentRound);
            tournament.personalBestMark = 0.0f;

            tournament.RecordAttempt(8.12f, isFoul: false);
            Assert.That(tournament.personalBestMark, Is.EqualTo(8.12f).Within(0.001f));

            tournament.RecordAttempt(8.45f, isFoul: false);
            Assert.That(tournament.personalBestMark, Is.EqualTo(8.45f).Within(0.001f));

            // Shorter jump shouldn't overwrite PB
            tournament.RecordAttempt(8.05f, isFoul: false);
            Assert.That(tournament.personalBestMark, Is.EqualTo(8.45f).Within(0.001f));
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void SprintForceVelocityProfiler_ComputesSamozinoProfile()
    {
        var go = new GameObject("fvp_test");
        try
        {
            var profiler = go.AddComponent<SprintForceVelocityProfiler>();
            var splits = new List<SplitTimeMeasurement>
            {
                new SplitTimeMeasurement { distanceMeters = 30f, timeSeconds = 3.82f },
                new SplitTimeMeasurement { distanceMeters = 60f, timeSeconds = 6.45f },
                new SplitTimeMeasurement { distanceMeters = 100f, timeSeconds = 9.85f }
            };

            profiler.ComputeForceVelocityProfile(splits);

            Assert.Greater(profiler.f0TheoreticalMaxForceNkg, 7.0f);
            Assert.Greater(profiler.v0TheoreticalMaxVelocityMps, 10.0f);
            Assert.Greater(profiler.pmaxMaximalPowerWkg, 20.0f);
            Assert.Less(profiler.sfvSlope, 0.0f);
            Assert.GreaterOrEqual(profiler.fvProfileBalancePercent, 0.0f);
            Assert.LessOrEqual(profiler.fvProfileBalancePercent, 100.0f);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void AchillesViscoelasticHysteresisEngine_CalculatesShearModulusAndElasticRecoil()
    {
        var go = new GameObject("achilles_test");
        try
        {
            var achilles = go.AddComponent<AchillesViscoelasticHysteresisEngine>();
            var tendon = achilles.MeasureTendonElastography(3200f);

            Assert.GreaterOrEqual(tendon.shearModulusKPa, 95.0f);
            Assert.LessOrEqual(tendon.shearModulusKPa, 168.0f);
            Assert.Greater(tendon.shearWaveVelocityMps, 9.0f);
            Assert.Less(tendon.shearWaveVelocityMps, 15.0f);
            Assert.GreaterOrEqual(tendon.elasticEnergyRetentionPercent, 94.0f);
            Assert.LessOrEqual(tendon.hysteresisHeatLossPercent, 6.0f);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CurveSprintingAsymmetricTorqueEngine_CalculatesCentripetalLeanAndAsymmetry()
    {
        var go = new GameObject("curve_test");
        try
        {
            var curve = go.AddComponent<CurveSprintingAsymmetricTorqueEngine>();

            var lane1 = curve.EvaluateCurveSprinting(1, 10.5f);
            float lane1Radius = lane1.curveRadiusMeters;
            float lane1Lean = lane1.centripetalLeanAngleDeg;
            float lane1Penalty = lane1.curveTimePenaltySeconds;

            Assert.That(lane1Radius, Is.EqualTo(36.5f).Within(0.01f));
            Assert.Greater(lane1Lean, 10.0f);
            Assert.Greater(lane1.leftLegGroundContactMs, lane1.rightLegGroundContactMs);

            var lane8 = curve.EvaluateCurveSprinting(8, 10.5f);
            Assert.Greater(lane8.curveRadiusMeters, lane1Radius);
            Assert.Less(lane8.centripetalLeanAngleDeg, lane1Lean);
            Assert.Less(lane8.curveTimePenaltySeconds, lane1Penalty);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CellularMetabolismAtpEngine_SimulatesPhosphagenDepletionAndLactate()
    {
        var go = new GameObject("metabolism_test");
        try
        {
            var atp = go.AddComponent<CellularMetabolismAtpEngine>();

            Assert.Greater(atp.intracellularAtpMmol, 20.0f);
            Assert.Greater(atp.creatinePhosphateMmol, 70.0f);
            Assert.That(atp.bloodLactateMmolPerLiter, Is.EqualTo(1.2f).Within(0.1f));
            Assert.That(atp.intracellularPh, Is.EqualTo(7.35f).Within(0.05f));

            atp.StartMetabolicSprint();
            atp.StopMetabolicSprint();
            Assert.GreaterOrEqual(atp.actinMyosinForceMultiplier, 0.65f);
            Assert.LessOrEqual(atp.actinMyosinForceMultiplier, 1.0f);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void DiscusThrowDisciplineService_CalculatesAerodynamicGlideAndHeadwindLift()
    {
        // Legal flight with headwind lift (+2.5 m/s)
        var legalFlight = DiscusThrowDisciplineService.CalculateDiscusFlight(
            releaseSpeedMps: 25.5f,
            releaseAngleDeg: 35f,
            angleOfAttackDeg: 35f,
            headwindMps: 2.5f,
            sectorOffsetDeg: 4.5f);

        Assert.IsTrue(legalFlight.isSectorLegal);
        Assert.Greater(legalFlight.finalDistanceMeters, 55.0f);
        Assert.Greater(legalFlight.aerodynamicLiftGainMeters, 2.0f);
        Assert.Greater(legalFlight.spinRpm, 400.0f);
        Assert.That(legalFlight.flightReport, Does.Contain("DISCUS GLIDE"));

        // Out-of-sector foul throw (> 17.46°)
        var foulFlight = DiscusThrowDisciplineService.CalculateDiscusFlight(
            releaseSpeedMps: 26.0f,
            releaseAngleDeg: 36f,
            angleOfAttackDeg: 35f,
            headwindMps: 1.0f,
            sectorOffsetDeg: 21.0f);

        Assert.IsFalse(foulFlight.isSectorLegal);
        Assert.AreEqual(0.0f, foulFlight.finalDistanceMeters);
        Assert.That(foulFlight.flightReport, Does.Contain("RED FLAG"));
    }

    [Test]
    public void ProceduralFieldApparatusBuilder_AssemblesThrowingCageRig()
    {
        var cage = ProceduralFieldApparatusBuilder.AssembleThrowingCage(1.25f);
        try
        {
            Assert.IsNotNull(cage);
            Assert.IsNotNull(cage.transform.Find("DiscusCircleRim"));
            Assert.IsNotNull(cage.transform.Find("CagePost_RearL"));
            Assert.IsNotNull(cage.transform.Find("CagePost_SideR"));
            Assert.IsNotNull(cage.transform.Find("PivotGate_L"));
            Assert.IsNotNull(cage.transform.Find("PivotGate_R"));

            var rimMf = cage.transform.Find("DiscusCircleRim").GetComponent<MeshFilter>();
            Assert.IsNotNull(rimMf);
            Assert.IsNotNull(rimMf.sharedMesh);
            Assert.AreEqual("ThrowingCircle", rimMf.sharedMesh.name);
        }
        finally
        {
            Object.DestroyImmediate(cage);
        }
    }

    [Test]
    public void HammerThrowDisciplineService_CalculatesBallisticsAndCableTension()
    {
        // Legal 4-turn hammer throw
        var legalThrow = HammerThrowDisciplineService.CalculateHammerThrow(
            rotationalAngularVelocityRadPerSec: 28.5f,
            releaseAngleDeg: 44.0f,
            sectorDeviationAngleDeg: 4.2f);

        Assert.IsTrue(legalThrow.isSectorLegal);
        Assert.Greater(legalThrow.finalDistanceMeters, 75.0f);
        Assert.Greater(legalThrow.releaseSpeedMps, 25.0f);
        Assert.Greater(legalThrow.peakCentripetalTensionKn, 2.5f);
        Assert.That(legalThrow.throwScoreboardText, Does.Contain("LEGAL THROW"));

        // Sector foul throw (> 17.46°)
        var foulThrow = HammerThrowDisciplineService.CalculateHammerThrow(
            rotationalAngularVelocityRadPerSec: 28.5f,
            releaseAngleDeg: 44.0f,
            sectorDeviationAngleDeg: 22.0f);

        Assert.IsFalse(foulThrow.isSectorLegal);
        Assert.AreEqual(0.0f, foulThrow.finalDistanceMeters);
        Assert.That(foulThrow.throwScoreboardText, Does.Contain("RED FLAG (FOUL)"));
    }

    [Test]
    public void FieldImplementMeshFactory_BuildsWatertightHammerMesh()
    {
        var mesh = FieldImplementMeshFactory.BuildHammer();
        try
        {
            Assert.IsNotNull(mesh);
            Assert.AreEqual("Hammer", mesh.name);
            Assert.Greater(mesh.vertexCount, 40);
            Assert.Greater(mesh.triangles.Length, 60);
            Assert.Greater(mesh.bounds.size.magnitude, 1.0f);
        }
        finally
        {
            Object.DestroyImmediate(mesh);
        }
    }

    [Test]
    public void SteeplechaseWaterJumpDisciplineService_CalculatesHydrodynamicWaterSplashdown()
    {
        var result = SteeplechaseWaterJumpDisciplineService.CalculateWaterJump(
            SteeplechaseWaterJumpDisciplineService.WaterJumpTechnique.TopBarrierStepPlant,
            entrySpeedMps: 6.8f,
            jumpPushOffForceNewtons: 1550f);

        Assert.IsTrue(result.isCleanExit);
        Assert.Less(result.landingWaterDepthCm, 35.0f);
        Assert.Greater(result.waterDragDecelerationMps, 0.0f);
        Assert.Greater(result.wetShoeAddedWeightGrams, 45.0f);
        Assert.That(result.steeplechaseReport, Does.Contain("WATER JUMP"));
    }

    [Test]
    public void OlympicStadiumDecibelAcousticEngine_ComputesAtmosphericDecibels()
    {
        // Calm ambient conditions
        var calm = OlympicStadiumDecibelAcousticEngine.CalculateSpl(
            excitement01: 0.1f,
            athleteVelocityMps: 0f,
            isRhythmicClapping: false,
            isRecordOrGold: false);

        Assert.GreaterOrEqual(calm.currentSplDba, 55f);
        Assert.Less(calm.currentSplDba, 75f);
        Assert.AreEqual("CALM ARENA AMBIENT", calm.splZoneLabel);
        Assert.IsFalse(calm.isPeakOverdrive);
        Assert.Greater(calm.acousticPressurePascals, 0.0f);

        // Olympic World Record gold surge
        var roar = OlympicStadiumDecibelAcousticEngine.CalculateSpl(
            excitement01: 1.0f,
            athleteVelocityMps: 11.8f,
            isRhythmicClapping: true,
            isRecordOrGold: true);

        Assert.GreaterOrEqual(roar.currentSplDba, 110f);
        Assert.IsTrue(roar.isPeakOverdrive);
        Assert.AreEqual("OLYMPIC GOLDEN ROAR", roar.splZoneLabel);
        Assert.Greater(roar.acousticPressurePascals, 2.0f);
    }

    [Test]
    public void WorldRecordRegistry_CatalogueContainsTwentyTwoOfficialDisciplines()
    {
        var state = WorldGameStateStore.Load();
        var records = WorldRecordRegistry.GetAllRecords(state, false);

        Assert.GreaterOrEqual(records.Count, 22, "Registry should track at least 22 official Olympic disciplines.");

        float htWr = WorldRecordRegistry.GetBaselineWR("ht", false);
        Assert.AreEqual(86.74f, htWr, 0.001f);

        float scWr = WorldRecordRegistry.GetBaselineWR("3000sc", false);
        Assert.AreEqual(472.11f, scWr, 0.001f);

        float relay400Wr = WorldRecordRegistry.GetBaselineWR("4x400", false);
        Assert.AreEqual(174.29f, relay400Wr, 0.001f);

        float walkWr = WorldRecordRegistry.GetBaselineWR("20kw", false);
        Assert.AreEqual(4596.0f, walkWr, 0.001f);

        Assert.IsTrue(WorldRecordRegistry.IsFieldEvent("ht"));
        Assert.IsTrue(WorldRecordRegistry.IsFieldEvent("hammer throw"));
        Assert.IsFalse(WorldRecordRegistry.IsFieldEvent("3000sc"));
        Assert.IsFalse(WorldRecordRegistry.IsFieldEvent("4x100"));
        Assert.IsFalse(WorldRecordRegistry.IsFieldEvent("4x400"));
        Assert.IsFalse(WorldRecordRegistry.IsFieldEvent("20kw"));
    }

    [Test]
    public void RelayBatonExchangeService_CalculatesExchangeQualityAndPenalties()
    {
        // Flawless pass at 18.5m inside 30m zone
        var clean = RelayBatonExchangeService.CalculateExchange(
            handoffPositionInZoneMeters: 18.5f,
            incomingSpeedMps: 11.4f,
            outgoingSpeedMps: 11.2f,
            hopCallTimingDeltaSec: 0.02f);

        Assert.IsFalse(clean.isDisqualified);
        Assert.AreEqual(RelayBatonExchangeService.ExchangeQuality.FlawlessElite, clean.quality);
        Assert.AreEqual(0.0f, clean.timeLossPenaltySec);
        Assert.That(clean.exchangeSummary, Does.Contain("FLAWLESS"));

        // Early pass before 0m boundary (Disqualification)
        var early = RelayBatonExchangeService.CalculateExchange(
            handoffPositionInZoneMeters: -1.5f,
            incomingSpeedMps: 10.5f,
            outgoingSpeedMps: 9.8f,
            hopCallTimingDeltaSec: 0.15f);

        Assert.IsTrue(early.isDisqualified);
        Assert.AreEqual(RelayBatonExchangeService.ExchangeQuality.DisqualifiedEarly, early.quality);
        Assert.That(early.exchangeSummary, Does.Contain("DISQUALIFIED"));

        // Late pass beyond 30m boundary (Disqualification)
        var late = RelayBatonExchangeService.CalculateExchange(
            handoffPositionInZoneMeters: 31.8f,
            incomingSpeedMps: 10.5f,
            outgoingSpeedMps: 10.2f,
            hopCallTimingDeltaSec: 0.20f);

        Assert.IsTrue(late.isDisqualified);
        Assert.AreEqual(RelayBatonExchangeService.ExchangeQuality.DisqualifiedLate, late.quality);
    }

    [Test]
    public void RelayTakeoverZoneValidationEngine_ValidatesOfficialThirtyMeterWindow()
    {
        var go = new GameObject("TestRelayValidation");
        try
        {
            var engine = go.AddComponent<RelayTakeoverZoneValidationEngine>();
            var legalHandoff = engine.ValidateBatonHandoff(19.2f, 11.6f);
            Assert.IsTrue(legalHandoff.isBatonHandoffLegal);
            Assert.AreEqual(19.2f, legalHandoff.batonHandoverPositionM, 0.001f);

            var illegalHandoff = engine.ValidateBatonHandoff(32.5f, 11.0f);
            Assert.IsFalse(illegalHandoff.isBatonHandoffLegal);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void WorldAthleticsGlobalRankingEngine_CalculatesPerformanceAndPlacingPoints()
    {
        var result = WorldAthleticsGlobalRankingEngine.CalculateRankingScore(
            WorldAthleticsGlobalRankingEngine.CompetitionCategory.CategoryOW_OlympicWorldChamps,
            finishingPosition: 1,
            recordedTimeSec: 9.85f,
            windMps: 0.0f);

        Assert.Greater(result.performanceScorePoints, 1200);
        Assert.AreEqual(350, result.placingScorePoints);
        Assert.Greater(result.totalRankingScore, 1600);
        Assert.LessOrEqual(result.projectedWorldRank, 5);
        Assert.That(result.officialRankingBreakdown, Does.Contain("RANKING"));
    }

    [Test]
    public void DiamondLeagueTrophyCircuitService_CalculatesPointsAndPrizeMoney()
    {
        // 1st place in standard Diamond League meet
        var meetReward = DiamondLeagueTrophyCircuitService.CalculateMeetReward(
            placing: 1,
            isGrandFinal: false,
            currentSeasonPoints: 16);

        Assert.AreEqual(8, meetReward.pointsAwarded);
        Assert.AreEqual(10000, meetReward.prizeMoneyWonDollars);
        Assert.IsTrue(meetReward.isQualifiedForFinal); // 16 + 8 = 24 pts >= 20 pts threshold

        // 1st place in Diamond League Grand Final (Zurich/Brussels)
        var finalReward = DiamondLeagueTrophyCircuitService.CalculateMeetReward(
            placing: 1,
            isGrandFinal: true,
            currentSeasonPoints: 24);

        Assert.AreEqual(0, finalReward.pointsAwarded); // Final awards trophy, no points
        Assert.AreEqual(30000, finalReward.prizeMoneyWonDollars);
        Assert.That(finalReward.placementSummary, Does.Contain("CHAMPION"));
    }

    [Test]
    public void RaceWalkingGaitLegalCheckerService_EvaluatesContinuousContactAndStraightKnee()
    {
        // Clean Olympic walking technique (< 40ms flight, < 4° knee flexion)
        var cleanGait = RaceWalkingGaitLegalCheckerService.EvaluateWalkingGait(
            flightDurationSec: 0.022f,
            kneeBendDeg: 2.1f,
            currentRedCards: 0);

        Assert.IsTrue(cleanGait.isContinuousContactLegal);
        Assert.IsTrue(cleanGait.isKneeStraighteningLegal);
        Assert.AreEqual(0, cleanGait.activeRedCardsCount);
        Assert.IsFalse(cleanGait.isSentToPenaltyZone);
        Assert.That(cleanGait.judgeScorecardSummary, Does.Contain("CLEAN WALKING GAIT"));

        // Warning card for knee bend (> 4°)
        var warnedGait = RaceWalkingGaitLegalCheckerService.EvaluateWalkingGait(
            flightDurationSec: 0.025f,
            kneeBendDeg: 7.5f,
            currentRedCards: 2);

        Assert.IsFalse(warnedGait.isKneeStraighteningLegal);
        Assert.AreEqual(3, warnedGait.activeRedCardsCount);
        Assert.IsTrue(warnedGait.isSentToPenaltyZone);
        Assert.That(warnedGait.judgeScorecardSummary, Does.Contain("DISQUALIFIED / PENALTY ZONE"));
    }

    [Test]
    public void CallRoomTechnicalInspectionEngine_ValidatesRuleTR5SpikesAndTR4Branding()
    {
        // 1. Fully compliant sprint athlete (7mm spikes, 6 pins, legal branding, RFID active)
        var cleanInspection = CallRoomTechnicalInspectionEngine.ConductInspection(
            discipline: "100m",
            spikeLengthMm: 7.0f,
            pinCount: 6,
            isPyramidOrCompression: true,
            manufacturerLogoCm2: 28.0f,
            sponsorBadgeCm2: 85.0f,
            transponderActive: true);

        Assert.IsTrue(cleanInspection.isClearedForTrack);
        Assert.AreEqual(CallRoomTechnicalInspectionEngine.InspectionVerdict.ClearedGreenBadge, cleanInspection.verdict);
        Assert.That(cleanInspection.inspectionSummary, Does.Contain("CLEARED FOR TRACK ENTRANCE"));

        // 2. High Jump / Javelin allows up to 12.0mm spikes
        var hjInspection = CallRoomTechnicalInspectionEngine.ConductInspection(
            discipline: "High Jump",
            spikeLengthMm: 11.5f,
            pinCount: 11,
            isPyramidOrCompression: true,
            manufacturerLogoCm2: 35.0f,
            sponsorBadgeCm2: 110.0f,
            transponderActive: true);

        Assert.IsTrue(hjInspection.isClearedForTrack);
        Assert.AreEqual(CallRoomTechnicalInspectionEngine.InspectionVerdict.ClearedGreenBadge, hjInspection.verdict);

        // 3. Oversized branding (Rule TR4 tape-over warning)
        var brandingWarning = CallRoomTechnicalInspectionEngine.ConductInspection(
            discipline: "400m",
            spikeLengthMm: 7.0f,
            pinCount: 6,
            isPyramidOrCompression: true,
            manufacturerLogoCm2: 55.0f, // > 40 cm² limit
            sponsorBadgeCm2: 90.0f,
            transponderActive: true);

        Assert.IsTrue(brandingWarning.isClearedForTrack);
        Assert.AreEqual(CallRoomTechnicalInspectionEngine.InspectionVerdict.WarningTapeOverRequired, brandingWarning.verdict);
        Assert.That(brandingWarning.inspectionSummary, Does.Contain("OVERSIZED BRANDING TAPED OVER"));

        // 4. Illegal spike length on track (15mm on 100m track)
        var disqualifiedInspection = CallRoomTechnicalInspectionEngine.ConductInspection(
            discipline: "100m",
            spikeLengthMm: 15.0f,
            pinCount: 6,
            isPyramidOrCompression: true,
            manufacturerLogoCm2: 20.0f,
            sponsorBadgeCm2: 60.0f,
            transponderActive: true);

        Assert.IsFalse(disqualifiedInspection.isClearedForTrack);
        Assert.AreEqual(CallRoomTechnicalInspectionEngine.InspectionVerdict.DisqualifiedNonCompliant, disqualifiedInspection.verdict);
        Assert.That(disqualifiedInspection.inspectionSummary, Does.Contain("DISQUALIFIED"));
    }

    [Test]
    public void MixedRelayTacticalMatrixEngine_CalculatesLegSplitsAndBreaklineCompliance()
    {
        var runnerOrder = new[] {
            RunCyra.MixedRelayTacticalMatrixEngine.RunnerGender.Male,
            RunCyra.MixedRelayTacticalMatrixEngine.RunnerGender.Female,
            RunCyra.MixedRelayTacticalMatrixEngine.RunnerGender.Male,
            RunCyra.MixedRelayTacticalMatrixEngine.RunnerGender.Female
        };

        var flat400s = new[] { 44.80f, 49.60f, 44.40f, 49.20f };

        // Legal race with clean breakline at 100.5m
        var legalRace = RunCyra.MixedRelayTacticalMatrixEngine.SolveMixedRelay(
            runnerOrder,
            flat400s,
            breaklineCutDistanceM: 100.5f,
            incomingRankAt200m: 1,
            batonExchangePrecision: 0.95f);

        Assert.IsFalse(legalRace.isDisqualifiedForEarlyBreak);
        Assert.IsTrue(legalRace.isBreaklineCleanRuleTR24);
        Assert.AreEqual(0f, legalRace.breaklinePositionErrorM, 0.001f);
        Assert.Less(legalRace.legSplitsSec[1], flat400s[1]); // Leg 2 rolling start discount
        Assert.Less(legalRace.totalRelayDurationSec, 188.0f);
        Assert.That(legalRace.tacticalDebrief, Does.Contain("Rule TR24.20 Breakline: LEGAL"));

        // Illegal early break (< 100m line)
        var earlyBreakRace = RunCyra.MixedRelayTacticalMatrixEngine.SolveMixedRelay(
            runnerOrder,
            flat400s,
            breaklineCutDistanceM: 92.0f,
            incomingRankAt200m: 4,
            batonExchangePrecision: 0.80f);

        Assert.IsTrue(earlyBreakRace.isDisqualifiedForEarlyBreak);
        Assert.IsFalse(earlyBreakRace.isBreaklineCleanRuleTR24);
        Assert.Greater(earlyBreakRace.breaklinePositionErrorM, 7.0f);
        Assert.That(earlyBreakRace.tacticalDebrief, Does.Contain("EARLY BREAK DQ"));
    }

    [Test]
    public void TrackSurfacePrecipitationEngine_ComputesWaterFilmAndTartanFriction()
    {
        // 1. Dry conditions (0 mm/h rain)
        var dryState = TrackSurfacePrecipitationEngine.CalculateSurfaceState(
            rainfallIntensityMmPerHour: 0.0f,
            runnerSpeedMps: 11.0f,
            curveRadiusM: 36.5f,
            isFootPlantOnPaintedLine: false);

        Assert.AreEqual(0.0f, dryState.surfaceWaterFilmDepthMm, 0.001f);
        Assert.AreEqual(TrackSurfacePrecipitationEngine.BaseDryMondoFriction, dryState.dynamicMondoFrictionCoeff, 0.01f);
        Assert.IsFalse(dryState.isHydroplaningRiskActive);
        Assert.That(dryState.surfaceConditionSummary, Does.Contain("OPTIMAL TRACTION"));

        // 2. Heavy rainstorm (25 mm/h rain)
        var stormState = TrackSurfacePrecipitationEngine.CalculateSurfaceState(
            rainfallIntensityMmPerHour: 25.0f,
            runnerSpeedMps: 10.5f,
            curveRadiusM: 36.5f,
            isFootPlantOnPaintedLine: false);

        Assert.Greater(stormState.surfaceWaterFilmDepthMm, 1.5f);
        Assert.Less(stormState.dynamicMondoFrictionCoeff, dryState.dynamicMondoFrictionCoeff);
        Assert.Greater(stormState.hydrodynamicSprayVolumeLiters, 3.0f);

        // 3. Painted lane line penalty
        var lineState = TrackSurfacePrecipitationEngine.CalculateSurfaceState(
            rainfallIntensityMmPerHour: 25.0f,
            runnerSpeedMps: 10.5f,
            curveRadiusM: 36.5f,
            isFootPlantOnPaintedLine: true);

        Assert.Less(lineState.paintedLineFrictionCoeff, stormState.dynamicMondoFrictionCoeff);
        Assert.Greater(lineState.curveSlipProbabilityPercent, stormState.curveSlipProbabilityPercent);
    }

    [Test]
    public void StadiumRaceController_MixedRelayProfile_RegistersAccurately()
    {
        var profiles = StadiumRaceController.DisciplineProfiles;
        Assert.IsNotNull(profiles);

        StadiumRaceController.DisciplineProfile mixedProfile = default;
        bool found = false;
        foreach (var p in profiles)
        {
            if (p.Label == "4x400X" || p.Name.Contains("Mixed"))
            {
                mixedProfile = p;
                found = true;
                break;
            }
        }

        Assert.IsTrue(found, "Mixed 4x400m Relay profile must be registered");
        Assert.AreEqual(1600f, mixedProfile.DisplayDistance);
        Assert.AreEqual(StadiumRaceController.DisciplineCategory.Distance, mixedProfile.Category);
        Assert.That(mixedProfile.Cue, Does.Contain("100m breakline"));
    }

    [Test]
    public void WorldRecordRegistry_CatalogueContainsTwentyFiveDisciplinesWithRoadMarathon()
    {
        var state = WorldGameStateStore.Load();
        var allRecords = WorldRecordRegistry.GetAllRecords(state, false);

        Assert.AreEqual(25, allRecords.Count, "Catalogue must contain exactly 25 official World Athletics disciplines");

        // Verify Mixed 4x400m Relay World Record
        float mixedWRMen = WorldRecordRegistry.GetBaselineWR("4x400X", false);
        float mixedWRWomen = WorldRecordRegistry.GetBaselineWR("4x400X", true);
        Assert.AreEqual(187.41f, mixedWRMen, 0.01f, "Mixed 4x400m WR must match 187.41s (3:07.41 USA Paris 2024)");
        Assert.AreEqual(187.41f, mixedWRWomen, 0.01f, "Mixed 4x400m WR for female must match 187.41s");
        Assert.AreEqual("3:07.41", WorldRecordRegistry.FormatRecord("4x400X", 187.41f));

        // Verify Marathon World Record
        float marathonWRMen = WorldRecordRegistry.GetBaselineWR("marathon", false);
        float marathonWRWomen = WorldRecordRegistry.GetBaselineWR("marathon", true);
        Assert.AreEqual(7235.0f, marathonWRMen, 0.1f, "Men's Marathon WR must be 2:00:35 (7235.0s, Kelvin Kiptum)");
        Assert.AreEqual(7796.0f, marathonWRWomen, 0.1f, "Women's Marathon WR must be 2:09:56 (7796.0s, Ruth Chepngetich)");
        Assert.AreEqual("2:00:35.00", WorldRecordRegistry.FormatRecord("marathon", 7235.0f));

        // Verify Half Marathon World Record
        float halfWRMen = WorldRecordRegistry.GetBaselineWR("halfmarathon", false);
        float halfWRWomen = WorldRecordRegistry.GetBaselineWR("halfmarathon", true);
        Assert.AreEqual(3450.0f, halfWRMen, 0.1f, "Men's Half Marathon WR must be 57:30 (3450.0s, Yomif Kejelcha)");
        Assert.AreEqual(3772.0f, halfWRWomen, 0.1f, "Women's Half Marathon WR must be 1:02:52 (3772.0s, Letesenbet Gidey)");
        Assert.AreEqual("57:30.00", WorldRecordRegistry.FormatRecord("halfmarathon", 3450.0f));
    }

    [Test]
    public void MarathonRoadPacingStrategyEngine_CalculatesMinettiGapAndCourseLegality()
    {
        // 1. Minetti Energy Cost on flat vs uphill (+2%) vs downhill (-3%)
        float flatCost = MarathonRoadPacingStrategyEngine.ComputeMinettiEnergyCost(0.0f);
        float uphillCost = MarathonRoadPacingStrategyEngine.ComputeMinettiEnergyCost(0.02f);
        float downhillCost = MarathonRoadPacingStrategyEngine.ComputeMinettiEnergyCost(-0.03f);

        Assert.AreEqual(3.60f, flatCost, 0.01f);
        Assert.Greater(uphillCost, flatCost, "Uphill running requires greater energetic expenditure");
        Assert.Less(downhillCost, flatCost, "Downhill running provides gravitational assistance");

        // 2. WA Rule TR31.21.2 Course Legality
        // Legal loop course (drop <= 1 m/km, separation <= 50%)
        var legalCourse = MarathonRoadPacingStrategyEngine.EvaluateCourseLegality(
            distanceM: 42195f,
            startElevationM: 45.0f,
            finishElevationM: 35.0f, // 10m drop over 42.195km = 0.24 m/km
            startFinishDirectDistanceM: 8500f // 20.1% separation
        );
        Assert.IsTrue(legalCourse.isNetDropEligibleRuleTR31);
        Assert.IsTrue(legalCourse.isSeparationEligibleRuleTR31);
        Assert.IsTrue(legalCourse.isWorldRecordEligible);
        Assert.That(legalCourse.certificationNotes, Does.Contain("Certified"));

        // Illegal point-to-point downhill course (e.g. Boston style: 139m drop, 90% separation)
        var pointToPointCourse = MarathonRoadPacingStrategyEngine.EvaluateCourseLegality(
            distanceM: 42195f,
            startElevationM: 145.0f,
            finishElevationM: 6.0f, // 139m drop = 3.29 m/km (> 1 m/km limit)
            startFinishDirectDistanceM: 38000f // 90% separation (> 50% limit)
        );
        Assert.IsFalse(pointToPointCourse.isNetDropEligibleRuleTR31);
        Assert.IsFalse(pointToPointCourse.isSeparationEligibleRuleTR31);
        Assert.IsFalse(pointToPointCourse.isWorldRecordEligible);
        Assert.That(pointToPointCourse.certificationNotes, Does.Contain("Ineligible"));
    }

    [Test]
    public void MarathonRoadPacingStrategyEngine_SimulatesGlycogenDepletionAndTheWall()
    {
        // 1. Well-fueled runner (60g/hr exogenous CHO, in drafting pack)
        var fueledRace = MarathonRoadPacingStrategyEngine.SimulateRoadRace(
            distanceM: 42195f,
            targetFlatPaceMinPerKm: 2.88f, // ~2:01:30 pace
            averageCourseGrade: 0.001f,
            athleteMassKg: 62.0f,
            vo2MaxMlKgMin: 82.0f,
            fuelingGramsPerHour: 60.0f,
            isInDraftingPack: true,
            startElevationM: 30.0f,
            finishElevationM: 28.0f,
            startFinishDirectDistanceM: 5000f);

        Assert.IsFalse(fueledRace.hasHitTheWall, "Well-fueled athlete should maintain glycogen above critical wall threshold");
        Assert.Greater(fueledRace.finalGlycogenGrams, MarathonRoadPacingStrategyEngine.CriticalGlycogenThresholdGrams);
        Assert.Greater(fueledRace.draftingTimeSavedSec, 45.0f, "Drafting pack must save substantial time over 42km");
        Assert.IsTrue(fueledRace.courseCertification.isWorldRecordEligible);

        // 2. Unfueled runner (0g/hr CHO, solo in headwind)
        var unfueledRace = MarathonRoadPacingStrategyEngine.SimulateRoadRace(
            distanceM: 42195f,
            targetFlatPaceMinPerKm: 2.88f,
            averageCourseGrade: 0.001f,
            athleteMassKg: 62.0f,
            vo2MaxMlKgMin: 82.0f,
            fuelingGramsPerHour: 0.0f, // No fueling
            isInDraftingPack: false,
            startElevationM: 30.0f,
            finishElevationM: 28.0f,
            startFinishDirectDistanceM: 5000f);

        Assert.IsTrue(unfueledRace.hasHitTheWall, "Unfueled marathoner must hit the wall from glycogen depletion");
        Assert.GreaterOrEqual(unfueledRace.wallHitDistanceKm, 25.0f);
        Assert.Greater(unfueledRace.totalDurationSec, fueledRace.totalDurationSec);
        Assert.That(unfueledRace.tacticalDebrief, Does.Contain("HIT THE WALL"));
    }

    [Test]
    public void WindTunnelAerodynamicWakeEngine_CalculatesWakeVortexAndDraftingCone()
    {
        // 1. Global wake field at 10.5 m/s sprint speed
        var wakeField = WindTunnelAerodynamicWakeEngine.SolveWakeVortexField(
            relativeAirSpeedMps: 10.5f,
            frontalAreaM2: 0.55f,
            baseCd: 0.90f);

        Assert.Greater(wakeField.reynoldsNumber, 5e5f, "Re at 10.5 m/s must be in turbulent regime");
        Assert.Greater(wakeField.frontalDragForceN, 30.0f, "Aerodynamic drag force must be > 30N");
        Assert.Greater(wakeField.wakeLengthM, 3.0f, "Turbulent wake cone must extend at least 3m behind runner");

        // 2. Drafting Sweet Spot (1.4m directly behind)
        var sweetSpotDraft = WindTunnelAerodynamicWakeEngine.EvaluateDraftingPosition(
            new Vector3(1.4f, 0.05f, 0f),
            runnerSpeedMps: 10.5f);

        Assert.IsTrue(sweetSpotDraft.isInsideDraftingCone);
        Assert.IsTrue(sweetSpotDraft.isSweetSpot);
        Assert.Greater(sweetSpotDraft.dragReductionPercent, 40.0f, "Sweet spot must provide > 40% drag reduction");
        Assert.Greater(sweetSpotDraft.powerSavingsWatts, 100.0f, "Power savings at sprint speed must exceed 100W");

        // 3. Out-of-cone position (5m behind or 2m to the side)
        var outsideDraft = WindTunnelAerodynamicWakeEngine.EvaluateDraftingPosition(
            new Vector3(1.4f, 2.2f, 0f),
            runnerSpeedMps: 10.5f);

        Assert.IsFalse(outsideDraft.isInsideDraftingCone);
        Assert.AreEqual(0f, outsideDraft.dragReductionPercent, 0.01f);

        // 4. Streamline probe sampling
        var chestStagnation = WindTunnelAerodynamicWakeEngine.SampleStreamlineFlow(new Vector3(-0.15f, 0f, 0f), 10.5f);
        Assert.Greater(chestStagnation.pressureCoefficientCp, 0.5f, "Chest frontal zone must exhibit positive stagnation pressure");

        var wakeCore = WindTunnelAerodynamicWakeEngine.SampleStreamlineFlow(new Vector3(1.5f, 0f, 0f), 10.5f);
        Assert.Less(wakeCore.pressureCoefficientCp, 0f, "Wake core must exhibit negative suction pressure");
        Assert.Greater(wakeCore.vorticityMagnitude, 5.0f, "Wake core must have non-zero vorticity");
    }

    [Test]
    public void SupercriticalFoamThermodynamicsEngine_ValidatesRuleTR5SoleStackAndHysteresis()
    {
        // 1. World Athletics Rule TR5.2 Stack Height Validation
        // Road Marathon shoe: 39.5mm heel / 33.0mm forefoot (Legal under 40.0mm road limit)
        var legalRoadShoe = SupercriticalFoamThermodynamicsEngine.ValidateRuleTR5Compliance(
            SupercriticalFoamThermodynamicsEngine.ShoeDisciplineCategory.RoadMarathon,
            forefootStackMm: 33.0f,
            heelStackMm: 39.5f);
        Assert.IsTrue(legalRoadShoe.isWorldAthleticsApproved);
        Assert.That(legalRoadShoe.certificationDocket, Does.Contain("COMPLIANT"));

        // Illegal Road shoe: 42.5mm heel (> 40.0mm limit)
        var illegalRoadShoe = SupercriticalFoamThermodynamicsEngine.ValidateRuleTR5Compliance(
            SupercriticalFoamThermodynamicsEngine.ShoeDisciplineCategory.RoadMarathon,
            forefootStackMm: 33.0f,
            heelStackMm: 42.5f);
        Assert.IsFalse(illegalRoadShoe.isWorldAthleticsApproved);
        Assert.That(illegalRoadShoe.certificationDocket, Does.Contain("DISQUALIFIED"));

        // Sprint spike in track event: 23.0mm (> 20.0mm sprint limit)
        var illegalSprintSpike = SupercriticalFoamThermodynamicsEngine.ValidateRuleTR5Compliance(
            SupercriticalFoamThermodynamicsEngine.ShoeDisciplineCategory.TrackSprint,
            forefootStackMm: 18.0f,
            heelStackMm: 23.0f);
        Assert.IsFalse(illegalSprintSpike.isWorldAthleticsApproved);

        // 2. Viscoelastic Hysteresis and Resilience
        var pebaxMidsole = SupercriticalFoamThermodynamicsEngine.EvaluateMidsoleThermodynamics(
            SupercriticalFoamThermodynamicsEngine.ShoeDisciplineCategory.RoadMarathon,
            SupercriticalFoamThermodynamicsEngine.MidsolePolymerType.SupercriticalPebaxBlockCopolymer,
            forefootStackMm: 32.0f,
            heelStackMm: 39.5f,
            runnerMassKg: 65.0f,
            completedStrides: 15000,
            ambientTempCelsius: 18.0f,
            hasFullLengthCarbonPlate: true);

        Assert.Greater(pebaxMidsole.energyReturnPercentage, 88.0f, "Supercritical PEBAX must provide > 88% energy return");
        Assert.Greater(pebaxMidsole.foamTemperatureCelsius, 18.0f, "Repeated hysteresis dissipation must generate thermal buildup");
        Assert.Greater(pebaxMidsole.energyReturnedPerStepJoules, 15.0f);
        Assert.IsTrue(pebaxMidsole.ruleTR5Certification.isWorldAthleticsApproved);
    }

    [Test]
    public void StadiumRaceController_MarathonAndHalfMarathonProfiles_RegisterAccurately()
    {
        var profiles = StadiumRaceController.DisciplineProfiles;
        Assert.IsNotNull(profiles);
        Assert.AreEqual(26, profiles.Length, "Total registered disciplines must be 26 (including Marathon and Half Marathon)");

        StadiumRaceController.DisciplineProfile marathon = null;
        StadiumRaceController.DisciplineProfile halfMarathon = null;

        foreach (var p in profiles)
        {
            if (p.Name == "Marathon") marathon = p;
            if (p.Name == "Half Marathon") halfMarathon = p;
        }

        Assert.IsNotNull(marathon, "Marathon profile must exist");
        Assert.AreEqual(42195f, marathon.DisplayDistance);
        Assert.AreEqual(42195f, marathon.TrackDistance);
        Assert.AreEqual(StadiumRaceController.DisciplineCategory.Distance, marathon.Category);

        Assert.IsNotNull(halfMarathon, "Half Marathon profile must exist");
        Assert.AreEqual(21097.5f, halfMarathon.DisplayDistance);
        Assert.AreEqual(21097.5f, halfMarathon.TrackDistance);
        Assert.AreEqual(StadiumRaceController.DisciplineCategory.Distance, halfMarathon.Category);
    }

    [Test]
    public void CombinedEventsScheduleAndRecoveryEngine_CalculatesInvertedTargetTimeAndSchedule()
    {
        // 1. Inverted formula for 1500m in Decathlon:
        // Athlete has 8200 pts after 9 events, targets 9000 pts (needs 800 pts in 1500m)
        var target1500 = CombinedEventsScheduleAndRecoveryEngine.CalculateRequiredMark(
            eventCode: "1500M",
            currentPoints: 8200,
            targetTotalPoints: 9000);

        Assert.IsTrue(target1500.isAchievable);
        Assert.AreEqual(800, target1500.pointsNeeded);
        // 800 points in 1500m corresponds to ~4:21.77 (261.77s)
        Assert.That(target1500.requiredMark, Is.EqualTo(261.77f).Within(1.5f));
        Assert.That(target1500.debrief, Does.Contain("1500M"));

        // 2. Inverted formula for Long Jump in Decathlon (needs 900 pts)
        var targetLJ = CombinedEventsScheduleAndRecoveryEngine.CalculateRequiredMark(
            eventCode: "LJ",
            currentPoints: 0,
            targetTotalPoints: 900);

        Assert.IsTrue(targetLJ.isAchievable);
        // 900 points in Long Jump is ~7.36m
        Assert.That(targetLJ.requiredMark, Is.EqualTo(7.36f).Within(0.10f));

        // 3. Rule TR39 Schedule Compliance
        bool legalSchedule = CombinedEventsScheduleAndRecoveryEngine.ValidateScheduleRuleTR39(
            restBetweenConsecutiveEventsMin: 45.0f, // >= 30 min (TR39.4)
            overnightRestHours: 11.5f               // >= 10 hrs (TR39.5)
        );
        Assert.IsTrue(legalSchedule, "45 min between events and 11.5h overnight rest is WA compliant");

        bool illegalSchedule = CombinedEventsScheduleAndRecoveryEngine.ValidateScheduleRuleTR39(
            restBetweenConsecutiveEventsMin: 20.0f, // Violates TR39.4 (< 30 min)
            overnightRestHours: 11.5f
        );
        Assert.IsFalse(illegalSchedule, "20 min between events violates Rule TR39.4");
    }

    [Test]
    public void CombinedEventsScheduleAndRecoveryEngine_SimulatesOvernightRecoveryAndFatigue()
    {
        // 1. Optimal recovery: 8.5h sleep, cold plunge, 550g carb refueling
        var optimalRecovery = CombinedEventsScheduleAndRecoveryEngine.SimulateOvernightRecovery(
            day1FatigueIndex: 75.0f,
            sleepHours: 8.5f,
            hadColdPlunge: true,
            carbohydrateIntakeGrams: 550.0f);

        Assert.Greater(optimalRecovery.day2NeuromotorReadiness, 0.90f, "Optimal recovery must provide > 90% readiness");
        Assert.Greater(optimalRecovery.glycogenRestorationPercent, 90.0f);
        Assert.That(optimalRecovery.recoveryVerdict, Does.Contain("Cold Plunge: YES"));

        // 2. Poor recovery: 4.5h sleep, no cold plunge, 150g carbs
        var poorRecovery = CombinedEventsScheduleAndRecoveryEngine.SimulateOvernightRecovery(
            day1FatigueIndex: 75.0f,
            sleepHours: 4.5f,
            hadColdPlunge: false,
            carbohydrateIntakeGrams: 150.0f);

        Assert.Less(poorRecovery.day2NeuromotorReadiness, optimalRecovery.day2NeuromotorReadiness);
        Assert.Less(poorRecovery.glycogenRestorationPercent, 50.0f);
    }

    [Test]
    public void CustomSpikeMatrixSynthesizer_GeneratesRuleTR5SpikesWithVoronoiPlate()
    {
        // 1. World Athletics Rule TR5 Certified Sprint Spike
        var certifiedSpike = CustomSpikeMatrixSynthesizer.SynthesizeSpikeShoe(
            modelName: "Novosad Cyber-Sprint V2",
            weave: CustomSpikeMatrixSynthesizer.CarbonWeaveArchitecture.VoronoiLatticeShank,
            pinType: CustomSpikeMatrixSynthesizer.PinProfileType.Pyramid7mm,
            pinCount: 6, // Legal <= 11
            forefootStackMm: 16.5f, // Legal <= 20mm
            heelStackMm: 19.5f,     // Legal <= 20mm
            upperTensionScale: 1.15f);

        Assert.IsTrue(certifiedSpike.isWorldAthleticsLegalRuleTR5);
        Assert.AreEqual(6, certifiedSpike.activePinCount);
        Assert.Greater(certifiedSpike.carbonPlateStiffnessNm2, 45.0f);
        Assert.Less(certifiedSpike.netShoeWeightGrams, 180.0f, "Sprint spike weight must be under 180g");
        Assert.That(certifiedSpike.technicalDocket, Does.Contain("WA RULE TR5 CERTIFIED"));

        // 2. Illegal spike exceeding pin count (> 11 pins) and stack (> 20mm)
        var illegalSpike = CustomSpikeMatrixSynthesizer.SynthesizeSpikeShoe(
            modelName: "Illegal Heavy Tractor",
            weave: CustomSpikeMatrixSynthesizer.CarbonWeaveArchitecture.UnidirectionalLongitudinal,
            pinType: CustomSpikeMatrixSynthesizer.PinProfileType.TitaniumCompression9mm,
            pinCount: 14, // Illegal > 11
            forefootStackMm: 22.0f, // Illegal > 20mm
            heelStackMm: 24.5f);

        Assert.IsFalse(illegalSpike.isWorldAthleticsLegalRuleTR5);
        Assert.That(illegalSpike.technicalDocket, Does.Contain("DISQUALIFIED"));
    }

    [Test]
    public void PhotofinishSlitScanSynthesisEngine_SynthesizesSlitScanAndDetectsTorso()
    {
        // Athlete with foot and hand reaching before torso (e.g. diving lunge)
        var anatomy = new PhotofinishSlitScanSynthesisEngine.BodyAnatomyCrossings
        {
            handReachingCrossingSec = 9.810f,    // Hand crosses first (rejected under TR19.2)
            headCrossingSec = 9.825f,            // Head crosses next (rejected)
            torsoClavicleCrossingSec = 9.832f,   // Torso crossing (official legal point)
            leadingFootCrossingSec = 9.815f      // Foot crosses before torso (rejected)
        };

        var reading = PhotofinishSlitScanSynthesisEngine.EvaluateAthleteCrossing(
            lane: 4,
            name: "Czech Sprinter",
            anatomy: anatomy);

        Assert.AreEqual(9.832f, reading.rawTorsoTimestampSec, 0.001f);
        Assert.AreEqual(9.84f, reading.officialHundredthSec, 0.001f, "Rule TR19.3.8 requires rounding up to 9.84s");
        Assert.AreEqual(9.832f, reading.preciseThousandthSec, 0.001f);
        Assert.AreEqual(98320, reading.scanlineIndexAtLine, "10,000 fps scanline index = 98320");
        Assert.IsTrue(reading.isTorsoRuleCompliant);
        Assert.AreEqual("9.84s", reading.formattedOfficialTime);
    }

    [Test]
    public void PhotofinishSlitScanSynthesisEngine_ResolvesDeadHeatMicroseconds()
    {
        // Two athletes finishing with identical official hundredths (9.84s)
        var athlete1 = new PhotofinishSlitScanSynthesisEngine.PhotofinishAthleteReading
        {
            lane = 3,
            athleteName = "Athlete 1",
            rawTorsoTimestampSec = 9.8321f,
            officialHundredthSec = 9.84f
        };

        var athlete2 = new PhotofinishSlitScanSynthesisEngine.PhotofinishAthleteReading
        {
            lane = 5,
            athleteName = "Athlete 2",
            rawTorsoTimestampSec = 9.8328f, // 0.7 ms behind
            officialHundredthSec = 9.84f
        };

        // 1. Separated by 0.7 ms (7 scanlines at 10,000 fps)
        var separationResult = PhotofinishSlitScanSynthesisEngine.ResolveSlitScanFinish(athlete1, athlete2);
        Assert.IsFalse(separationResult.isDeadHeat);
        Assert.AreEqual(3, separationResult.winnerLane);
        Assert.That(separationResult.timeDifferentialMilliseconds, Is.EqualTo(0.70f).Within(0.01f));
        Assert.That(separationResult.officialVerdict, Does.Contain("SEPARATED BY SLIT-SCAN"));

        // 2. True Dead Heat within 0.0001s (1 scanline)
        var athlete3 = new PhotofinishSlitScanSynthesisEngine.PhotofinishAthleteReading
        {
            lane = 6,
            athleteName = "Athlete 3",
            rawTorsoTimestampSec = 9.83214f, // 0.04 ms diff
            officialHundredthSec = 9.84f
        };
        var deadHeatResult = PhotofinishSlitScanSynthesisEngine.ResolveSlitScanFinish(athlete1, athlete3);
        Assert.IsTrue(deadHeatResult.isDeadHeat);
        Assert.That(deadHeatResult.officialVerdict, Does.Contain("OFFICIAL DEAD HEAT (EX AEQUO)"));
    }

    [Test]
    public void ThermoregulationWbgtEngine_CalculatesWbgtAndSimulatesExtremeHeatStrain()
    {
        // 1. WBGT calculation under warm, humid conditions: Td=32°C, Tw=26°C, Tg=40°C
        // Expected WBGT = 0.7*26 + 0.2*40 + 0.1*32 = 18.2 + 8.0 + 3.2 = 29.4°C (Extreme Black/Red)
        var reading = ThermoregulationWbgtEngine.CalculateWbgt(32.0f, 26.0f, 40.0f);
        Assert.AreEqual(29.4f, reading.calculatedWbgt, 0.05f);
        Assert.AreEqual(ThermoregulationWbgtEngine.HeatRiskLevel.Extreme, reading.riskLevel);
        Assert.That(reading.advisoryMessage, Does.Contain("heat stroke danger"));

        // 2. Physiological simulation over 30 minutes in high heat (WBGT 29.4°C)
        var uncooled = ThermoregulationWbgtEngine.SimulateHeatDynamics(
            initialCoreC: 37.0f,
            durationMinutes: 30.0f,
            speedMps: 5.5f, // ~19.8 km/h
            athleteWeightKg: 70.0f,
            wbgtIndex: reading.calculatedWbgt,
            appliedCoolingStation: false);

        Assert.Greater(uncooled.coreTemperatureC, 37.8f);
        Assert.Greater(uncooled.cumulativeFluidLossLiters, 0.5f);
        Assert.Greater(uncooled.cardiovascularDriftBpm, 5.0f);
        Assert.Less(uncooled.performanceThrottleModifier, 1.0f);

        // 3. Application of active cooling intervention (Ice Sponging + Misting)
        var cooled = uncooled;
        ThermoregulationWbgtEngine.ApplyCoolingIntervention(ref cooled, ThermoregulationWbgtEngine.CoolingIntervention.IceSponging);
        Assert.Less(cooled.coreTemperatureC, uncooled.coreTemperatureC);
        Assert.Less(cooled.skinTemperatureC, uncooled.skinTemperatureC);
    }

    [Test]
    public void ImplementFlightRadarTelemetryEngine_TracksJavelinTrajectoryAndValidatesRuleTR33()
    {
        // Javelin launch at 29.0 m/s with 35.0 deg release pitch, 18 rev/s spin, 1.5 m/s headwind
        var javelinSummary = ImplementFlightRadarTelemetryEngine.ComputeTrajectory(
            implement: ImplementFlightRadarTelemetryEngine.ImplementType.Javelin,
            releaseSpeedMps: 29.0f,
            releasePitchDeg: 35.0f,
            releaseAzimuthDeg: 1.0f,
            spinRateRps: 18.0f,
            headwindMps: 1.5f,
            isFemale: false);

        Assert.Greater(javelinSummary.horizontalDistanceMeters, 70.0f);
        Assert.Less(javelinSummary.horizontalDistanceMeters, 95.0f);
        Assert.Greater(javelinSummary.apexHeightMeters, 10.0f);
        Assert.Greater(javelinSummary.flightTimeSeconds, 3.0f);
        Assert.IsTrue(javelinSummary.isRuleTR33AerodynamicallyStable, "CG shifted forward 4cm gives restorative stability");
        Assert.IsTrue(javelinSummary.hasLegalPointFirstPenetration, "Javelin must strike ground point-first");
        Assert.AreEqual(1080.0f, javelinSummary.initialSpinRpm, 1.0f, "18 rev/s = 1080 RPM");
        Assert.Greater(javelinSummary.impactKineticJoules, 100.0f);

        // Shot put comparison: heavy 7.26kg sphere launched at 14.0 m/s
        var shotSummary = ImplementFlightRadarTelemetryEngine.ComputeTrajectory(
            implement: ImplementFlightRadarTelemetryEngine.ImplementType.ShotPut,
            releaseSpeedMps: 14.0f,
            releasePitchDeg: 38.0f,
            releaseAzimuthDeg: 0.0f,
            spinRateRps: 0.0f);

        Assert.Greater(shotSummary.horizontalDistanceMeters, 18.0f);
        Assert.Less(shotSummary.horizontalDistanceMeters, 24.0f);
        Assert.Greater(shotSummary.impactKineticJoules, 400.0f, "Heavy metal shot carries substantial kinetic energy");
    }

    [Test]
    public void SprintBlockLoadCellSisEngine_EvaluatesMultiAxisForcesAndDetectsFalseStartTR16()
    {
        // 1. Legal explosive world-class start: reaction time 118 ms (>= 100 ms)
        var legalStart = SprintBlockLoadCellSisEngine.EvaluateStart(
            lane: 4,
            reactionTimeMs: 118.0f,
            athleteMassKg: 78.0f,
            frontThrustN: 950.0f,
            rearThrustN: 550.0f,
            rfdNps: 7200.0f);

        Assert.IsTrue(legalStart.isRuleTR16Compliant);
        Assert.AreEqual(SprintBlockLoadCellSisEngine.StartLegality.WorldClassReaction, legalStart.legality);
        Assert.AreEqual(1500.0f, legalStart.combinedPeakPropulsionForceN, 1.0f);
        Assert.That(legalStart.bilateralForceRatioFrontPct, Is.EqualTo(63.33f).Within(1.0f));
        Assert.Greater(legalStart.blockExitVelocityMps, 2.8f);
        Assert.GreaterOrEqual(legalStart.blockExitAngleDeg, 40.0f);
        Assert.LessOrEqual(legalStart.blockExitAngleDeg, 46.0f);
        Assert.That(legalStart.sisTelemetryReport, Does.Contain("WORLD-CLASS REACTION"));

        // 2. Illegal reaction time below 100 ms: 84 ms (Disqualification under Rule TR16.8)
        var falseStart = SprintBlockLoadCellSisEngine.EvaluateStart(
            lane: 6,
            reactionTimeMs: 84.0f, // Illegal < 100 ms
            athleteMassKg: 78.0f,
            frontThrustN: 900.0f,
            rearThrustN: 500.0f);

        Assert.IsFalse(falseStart.isRuleTR16Compliant);
        Assert.AreEqual(SprintBlockLoadCellSisEngine.StartLegality.FalseStartDisqualified, falseStart.legality);
        Assert.That(falseStart.sisTelemetryReport, Does.Contain("DISQUALIFIED (RULE TR16.8)"));
        Assert.That(falseStart.sisTelemetryReport, Does.Contain("RED/BLACK CARD"));
    }

    [Test]
    public void OlympicVideoRefereeJuryEngine_EvaluatesProtestAndOverturnsOrConfirmsDQ()
    {
        // 1. Valid protest with conclusive multi-angle video exoneration (e.g. inner kerb hover without contact)
        var submission = new OlympicVideoRefereeJuryEngine.ProtestSubmission
        {
            protestId = "PROTEST-2026-088",
            athleteName = "Czech Sprinter",
            discipline = "200m",
            infringement = OlympicVideoRefereeJuryEngine.InfringementType.LaneKerbStepTR17,
            depositAmountUsd = 100.0f,
            isDepositPaid = true,
            protestBasis = "Foot hovered above white line without surface contact"
        };

        var exoneratingFeeds = new List<OlympicVideoRefereeJuryEngine.VideoReviewCameraFeed>
        {
            new OlympicVideoRefereeJuryEngine.VideoReviewCameraFeed
            {
                cameraLabel = "CurbCam_500fps_Overhead",
                frameRateFps = 500.0f,
                showsConclusiveExoneration = true,
                forensicAnalysis = "Spike plate cleared painted line by 4mm vertical gap"
            },
            new OlympicVideoRefereeJuryEngine.VideoReviewCameraFeed
            {
                cameraLabel = "Trackside_Turn_Telephoto",
                frameRateFps = 500.0f,
                showsConclusiveExoneration = true,
                forensicAnalysis = "No rubber line compression observed"
            }
        };

        var decision = OlympicVideoRefereeJuryEngine.AdjudicateProtest(submission, exoneratingFeeds);
        Assert.AreEqual(OlympicVideoRefereeJuryEngine.JuryVerdict.OverturnedAndReinstated, decision.verdict);
        Assert.IsTrue(decision.isReinstated);
        Assert.IsTrue(decision.isDepositRefunded);
        Assert.AreEqual(3, decision.votesToOverturn);
        Assert.That(decision.officialCommunique, Does.Contain("OVERTURNED"));

        // 2. Obstruction appeal granting solo re-run (Rule TR17.2)
        var obstructionSubmission = new OlympicVideoRefereeJuryEngine.ProtestSubmission
        {
            protestId = "PROTEST-2026-089",
            athleteName = "Distance Runner",
            discipline = "800m Semifinal",
            infringement = OlympicVideoRefereeJuryEngine.InfringementType.ObstructionImpedanceTR17,
            depositAmountUsd = 100.0f,
            isDepositPaid = true,
            protestBasis = "Tripped from behind by disqualified competitor"
        };
        var rerunDecision = OlympicVideoRefereeJuryEngine.AdjudicateProtest(obstructionSubmission, exoneratingFeeds, hasExtenuatingCircumstances: true);
        Assert.AreEqual(OlympicVideoRefereeJuryEngine.JuryVerdict.AwardReRunSolo, rerunDecision.verdict);
        Assert.IsTrue(rerunDecision.isSoloRerunGranted);
        Assert.IsTrue(rerunDecision.isDepositRefunded);
    }

    [Test]
    public void CampusLabCfdAeroMeshEngine_SimulatesBoundaryLayerTripStripsAndDragReduction()
    {
        // Sprint velocity 10.5 m/s (~37.8 km/h)
        float sprintSpeed = 10.5f;

        // 1. Baseline smooth Lycra suit
        var baseline = CampusLabCfdAeroMeshEngine.SimulateAeroProfile(
            sprintVelocityMps: sprintSpeed,
            fabric: CampusLabCfdAeroMeshEngine.AeroFabricTexture.SmoothLycraStandard);

        Assert.Greater(baseline.baselineDragForceN, 25.0f);
        Assert.AreEqual(0.0f, baseline.totalDragReductionN, 0.001f);
        Assert.AreEqual(0.0f, baseline.powerSavingsWatts, 0.001f);

        // 2. Nike Swift aerodynamic trip-strip ribbing
        var swiftRibbed = CampusLabCfdAeroMeshEngine.SimulateAeroProfile(
            sprintVelocityMps: sprintSpeed,
            fabric: CampusLabCfdAeroMeshEngine.AeroFabricTexture.NikeSwiftAeroRibbing);

        Assert.Greater(swiftRibbed.totalDragReductionN, 3.5f);
        Assert.Greater(swiftRibbed.dragReductionPercent, 10.0f);
        Assert.Greater(swiftRibbed.powerSavingsWatts, 35.0f, "Saves substantial aerodynamic watts at sprint velocity");
        Assert.Greater(swiftRibbed.sprint100mTimeDeltaSec, 0.08f, "Equates to ~0.10s savings in 100m sprint");
        Assert.Greater(swiftRibbed.averageVortexFrequencyHz, 15.0f);
    }

    [Test]
    public void PoleVaultElasticKineticsEngine_CalculatesStrainEnergyAndVaultHazard()
    {
        // Elite vaulter (Mondo Duplantis tier: 79 kg, 9.85 m/s approach, 5.20m carbon pole rated 86 kg)
        var pole = new PoleVaultElasticKineticsEngine.PoleSpecification
        {
            poleLengthMeters = 5.20f,
            vaulterWeightRatingKg = 86.0f,
            flexNumberMm = 16.5f,
            material = PoleVaultElasticKineticsEngine.PoleMaterialType.CarbonComposite
        };

        var eliteVault = PoleVaultElasticKineticsEngine.EvaluatePoleVaultAttempt(
            pole: pole,
            approachSpeedMps: 9.85f,
            vaulterMassKg: 79.0f,
            pushOffWorkJoules: 460.0f);

        Assert.IsTrue(eliteVault.isRuleTR28Certified);
        Assert.AreEqual(PoleVaultElasticKineticsEngine.VaultHazardOutcome.CleanVault, eliteVault.hazard);
        Assert.Greater(eliteVault.kineticEnergyJoules, 3800.0f);
        Assert.Greater(eliteVault.storedStrainEnergyJoules, 3400.0f);
        Assert.Greater(eliteVault.maximumClearanceHeightMeters, 6.10f, "Capable of clearing WR heights > 6.10m");
        Assert.Greater(eliteVault.peakChordRatio, 0.55f);
        Assert.Less(eliteVault.peakChordRatio, 0.72f);

        // Hazard test: vaulter with slow approach (6.8 m/s) on an excessively stiff pole (95 kg rating) -> Stalls in box
        var stiffPole = new PoleVaultElasticKineticsEngine.PoleSpecification
        {
            poleLengthMeters = 5.20f,
            vaulterWeightRatingKg = 95.0f,
            flexNumberMm = 14.0f,
            material = PoleVaultElasticKineticsEngine.PoleMaterialType.CarbonComposite
        };

        var stalledVault = PoleVaultElasticKineticsEngine.EvaluatePoleVaultAttempt(
            pole: stiffPole,
            approachSpeedMps: 6.8f,
            vaulterMassKg: 70.0f);

        Assert.AreEqual(PoleVaultElasticKineticsEngine.VaultHazardOutcome.StalledInBox, stalledVault.hazard);
    }
}






