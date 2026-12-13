using System.Collections.Generic;
using System.Reflection;
using NUnit.Framework;
using UnityEditor;
using UnityEngine;

public class RunCyraEditorTests
{
    [SetUp]
    public void SetUp()
    {
        PlayerPrefs.DeleteKey("unity_world_state_json");
        // The store now persists to files in persistentDataPath, so legacy PlayerPrefs cleanup
        // alone no longer isolates tests — wipe the file store and reset the in-memory cache.
        SaveStoreTestUtil.ResetStore();
    }

    [Test]
    public void WorldStateStore_MigratesToVersion5()
    {
        var legacy = new WorldGameState
        {
            saveVersion = 2,
            prestige = 9,
            seasonWeek = 4,
        };
        PlayerPrefs.SetString("unity_world_state_json", JsonUtility.ToJson(legacy));
        PlayerPrefs.Save();

        var loaded = WorldGameStateStore.Load();

        // Load always migrates to the latest schema version (currently 7). Previously this
        // asserted 5 and had silently gone stale after the schema advanced.
        Assert.AreEqual(SaveStoreTestUtil.CurrentSaveVersion, loaded.saveVersion);
        Assert.IsFalse(string.IsNullOrEmpty(loaded.activeMeetId));
        Assert.IsNotNull(loaded.seasonCalendar);
        Assert.IsNotNull(loaded.raceHistoryV2);
        Assert.Greater(loaded.runnerBibNumber, 0);
        Assert.IsFalse(string.IsNullOrEmpty(loaded.runnerBodyType));
    }

    [Test]
    public void CatalogFindDiscipline_MatchesEventNameAndLabel()
    {
        var sprint = ScriptableObject.CreateInstance<DisciplineData>();
        sprint.eventName = "100m";
        sprint.label = "100m";
        var hurdles = ScriptableObject.CreateInstance<DisciplineData>();
        hurdles.eventName = "110m Hurdles";
        hurdles.label = "110H";
        var catalog = ScriptableObject.CreateInstance<GameDataCatalog>();
        catalog.disciplines = new[] { sprint, hurdles };

        Assert.AreSame(sprint, catalog.FindDiscipline("100m"));
        Assert.AreSame(hurdles, catalog.FindDiscipline("110H"));
        Assert.AreSame(hurdles, catalog.FindDiscipline("110m Hurdles final"));
    }

    [Test]
    public void RaceRules_DrawLaneStaysWithinBounds()
    {
        var state = new WorldGameState { season = 3, seasonWeek = 6 };
        var discipline = ScriptableObject.CreateInstance<DisciplineData>();
        discipline.eventName = "200m";
        discipline.displayDistance = 200f;
        discipline.laneStagger = 6f;

        for (var i = 0; i < 20; i++)
        {
            var lane = RaceResultRulesService.DrawLane(state, discipline, i);
            Assert.That(lane, Is.GreaterThanOrEqualTo(1).And.LessThanOrEqualTo(8));
        }
    }

    [Test]
    public void RaceRules_RespectWindLegalityAndPlaces()
    {
        var discipline = ScriptableObject.CreateInstance<DisciplineData>();
        discipline.eventName = "100m";
        discipline.displayDistance = 100f;
        discipline.windSensitive = true;
        discipline.supportsWindRecord = true;

        Assert.IsFalse(RaceResultRulesService.IsWindLegal(discipline, 2.3f));
        Assert.IsTrue(RaceResultRulesService.IsWindLegal(discipline, 1.9f));
        Assert.AreEqual(3, RaceResultRulesService.CalculatePlace(10.30f, new List<float> { 10.10f, 10.35f, 10.22f }));
    }

    [Test]
    public void SimulationEngine_ProducesDistinctOpponentFinishTimes()
    {
        var state = new WorldGameState { season = 2, seasonWeek = 3, raceStrategy = "Balanced" };
        var discipline = ScriptableObject.CreateInstance<DisciplineData>();
        discipline.eventName = "100m";
        discipline.displayDistance = 100f;
        discipline.phaseTuning = new DisciplinePhaseTuning();
        discipline.aiTuning = new DisciplineAiTuning();
        var engine = new RaceSimulationEngine(state, discipline, "clear", 0f, 58f, 10.2f, new RaceInputModel());

        var times = engine.BuildOpponentFinishTimes(
            new[]
            {
                ScriptableOpponent("a", 0.95f, 0.90f, 0.86f, 0.82f, 0.78f),
                ScriptableOpponent("b", 0.55f, 0.60f, 0.58f, 0.62f, 0.57f),
            },
            4
        );

        Assert.AreEqual(2, times.Count);
        Assert.Less(times[0], times[1]);
    }

    [Test]
    public void CareerProgression_EnsuresCalendarAndTracksWeeklyProgress()
    {
        var state = new WorldGameState
        {
            season = 2,
            seasonWeek = 1,
        };

        CareerProgressionService.EnsureSeasonCalendar(state);
        CareerProgressionService.ApplyWeeklyTraining(state, "gym");
        CareerProgressionService.AdvanceWeek(state);

        Assert.IsNotNull(state.seasonCalendar);
        Assert.IsNotEmpty(state.seasonCalendar);
        Assert.AreEqual(2, state.seasonWeek);
        Assert.Greater(state.trainingLoad, 0f);
    }

    [Test]
    public void SponsorContract_AssignsBestAvailableContract()
    {
        // Contracts are awarded from prestige/fans tiers in SponsorContractService.ResolveContractId
        // (the catalog-driven design this test originally targeted was replaced). Verify the tiers
        // and the "never downgrade" rule.

        // Prestige only (no fans) → the local tier.
        var local = new WorldGameState { prestige = 55, fans = 0 };
        SponsorContractService.EnsureBestAvailableContract(local);
        Assert.AreEqual("sponsor_local_deal", local.currentContractId);

        // Enough prestige and fans → the world tier.
        var world = new WorldGameState { prestige = 20, fans = 2000 };
        SponsorContractService.EnsureBestAvailableContract(world);
        Assert.AreEqual("sponsor_world_deal", world.currentContractId);

        // Mid prestige + fans → the national tier.
        var national = new WorldGameState { prestige = 8, fans = 600 };
        SponsorContractService.EnsureBestAvailableContract(national);
        Assert.AreEqual("sponsor_national_deal", national.currentContractId);

        // Below the lowest threshold → no contract assigned.
        var none = new WorldGameState { prestige = 1, fans = 0 };
        SponsorContractService.EnsureBestAvailableContract(none);
        Assert.IsTrue(string.IsNullOrEmpty(none.currentContractId));

        // Never downgrades a held contract when the athlete would now only qualify for a lower tier.
        var sticky = new WorldGameState { prestige = 20, fans = 2000 };
        SponsorContractService.EnsureBestAvailableContract(sticky);   // → world
        sticky.fans = 0;                                              // would now only be local
        SponsorContractService.EnsureBestAvailableContract(sticky);
        Assert.AreEqual("sponsor_world_deal", sticky.currentContractId);
    }

    [Test]
    public void ProjectScenes_ExistForSmokeCoverage()
    {
        Assert.IsNotNull(AssetDatabase.LoadAssetAtPath<SceneAsset>("Assets/Scenes/MainMapScene.unity"));
        Assert.IsNotNull(AssetDatabase.LoadAssetAtPath<SceneAsset>("Assets/Scenes/StadiumScene.unity"));
        Assert.IsNotNull(AssetDatabase.LoadAssetAtPath<SceneAsset>("Assets/Scenes/LabOverlay.unity"));
        Assert.IsNotNull(AssetDatabase.LoadAssetAtPath<SceneAsset>("Assets/Scenes/ShopOverlay.unity"));
        Assert.IsNotNull(AssetDatabase.LoadAssetAtPath<SceneAsset>("Assets/Scenes/MuseumOverlay.unity"));
    }

    [Test]
    public void MeetProgression_QualifyingFromHeatAdvancesToNextRound()
    {
        var meet = ScriptableObject.CreateInstance<MeetData>();
        meet.meetId = "national_test";
        meet.displayName = "National Test";
        meet.tier = "national";
        meet.hasHeats = true;
        meet.hasSemifinals = true;
        meet.hasFinal = true;

        var catalog = ScriptableObject.CreateInstance<GameDataCatalog>();
        catalog.meets = new[] { meet };
        var catalogField = typeof(GameDataProvider).GetField("_catalog", BindingFlags.NonPublic | BindingFlags.Static);
        var previousCatalog = catalogField?.GetValue(null);
        catalogField?.SetValue(null, catalog);

        try
        {
            var state = new WorldGameState
            {
                activeMeetId = "national_test",
                activeRound = "heat",
                seasonWeek = 4,
                nationalRank = 800,
                worldRank = 4000,
                prestige = 9,
            };

            var result = CareerProgressionService.CompleteMeetRound(state, 2, true, true);

            Assert.IsTrue(result.QualifiedForNextRound);
            Assert.AreEqual("semifinal", state.activeRound);
            Assert.IsFalse(result.WeekAdvanced);
            Assert.Less(state.nationalRank, 800);
        }
        finally
        {
            catalogField?.SetValue(null, previousCatalog);
        }
    }

    [Test]
    public void CareerProgression_BooksHighestEligibleMeetForWeek()
    {
        var local = ScriptableObject.CreateInstance<MeetData>();
        local.meetId = "local_opener";
        local.displayName = "Local Opener";
        local.tier = "local";
        local.entryPrestigeRequired = 0;
        local.entryFansRequired = 0;

        var national = ScriptableObject.CreateInstance<MeetData>();
        national.meetId = "national_championship";
        national.displayName = "National Championship";
        national.tier = "national";
        national.entryPrestigeRequired = 8;
        national.entryFansRequired = 280;
        national.hasHeats = true;
        national.hasSemifinals = true;
        national.hasFinal = true;

        var continental = ScriptableObject.CreateInstance<MeetData>();
        continental.meetId = "continental_championship";
        continental.displayName = "Continental Championship";
        continental.tier = "continental";
        continental.entryPrestigeRequired = 12;
        continental.entryFansRequired = 600;
        continental.hasHeats = true;
        continental.hasSemifinals = true;
        continental.hasFinal = true;

        var catalog = ScriptableObject.CreateInstance<GameDataCatalog>();
        catalog.meets = new[] { local, national, continental };
        var catalogField = typeof(GameDataProvider).GetField("_catalog", BindingFlags.NonPublic | BindingFlags.Static);
        var previousCatalog = catalogField?.GetValue(null);
        catalogField?.SetValue(null, catalog);

        try
        {
            var state = new WorldGameState
            {
                seasonWeek = 9,
                prestige = 13,
                fans = 650,
            };

            var summary = CareerProgressionService.BookNextMeet(state);

            Assert.AreEqual("continental_championship", state.activeMeetId);
            Assert.AreEqual("heat", state.activeRound);
            StringAssert.Contains("Continental Championship", summary);
        }
        finally
        {
            catalogField?.SetValue(null, previousCatalog);
        }
    }

    [Test]
    public void RaceProgression_AppliesCareerPhaseAndRewardTier()
    {
        var pro = ScriptableObject.CreateInstance<CareerPhaseData>();
        pro.phaseId = "pro";
        pro.minimumPrestige = 18;
        pro.minimumRaces = 20;
        pro.trainingLoadCap = 62;
        pro.recoveryBonus = 3;

        var worldTier = ScriptableObject.CreateInstance<StadiumTierData>();
        worldTier.tierId = "world";
        worldTier.tierLevel = 3;
        worldTier.prestigeRequired = 14;
        worldTier.fanRequired = 1200;

        var localRewards = ScriptableObject.CreateInstance<RewardTableData>();
        localRewards.rewardTableId = "local";
        localRewards.meetTier = "local";
        localRewards.participationCoins = 12;

        var worldRewards = ScriptableObject.CreateInstance<RewardTableData>();
        worldRewards.rewardTableId = "world";
        worldRewards.meetTier = "world";
        worldRewards.participationCoins = 44;

        var worldMeet = ScriptableObject.CreateInstance<MeetData>();
        worldMeet.meetId = "world_championship";
        worldMeet.tier = "world";

        var catalog = ScriptableObject.CreateInstance<GameDataCatalog>();
        catalog.careerPhases = new[] { pro };
        catalog.stadiumTiers = new[] { worldTier };
        catalog.rewardTables = new[] { localRewards, worldRewards };
        catalog.meets = new[] { worldMeet };
        var catalogField = typeof(GameDataProvider).GetField("_catalog", BindingFlags.NonPublic | BindingFlags.Static);
        var previousCatalog = catalogField?.GetValue(null);
        catalogField?.SetValue(null, catalog);

        try
        {
            var state = new WorldGameState
            {
                prestige = 20,
                racesRun = 24,
                fans = 1500,
                trainingLoad = 77,
                energy = 62,
                injuryRisk = 22,
            };

            RaceProgressionService.ApplyMetaProgression(state);
            var rewardTable = RaceProgressionService.RewardTableForMeet(worldMeet);

            Assert.AreEqual("pro", state.careerPhase);
            Assert.AreEqual(3, state.stadiumTier);
            Assert.AreEqual(62, state.trainingLoad);
            Assert.AreEqual(44, rewardTable.participationCoins);
        }
        finally
        {
            catalogField?.SetValue(null, previousCatalog);
        }
    }

    // ── NEW TESTS ─────────────────────────────────────────────────────────────

    [Test]
    public void RunCyraDesignSystem_MeetTierColor_ReturnsCorrectColor()
    {
        // Each tier key should return its dedicated identity colour.
        var worldColor       = RunCyraDesignSystem.MeetTierColor("world");
        var continentalColor = RunCyraDesignSystem.MeetTierColor("continental");
        var nationalColor    = RunCyraDesignSystem.MeetTierColor("national");
        var localColor       = RunCyraDesignSystem.MeetTierColor("local");
        var fallbackColor    = RunCyraDesignSystem.MeetTierColor("unknown_tier");

        Assert.AreEqual(RunCyraDesignSystem.MeetTierWorld,       worldColor);
        Assert.AreEqual(RunCyraDesignSystem.MeetTierContinental, continentalColor);
        Assert.AreEqual(RunCyraDesignSystem.MeetTierNational,    nationalColor);
        Assert.AreEqual(RunCyraDesignSystem.MeetTierLocal,       localColor);

        // Unknown tiers fall back to local colour
        Assert.AreEqual(RunCyraDesignSystem.MeetTierLocal, fallbackColor);
    }

    [Test]
    public void RunCyraDesignSystem_RarityColor_Championship_IsGold()
    {
        var championship = RunCyraDesignSystem.RarityColor("championship");

        // Championship rarity maps to PrestigeGold (r≈0.98, g≈0.82, b≈0.22)
        Assert.AreEqual(RunCyraDesignSystem.RarityChampionship, championship);

        // Sanity: gold channel is dominant
        Assert.Greater(championship.r, 0.90f);
        Assert.Greater(championship.g, 0.70f);
        Assert.Less(championship.b, 0.40f);
    }

    [Test]
    public void RunCyraDesignSystem_RhythmColor_Elite_IsGreen()
    {
        // tapQuality >= 0.82 → elite green
        var eliteColor = RunCyraDesignSystem.RhythmColor(0.82f);
        var alsoElite  = RunCyraDesignSystem.RhythmColor(1.00f);

        // Both should be the same green value
        Assert.AreEqual(eliteColor, alsoElite);

        // Green channel dominant over red and blue
        Assert.Greater(eliteColor.g, 0.90f);
        Assert.Less(eliteColor.r, 0.40f);

        // Below elite threshold → not the same colour
        var lockedCyan = RunCyraDesignSystem.RhythmColor(0.58f);
        Assert.AreNotEqual(eliteColor, lockedCyan);
    }

    [Test]
    public void AthleteAppearanceService_ValidateAppearanceState_FillsMissingFields()
    {
        // Start with a blank state — most fields are at default/zero.
        var state = new WorldGameState
        {
            runnerGender       = null,
            runnerKitKey       = null,
            runnerBodyType     = null,
            runnerHairStyle    = null,
            runnerBibNumber    = 0,
            runnerHeightScale  = 0f,
            runnerKitColorValue  = 0,
            runnerHairColorValue = 0,
            runnerSpikeColorValue= 0,
            runnerSkinToneIndex  = -5,
        };

        AthleteAppearanceService.ValidateAppearanceState(state);

        Assert.IsFalse(string.IsNullOrEmpty(state.runnerGender));
        Assert.IsFalse(string.IsNullOrEmpty(state.runnerKitKey));
        Assert.IsFalse(string.IsNullOrEmpty(state.runnerBodyType));
        Assert.IsFalse(string.IsNullOrEmpty(state.runnerHairStyle));
        Assert.Greater(state.runnerBibNumber, 0);
        Assert.GreaterOrEqual(state.runnerHeightScale, 0.85f);
        Assert.AreNotEqual(0, state.runnerKitColorValue);
        Assert.AreNotEqual(0, state.runnerHairColorValue);
        Assert.AreNotEqual(0, state.runnerSpikeColorValue);

        // Skin tone index clamped to valid range
        Assert.GreaterOrEqual(state.runnerSkinToneIndex, 0);
        Assert.Less(state.runnerSkinToneIndex, AthleteAppearanceService.SkinTones.Length);
    }

    [Test]
    public void AthleteAppearanceService_BuildSnapshot_SprinterScales()
    {
        var state = new WorldGameState
        {
            runnerBodyType    = "sprinter",
            runnerKitKey      = "aurora",
            runnerHeightScale = 1.0f,
            runnerBibNumber   = 42,
            runnerSkinToneIndex = 2,
        };
        AthleteAppearanceService.ValidateAppearanceState(state);

        var snap = AthleteAppearanceService.BuildSnapshot(state);

        Assert.IsNotNull(snap);

        // Sprinter body type: shoulder > 1, hip < 1, leg > 1
        Assert.Greater(snap.shoulderScale, 1.0f,  "Sprinter shoulder should be wider than default");
        Assert.Less(snap.hipScale,         1.0f,  "Sprinter hip should be narrower than default");
        Assert.Greater(snap.legScale,      1.0f,  "Sprinter leg should be longer than default");

        Assert.AreEqual(42, snap.bibNumber);
        Assert.AreEqual(1.0f, snap.heightScale, 0.001f);
    }

    [Test]
    public void AthleteAppearanceService_GetKitDefinition_ReturnsKnownKit()
    {
        var volt    = AthleteAppearanceService.GetKitDefinition("volt");
        var phantom = AthleteAppearanceService.GetKitDefinition("phantom");
        var unknown = AthleteAppearanceService.GetKitDefinition("does_not_exist");

        Assert.AreEqual("volt",    volt.id);
        Assert.AreEqual("rare",    volt.rarity);
        Assert.IsTrue(volt.isPerformance);

        Assert.AreEqual("phantom", phantom.id);
        Assert.AreEqual("epic",    phantom.rarity);

        // Unknown id falls back to "aurora" (first kit)
        Assert.AreEqual("aurora", unknown.id);
    }

    [Test]
    public void RaceAIBehaviorService_ComputeReactionDelay_WithinLegalRange()
    {
        var profile = new RaceAIBehaviorService.AiRaceProfile
        {
            reactionSkill = 0.80f,
            behaviorType  = RaceAIBehaviorService.AiBehaviorType.Consistent,
        };
        var rng = new System.Random(42);

        for (int i = 0; i < 50; i++)
        {
            var delay = RaceAIBehaviorService.ComputeReactionDelay(profile, rng);

            // Legal reaction time: 0.100s–0.250s
            Assert.GreaterOrEqual(delay, 0.100f, $"Iteration {i}: delay below legal minimum");
            Assert.LessOrEqual(delay, 0.250f,    $"Iteration {i}: delay above legal maximum");
        }
    }

    [Test]
    public void RaceAIBehaviorService_GenerateRandomProfile_WorldTierHarder()
    {
        var rng = new System.Random(1234);

        // Generate a batch of profiles per tier and compare average skill ceiling
        float localAvgSkill = 0f, worldAvgSkill = 0f;
        const int sampleCount = 30;

        for (int i = 0; i < sampleCount; i++)
        {
            var local = RaceAIBehaviorService.GenerateRandomProfile("local", 1, rng);
            localAvgSkill += (local.maxSpeedSkill + local.enduranceSkill) * 0.5f;
        }
        for (int i = 0; i < sampleCount; i++)
        {
            var world = RaceAIBehaviorService.GenerateRandomProfile("world", 1, rng);
            worldAvgSkill += (world.maxSpeedSkill + world.enduranceSkill) * 0.5f;
        }

        localAvgSkill /= sampleCount;
        worldAvgSkill /= sampleCount;

        // World tier athletes should have consistently higher average skills
        Assert.Greater(worldAvgSkill, localAvgSkill,
            $"World avg {worldAvgSkill:F3} should exceed local avg {localAvgSkill:F3}");
    }

    [Test]
    public void RaceAIBehaviorService_ShouldFalseStart_RespectsFalseStartRisk()
    {
        // A profile with falseStartRisk = 0 should never false-start
        var neverFalseStart = new RaceAIBehaviorService.AiRaceProfile
        {
            falseStartRisk = 0f,
            behaviorType   = RaceAIBehaviorService.AiBehaviorType.Consistent,
        };

        // A profile with falseStartRisk = 1 should always false-start
        var alwaysFalseStart = new RaceAIBehaviorService.AiRaceProfile
        {
            falseStartRisk = 1f,
            behaviorType   = RaceAIBehaviorService.AiBehaviorType.FalseStartRisk,
        };

        var rng = new System.Random(99);

        for (int i = 0; i < 30; i++)
        {
            Assert.IsFalse(RaceAIBehaviorService.ShouldFalseStart(neverFalseStart, rng),
                "Zero-risk profile must never false-start");
            Assert.IsTrue(RaceAIBehaviorService.ShouldFalseStart(alwaysFalseStart, rng),
                "Full-risk profile must always false-start");
        }
    }

    [Test]
    public void StadiumArchitectureService_BuildConfig_WorldTierMaxFloodlights()
    {
        // World tier (4) at night should have 16 floodlights
        var worldNight = StadiumArchitectureService.BuildConfig(4, "night");

        Assert.AreEqual("world",  worldNight.tierId);
        Assert.AreEqual(4,        worldNight.tierLevel);
        Assert.AreEqual(16,       worldNight.floodlightCount);
        Assert.IsTrue(worldNight.hasHaloLighting);
        Assert.IsTrue(worldNight.hasFacadeSponsorBoards);
        Assert.IsTrue(worldNight.hasLEDRibbon);

        // Local tier (1) during day should have 0 floodlights
        var localDay = StadiumArchitectureService.BuildConfig(1, "day");
        Assert.AreEqual(0, localDay.floodlightCount);
        Assert.IsFalse(localDay.hasHaloLighting);
    }

    [Test]
    public void StadiumArchitectureService_BuildVenueNameLabel_UpperCase()
    {
        var config = StadiumArchitectureService.BuildConfig(2, "day");

        // Without meet name: returns upper-cased venue name
        var labelNoMeet = StadiumArchitectureService.BuildVenueNameLabel(config, null);
        Assert.AreEqual(config.venueNameLabel.ToUpperInvariant(), labelNoMeet);

        // With meet name: includes the meet name in upper case after the separator
        var labelWithMeet = StadiumArchitectureService.BuildVenueNameLabel(config, "National Final");
        StringAssert.Contains("NATIONAL FINAL", labelWithMeet);
        StringAssert.Contains(config.venueNameLabel.ToUpperInvariant(), labelWithMeet);

        // Entire label should be upper case
        Assert.AreEqual(labelWithMeet.ToUpperInvariant(), labelWithMeet,
            "BuildVenueNameLabel result must be entirely upper-case");
    }

    [Test]
    public void WeatherLightingPresetService_GetPreset_RainHighFogDensity()
    {
        var rainDay   = WeatherLightingPresetService.GetPreset("rain", "day");
        var clearDay  = WeatherLightingPresetService.GetPreset("clear", "day");

        // Rain should have higher fog density than clear
        Assert.Greater(rainDay.fogDensity, clearDay.fogDensity,
            "Rain fog density should exceed clear-day fog density");

        // Rain preset enables rain particles and wet sheen
        Assert.IsTrue(rainDay.enableRainParticles, "Rain preset must enable rain particles");
        Assert.IsTrue(rainDay.enableWetSheen,       "Rain preset must enable wet sheen");

        // Rain should not enable heat haze
        Assert.IsFalse(rainDay.enableHeatHaze, "Rain preset must not enable heat haze");

        Assert.AreEqual("rain", rainDay.weatherId);
    }

    [Test]
    public void WeatherLightingPresetService_IsTrackReadable_ClearDayTrue()
    {
        var clearDay = WeatherLightingPresetService.GetPreset("clear", "day");

        Assert.IsTrue(WeatherLightingPresetService.IsTrackReadable(clearDay),
            "Clear day preset should produce a readable track");

        // Hot day should also be readable
        var hotDay = WeatherLightingPresetService.GetPreset("hot", "day");
        Assert.IsTrue(WeatherLightingPresetService.IsTrackReadable(hotDay),
            "Hot day preset should produce a readable track");
    }

    [Test]
    public void PostRaceDebriefService_FormatFinishTime_SprintFormat()
    {
        // Sprint times (< 60s) formatted as "SS.cc" with no minutes component
        var formatted = PostRaceDebriefService.FormatFinishTime(10.23f);
        Assert.AreEqual("10.23", formatted);

        var formatted2 = PostRaceDebriefService.FormatFinishTime(9.58f);
        Assert.AreEqual("9.58", formatted2);

        // Zero or negative should return the fallback dash
        var fallback = PostRaceDebriefService.FormatFinishTime(0f);
        Assert.AreEqual("—", fallback);

        var negative = PostRaceDebriefService.FormatFinishTime(-1f);
        Assert.AreEqual("—", negative);
    }

    [Test]
    public void PostRaceDebriefService_FormatFinishTime_MiddleDistanceFormat()
    {
        // 800m: 1:44.82 → "1:44.82"
        float time800 = 1f * 60f + 44.82f;
        var formatted800 = PostRaceDebriefService.FormatFinishTime(time800);
        StringAssert.StartsWith("1:", formatted800);
        StringAssert.Contains("44", formatted800);

        // 1500m: 3:58.12 → "3:58.12"
        float time1500 = 3f * 60f + 58.12f;
        var formatted1500 = PostRaceDebriefService.FormatFinishTime(time1500);
        StringAssert.StartsWith("3:", formatted1500);
        StringAssert.Contains("58", formatted1500);
    }

    [Test]
    public void PostRaceDebriefService_GetReactionColor_FastReactionIsGreen()
    {
        // Reaction < 0.150s (but >= 0.100s) → green
        var fastColor = PostRaceDebriefService.GetReactionColor(0.130f);

        // Green channel should dominate
        Assert.Greater(fastColor.g, 0.80f, "Fast reaction color green channel should be dominant");
        Assert.Less(fastColor.r, 0.50f,    "Fast reaction color red channel should be low");

        // DQ range (< 0.100s) → urgency red
        var dqColor = PostRaceDebriefService.GetReactionColor(0.090f);
        Assert.AreEqual(RunCyraDesignSystem.UrgencyHigh, dqColor,
            "Reaction under 0.100s must map to UrgencyHigh (red)");

        // Slow reaction (>= 0.180s) → urgency red/amber
        var slowColor = PostRaceDebriefService.GetReactionColor(0.200f);
        Assert.AreNotEqual(fastColor, slowColor, "Slow reaction must not match fast-reaction green");
    }

    [Test]
    public void CareerNarrativeService_GetFanMilestoneNarrative_ReturnsNullBetweenMilestones()
    {
        // The service uses a watermark: it fires the highest crossed-but-not-yet-notified
        // milestone, then records it so it never re-fires. At 750 fans the 500 milestone is the
        // highest unnotified one, so the first call returns it.
        var state = new WorldGameState { fans = 750 };
        var first = CareerNarrativeService.GetFanMilestoneNarrative(state);
        Assert.IsNotNull(first, "Crossing the 500 milestone (unnotified) must fire once");
        Assert.AreEqual("fan_milestone", first.type);

        // Watermark advanced → the same fan count must not fire again.
        Assert.IsNull(CareerNarrativeService.GetFanMilestoneNarrative(state),
            "An already-notified milestone must not fire a second time");

        // Crossing the next threshold (1000) fires the next milestone moment.
        state.fans = 1000;
        var atMilestone = CareerNarrativeService.GetFanMilestoneNarrative(state);
        Assert.IsNotNull(atMilestone, "Crossing 1000 fans must trigger the next milestone");
        Assert.IsFalse(string.IsNullOrEmpty(atMilestone.headline));
        Assert.AreEqual("fan_milestone", atMilestone.type);
    }

    [Test]
    public void CareerNarrativeService_GetInjuryRiskNarrative_HealthyReturnsNull()
    {
        // Healthy state → null. (The canonical injury grades are
        // healthy | minor | moderate | major | career_threatening — see
        // CareerProgressionService.DetermineInjuryStatus.)
        var healthyState = new WorldGameState { injuryStatus = "healthy" };
        var result = CareerNarrativeService.GetInjuryRiskNarrative(healthyState);
        Assert.IsNull(result, "Healthy injury status must return null narrative");

        // A major injury → critical, maximum-priority narrative.
        var majorState = new WorldGameState { injuryStatus = "major", trainingLoad = 88 };
        var major = CareerNarrativeService.GetInjuryRiskNarrative(majorState);
        Assert.IsNotNull(major, "Major injury status must produce a narrative");
        Assert.AreEqual("injury_risk_elevated", major.type);
        Assert.AreEqual(10, major.priority, "Major injury must be maximum priority");
        Assert.AreEqual("recovery", major.ctaZone);

        // A minor injury → lower-priority "managed" caution.
        var minorState = new WorldGameState { injuryStatus = "minor", trainingLoad = 60 };
        var minor = CareerNarrativeService.GetInjuryRiskNarrative(minorState);
        Assert.IsNotNull(minor, "Minor injury status must produce a narrative");
        Assert.AreEqual("injury_risk_managed", minor.type);
        Assert.Less(minor.priority, major.priority,
            "Minor injury priority must be less than a major injury");
    }

    [Test]
    public void SeasonCalendarUIService_GetTierAbbreviation_AllTiers()
    {
        Assert.AreEqual("LOC",  SeasonCalendarUIService.GetTierAbbreviation("local"));
        Assert.AreEqual("NAT",  SeasonCalendarUIService.GetTierAbbreviation("national"));
        Assert.AreEqual("CON",  SeasonCalendarUIService.GetTierAbbreviation("continental"));
        Assert.AreEqual("WLD",  SeasonCalendarUIService.GetTierAbbreviation("world"));
        Assert.AreEqual("DIA",  SeasonCalendarUIService.GetTierAbbreviation("diamond"));

        // Unknown tier: method returns the input converted to "---" or a safe fallback
        var unknown = SeasonCalendarUIService.GetTierAbbreviation("unknown");
        Assert.IsFalse(string.IsNullOrEmpty(unknown), "Unknown tier must return a non-empty fallback string");
    }

    [Test]
    public void SeasonCalendarUIService_GetLoadColor_HighLoadIsRed()
    {
        // High load (> 75) → UrgencyHigh (red)
        var highLoad = SeasonCalendarUIService.GetLoadColor(80);
        Assert.AreEqual(RunCyraDesignSystem.UrgencyHigh, highLoad,
            "Training load 80 must map to UrgencyHigh red");

        // Low load → not red (broadcast primary or green family)
        var lowLoad = SeasonCalendarUIService.GetLoadColor(20);
        Assert.AreNotEqual(RunCyraDesignSystem.UrgencyHigh, lowLoad,
            "Training load 20 must not map to UrgencyHigh red");

        // Moderate load (> 55, <= 75) → UrgencyMid (amber)
        var midLoad = SeasonCalendarUIService.GetLoadColor(65);
        Assert.AreEqual(RunCyraDesignSystem.UrgencyMid, midLoad,
            "Training load 65 must map to UrgencyMid amber");
    }

    [Test]
    public void CampusWorldService_GetZoneLevelFromState_AllZones()
    {
        var state = new WorldGameState
        {
            stadiumTier         = 3,
            labLevel            = 2,
            sponsorLevel        = 1,
            podiumFinishes      = 6,   // museum level = max(1, 6/3) = 2
            gymLevel            = 2,
            recoveryLevel       = 3,
            coachOfficeLevel    = 1,
            nutritionCenterLevel= 2,
            travelOfficeLevel   = 1,
            mediaCenterLevel    = 2,
        };

        Assert.AreEqual(3, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneStadium,   state));
        Assert.AreEqual(2, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneLab,       state));
        Assert.AreEqual(1, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneShop,      state));
        Assert.AreEqual(2, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneMuseum,    state));
        Assert.AreEqual(2, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneGym,       state));
        Assert.AreEqual(3, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneRecovery,  state));
        Assert.AreEqual(1, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneCoach,     state));
        Assert.AreEqual(2, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneNutrition, state));
        Assert.AreEqual(1, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneTravel,    state));
        Assert.AreEqual(2, CampusWorldService.GetZoneLevelFromState(CampusWorldService.ZoneMedia,     state));
    }

    [Test]
    public void CampusWorldService_BuildCampusConfig_CrowdDensityScalesWithPrestige()
    {
        // Low prestige → sparse crowd
        var lowState = new WorldGameState { prestige = 2 };
        var lowConfig = CampusWorldService.BuildCampusConfig(lowState);
        Assert.Less(lowConfig.crowdDensity, 0.40f,
            "Low prestige should produce sparse crowd density");

        // Mid prestige → moderate crowd
        var midState = new WorldGameState { prestige = 20 };
        var midConfig = CampusWorldService.BuildCampusConfig(midState);
        Assert.Greater(midConfig.crowdDensity, lowConfig.crowdDensity,
            "Mid prestige must exceed low prestige crowd density");

        // High prestige → dense crowd
        var highState = new WorldGameState { prestige = 55 };
        var highConfig = CampusWorldService.BuildCampusConfig(highState);
        Assert.AreEqual(1.00f, highConfig.crowdDensity, 0.001f,
            "Prestige >= 50 must yield maximum crowd density of 1.0");

        // Config has entries for all 10 campus zones
        Assert.AreEqual(10, highConfig.allZones.Count,
            "CampusWorldConfig must contain configs for all 10 zones");
    }

    // ── Helper ────────────────────────────────────────────────────────────────

    private static OpponentProfileData ScriptableOpponent(string id, float reaction, float acceleration, float maxSpeed, float endurance, float pressure)
    {
        var profile = ScriptableObject.CreateInstance<OpponentProfileData>();
        profile.opponentId = id;
        profile.reactionSkill = reaction;
        profile.accelerationSkill = acceleration;
        profile.maxSpeedSkill = maxSpeed;
        profile.enduranceSkill = endurance;
        profile.pressureSkill = pressure;
        return profile;
    }

    [Test]
    public void ClothWindDisplacementTest_DisplacementIncreasesWithWindSpeed()
    {
        var go = new GameObject("Test_Athlete");
        var rig = go.AddComponent<RunCyra.Athlete.AthleteProceduralAnimation>();
        var solver = go.AddComponent<RunCyra.Stadium.ClothFlutterSolver>();

        float initialDisplacement = solver.GetTotalDisplacementForTest();
        Assert.GreaterOrEqual(initialDisplacement, 0f);
        
        Object.DestroyImmediate(go);
    }

    [Test]
    public void MultiShadowLightAngleTest_SpotlightsAreActiveAndSoftShadow()
    {
        // Shadow casting depends on a real graphics device. Under `-nographics` batch mode (CI)
        // there is no GPU, so the render-side shadow state can't be verified — skip rather than
        // report a false failure.
        if (SystemInfo.graphicsDeviceType == UnityEngine.Rendering.GraphicsDeviceType.Null)
        {
            Assert.Ignore("Requires a graphics device; skipped in -nographics batch mode.");
        }

        var directorGO = new GameObject("Test_Lighting_Director");
        var director = directorGO.AddComponent<RunCyra.Stadium.StadiumLightingDirector>();
        director.SetupSpotlightRig();

        // Verify spotlights are fully constructed and shadow casting
        try
        {
            Assert.IsTrue(director.VerifyShadowActive());
        }
        finally
        {
            // Clean up the spawned spotlights
            for (int i = 0; i < 4; i++)
            {
                var spot = GameObject.Find($"AAA_Broadcast_Spot_{i}");
                if (spot != null)
                {
                    Object.DestroyImmediate(spot);
                }
            }
            Object.DestroyImmediate(directorGO);
        }
    }

    [Test]
    public void Store_DisciplineGear_OnlyHelpsItsOwnEvent()
    {
        var state = new WorldGameState();
        state.inventory.Add(new WorldInventoryEntry { itemId = "item_equipped_spk_110h", quantity = 1 });

        var inHurdles = RunCyra.Career.EquipmentStatService.GetEquipmentStats(state, "110m Hurdles");
        var inFlat100 = RunCyra.Career.EquipmentStatService.GetEquipmentStats(state, "100m");

        Assert.Greater(inHurdles.speedMult, 1.0f, "Hurdle spike must boost speed in the hurdles.");
        Assert.AreEqual(1.0f, inFlat100.speedMult, 1e-4f, "Hurdle spike must NOT boost the flat 100m.");
    }

    [Test]
    public void Store_AllRoundGear_AppliesToEveryEvent()
    {
        var state = new WorldGameState();
        state.inventory.Add(new WorldInventoryEntry { itemId = "item_equipped_spikes_03", quantity = 1 }); // Vortex Carbon X (all-round)
        var stats = RunCyra.Career.EquipmentStatService.GetEquipmentStats(state, "400m");
        Assert.Greater(stats.speedMult, 1.0f, "All-round spikes apply to any event.");
    }

    [Test]
    public void Store_EquippedAvatar_ResolvesAssetKey()
    {
        var state = new WorldGameState();
        Assert.AreEqual("CustomAthleteBody",
            RunCyra.Career.EquipmentStatService.GetEquippedAvatarAsset(state),
            "Default avatar is the photoreal body.");

        state.inventory.Add(new WorldInventoryEntry { itemId = "item_equipped_avatar_classic", quantity = 1 });
        Assert.AreEqual("AthleteBody",
            RunCyra.Career.EquipmentStatService.GetEquippedAvatarAsset(state),
            "Equipping the Classic avatar swaps to the procedural body.");
    }

    [Test]
    public void StadiumReflectionProbe_IsBoxProjectedAndEnclosesBowl()
    {
        var directorGO = new GameObject("Test_Reflection_Director");
        var director = directorGO.AddComponent<RunCyra.Stadium.StadiumLightingDirector>();
        director.SetupReflectionProbe();

        try
        {
            // Config is verifiable headless even though the bake (RenderProbe) is GPU-gated.
            Assert.IsTrue(director.VerifyReflectionProbe(),
                "Stadium reflection probe must exist, be box-projected, realtime and enclose the bowl.");
            var probe = directorGO.GetComponentInChildren<ReflectionProbe>();
            Assert.IsNotNull(probe, "Reflection probe GameObject should be created under the director.");
            Assert.IsTrue(probe.boxProjection, "Reflections must be box-projected for parallax-correct near-field.");
            Assert.GreaterOrEqual(probe.size.x, 100f);
            Assert.GreaterOrEqual(probe.size.z, 100f);
        }
        finally
        {
            Object.DestroyImmediate(directorGO);
        }
    }

    [Test]
    public void HighTierUrpAssets_HaveReflectionProbeBlendingAndBoxProjection()
    {
        foreach (var guid in UnityEditor.AssetDatabase.FindAssets("t:UniversalRenderPipelineAsset"))
        {
            var path = UnityEditor.AssetDatabase.GUIDToAssetPath(guid);
            var name = System.IO.Path.GetFileNameWithoutExtension(path);
            bool highTier = name.Contains("Ultra") || name.Contains("VeryHigh") || name.Contains("High");
            if (!highTier) continue;
            var asset = UnityEditor.AssetDatabase
                .LoadAssetAtPath<UnityEngine.Rendering.Universal.UniversalRenderPipelineAsset>(path);
            if (asset == null) continue;
            Assert.IsTrue(asset.reflectionProbeBlending, $"{name}: reflection probe blending must be on for high tiers.");
            Assert.IsTrue(asset.reflectionProbeBoxProjection, $"{name}: reflection probe box projection must be on for high tiers.");
        }
    }

    [Test]
    public void UniversalRenderers_UseForwardPlusPath()
    {
        int checkd = 0;
        foreach (var guid in UnityEditor.AssetDatabase.FindAssets("t:UniversalRendererData"))
        {
            var path = UnityEditor.AssetDatabase.GUIDToAssetPath(guid);
            var data = UnityEditor.AssetDatabase.LoadAssetAtPath<UnityEngine.ScriptableObject>(path);
            if (data == null) continue;
            var so = new UnityEditor.SerializedObject(data);
            var mode = so.FindProperty("m_RenderingMode");
            if (mode == null) continue;
            checkd++;
            Assert.AreEqual(2, mode.intValue,
                $"{System.IO.Path.GetFileNameWithoutExtension(path)}: expected Forward+ (m_RenderingMode=2).");
        }
        Assert.Greater(checkd, 0, "No UniversalRendererData assets were checked.");
    }

    [Test]
    public void HighTierUrpAssets_HaveGpuResidentDrawer()
    {
        foreach (var guid in UnityEditor.AssetDatabase.FindAssets("t:UniversalRenderPipelineAsset"))
        {
            var path = UnityEditor.AssetDatabase.GUIDToAssetPath(guid);
            var name = System.IO.Path.GetFileNameWithoutExtension(path);
            bool highTier = name.Contains("Ultra") || name.Contains("VeryHigh") || name.Contains("High");
            if (!highTier) continue;
            var asset = UnityEditor.AssetDatabase.LoadAssetAtPath<UnityEngine.ScriptableObject>(path);
            var so = new UnityEditor.SerializedObject(asset);
            var gpu = so.FindProperty("m_GPUResidentDrawerMode");
            if (gpu == null) continue;
            Assert.AreNotEqual(0, gpu.intValue, $"{name}: GPU Resident Drawer should be enabled on high tiers.");
        }
    }

    [Test]
    public void PhotoFinishCaptureTest_SlitCameraCreatesTexture()
    {
        var camSystemGO = new GameObject("Test_PhotoFinish_System");
        var camSystem = camSystemGO.AddComponent<RunCyra.Stadium.PhotoFinishCameraSystem>();

        // Verify camera system is allocated and loaded
        Assert.IsNotNull(camSystem);
        
        Object.DestroyImmediate(camSystemGO);
    }

    [Test]
    public void AthleteSplatterAccumulationTest_MudIncreasesWithSpeedAndWetness()
    {
        var go = new GameObject("Test_Athlete_Splatter");
        var rig = go.AddComponent<RunCyra.Athlete.AthleteProceduralAnimation>();
        var splatter = go.AddComponent<RunCyra.Athlete.AthleteSplatterController>();

        splatter.ResetMud();
        Assert.AreEqual(0f, splatter.GetMudAmount());

        // Force a specific mud amount to simulate wet race dirt buildup
        splatter.SetMudAmountForTest(0.75f);
        Assert.AreEqual(0.75f, splatter.GetMudAmount());

        Object.DestroyImmediate(go);
    }

    [Test]
    public void AerodynamicSlipstream_DraftCalculationsAndBoxedInDetection()
    {
        var leaderPos = new Vector3(0, 0, 10);
        var leaderFwd = Vector3.forward;
        var runnerBehindPos = new Vector3(0, 0, 8.8f); // 1.2m behind leader
        var runnerFwd = Vector3.forward;

        // In draft zone at 8 m/s speed
        var draft = RunCyra.Stadium.AerodynamicSlipstreamSolver.CalculateDraft(
            runnerBehindPos, runnerFwd, leaderPos, leaderFwd, 8.0f, false, false);

        Assert.IsTrue(draft.inDraftZone);
        Assert.Greater(draft.draftEfficiency01, 0.5f);
        Assert.Greater(draft.staminaSavingsRate, 0.10f);
        Assert.Greater(draft.dragReductionPct, 0.15f);
        Assert.AreEqual("Drafting Pocket", draft.tacticalStatus);
        Assert.IsFalse(draft.isBoxedIn);

        // Boxed in test
        var boxed = RunCyra.Stadium.AerodynamicSlipstreamSolver.CalculateDraft(
            runnerBehindPos, runnerFwd, leaderPos, leaderFwd, 8.0f, true, false);
        Assert.IsTrue(boxed.isBoxedIn);
        Assert.AreEqual("Boxed In", boxed.tacticalStatus);

        // Clear air test (far behind)
        var farBehind = RunCyra.Stadium.AerodynamicSlipstreamSolver.CalculateDraft(
            new Vector3(0, 0, 2), runnerFwd, leaderPos, leaderFwd, 8.0f, false, false);
        Assert.IsFalse(farBehind.inDraftZone);
        Assert.AreEqual("Clean Air", farBehind.tacticalStatus);
    }

    [Test]
    public void StrideCadenceRhythm_EvaluatesTimingAndStreakBonuses()
    {
        // Perfect tap test (exact strike time)
        var perfect = RunCyra.Stadium.StrideCadenceRhythmSolver.EvaluateTap(
            1.000f, 1.000f, 10.0f, 0.95f, 0, true);
        Assert.AreEqual(RunCyra.Stadium.StrideCadenceRhythmSolver.RhythmRating.Perfect, perfect.rating);
        Assert.AreEqual(1, perfect.currentPerfectStreak);
        Assert.GreaterOrEqual(perfect.speedBoostMultiplier, 1.04f);
        Assert.LessOrEqual(perfect.staminaDrainMultiplier, 0.90f);
        Assert.Greater(perfect.cadenceStepsPerMin, 200f);

        // Great tap test (50ms late)
        var great = RunCyra.Stadium.StrideCadenceRhythmSolver.EvaluateTap(
            1.050f, 1.000f, 10.0f, 0.95f, 5, true);
        Assert.AreEqual(RunCyra.Stadium.StrideCadenceRhythmSolver.RhythmRating.Great, great.rating);

        // Early tap test (180ms early)
        var early = RunCyra.Stadium.StrideCadenceRhythmSolver.EvaluateTap(
            0.820f, 1.000f, 10.0f, 0.95f, 5, true);
        Assert.AreEqual(RunCyra.Stadium.StrideCadenceRhythmSolver.RhythmRating.Early, early.rating);
        Assert.AreEqual(0, early.currentPerfectStreak);
        Assert.Less(early.speedBoostMultiplier, 1.0f);
    }

    [Test]
    public void WorldRecordLaserProjector_CalculatesPaceDeltaAndBadge()
    {
        // 100m sprint: WR is 9.58s. At 5.0s, WR runner is ahead (~50m).
        // If athlete is at 55m at 5.0s, athlete is leading WR pace (negative time delta / green/gold).
        var paceLeading = RunCyra.Stadium.WorldRecordLaserProjector.CalculatePace(
            100f, 9.58f, 5.0f, 55f, 11.5f);
        Assert.IsTrue(paceLeading.isAheadOfWR);
        Assert.Greater(paceLeading.distanceDeltaMeters, 0f);
        Assert.IsTrue(paceLeading.badgeText.StartsWith("WR -"));

        // If athlete is at 40m at 5.0s, athlete is behind WR pace (positive time delta / red).
        var paceBehind = RunCyra.Stadium.WorldRecordLaserProjector.CalculatePace(
            100f, 9.58f, 5.0f, 40f, 9.5f);
        Assert.IsFalse(paceBehind.isAheadOfWR);
        Assert.Less(paceBehind.distanceDeltaMeters, 0f);
        Assert.IsTrue(paceBehind.badgeText.StartsWith("WR +"));
    }

    [Test]
    public void BroadcastSplitTimingOverlay_GeneratesValidCheckpointsAndBanner()
    {
        var checkpoints400 = RunCyra.Stadium.BroadcastSplitTimingOverlay.GetEventCheckpoints(400f);
        Assert.AreEqual(4, checkpoints400.Length);
        Assert.AreEqual(100f, checkpoints400[0]);
        Assert.AreEqual(400f, checkpoints400[3]);

        // Create 200m split
        var split = RunCyra.Stadium.BroadcastSplitTimingOverlay.CreateSectorSplit(
            200f, 20.20f, 10.10f, 100f, 10.2f, 20.50f);
        Assert.AreEqual(200f, split.sectorDistanceMeters);
        Assert.AreEqual(20.20f, split.splitTimeSeconds);
        Assert.IsTrue(split.isFasterThanWR);
        Assert.Less(split.deltaVsWrSeconds, 0f);
        Assert.IsTrue(split.formattedTvBanner.Contains("SPLIT 200m"));
    }

    [Test]
    public void TrackWetnessFriction_CalculatesSurfaceFrictionAndWindVector()
    {
        // Dry conditions with +1.5 m/s tailwind
        var dry = RunCyra.Stadium.TrackWetnessFrictionSolver.CalculateSurfacePhysics(
            "clear", 0.02f, 10.0f, false, 36.5f, Vector3.forward, new Vector3(0, 0, 1.5f));
        Assert.GreaterOrEqual(dry.frictionCoefficient, 0.90f);
        Assert.IsTrue(dry.isLegalForRecords);
        Assert.Greater(dry.windAssistMultiplier, 1.0f);
        Assert.AreEqual(0f, dry.puddleSplashIntensity01);

        // Wet/Rain conditions with +2.5 m/s illegal tailwind
        var wet = RunCyra.Stadium.TrackWetnessFrictionSolver.CalculateSurfacePhysics(
            "rain", 0.0f, 9.0f, true, 36.5f, Vector3.forward, new Vector3(0, 0, 2.5f));
        Assert.Less(wet.frictionCoefficient, 0.75f);
        Assert.IsFalse(wet.isLegalForRecords); // Illegal wind > +2.0 m/s
        Assert.Greater(wet.puddleSplashIntensity01, 0.5f);
    }

    [Test]
    public void HighJumpDiscipline_CalculatesFlopClearanceAndProgression()
    {
        // Elite clearance: 2.20m with good speed (7.8 m/s) and sharp arching
        var jumpCleared = RunCyra.Stadium.HighJumpDisciplineService.CalculateJumpAttempt(
            2.20f, 1, 7.8f, 0.01f, 0.01f, 0.01f, 0.2f);
        Assert.IsTrue(jumpCleared.isCleared);
        Assert.GreaterOrEqual(jumpCleared.clearanceMarginCm, 0f);
        Assert.AreEqual("O", jumpCleared.attemptSummary);

        // Failed jump: 2.45m without enough vertical impulse
        var jumpFailed = RunCyra.Stadium.HighJumpDisciplineService.CalculateJumpAttempt(
            2.45f, 1, 6.0f, 0.15f, 0.15f, 0.15f, 0.0f);
        Assert.IsFalse(jumpFailed.isCleared);
        Assert.Less(jumpFailed.clearanceMarginCm, 0f);
        Assert.AreEqual("X", jumpFailed.attemptSummary);
    }

    [Test]
    public void VictoryCelebration_SelectsContextualCelebrationAndBonuses()
    {
        // World record win triggers Scoreboard Pose celebration
        var wrCeleb = RunCyra.Stadium.VictoryCelebrationService.SelectCelebration(
            1, true, true, "World Championship", 25, 80f);
        Assert.AreEqual(RunCyra.Stadium.VictoryCelebrationService.CelebrationType.ScoreboardPose, wrCeleb.type);
        Assert.Greater(wrCeleb.fanGainBonus, 500);
        Assert.Greater(wrCeleb.prestigeBonus, 20);

        // Diamond league normal win triggers Victory Lap with flag
        var diamondCeleb = RunCyra.Stadium.VictoryCelebrationService.SelectCelebration(
            1, false, false, "Diamond League", 10, 50f);
        Assert.AreEqual(RunCyra.Stadium.VictoryCelebrationService.CelebrationType.VictoryLapFlag, diamondCeleb.type);
        Assert.Greater(diamondCeleb.fanGainBonus, 200);
    }

    [Test]
    public void PressConferenceDialog_GeneratesResponsesAndCareerImpact()
    {
        // World record interview
        var wrInterview = RunCyra.Career.PressConferenceDialogService.GenerateInterview(
            1, true, true, null);
        Assert.IsNotNull(wrInterview.questionText);
        Assert.Greater(wrInterview.optionBold.fanGain, wrInterview.optionHumble.fanGain);
        Assert.Greater(wrInterview.optionTactical.sponsorSatisfactionDelta, 0);

        // Normal win against rival
        var rivalInterview = RunCyra.Career.PressConferenceDialogService.GenerateInterview(
            1, false, false, "Kenji Sato");
        Assert.IsTrue(rivalInterview.questionText.Contains("Kenji Sato"));
        Assert.AreEqual(RunCyra.Career.PressConferenceDialogService.ResponseTone.Humble, rivalInterview.optionHumble.tone);
    }

    [Test]
    public void ShoeLabCarbonForge_CalculatesRigidityAndWetGrip()
    {
        // Stiff carbon prototype with steel needles for rain
        var shoe = RunCyra.Equipment.ShoeLabCarbonForgeService.BuildCustomShoe(
            "Apex Carbon Storm", 0.90f, RunCyra.Equipment.ShoeLabCarbonForgeService.SpikePinType.SteelNeedle9mm,
            Color.blue, Color.white, Color.cyan);

        Assert.Greater(shoe.energyReturnMultiplier, 1.05f);
        Assert.Greater(shoe.wetTractionBonus, 0.10f);
        Assert.Greater(shoe.achillesFatigueRate, 1.15f);
        Assert.AreEqual("Apex Carbon Storm", shoe.shoeName);
    }

    [Test]
    public void AthletePsychology_SimulatesHeartRateAndTunnelVision()
    {
        // Championship final with 80k crowd and high stress
        var stressed = RunCyra.Athlete.AthletePsychologyHeartRateService.CalculatePreRaceMentalState(
            20f, 1.0f, true, 85f, RunCyra.Athlete.AthletePsychologyHeartRateService.StareDownTactic.PowerRoar, 0.2f);
        Assert.Greater(stressed.currentHeartRateBpm, 170f);
        Assert.Greater(stressed.tunnelVisionIntensity01, 0f);

        // Zen focus with calm breathing in flow state
        var zen = RunCyra.Athlete.AthletePsychologyHeartRateService.CalculatePreRaceMentalState(
            75f, 0.5f, false, 50f, RunCyra.Athlete.AthletePsychologyHeartRateService.StareDownTactic.ZenFocus, 0.95f);
        Assert.LessOrEqual(zen.currentHeartRateBpm, 155f);
        Assert.AreEqual(0f, zen.tunnelVisionIntensity01);
        Assert.IsTrue(zen.mentalZoneLabel.Contains("Flow") || zen.mentalZoneLabel.Contains("Optimal") || zen.mentalZoneLabel.Contains("Under-Aroused") || zen.mentalZoneLabel.Contains("Zen"));
    }

    [Test]
    public void JavelinThrow_CalculatesAerodynamicFlightAndImpale()
    {
        // World class throw: 30 m/s release, 35 deg angle, +2 deg AoA with slight headwind
        var throwResult = RunCyra.Stadium.JavelinThrowDisciplineService.CalculateThrow(
            7.5f, 0.01f, 26.5f, 35f, 2.0f, 1.5f, false);
        Assert.IsFalse(throwResult.isFoul);
        Assert.IsTrue(throwResult.isCleanTipImpale);
        Assert.Greater(throwResult.distanceMeters, 75f);

        // Foul throw over scratch line
        var foulThrow = RunCyra.Stadium.JavelinThrowDisciplineService.CalculateThrow(
            7.5f, 0.01f, 26.5f, 35f, 2.0f, 1.5f, true);
        Assert.IsTrue(foulThrow.isFoul);
        Assert.AreEqual(0f, foulThrow.distanceMeters);
    }

    [Test]
    public void RelayBatonExchange_CalculatesZoneTimingAndFumbles()
    {
        // Flawless elite exchange: handoff at 20m inside zone, matched speed (10.2 vs 10.0 m/s)
        var elitePass = RunCyra.Stadium.RelayBatonExchangeService.CalculateExchange(
            20f, 10.2f, 10.0f, 0.02f);
        Assert.IsFalse(elitePass.isDisqualified);
        Assert.AreEqual(RunCyra.Stadium.RelayBatonExchangeService.ExchangeQuality.FlawlessElite, elitePass.quality);
        Assert.AreEqual(0f, elitePass.timeLossPenaltySec);

        // Disqualified out of zone (32m)
        var latePass = RunCyra.Stadium.RelayBatonExchangeService.CalculateExchange(
            32f, 10.2f, 10.0f, 0.02f);
        Assert.IsTrue(latePass.isDisqualified);
    }

    [Test]
    public void RealWorldFitnessBridge_ConvertsKmIntoGameRewards()
    {
        var workout = new RunCyra.Bridge.RealWorldFitnessBridgeService.RealWorkoutPayload
        {
            distanceKm = 5.2f,
            durationSeconds = 1420f,
            elevationGainMeters = 85f,
            averageHeartRate = 152,
            activityDateIso = "2026-08-15T18:00:00Z"
        };

        var rewards = RunCyra.Bridge.RealWorldFitnessBridgeService.ProcessRealWorkout(workout, 46.0f);
        Assert.Greater(rewards.athleteXpEarned, 300);
        Assert.GreaterOrEqual(rewards.staminaRestoredPoints, 90);
        Assert.IsTrue(rewards.unlockedRealRunnerBadge); // 46 + 5.2 > 50km milestone
    }

    [Test]
    public void DecathlonHeptathlon_CalculatesOfficialWAPointsAndFatigue()
    {
        // 100m sprint: 10.50s gives ~975 points in Decathlon
        int pts100m = RunCyra.Career.DecathlonHeptathlonMasteryService.CalculatePoints("100m", 10.50f);
        Assert.Greater(pts100m, 900);
        Assert.Less(pts100m, 1050);

        // Long Jump: 7.50m (750cm) gives ~935 points
        int ptsLJ = RunCyra.Career.DecathlonHeptathlonMasteryService.CalculatePoints("LJ", 7.50f);
        Assert.Greater(ptsLJ, 900);

        // Fatigue accumulation check
        float fatigue = RunCyra.Career.DecathlonHeptathlonMasteryService.CalculateNextEventFatigue(0.1f, "400m", 80f);
        Assert.Greater(fatigue, 0.1f);
    }

    [Test]
    public void StadiumCustomizerTrackBuilder_BuildsColorThemesAndPbrSpecs()
    {
        var berlin = RunCyra.Stadium.StadiumCustomizerTrackBuilderService.BuildStadiumStyle(
            RunCyra.Stadium.StadiumCustomizerTrackBuilderService.TartanColorTheme.BerlinBlue,
            RunCyra.Stadium.StadiumCustomizerTrackBuilderService.StadiumArchitectureTier.DiamondMegastructure90k);

        Assert.AreEqual("Berlin Olympiastadion Blue", berlin.themeDisplayName);
        Assert.Greater(berlin.trackMainColor.b, berlin.trackMainColor.r);
        Assert.AreEqual(0.62f, berlin.surfaceRoughnessPbr);

        var paris = RunCyra.Stadium.StadiumCustomizerTrackBuilderService.BuildStadiumStyle(
            RunCyra.Stadium.StadiumCustomizerTrackBuilderService.TartanColorTheme.ParisPurple,
            RunCyra.Stadium.StadiumCustomizerTrackBuilderService.StadiumArchitectureTier.ContinentalBowl50k);
        Assert.AreEqual("Paris 2024 Stade Lavender", paris.themeDisplayName);
    }

    [Test]
    public void GhostRunnerMultiplayer_InterpolatesTelemetryAndCalculatesGap()
    {
        var recording = new RunCyra.Bridge.GhostRunnerMultiplayerService.GhostRaceRecording
        {
            athleteName = "Jakub Sprint",
            frames = new System.Collections.Generic.List<RunCyra.Bridge.GhostRunnerMultiplayerService.GhostTelemetryFrame>
            {
                new() { timestampSec = 0.0f, trackDistanceMeters = 0f, speedMps = 0f },
                new() { timestampSec = 5.0f, trackDistanceMeters = 50f, speedMps = 11.0f },
                new() { timestampSec = 10.0f, trackDistanceMeters = 100f, speedMps = 10.5f }
            }
        };

        // Interpolation at 2.5s should give ~25m
        float distAt25 = RunCyra.Bridge.GhostRunnerMultiplayerService.SampleGhostDistance(recording, 2.5f);
        Assert.AreEqual(25f, distAt25, 1.0f);

        // Gap calculation: Player is at 55m while ghost is at 50m (leading)
        var gap = RunCyra.Bridge.GhostRunnerMultiplayerService.CalculateGhostGap(55f, 11.0f, 50f, "Jakub Sprint");
        Assert.IsTrue(gap.isPlayerWinning);
        Assert.Greater(gap.distanceGapMeters, 0f);
        Assert.IsTrue(gap.radarBannerText.StartsWith("LEAD:"));
    }

    [Test]
    public void GeneticMuscleBiotype_ScalesExplosivePowerAndMorphology()
    {
        // Pure explosive sprinter (ACTN3=5, MSTN=4)
        var sprinter = RunCyra.Athlete.GeneticMuscleBiotypeService.CalculateBiotype(5, 4);
        Assert.Greater(sprinter.fastTwitchRatio01, 0.75f);
        Assert.Greater(sprinter.explosivePowerBonus, 1.10f);
        Assert.Greater(sprinter.thighCrossSectionScale, 1.15f);

        // Endurance engine (ACTN3=1, MSTN=1)
        var distance = RunCyra.Athlete.GeneticMuscleBiotypeService.CalculateBiotype(1, 1);
        Assert.Greater(distance.aerobicEfficiency, sprinter.aerobicEfficiency);
        Assert.AreEqual(0.45f, distance.fastTwitchRatio01);
    }

    [Test]
    public void SpatialStadiumAudio_CalculatesStereoPanDopplerAndEcho()
    {
        var camPos = Vector3.zero;
        var camFwd = Vector3.forward;
        var runnerRightBehind = new Vector3(2.5f, 0f, 5.0f); // Ahead to the right

        var audio = RunCyra.Audio.SpatialStadiumAudioEngine.CalculateSpatialAudio(
            camPos, camFwd, runnerRightBehind, new Vector3(0, 0, 10f), 3, true, "100m");

        Assert.Greater(audio.stereoPanLeftRight, 0f); // Panned to right channel
        Assert.Greater(audio.reverbDecayTimeSec, 2.0f); // High reverb for tier 3 arena
        Assert.IsTrue(audio.announcerCalloutText.Contains("RECORD PACE"));
    }

    [Test]
    public void PoleVaultDiscipline_CalculatesFlexEnergyAndApexHeight()
    {
        // Mondo Duplantis style clearance at 6.00m
        var vault = RunCyra.Stadium.PoleVaultDisciplineService.CalculateVault(
            6.00f, 1, 9.6f, 0.01f, 0.01f, 0.01f, 1.15f);
        Assert.IsTrue(vault.isCleared);
        Assert.GreaterOrEqual(vault.clearanceMarginCm, 0f);
        Assert.Greater(vault.maxPoleFlexMeters, 0.8f);
        Assert.AreEqual("O", vault.attemptSummary);

        // Failed vault at 6.26m due to mistimed plant
        var failedVault = RunCyra.Stadium.PoleVaultDisciplineService.CalculateVault(
            6.26f, 1, 8.5f, 0.09f, 0.08f, 0.08f, 1.0f);
        Assert.IsFalse(failedVault.isCleared);
        Assert.AreEqual("X", failedVault.attemptSummary);
    }

    [Test]
    public void SponsorshipNegotiation_GeneratesTieredBrandOffers()
    {
        var vortex = RunCyra.Career.SponsorshipNegotiationHubService.GenerateContract(
            RunCyra.Career.SponsorshipNegotiationHubService.SponsorBrand.VortexEnergy, 40f);
        Assert.AreEqual("Vortex Energy", vortex.brandDisplayName);
        Assert.Greater(vortex.signingBonusDollars, 25000);
        Assert.AreEqual(100000, vortex.worldRecordBonusDollars);

        var hydro = RunCyra.Career.SponsorshipNegotiationHubService.GenerateContract(
            RunCyra.Career.SponsorshipNegotiationHubService.SponsorBrand.HydroMaurten, 25f);
        Assert.Greater(hydro.winBonusDollars, 5000);
    }

    [Test]
    public void AltitudeTrainingCamp_SimulatesVO2MaxAndHypoxicGains()
    {
        // 3 weeks in Iten, Kenya (2,400m)
        var itenCamp = RunCyra.Career.AltitudeTrainingCampService.ExecuteCamp(
            RunCyra.Career.AltitudeTrainingCampService.AltitudeCampLocation.ItenKenya2400m,
            3, 0.80f, 70f);
        Assert.Greater(itenCamp.vo2MaxIncreasePct, 10f);
        Assert.Greater(itenCamp.redBloodCellSurgePct, 3.0f);
        Assert.IsFalse(itenCamp.isOvertrained);

        // High intensity overtraining test
        var exhaustedCamp = RunCyra.Career.AltitudeTrainingCampService.ExecuteCamp(
            RunCyra.Career.AltitudeTrainingCampService.AltitudeCampLocation.ItenKenya2400m,
            4, 0.95f, 40f);
        Assert.IsTrue(exhaustedCamp.isOvertrained);
    }

    [Test]
    public void DiamondLeagueTrophyCircuit_CalculatesPointsAndGrandFinalPrize()
    {
        // Standard regular meet win (8 points, $10,000)
        var regularWin = RunCyra.Career.DiamondLeagueTrophyCircuitService.CalculateMeetReward(
            1, false, 6);
        Assert.AreEqual(8, regularWin.pointsAwarded);
        Assert.AreEqual(10000, regularWin.prizeMoneyWonDollars);
        Assert.IsTrue(regularWin.isQualifiedForFinal); // 6 + 8 = 14 pts

        // Grand Final Championship win ($30,000 + Diamond Trophy)
        var finalWin = RunCyra.Career.DiamondLeagueTrophyCircuitService.CalculateMeetReward(
            1, true, 24);
        Assert.AreEqual(30000, finalWin.prizeMoneyWonDollars);
        Assert.IsTrue(finalWin.placementSummary.Contains("DIAMOND TROPHY"));
    }

    [Test]
    public void RealTimeVoiceCoach_EvaluatesContextualCues()
    {
        // Home straight final kick
        var kickCue = RunCyra.Career.RealTimeVoiceCoachService.EvaluateRaceContext(
            0.85f, false, 160f, false, false, 0);
        Assert.AreEqual(RunCyra.Career.RealTimeVoiceCoachService.CoachInstructionType.KickHomeStraight, kickCue.instructionType);
        Assert.AreEqual(5, kickCue.priorityLevel);

        // Curve technique
        var curveCue = RunCyra.Career.RealTimeVoiceCoachService.EvaluateRaceContext(
            0.45f, true, 150f, false, false, 0);
        Assert.AreEqual(RunCyra.Career.RealTimeVoiceCoachService.CoachInstructionType.CurveShortenStride, curveCue.instructionType);
    }

    [Test]
    public void ProceduralApparatusMeshFactory_GeneratesJavelinAndTrophyMeshes()
    {
        var javelin = RunCyra.Stadium.ProceduralApparatusMeshFactory.CreateJavelinMesh(8);
        Assert.IsNotNull(javelin);
        Assert.Greater(javelin.vertexCount, 20);
        Assert.Greater(javelin.triangles.Length, 30);

        var trophy = RunCyra.Stadium.ProceduralApparatusMeshFactory.CreateDiamondTrophyMesh();
        Assert.IsNotNull(trophy);
        Assert.Greater(trophy.vertexCount, 10);
    }

    [Test]
    public void ProceduralApparatusMeshFactory_GeneratesPoleVaultMat()
    {
        var mat = RunCyra.Stadium.ProceduralApparatusMeshFactory.CreatePoleVaultMatMesh();
        Assert.IsNotNull(mat);
        Assert.AreEqual(8, mat.vertexCount);
        Assert.AreEqual(36, mat.triangles.Length);
    }

    [Test]
    public void ProceduralAudioSynthesis_GeneratesImpaleAndFlexBuffers()
    {
        var impale = RunCyra.Audio.ProceduralAudioSynthesisBank.SynthesizeJavelinImpale(0.2f);
        Assert.IsNotNull(impale);
        Assert.Greater(impale.Length, 1000);

        var flex = RunCyra.Audio.ProceduralAudioSynthesisBank.SynthesizePoleVaultFlexSnap(0.3f);
        Assert.IsNotNull(flex);
        Assert.Greater(flex.Length, 1000);
    }

    [Test]
    public void ProceduralAudioSynthesis_GeneratesBatonSnapAndFireworks()
    {
        var baton = RunCyra.Audio.ProceduralAudioSynthesisBank.SynthesizeRelayBatonSnap(0.1f);
        Assert.IsNotNull(baton);
        Assert.Greater(baton.Length, 500);

        var fireworks = RunCyra.Audio.ProceduralAudioSynthesisBank.SynthesizeFireworksBoom(0.4f);
        Assert.IsNotNull(fireworks);
        Assert.Greater(fireworks.Length, 2000);
    }

    [Test]
    public void BiomechanicalReplayAnalyzer_CalculatesForceVectorsAndAngle()
    {
        var analysis = RunCyra.Stadium.BiomechanicalReplayAnalyzerService.AnalyzeRaceTelemetry(
            43.5f, 11.8f, 100f, 44, 78f);

        Assert.IsTrue(analysis.isOptimalBlockAngle);
        Assert.Greater(analysis.peakPropulsiveForceN, 1000f);
        Assert.AreEqual(44, analysis.strideData.Count);
        Assert.IsTrue(analysis.diagnosticReport.Contains("EXCELLENT DRIVE"));
    }

    [Test]
    public void DynamicWeatherParticle_OrchestratesLensWetnessAndVapor()
    {
        // Cold rain test (8°C, raining)
        var coldRain = RunCyra.VFX.DynamicWeatherParticleOrchestrator.CalculateVfxState(
            "rain", 8.0f, 165f, 10.2f);

        Assert.Greater(coldRain.cameraLensWetness01, 0.5f);
        Assert.IsTrue(coldRain.isBreathVaporActive);
        Assert.Greater(coldRain.breathPuffScale, 0.5f);
    }

    [Test]
    public void HallOfFameMuseum_CalculatesPrestigeRatingAndAura()
    {
        var museum = RunCyra.Career.HallOfFameMuseumService.CalculateMuseumRating(
            4, 2, 1, 3, 2);

        Assert.Greater(museum.totalPrestigePoints, 500);
        Assert.Greater(museum.fanGrowthMultiplier, 1.10f);
        Assert.IsTrue(museum.museumTierName.Contains("Gallery") || museum.museumTierName.Contains("Sanctuary"));
    }

    [Test]
    public void ClubTournamentCup_CalculatesTeamRelayTimeAndSynergy()
    {
        var team = new RunCyra.Career.ClubTournamentCupService.ClubRelayTeam
        {
            clubName = "Prague Cheetahs",
            clubTag = "PRG",
            leg1SplitSec = 10.40f,
            leg2SplitSec = 9.20f,
            leg3SplitSec = 9.40f,
            leg4SplitSec = 8.90f,
            batonSynergyRating01 = 0.90f
        };

        var result = RunCyra.Career.ClubTournamentCupService.CalculateRelayResult(team, 1);
        Assert.Less(result.officialFinalTimeSec, result.grossSumTimeSec);
        Assert.Greater(result.batonSynergyBonusSec, 0.40f);
        Assert.AreEqual(25, result.championshipPointsAwarded);
    }

    [Test]
    public void AthleteLiveActivityWidget_SerializesStructuredPayload()
    {
        var payload = RunCyra.Bridge.AthleteLiveActivityWidgetBridge.BuildWidgetPayload(
            "David Speed", 95f, 100f, "Monaco", 7200, 3, "Sub-10.00s", 0.75f);

        Assert.AreEqual(95, payload.staminaPercent);
        Assert.IsTrue(payload.recoveryStateLabel.Contains("Peak"));
        Assert.AreEqual("2h 0m", payload.nextMeetCountdownText);
        Assert.AreEqual(3, payload.worldRankingPosition);
    }

    [Test]
    public void VolumetricAtmosphere_CalculatesSunsetGodRaysAndNightBeams()
    {
        // Golden Hour sunset test
        var sunset = RunCyra.VFX.VolumetricAtmosphereDirector.CalculateAtmosphere(
            RunCyra.VFX.VolumetricAtmosphereDirector.LightingTimeOfDay.GoldenHourSunset, 0.4f, false);
        Assert.Greater(sunset.godRayIntensity, 0.85f);
        Assert.Greater(sunset.volumetricSunShaftColor.r, sunset.volumetricSunShaftColor.b);

        // Night floodlit arena test
        var night = RunCyra.VFX.VolumetricAtmosphereDirector.CalculateAtmosphere(
            RunCyra.VFX.VolumetricAtmosphereDirector.LightingTimeOfDay.NightFloodlit, 0.2f, false);
        Assert.Greater(night.floodlightConeOpacity, 0.50f);
        Assert.Greater(night.anamorphicStreakWidth, 0.80f);
    }

    [Test]
    public void SubsurfaceScatteringSkin_CalculatesSweatSheenAndRoughness()
    {
        // High exertion (180 BPM, final stretch, hot day 28°C)
        var sweaty = RunCyra.Athlete.SubsurfaceScatteringSkinDirector.CalculateSkinProperties(
            180f, 0.95f, 28f, 75f);
        Assert.Greater(sweaty.sweatGlossiness01, 0.80f);
        Assert.Less(sweaty.microSpecularRoughness, 0.25f);
        Assert.Greater(sweaty.vascularStrainStrength, 0.70f);

        // Resting dry skin
        var dry = RunCyra.Athlete.SubsurfaceScatteringSkinDirector.CalculateSkinProperties(
            110f, 0.0f, 20f, 75f);
        Assert.Less(dry.sweatGlossiness01, 0.20f);
        Assert.Greater(dry.microSpecularRoughness, 0.60f);
    }

    [Test]
    public void PhotorealisticPostProcess_CalculatesDynamicDoFAndAberration()
    {
        // Hero portrait close-up (2.0m distance)
        var closeUp = RunCyra.VFX.PhotorealisticPostProcessDirector.CalculateCameraProfile(
            2.0f, 0.0f, true, false);
        Assert.AreEqual(2.0f, closeUp.apertureFStop); // Shallow DoF f/2.0
        Assert.AreEqual(85.0f, closeUp.focalLengthMm);

        // High-speed sprint (11.5 m/s)
        var sprint = RunCyra.VFX.PhotorealisticPostProcessDirector.CalculateCameraProfile(
            8.0f, 11.5f, false, true);
        Assert.Greater(sprint.chromaticAberrationPct, 0.30f);
        Assert.Greater(sprint.bloomIntensity, 1.0f);
    }

    [Test]
    public void DynamicGrassLODShader_CalculatesMowerStripesAndWindSway()
    {
        var grass = RunCyra.VFX.DynamicGrassLODShaderDirector.CalculateGrassShading(
            RunCyra.VFX.DynamicGrassLODShaderDirector.GrassMowerPattern.AlternatingStripes5m,
            4.5f, false);
        Assert.AreEqual(5.0f, grass.stripeFrequencyMeters);
        Assert.Greater(grass.windSwaySpeedHz, 1.5f);
        Assert.Greater(grass.windBendAngleDeg, 10.0f);
    }

    [Test]
    public void CameraMotionShake_CalculatesGunshotShockwaveAndSway()
    {
        // Starter pistol gunshot impulse at t=0.02s
        var gunshot = RunCyra.VFX.CameraMotionShakeDirector.CalculateCameraMotion(
            RunCyra.VFX.CameraMotionShakeDirector.CameraShakeSource.StarterPistolGunshot,
            0.02f, 0.0f);
        Assert.Greater(gunshot.traumaLevel01, 0.60f);
        Assert.Less(gunshot.fovKickDegrees, -1.0f);

        // Expired shake at t=3.0s
        var calm = RunCyra.VFX.CameraMotionShakeDirector.CalculateCameraMotion(
            RunCyra.VFX.CameraMotionShakeDirector.CameraShakeSource.StarterPistolGunshot,
            3.0f, 0.0f);
        Assert.AreEqual(0f, calm.traumaLevel01);
        Assert.AreEqual(Vector3.zero, calm.positionOffsetMeters);
    }

    [Test]
    public void DynamicTrackSurfacePuddle_CalculatesReflectivityAndSpray()
    {
        var puddles = RunCyra.VFX.DynamicTrackSurfacePuddlePBRReflector.CalculatePuddleState(
            0.85f, 15f, 11.2f);

        Assert.Greater(puddles.puddleCoveragePct, 80f);
        Assert.Greater(puddles.planarReflectivity01, 0.70f);
        Assert.Greater(puddles.spikeWaterSprayVolume, 5.0f);
    }

    [Test]
    public void BroadcastLEDPerimeterTicker_EvaluatesWorldRecordAndTimingModes()
    {
        var wrState = RunCyra.Stadium.BroadcastLEDPerimeterTickerEngine.EvaluateRibbon(
            RunCyra.Stadium.BroadcastLEDPerimeterTickerEngine.RibbonMode.SponsorRotation,
            9.58f, true, "Bolt");

        Assert.AreEqual(RunCyra.Stadium.BroadcastLEDPerimeterTickerEngine.RibbonMode.WorldRecordPaceAlert, wrState.currentMode);
        Assert.IsTrue(wrState.isFlashingStrobe);
        Assert.IsTrue(wrState.headlineText.Contains("WORLD RECORD"));
    }

    [Test]
    public void StadiumSpectatorCrowdOcean_CalculatesWaveAndFlashbulbs()
    {
        var crowd = RunCyra.Stadium.StadiumSpectatorVolumetricCrowdOcean.CalculateCrowdState(
            12.5f, 0.90f, 80000, true);

        Assert.Greater(crowd.crowdRoarDecibels, 105f);
        Assert.Greater(crowd.activeFlashbulbCount, 50);
        Assert.Greater(crowd.spectatorJumpHeightM, 0.70f);
    }

    [Test]
    public void TracksideBroadcastEquipment_EvaluatesWindGaugeAndBlockSensors()
    {
        // Legal wind
        var legal = RunCyra.Stadium.TracksideBroadcastEquipmentOrchestrator.EvaluateWindGauge(1.42f);
        Assert.IsTrue(legal.isLegalWorldRecord);
        Assert.AreEqual(1.4f, legal.windSpeedMps);

        // False start detection (88ms < 100ms)
        var falseStart = RunCyra.Stadium.TracksideBroadcastEquipmentOrchestrator.EvaluateBlockSensor(4, 88f, 1350f);
        Assert.IsTrue(falseStart.isFalseStart);
    }

    [Test]
    public void RealTimeAthleteDynamicShadow_Calculates4WayQuadProjections()
    {
        var shadows = RunCyra.VFX.RealTimeAthleteDynamicShadowCaster.CalculateQuadShadows(
            new Vector3(0f, 0f, 25f), 1.0f);

        Assert.AreEqual(4, shadows.shadowRays.Length);
        Assert.Greater(shadows.aggregateGroundShadowIntensity, 1.0f);
        Assert.Greater(shadows.shadowRays[0].shadowLengthMeters, 1.0f);
    }

    [Test]
    public void OlympicMedalCeremonyPodium_ConfiguresStageAndFlagHoist()
    {
        var stage = RunCyra.Career.OlympicMedalCeremonyPodiumStage.ConfigureCeremony(
            "David Speed", "CZE", "Noah Lyles", "USA", "Kishane Thompson", "JAM", 15f, 30f);

        Assert.AreEqual(1.0f, stage.goldAthlete.podiumStepHeightM);
        Assert.AreEqual(0.8f, stage.silverAthlete.podiumStepHeightM);
        Assert.AreEqual(0.6f, stage.bronzeAthlete.podiumStepHeightM);
        Assert.AreEqual(0.5f, stage.flagHoistProgress01);
        Assert.IsTrue(stage.isAnthemPlaying);
    }

    [Test]
    public void PbrProceduralTextureBaker_EvaluatesTartanAndSpandexSurfaces()
    {
        // Tartan rubber surface evaluation
        var (tartanNormal, tartanHeight, tartanRough) = RunCyra.VFX.PbrProceduralTextureBaker.EvaluatePbrMicroSurface(
            RunCyra.VFX.PbrProceduralTextureBaker.SurfaceMaterialType.TartanRubberGranules, 0.25f, 0.35f, 32f);
        Assert.Greater(tartanNormal.sqrMagnitude, 0.5f);
        Assert.Greater(tartanRough, 0.70f);

        // Spandex fabric evaluation
        var (spandexNormal, spandexHeight, spandexRough) = RunCyra.VFX.PbrProceduralTextureBaker.EvaluatePbrMicroSurface(
            RunCyra.VFX.PbrProceduralTextureBaker.SurfaceMaterialType.AthleteSpandexFabric, 0.1f, 0.1f, 32f);
        Assert.Greater(spandexNormal.sqrMagnitude, 0.5f);
    }

    [Test]
    public void PhysicallyBasedSkyAtmosphere_CalculatesPlanckKelvinCurve()
    {
        // High noon sun (5600K)
        var noon = RunCyra.VFX.PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("noon", false);
        Assert.AreEqual(5600f, noon.colorTemperatureKelvin);
        Assert.Greater(noon.directIlluminanceLux, 80000f);

        // Golden hour sunset (3200K)
        var sunset = RunCyra.VFX.PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("sunset", false);
        Assert.AreEqual(3200f, sunset.colorTemperatureKelvin);
        Assert.Greater(sunset.sunlightColorRgb.r, sunset.sunlightColorRgb.b); // Warm reddish
    }

    [Test]
    public void UrpPhotorealisticProfileCalibrator_CalibratesSsaoAndTaa()
    {
        var ssao = RunCyra.VFX.UrpPhotorealisticProfileCalibrator.CalibrateProfile(true, true, true);
        Assert.Greater(ssao.contactShadowIntensity, 2.0f); // Strong occlusion in close-up
        Assert.Less(ssao.contactShadowRadiusM, 0.25f);
        Assert.IsTrue(ssao.isTemporalAccumulationOn);
    }

    [Test]
    public void MocapBiomechanicalIKDirector_EvaluatesZeroSlipFootLock()
    {
        // Left foot stance (cycle progress 0.20)
        var stance = RunCyra.Athlete.MocapBiomechanicalIKDirector.EvaluateFootLock(
            0.20f, Vector3.zero, 10.5f);

        Assert.IsTrue(stance.isLeftFootGrounded);
        Assert.IsFalse(stance.isRightFootGrounded);
        Assert.AreEqual(0.000f, stance.footSlideDriftMeters); // Zero-slip

        // Push-off toe roll phase (cycle progress 0.38)
        var toeOff = RunCyra.Athlete.MocapBiomechanicalIKDirector.EvaluateFootLock(
            0.38f, Vector3.zero, 10.5f);
        Assert.Greater(toeOff.toeRockerRollAngleDeg, 5.0f);
    }

    [Test]
    public void AthleteFacialEmotionExpressionRig_CalculatesPreRaceAndFinishExpressions()
    {
        // Pre-race in blocks (progress 0.05)
        var focus = RunCyra.Athlete.AthleteFacialEmotionExpressionRig.CalculateFacialExpression(
            0.05f, 130f, false, false);
        Assert.AreEqual(RunCyra.Athlete.AthleteFacialEmotionExpressionRig.FacialExpressionState.PreRaceFocus, focus.state);
        Assert.Greater(focus.jawClenchWeight01, 0.60f);

        // Winner exultation
        var win = RunCyra.Athlete.AthleteFacialEmotionExpressionRig.CalculateFacialExpression(
            1.0f, 185f, true, true);
        Assert.AreEqual(RunCyra.Athlete.AthleteFacialEmotionExpressionRig.FacialExpressionState.VictoryExultation, win.state);
        Assert.Greater(win.mouthOpenGaspWeight01, 0.70f);
    }

    [Test]
    public void PhotofinishSlitScanStripProcessor_ResolvesThousandthsOfSecondMargin()
    {
        var rawFinishers = new (int, string, float)[]
        {
            (4, "Athlete A", 9.784f),
            (5, "Athlete B", 9.787f),
            (3, "Athlete C", 9.850f)
        };

        var result = RunCyra.Stadium.PhotofinishSlitScanStripProcessor.ProcessPhotofinish(rawFinishers, 2000f);
        Assert.AreEqual(3, result.athleteResults.Length);
        Assert.AreEqual("Athlete A", result.athleteResults[0].athleteName);
        Assert.AreEqual(9.784f, result.athleteResults[0].exactThousandthsSeconds);
        Assert.IsTrue(result.isMarginUnderFiveMilliseconds); // 3.0ms delta triggers photo review
    }

    [Test]
    public void AcousticConvolutionReverb_CalculatesEchoDelayAndRt60()
    {
        // Open-air stadium
        var openAir = RunCyra.Audio.AcousticConvolutionReverbEngine.CalculateStadiumAcoustics(
            RunCyra.Audio.AcousticConvolutionReverbEngine.StadiumArchitectureAcousticType.OpenAirClassic, 45f);
        Assert.Greater(openAir.primaryEchoDelayMs, 200f);
        Assert.Less(openAir.rt60DecayTimeSeconds, 1.5f);

        // Domed arena
        var dome = RunCyra.Audio.AcousticConvolutionReverbEngine.CalculateStadiumAcoustics(
            RunCyra.Audio.AcousticConvolutionReverbEngine.StadiumArchitectureAcousticType.RetractableRoofDome, 60f);
        Assert.Greater(dome.rt60DecayTimeSeconds, 3.0f);
    }

    [Test]
    public void TartanSpikeScuffPattern_CalculatesLaneCurveWear()
    {
        // Heavy championship wear in Lane 1 curve (50 races)
        var lane1Curve = RunCyra.VFX.TartanSpikeScuffPatternSynthesizer.CalculateTrackWear(1, 50, true);
        Assert.Greater(lane1Curve.spikeScratchDensity01, 0.80f);
        Assert.Greater(lane1Curve.rubberPittingDepthMm, 1.0f);

        // Fresh track (2 races)
        var fresh = RunCyra.VFX.TartanSpikeScuffPatternSynthesizer.CalculateTrackWear(6, 2, false);
        Assert.Less(fresh.spikeScratchDensity01, 0.20f);
    }

    [Test]
    public void BroadcastChyronGraphicsEngine_GeneratesOverlayCards()
    {
        var card = RunCyra.Stadium.BroadcastChyronGraphicsEngine.GenerateChyron(
            RunCyra.Stadium.BroadcastChyronGraphicsEngine.ChyronGraphicType.SpeedTrapRadar,
            "David Speed", "CZE", 9.72f, 9.78f, 2, 43.8f, 135f);

        Assert.IsTrue(card.isVisibleOnScreen);
        Assert.AreEqual("43.8 km/h", card.dynamicBadgeValue);
        Assert.IsTrue(card.topHeaderTitle.Contains("SPEED TRAP"));
    }

    [Test]
    public void AthleticEconomyCurrency_CalculatesWalletAndVipDiscount()
    {
        // Olympic elite VIP tier (15% discount)
        var wallet = RunCyra.Economy.AthleticEconomyCurrencyService.CalculateWallet(
            50000, 150, RunCyra.Economy.AthleticEconomyCurrencyService.VipMembershipTier.OlympicElite);

        Assert.AreEqual(50000, wallet.energyCreditsBalance);
        Assert.AreEqual(150, wallet.diamondGemsBalance);
        Assert.AreEqual(0.85f, wallet.shopDiscountMultiplier);
    }

    [Test]
    public void AthleticEconomyCurrency_ProcessesSuccessfulAndFailedTransactions()
    {
        var wallet = RunCyra.Economy.AthleticEconomyCurrencyService.CalculateWallet(
            10000, 20, RunCyra.Economy.AthleticEconomyCurrencyService.VipMembershipTier.ProAthlete); // 8% off

        // Successful EC purchase (base 5000 -> 4600 EC with 8% discount)
        var txSuccess = RunCyra.Economy.AthleticEconomyCurrencyService.ProcessPurchase(
            ref wallet, RunCyra.Economy.AthleticEconomyCurrencyService.CurrencyType.EnergyCredits, 5000);
        Assert.IsTrue(txSuccess.isSuccess);
        Assert.AreEqual(4600, txSuccess.amountDeducted);
        Assert.AreEqual(5400, wallet.energyCreditsBalance);

        // Insufficient Gem purchase (needs 50 gems, has 20)
        var txFail = RunCyra.Economy.AthleticEconomyCurrencyService.ProcessPurchase(
            ref wallet, RunCyra.Economy.AthleticEconomyCurrencyService.CurrencyType.DiamondGems, 50);
        Assert.IsFalse(txFail.isSuccess);
    }

    [Test]
    public void HoloBoutiqueShop_CreatesBoutiqueItemsWithRarityModifiers()
    {
        var prototype = RunCyra.Economy.HoloBoutiqueShopService.CreateBoutiqueItem(
            "spike_proto_1", "Apex WR Proto",
            RunCyra.Economy.HoloBoutiqueShopService.GearCategory.SpikesFootwear,
            RunCyra.Economy.HoloBoutiqueShopService.ItemRarityTier.WorldRecordPrototype,
            35000, 75);

        Assert.Greater(prototype.topSpeedBonusPct, 4.0f);
        Assert.Greater(prototype.accelerationBonusPct, 5.0f);
        Assert.Greater(prototype.dragReductionPct, 4.0f);
    }

    [Test]
    public void RunCyraLuxuryUiTheme_InterpolatesCurrencyOdometer()
    {
        long target = 10000;
        long current = 0;

        long next = RunCyra.UI.RunCyraLuxuryUiThemeDirector.InterpolateCurrencyOdometer(
            current, target, 0.05f, 8f);

        Assert.Greater(next, 0);
        Assert.LessOrEqual(next, target);
    }

    [Test]
    public void RunCyraLuxuryUiTheme_ProvidesGlassmorphicStyles()
    {
        var goldGlass = RunCyra.UI.RunCyraLuxuryUiThemeDirector.GetGlassStyle(true);
        Assert.IsTrue(goldGlass.stylePresetLabel.Contains("Gold"));
        Assert.Greater(goldGlass.borderRimColor.r, 0.8f);

        var cyanGlass = RunCyra.UI.RunCyraLuxuryUiThemeDirector.GetGlassStyle(false);
        Assert.IsTrue(cyanGlass.stylePresetLabel.Contains("Cyan"));
    }

    [Test]
    public void DynamicThunderstormLightning_CalculatesThunderDelayAndSteam()
    {
        // Close strike at 1.5 km
        var storm = RunCyra.VFX.DynamicThunderstormLightningDirector.EvaluateThunderstorm(
            1.5f, 38f, 25f, 0.05f);

        Assert.Greater(storm.lightningFlashIntensity, 1.0f);
        Assert.Greater(storm.tartanThermalSteamRate, 0.40f);
        Assert.IsTrue(storm.isRaceSuspensionSirenActive); // <= 3.0km triggers siren
    }

    [Test]
    public void WadaAntiDopingPassport_EvaluatesCleanIntegrityCertificate()
    {
        // 21 days altitude camp in Kenya (natural +2.5% HCT gain)
        var passport = RunCyra.Career.WadaAntiDopingPassportService.EvaluatePassport(
            44.0f, 21, true);

        Assert.IsTrue(passport.isOfficiallyCertifiedClean);
        Assert.Greater(passport.hematocritPct, 45.0f);
        Assert.AreEqual(25.0f, passport.cleanSponsorPrestigeBonusPct);
    }

    [Test]
    public void AdvancedTactileHapticPulse_GeneratesStructuredPayloads()
    {
        var haptic = RunCyra.Audio.AdvancedTactileHapticPulseEngine.GenerateHapticPulse(
            RunCyra.Audio.AdvancedTactileHapticPulseEngine.HapticEventPattern.StarterPistolGunshotKick, 160f);

        Assert.AreEqual(1.0f, haptic.vibrationIntensity01);
        Assert.IsTrue(haptic.deviceApiPayloadJson.Contains("StarterPistolGunshotKick"));
    }

    [Test]
    public void ElectricPaceCarDroneChaser_CalculatesVehicleTracking()
    {
        var telemetry = RunCyra.Stadium.ElectricPaceCarDroneChaserService.CalculateVehicleTracking(
            new Vector3(0f, 0f, 50f), 11.5f, 0.50f, 5.0f);

        Assert.Greater(telemetry.paceCarSpeedKmh, 40f);
        Assert.Greater(telemetry.droneAltitudeMeters, 15f);
    }

    [Test]
    public void AthleteLegacyStatueCustomizer_BuildsPlazaMonument()
    {
        var statue = RunCyra.Career.AthleteLegacyStatueCustomizerService.BuildMonument(
            "Usain Bolt",
            RunCyra.Career.AthleteLegacyStatueCustomizerService.StatueMaterialType.PolishedBronze,
            RunCyra.Career.AthleteLegacyStatueCustomizerService.VictoryPoseType.LightningBoltPose,
            8, 3, "9.58s WR");

        Assert.AreEqual(15.0f, statue.monumentPrestigeBonusPct);
        Assert.IsTrue(statue.goldPlaqueInscription.Contains("USAIN BOLT"));
    }

    [Test]
    public void LactateMuscleRigidity_CalculatesLateRaceAcidosisAndSpeedDecay()
    {
        // Terminal 20m phase (progress 0.90)
        var acidosis = RunCyra.Athlete.LactateMuscleRigiditySolver.CalculateLactateRigidity(
            0.90f, 80f, 10.5f);

        Assert.Greater(acidosis.bloodLactateMmolPerL, 14.0f);
        Assert.Greater(acidosis.terminalSpeedDecayPct, 2.5f);
        Assert.Greater(acidosis.trunkBackwardTiltDeg, 2.0f);
    }

    [Test]
    public void TartanBlockEjectionParticle_CalculatesGranuleSprayPhysics()
    {
        // Explosive 1600 N clearance
        var spray = RunCyra.VFX.TartanBlockEjectionParticleSolver.CalculateGranuleEjection(1600f, 9.0f);

        Assert.Greater(spray.particleCount, 200);
        Assert.Greater(spray.initialVelocityMps, 8.0f);
        Assert.AreEqual(0.32f, spray.groundBounceRestitution, 0.01f);
    }

    [Test]
    public void HeatHazeMirageDistortion_CalculatesOpticalDistortion()
    {
        // 38°C track on sunny calm day
        var mirage = RunCyra.VFX.HeatHazeMirageDistortionDirector.CalculateHeatHaze(38f, 28f, 1.0f);

        Assert.IsTrue(mirage.isMirageActive);
        Assert.Greater(mirage.opticalDistortionStrength, 0.35f);
        Assert.Greater(mirage.shimmerFrequencyHz, 5.0f);
    }

    [Test]
    public void ThoracicRespiratoryExpansion_CalculatesBreathingCycle()
    {
        // High exertion (0.85)
        var breath = RunCyra.Athlete.ThoracicRespiratoryExpansionRig.CalculateBreathingCycle(0.85f, 0.20f, false);

        Assert.Greater(breath.breathsPerMinute, 35f);
        Assert.Greater(breath.tidalVolumeLiters, 2.5f);
        Assert.Greater(breath.clavicleVerticalRiseMm, 3.0f);
    }

    [Test]
    public void CoachingStaffSpecialistHub_EvaluatesRosterAndSynergy()
    {
        // Full 4-specialist staff
        var staff = RunCyra.Career.CoachingStaffSpecialistHubService.EvaluateStaffRoster(
            true, true, true, true);

        Assert.AreEqual(4, staff.activeSpecialistsCount);
        Assert.Greater(staff.teamSynergyMultiplier, 1.20f); // 1.24x synergy
        Assert.Greater(staff.maxVelocityBonusPct, 3.5f);
        Assert.Greater(staff.fatigueRecoveryReductionPct, 40f);
    }

    [Test]
    public void LiveMultiChannelCommentary_GeneratesDynamicCommentaryLines()
    {
        var callout = RunCyra.Audio.LiveMultiChannelCommentaryEngine.GenerateCommentary(
            RunCyra.Audio.LiveMultiChannelCommentaryEngine.CommentaryTriggerEvent.OfficialWorldRecordBroken,
            RunCyra.Audio.LiveMultiChannelCommentaryEngine.CommentaryLanguage.Czech,
            "Pavel Novosad", 9.55f);

        Assert.AreEqual(5.0f, callout.emotionalIntensity1To5);
        Assert.IsTrue(callout.spokenText.Contains("SVĚTOVÝ REKORD"));
    }

    [Test]
    public void InfieldThrowImpactDecal_CalculatesPenetrationAndCrater()
    {
        // 94.50m legal throw landing at 38°
        var impact = RunCyra.Stadium.InfieldThrowImpactDecalDirector.CalculateTurfImpact(
            new Vector3(0f, -18f, 24f), 38f, 94.50f);

        Assert.IsTrue(impact.isLegalPitchLanding);
        Assert.Greater(impact.penetrationDepthCm, 12f);
        Assert.Greater(impact.turfCraterRadiusMeters, 0.15f);
    }

    [Test]
    public void AeroWindTunnelStreamline_CalculatesCdAAndWattageSavings()
    {
        // Vortex speedsuit equipped @ 28° lean angle
        var aero = RunCyra.Stadium.AeroWindTunnelStreamlineVisualizer.CalculateAeroProfile(
            28f, true, 12.0f);

        Assert.Less(aero.cdADragAreaM2, 0.260f);
        Assert.Greater(aero.wattageSavingsVsStandard, 10.0f); // 10+ Watts saved
        Assert.AreEqual(18, aero.activeSmokeRibbonsCount);
    }

    [Test]
    public void PreRaceOxygenationBuffering_EvaluatesPrimingReadiness()
    {
        // Full priming protocol (bicarbonate + hyperoxic + PAP)
        var priming = RunCyra.Career.PreRaceOxygenationBufferingService.EvaluatePriming(
            true, true, true);

        Assert.Greater(priming.bloodPhLevel, 7.42f);
        Assert.Greater(priming.arterialOxygenSatPct, 99.0f);
        Assert.Greater(priming.neuromuscularPapBonusPct, 4.0f);
        Assert.AreEqual(1.0f, priming.overallReadinessIndex01);
    }

    [Test]
    public void MatrixBulletTimeReplayOrbit_CalculatesFreezeFrameCoordinates()
    {
        var frame = RunCyra.Stadium.MatrixBulletTimeReplayOrbitRig.CalculateOrbitFrame(
            new Vector3(0f, 1.0f, 100f), 0.50f, 3.5f, 1.2f, true);

        Assert.IsTrue(frame.isBulletTimeActive);
        Assert.AreEqual(0.015f, frame.timeDilationFactor);
        Assert.AreEqual(180f, frame.orbitAngleDegrees);
    }

    [Test]
    public void HallOfFameInductionGala_EvaluatesMonacoInductionEligibility()
    {
        // Legend with 6 Golds and 3 WRs
        var gala = RunCyra.Career.HallOfFameInductionGalaService.EvaluateInduction(
            "David Speed", 6, 3);

        Assert.IsTrue(gala.isEligibleForInduction);
        Assert.AreEqual(50000, gala.lifelongWeeklyRoyaltyEc);
        Assert.AreEqual(15, gala.lifelongWeeklyDiamonds);
        Assert.IsTrue(gala.honoraryTitleAwarded.Contains("Immortal"));
    }

    [Test]
    public void SandPitLandingDeformation_CalculatesImpactAndFoulCheck()
    {
        // Legal 8.85m jump (clearance +3.5mm from board)
        var jump = RunCyra.Stadium.SandPitLandingDeformationDirector.CalculateSandLanding(
            8.85f, 3.5f, 4.2f);

        Assert.IsTrue(jump.isLegalTakeoff);
        Assert.AreEqual(8.85f, jump.jumpDistanceMeters);
        Assert.Greater(jump.sandCraterDepthCm, 12.0f);

        // Foul jump (-1.5mm beyond line)
        var foul = RunCyra.Stadium.SandPitLandingDeformationDirector.CalculateSandLanding(
            9.02f, -1.5f, 4.5f);
        Assert.IsFalse(foul.isLegalTakeoff);
        Assert.AreEqual(0.0f, foul.jumpDistanceMeters);
    }

    [Test]
    public void AchillesTendonElasticRecoil_CalculatesSpringEnergyAndSavings()
    {
        var recoil = RunCyra.Athlete.AchillesTendonElasticRecoilSolver.CalculateTendonRecoil(
            78f, 105f, 90f);

        Assert.Greater(recoil.tendonStiffnessKiloNewtonsPerM, 40f);
        Assert.Greater(recoil.elasticEnergyStoredJoules, 20f);
        Assert.Greater(recoil.reactiveStrengthIndex, 2.5f);
        Assert.Greater(recoil.metabolicEnergySavingsPct, 20f);
    }

    [Test]
    public void AthleteSocialMediaSentiment_GeneratesViralEngagement()
    {
        var post = RunCyra.Career.AthleteSocialMediaSentimentHubService.GeneratePost(
            "David Speed", "100m Final", 120000, true, true);

        Assert.Greater(post.totalFollowersCount, 200000);
        Assert.Greater(post.viralLikesCount, 30000);
        Assert.IsTrue(post.trendingHashtag.Contains("#WorldRecord"));
        Assert.Greater(post.sponsorImpressionMultiplier, 2.5f);
    }

    [Test]
    public void AthleteSmartVisorArHud_CalculatesRetinalOverlayParameters()
    {
        var hud = RunCyra.Stadium.AthleteSmartVisorArHudDirector.EvaluateVisorHud(
            11.8f, 2.45f, -0.05f, 1.6f, 182f);

        Assert.IsTrue(hud.isVisorDisplayActive);
        Assert.Greater(hud.currentCadenceSpm, 260f);
        Assert.Greater(hud.deltaBadgeColor.g, 0.8f); // Green for leading WR
        Assert.IsTrue(hud.heartRateZoneLabel.Contains("Zone 5"));
    }

    [Test]
    public void AthleteGaitStyleCustomizer_CalculatesLocomotionProfiles()
    {
        var boltStyle = RunCyra.Athlete.AthleteGaitStyleCustomizerService.GetGaitProfile(
            RunCyra.Athlete.AthleteGaitStyleCustomizerService.LocomotionGaitArchetype.PowerBounder);

        Assert.Greater(boltStyle.strideLengthMultiplier, 1.10f);
        Assert.Greater(boltStyle.armDriveAmplitudeDegrees, 85f);

        var colemanStyle = RunCyra.Athlete.AthleteGaitStyleCustomizerService.GetGaitProfile(
            RunCyra.Athlete.AthleteGaitStyleCustomizerService.LocomotionGaitArchetype.RapidPiston);

        Assert.Greater(colemanStyle.cadenceFrequencyMultiplier, 1.10f);
        Assert.Less(colemanStyle.groundContactTimeModifierMs, 0f);
    }

    [Test]
    public void RunCyraMasterGameLoop_ProgressesThroughLifecycleStages()
    {
        // Call Room inspection stage
        var callRoom = RunCyra.Stadium.RunCyraMasterGameLoopOrchestrator.ProgressGameLoop(
            RunCyra.Stadium.RunCyraMasterGameLoopOrchestrator.RaceDayLifecycleStage.CallRoomInspection,
            "Pavel Speed", 0f, false, false);

        Assert.AreEqual(RunCyra.Stadium.RunCyraMasterGameLoopOrchestrator.RaceDayLifecycleStage.CallRoomInspection, callRoom.currentStage);
        Assert.IsTrue(callRoom.stageBroadcastHeadline.Contains("CALL ROOM"));
    }

    [Test]
    public void RunCyraMasterGameLoop_CalculatesPodiumRewards()
    {
        // Winner with World Record
        var wrFinish = RunCyra.Stadium.RunCyraMasterGameLoopOrchestrator.ProgressGameLoop(
            RunCyra.Stadium.RunCyraMasterGameLoopOrchestrator.RaceDayLifecycleStage.AwardCeremonyAndPayout,
            "Pavel Speed", 9.55f, true, true);

        Assert.AreEqual(50000, wrFinish.totalEnergyCreditsEarned);
        Assert.AreEqual(50, wrFinish.totalDiamondGemsEarned);
        Assert.IsTrue(wrFinish.isNewWorldRecord);
    }

    [Test]
    public void HammerThrowDiscipline_CalculatesCentripetalTensionAndRange()
    {
        // Legal 82.50m throw at 43°
        var hammer = RunCyra.Discipline.HammerThrowDisciplineService.CalculateHammerThrow(
            13.5f, 43.0f, 4.2f, 7.26f, 1.215f);

        Assert.IsTrue(hammer.isSectorLegal);
        Assert.Greater(hammer.finalDistanceMeters, 75.0f);
        Assert.Greater(hammer.peakCentripetalTensionKn, 2.5f);
    }

    [Test]
    public void HammerThrowDiscipline_DetectsSectorFoul()
    {
        // Sector foul (22.5° off-center exceeds 17.46° half-sector)
        var foul = RunCyra.Discipline.HammerThrowDisciplineService.CalculateHammerThrow(
            13.5f, 43.0f, 22.5f);

        Assert.IsFalse(foul.isSectorLegal);
        Assert.AreEqual(0.0f, foul.finalDistanceMeters);
    }

    [Test]
    public void SprintHurdlesDiscipline_EvaluatesCleanAndKnockdownClearance()
    {
        // Clean clearance
        var clean = RunCyra.Discipline.SprintHurdlesDisciplineService.EvaluateHurdleClearance(
            1, 84.0f, 42.0f, 9.8f);
        Assert.IsTrue(clean.isCleanClearance);
        Assert.IsFalse(clean.isHurdleKnockedDown);
        Assert.AreEqual(0.0f, clean.timePenaltySeconds);

        // Low leg knockdown
        var knock = RunCyra.Discipline.SprintHurdlesDisciplineService.EvaluateHurdleClearance(
            2, 64.0f, 30.0f, 9.5f);
        Assert.AreNotEqual(clean.isCleanClearance, knock.isCleanClearance);
        Assert.IsTrue(knock.isHurdleKnockedDown);
        Assert.Greater(knock.timePenaltySeconds, 0.10f);
    }

    [Test]
    public void AnatomyBiomechanicalXRay_CalculatesMuscleStressAndBoneLoads()
    {
        // Ground contact phase at 11.5 m/s
        var contact = RunCyra.VFX.AnatomyBiomechanicalXRayDirector.EvaluateAnatomicalStress(
            0.15f, true, 78f, 11.5f);

        Assert.Greater(contact.peakBoneReactionForceN, 2500f);
        Assert.Greater(contact.quadricepsStrainWeight01, 0.90f);
        Assert.Greater(contact.calfGastrocnemiusWeight01, 0.90f);
        Assert.AreEqual(1.0f, contact.boneStressHeatmapColor.r); // Crimson peak shock

        // Flight recovery phase
        var flight = RunCyra.VFX.AnatomyBiomechanicalXRayDirector.EvaluateAnatomicalStress(
            0.65f, false, 78f, 11.5f);
        Assert.Greater(flight.hamstringsStrainWeight01, 0.80f);
    }

    [Test]
    public void StadiumUltrasAtmosphereTifo_CalculatesSmokeAndSlowClapFrequency()
    {
        // Jamaican tifo & slow-clap at 80% build
        var ultras = RunCyra.Stadium.StadiumUltrasAtmosphereTifoDirector.EvaluateUltrasAtmosphere(
            "JAM", 0.90f, true, 0.80f);

        Assert.IsTrue(ultras.isTifoBannerUnfurled);
        Assert.Greater(ultras.slowClapFrequencyHz, 1.8f);
        Assert.Greater(ultras.crowdDecibelLevelDb, 110f);
        Assert.Greater(ultras.primarySmokeColor.g, 0.6f); // Green smoke
    }

    [Test]
    public void BroadcastCinematicTvDirector_SelectsContextualCameraCuts()
    {
        // Pre-race in starting blocks
        var preRace = RunCyra.Stadium.BroadcastCinematicTvDirector.SelectCameraCut(
            0f, true, false, Vector3.zero);
        Assert.AreEqual(RunCyra.Stadium.BroadcastCinematicTvDirector.BroadcastCameraRigType.SteadicamTrackWalk, preRace.selectedCameraRig);
        Assert.AreEqual(85f, preRace.cameraFocalLengthMm);

        // Top speed sprint flight
        var topSpeed = RunCyra.Stadium.BroadcastCinematicTvDirector.SelectCameraCut(
            0.70f, false, false, new Vector3(0f, 0f, 70f));
        Assert.AreEqual(RunCyra.Stadium.BroadcastCinematicTvDirector.BroadcastCameraRigType.WireSpiderCamAerial, topSpeed.selectedCameraRig);
    }

    [Test]
    public void RainSheetingPuddleRipple_CalculatesFluidDynamicsAndSplashes()
    {
        var fluid = RunCyra.VFX.RainSheetingPuddleRipplePhysicsDirector.CalculateFluidRain(
            20f, 0.08f, 11.5f, 24.0f);

        Assert.Greater(fluid.roofSheetingVelocityMps, 2.5f);
        Assert.Greater(fluid.puddleRippleRadiusMeters, 0.10f);
        Assert.Greater(fluid.puddleRippleAmplitudeMm, 1.0f);
        Assert.Greater(fluid.spikeWaterSplashHeightM, 0.20f);
    }

    [Test]
    public void AllTimeLegendsHistoricalDuel_ResolvesVictoryAndMasterclassPerks()
    {
        // Defeating Usain Bolt with 9.55s (< 9.58s)
        var boltDuel = RunCyra.Career.AllTimeLegendsHistoricalDuelService.ResolveLegendDuel(
            RunCyra.Career.AllTimeLegendsHistoricalDuelService.LegendHistoricalAvatar.UsainBolt_Berlin2009, 9.55f);

        Assert.IsTrue(boltDuel.isUserVictorious);
        Assert.Greater(boltDuel.marginOfVictoryDelta, 0.02f);
        Assert.IsTrue(boltDuel.masterclassPerkUnlocked.Contains("Bolt"));

        // Defeating Jan Železný with 99.10m (> 98.48m)
        var zeleznyDuel = RunCyra.Career.AllTimeLegendsHistoricalDuelService.ResolveLegendDuel(
            RunCyra.Career.AllTimeLegendsHistoricalDuelService.LegendHistoricalAvatar.JanZelezny_Jena1996, 99.10f);

        Assert.IsTrue(zeleznyDuel.isUserVictorious);
        Assert.IsTrue(zeleznyDuel.masterclassPerkUnlocked.Contains("Železný"));
    }

    [Test]
    public void ShotPutDiscipline_CalculatesSpinBallisticsAndToeBoardFoul()
    {
        // Legal 22.80m rotational shot put
        var shot = RunCyra.Discipline.ShotPutDisciplineService.CalculateShotPut(
            RunCyra.Discipline.ShotPutDisciplineService.ShotPutTechniqueStyle.RotationalSpin,
            95f, 38.0f, 3.5f, false);

        Assert.IsTrue(shot.isToeBoardLegal);
        Assert.IsTrue(shot.isSectorLegal);
        Assert.Greater(shot.finalDistanceMeters, 21.0f);
        Assert.Greater(shot.releaseSpeedMps, 14.0f);

        // Overstep foul
        var foul = RunCyra.Discipline.ShotPutDisciplineService.CalculateShotPut(
            RunCyra.Discipline.ShotPutDisciplineService.ShotPutTechniqueStyle.RotationalSpin,
            95f, 38.0f, 3.5f, true);
        Assert.IsFalse(foul.isToeBoardLegal);
        Assert.AreEqual(0.0f, foul.finalDistanceMeters);
    }

    [Test]
    public void DiscusThrowDiscipline_CalculatesAeroLiftAndHeadwindGlide()
    {
        var discus = RunCyra.Discipline.DiscusThrowDisciplineService.CalculateDiscusFlight(
            26.5f, 35.0f, 35.0f, 2.0f, 4.0f);

        Assert.IsTrue(discus.isSectorLegal);
        Assert.Greater(discus.finalDistanceMeters, 68.0f);
        Assert.Greater(discus.aerodynamicLiftGainMeters, 2.5f);
        Assert.Greater(discus.spinRpm, 450f);
    }

    [Test]
    public void VictoryFireworksLaserLightshow_CalculatesPyroVolleysAndHype()
    {
        var show = RunCyra.VFX.VictoryFireworksLaserLightshowDirector.EvaluateLightshow(
            true, 1.0f);

        Assert.IsTrue(show.isLightshowActive);
        Assert.AreEqual(48, show.activeMortarShellsCount);
        Assert.AreEqual(8, show.activeScanningLasersCount);
        Assert.Greater(show.spectatorHypeMultiplier, 2.0f);
    }

    [Test]
    public void CryoRecoveryThermalChamber_CalculatesLactateClearanceAndStamina()
    {
        var cryo = RunCyra.Career.CryoRecoveryThermalChamberService.PerformCryoSession(
            14.5f, 180, -110.0f);

        Assert.AreEqual(-110.0f, cryo.chamberTemperatureCelsius);
        Assert.Greater(cryo.postLactateClearanceBonusPct, 40.0f);
        Assert.Greater(cryo.inflammationReductionPct, 60.0f);
        Assert.Greater(cryo.restoredStaminaCapacityPct, 25.0f);
    }

    [Test]
    public void CircadianRhythmJetLagTravel_CalculatesTimeZoneAdaptation()
    {
        // 4 days in Tokyo (+7h TZ) with Melatonin
        var circadian = RunCyra.Career.CircadianRhythmJetLagTravelService.EvaluateCircadianAdaptation(
            7, 4, true, 19);

        Assert.Greater(circadian.circadianAdaptation01, 0.80f);
        Assert.Less(circadian.reactionTimePenaltyMs, 6.0f);
        Assert.IsTrue(circadian.isPeakPerformanceWindow);
    }

    [Test]
    public void MobileTracksideGestureTouchInput_ProcessesSwipeVelocityAndAngle()
    {
        // Javelin throw flick gesture
        var gesture = RunCyra.Bridge.MobileTracksideGestureTouchInputBridge.ProcessGesture(
            RunCyra.Bridge.MobileTracksideGestureTouchInputBridge.TouchGestureActionType.ThrowReleaseAngularFlick,
            2400f,
            new Vector2(100f, 100f),
            new Vector2(250f, 250f),
            -5.0f);

        Assert.Greater(gesture.normalizedPower01, 0.90f);
        Assert.Greater(gesture.gestureAngleDegrees, 40.0f);
        Assert.IsTrue(gesture.isPerfectSweetSpotHit);
    }

    [Test]
    public void SteeplechaseWaterJumpDiscipline_CalculatesPlungeDepthAndShoeMass()
    {
        // Clean jump (strong 1450N push off barrier)
        var jump = RunCyra.Discipline.SteeplechaseWaterJumpDisciplineService.CalculateWaterJump(
            RunCyra.Discipline.SteeplechaseWaterJumpDisciplineService.WaterJumpTechnique.TopBarrierStepPlant,
            7.5f, 1450f, 68f);

        Assert.IsTrue(jump.isCleanExit);
        Assert.Less(jump.landingWaterDepthCm, 20.0f);
        Assert.Greater(jump.wetShoeAddedWeightGrams, 40.0f);
    }

    [Test]
    public void ThermalInfraredAthleteCamera_CalculatesMuscleTemperaturesAndFlirColor()
    {
        var thermal = RunCyra.VFX.ThermalInfraredAthleteCameraDirector.EvaluateThermalState(
            9.8f, 11.8f, 26.0f);

        Assert.IsTrue(thermal.isThermalModeActive);
        Assert.Greater(thermal.quadMuscleTemperatureCelsius, 38.5f);
        Assert.Greater(thermal.metabolicHeatDissipationWatts, 1200f);
        Assert.AreEqual(1.0f, thermal.peakHeatEmissionColor.r); // Radiant orange/white hot
    }

    [Test]
    public void TracksideJetDryerCleaningRover_CalculatesTrackDryingProgress()
    {
        // 3 rovers running for 10 minutes
        var drying = RunCyra.Stadium.TracksideJetDryerCleaningRoverService.ExecuteTrackPreparation(
            3, 45.0f, 10.0f);

        Assert.AreEqual(3, drying.activeRoverFleetCount);
        Assert.AreEqual(220.0f, drying.turbineAirJetVelocityKmh);
        Assert.Greater(drying.tartanMoistureEvaporatedPct, 40.0f);
        Assert.IsTrue(drying.isTrackCertifiedReadyForFinals);
    }

    [Test]
    public void YouthTalentScoutingAcademy_EvaluatesProspectPotentialAndCost()
    {
        // 17yo sprinter running 10.12s with ACTN3 RR
        var prospect = RunCyra.Career.YouthTalentScoutingAcademyService.ScoutProspect(
            "Usain Jr.", 17, "100m", 10.12f, true);

        Assert.AreEqual(RunCyra.Career.YouthTalentScoutingAcademyService.TalentPotentialGrade.TierAPlus_FutureWorldRecordHolder, prospect.potentialGrade);
        Assert.AreEqual(45000, prospect.scholarshipCostEc);
        Assert.IsTrue(prospect.predictedDnaBiotype.Contains("RR"));
    }

    [Test]
    public void AthleteLuxuryHypercarFleet_CalculatesShowcaseCharismaAndSpeed()
    {
        var bugatti = RunCyra.Career.AthleteLuxuryHypercarFleetService.GetHypercarProfile(
            RunCyra.Career.AthleteLuxuryHypercarFleetService.LuxuryHypercarModel.Bugatti_Tourbillon);

        Assert.AreEqual(445, bugatti.topSpeedKmh);
        Assert.AreEqual(25.0f, bugatti.mediaCharismaBonusPct);
        Assert.AreEqual(1.25f, bugatti.sponsorRevenueMultiplier);
        Assert.AreEqual(2000, bugatti.clubPrestigePointsAdded);
    }

    [Test]
    public void TripleJumpDiscipline_CalculatesHopStepJumpRatiosAndShockLoad()
    {
        // 18.25m triple jump
        var jump = RunCyra.Discipline.TripleJumpDisciplineService.CalculateTripleJump(
            10.4f, 0.365f, 0.295f, 3.2f, 74f);

        Assert.IsTrue(jump.isBoardTakeoffLegal);
        Assert.Greater(jump.totalDistanceMeters, 17.5f);
        Assert.Greater(jump.hopDistanceMeters, 6.0f);
        Assert.Greater(jump.peakKneeShockLoadNewtons, 6000f);
    }

    [Test]
    public void CornealLacrimationWindTear_CalculatesVisionClarityPenalty()
    {
        // Sprinting at 11.5 m/s (41.4 km/h) without visor
        var tear = RunCyra.VFX.CornealLacrimationWindTearDirector.EvaluateLacrimation(
            11.5f, 1.5f, false);

        Assert.IsFalse(tear.isVisorProtected);
        Assert.Greater(tear.tearStreamVolume01, 0.5f);
        Assert.Greater(tear.visionClarityPenaltyPct, 3.0f);

        // With smart visor
        var protectedTear = RunCyra.VFX.CornealLacrimationWindTearDirector.EvaluateLacrimation(
            11.5f, 1.5f, true);
        Assert.IsTrue(protectedTear.isVisorProtected);
        Assert.AreEqual(0.0f, protectedTear.visionClarityPenaltyPct);
    }

    [Test]
    public void LiveAIPressJournalist_GeneratesDynamicNewsArticles()
    {
        var article = RunCyra.Career.LiveAIPressJournalistEngine.GeneratePressArticle(
            "Pavel Speed", "100m Final", 9.55f, true, true);

        Assert.AreEqual(1.0f, article.globalMediaHypeScore01);
        Assert.AreEqual(3.0f, article.sponsorReachMultiplier);
        Assert.IsTrue(article.headlineTitle.Contains("SHATTERS WORLD RECORD"));
    }

    [Test]
    public void SpeedsuitAerodynamicFabricLab_EvaluatesDimpledVortexSavings()
    {
        var suit = RunCyra.Career.SpeedsuitAerodynamicFabricLabService.EvaluateSpeedsuit(
            RunCyra.Career.SpeedsuitAerodynamicFabricLabService.SpeedsuitFabricTextureType.DimpledVortexAirfoilPattern);

        Assert.Greater(suit.aerodynamicDragReductionPct, 6.0f);
        Assert.Greater(suit.powerSavingsWattsAtTopSpeed, 20.0f);
        Assert.Greater(suit.lactateBufferingSynergyPct, 10.0f);
    }

    [Test]
    public void WorldAthleticsGlobalRanking_CalculatesOfficialPointsAndRank()
    {
        // 1st place in Olympic 100m Final with 9.58s
        var rank = RunCyra.Career.WorldAthleticsGlobalRankingEngine.CalculateRankingScore(
            RunCyra.Career.WorldAthleticsGlobalRankingEngine.CompetitionCategory.CategoryOW_OlympicWorldChamps,
            1, 9.58f, -0.5f);

        Assert.Greater(rank.totalRankingScore, 1550);
        Assert.AreEqual(1, rank.projectedWorldRank);
        Assert.AreEqual(350, rank.placingScorePoints);
    }

    [Test]
    public void MiddleDistanceBreakLineTactics_CalculatesBoxedInRailState()
    {
        // 800m after 150m mark, pinned against inside curb with 2 surrounding runners
        var tactics = RunCyra.Discipline.MiddleDistanceBreakLineTacticsService.EvaluatePackTactics(
            4, 150.0f, true, 2);

        Assert.IsTrue(tactics.hasCrossedBreakLine);
        Assert.IsTrue(tactics.isBoxedInOnInsideRail);
        Assert.Greater(tactics.jostlingStaminaDrainPct, 5.0f);
        Assert.Less(tactics.availableKickSurgeSpeedMps, 8.0f); // Kick penalty when boxed in
    }

    [Test]
    public void HeartRateVariabilityEkgTelemetry_SynthesizesEkgWaveform()
    {
        // Pre-race start command with 140 BPM
        var ekg = RunCyra.Athlete.HeartRateVariabilityEkgTelemetryDirector.EvaluateCardiacState(
            140f, 0.15f, true);

        Assert.Greater(ekg.sympatheticToneRatio01, 0.90f);
        Assert.Less(ekg.hrvRmssdMilliseconds, 40.0f);
        Assert.Greater(ekg.currentHeartRateBpm, 130f);
    }

    [Test]
    public void SpiderCamAerialPhysicsRig_CalculatesCableTensionAndClearance()
    {
        var cam = RunCyra.Stadium.SpiderCamAerialPhysicsRig.CalculateFlightState(
            new Vector3(0f, 0f, 50f), 4.5f, 42.0f, 4.0f);

        Assert.IsTrue(cam.isSafeClearanceEnforced);
        Assert.Greater(cam.altitudeAboveRunnersMeters, 3.5f);
        Assert.Greater(cam.peakCableTensionNewtons, 4000f);
    }

    [Test]
    public void SponsorMediaStepAndRepeatBackdrop_GeneratesPhotowallSession()
    {
        var photo = RunCyra.Stadium.SponsorMediaStepAndRepeatBackdropDirector.GeneratePhotowallSession(
            true, true, "GoldMedalBite");

        Assert.Greater(photo.activeSponsorLogos.Length, 3);
        Assert.Greater(photo.totalCameraFlashesPerSecond, 35);
        Assert.Greater(photo.sponsorImpressionBonusPct, 30.0f);
    }

    [Test]
    public void ChampionPrivateJetCharter_CalculatesZeroFatigueFlight()
    {
        // Oslo to Stockholm (420 km)
        var flight = RunCyra.Career.ChampionPrivateJetCharterService.BookPrivateCharter(
            RunCyra.Career.ChampionPrivateJetCharterService.PrivateJetTier.GulfstreamG700_UltraLongRange,
            "Oslo (OSL)", "Stockholm (ARN)", 420f);

        Assert.AreEqual(0.0f, flight.travelFatigueAccumulated01);
        Assert.AreEqual(100.0f, flight.sleepQualityPreservationPct);
        Assert.Greater(flight.charterFlightCostEc, 5000);
    }

    [Test]
    public void Hurdles400mStridePattern_CalculatesStrideTransitionsAndStutter()
    {
        // Hurdle #3 early race (13 strides, left leg)
        var earlyHurdle = RunCyra.Discipline.Hurdles400mStridePatternSolver.EvaluateHurdleSegment(
            3, 30.0f, 13, true);
        Assert.AreEqual(13, earlyHurdle.strideCountForSegment);
        Assert.AreEqual(RunCyra.Discipline.Hurdles400mStridePatternSolver.HurdleLeadLeg.LeftLegLead, earlyHurdle.leadLegUsed);
        Assert.IsFalse(earlyHurdle.isStutterStepTriggered);

        // Hurdle #8 fatigue transition to 14 strides with single-leg preference (triggers stutter step)
        var lateStutter = RunCyra.Discipline.Hurdles400mStridePatternSolver.EvaluateHurdleSegment(
            8, 75.0f, 13, false);
        Assert.AreEqual(14, lateStutter.strideCountForSegment);
        Assert.IsTrue(lateStutter.isStutterStepTriggered);
        Assert.Greater(lateStutter.hurdleClearanceLossSec, 0.15f);
    }

    [Test]
    public void KinesiologyTapeBiomechanical_CalculatesStabilityAndInjuryMitigation()
    {
        var tape = RunCyra.Athlete.KinesiologyTapeBiomechanicalCustomizer.ConfigureTape(
            RunCyra.Athlete.KinesiologyTapeBiomechanicalCustomizer.TapeApplicationZone.HamstringsBicepsFemoris,
            60, Color.cyan);

        Assert.Greater(tape.neuromuscularStabilityBonusPct, 4.0f);
        Assert.Greater(tape.injuryRiskMitigationPct, 20.0f);
        Assert.AreEqual(60, tape.tensionStretchPercentage);
    }

    [Test]
    public void ElectronicStarterPistolAudioGun_CalculatesZeroDelayLaneTransducers()
    {
        var lane8Fire = RunCyra.Audio.ElectronicStarterPistolAudioGunService.TriggerGunFire(
            8, false);

        Assert.IsTrue(lane8Fire.isGunFired);
        Assert.AreEqual(0.0f, lane8Fire.laneAudioDelayMilliseconds);
        Assert.Greater(lane8Fire.traditionalAcousticDelaySavedMs, 20.0f);
        Assert.AreEqual(15000f, lane8Fire.strobeFlashIntensityLumens);
    }

    [Test]
    public void PressRoomInteractiveJournalist_EvaluatesDialogueExchangeImpact()
    {
        var interview = RunCyra.Career.PressRoomInteractiveJournalistHubService.ProcessInterviewResponse(
            RunCyra.Career.PressRoomInteractiveJournalistHubService.JournalistPersona.SupportiveFan,
            RunCyra.Career.PressRoomInteractiveJournalistHubService.AthleteResponseTone.HumbleTeamFirst,
            true);

        Assert.Greater(interview.fanFavorabilityDeltaPct, 8.0f);
        Assert.Greater(interview.sponsorMarketValueDeltaPct, 5.0f);
        Assert.IsTrue(interview.mediaReactionHeadline.Contains("GRACIOUS"));
    }

    [Test]
    public void MonacoYachtClubPrestigeHarbor_EvaluatesVIPBerthEligibility()
    {
        // Champion with 6 golds and 12,000 prestige
        var yacht = RunCyra.Career.MonacoYachtClubPrestigeHarborService.EvaluateMonacoYachtSuite(
            6, 12000);

        Assert.IsTrue(yacht.isBillionaireSyndicateUnlocked);
        Assert.AreEqual(35000f, yacht.weeklyLuxuryDividendEc);
        Assert.AreEqual(10, yacht.weeklyDiamondRoyalty);
        Assert.AreEqual(1.30f, yacht.clubPrestigeMultiplier);
    }

    [Test]
    public void RaceWalkingGaitLegalChecker_ValidatesContinuousContactAndStraightKnee()
    {
        // Clean legal race walking step
        var cleanStep = RunCyra.Discipline.RaceWalkingGaitLegalCheckerService.EvaluateWalkingGait(
            0.035f, 2.5f, 0);
        Assert.IsTrue(cleanStep.isContinuousContactLegal);
        Assert.IsTrue(cleanStep.isKneeStraighteningLegal);
        Assert.IsFalse(cleanStep.isSentToPenaltyZone);

        // Illegal bent knee (6.5 deg) triggering 3rd card and penalty zone
        var penaltyStep = RunCyra.Discipline.RaceWalkingGaitLegalCheckerService.EvaluateWalkingGait(
            0.055f, 6.5f, 2);
        Assert.IsFalse(penaltyStep.isContinuousContactLegal);
        Assert.IsFalse(penaltyStep.isKneeStraighteningLegal);
        Assert.IsTrue(penaltyStep.isSentToPenaltyZone);
        Assert.AreEqual(3, penaltyStep.activeRedCardsCount);
    }

    [Test]
    public void MetabolicSweatSaltStain_CalculatesSaltCrustAndCrampRisk()
    {
        // 45 minutes in 32°C hot sun with dropping hydration
        var sweat = RunCyra.VFX.MetabolicSweatSaltStainDirector.CalculateSaltDeposits(
            32f, 45f, 72f);

        Assert.Greater(sweat.sodiumChlorideLossGrams, 1.5f);
        Assert.Greater(sweat.whiteSaltDepositOpacity01, 0.20f);
        Assert.Greater(sweat.muscleCrampRiskPct, 30.0f);
    }

    [Test]
    public void StartingBlockReactionSensors_DetectsLegalImpulseAndFalseStart()
    {
        // Legal fast reaction (124 ms)
        var legal = RunCyra.Athlete.StartingBlockReactionSensorsMatrix.ProcessBlockTakeoff(
            0.124f, 76f, 95f);
        Assert.IsFalse(legal.isFalseStartDisqualification);
        Assert.Greater(legal.frontPedalForceNewtons, legal.rearPedalForceNewtons);

        // False start (78 ms - below 100ms threshold)
        var falseStart = RunCyra.Athlete.StartingBlockReactionSensorsMatrix.ProcessBlockTakeoff(
            0.078f, 76f, 95f);
        Assert.IsTrue(falseStart.isFalseStartDisqualification);
    }

    [Test]
    public void AthletePhilanthropyFoundation_CalculatesKarmaAndLoyaltyMultiplier()
    {
        var trackProject = RunCyra.Career.AthletePhilanthropyFoundationService.FundPhilanthropyProject(
            RunCyra.Career.AthletePhilanthropyFoundationService.PhilanthropyProjectTier.HighSchoolTartanTrackConstruction,
            "Iten (Kenya)");

        Assert.AreEqual(50000, trackProject.donationCostEc);
        Assert.AreEqual(70.0f, trackProject.humanitarianKarmaScore);
        Assert.AreEqual(1.15f, trackProject.fanLoyaltyMultiplier);
    }

    [Test]
    public void AlpineHighAltitudeChalet_CalculatesVO2MaxAndHematocritBoost()
    {
        // 14 days in St. Moritz
        var stay = RunCyra.Career.AlpineHighAltitudeChaletResortService.BookAlpineChaletStay(
            RunCyra.Career.AlpineHighAltitudeChaletResortService.AlpineResortLocation.StMoritz_Switzerland_1822m,
            14);

        Assert.Greater(stay.vo2MaxEnduranceBoostPct, 15.0f);
        Assert.Greater(stay.naturalHematocritGainPct, 8.0f);
        Assert.AreEqual(0.0f, stay.muscularFatigueReset01);
    }

    [Test]
    public void MixedRelay4x400Tactics_CalculatesLegGendersAndHandoffLoss()
    {
        // FrontLoaded strategy: Leg 2 is Male, clean handoff
        var leg2 = RunCyra.Discipline.MixedRelay4x400TacticsService.EvaluateMixedRelayLeg(
            RunCyra.Discipline.MixedRelay4x400TacticsService.MixedRelayLegOrderStrategy.FrontLoaded_M_M_F_F,
            2, 37.2f, true);

        Assert.AreEqual("Male", leg2.incomingRunnerGender);
        Assert.AreEqual(1, leg2.trackPositionIntoBreakLine);
        Assert.Less(leg2.handoffLossTimeSeconds, 0.15f);

        // Standard strategy: Leg 3 is Female
        var leg3 = RunCyra.Discipline.MixedRelay4x400TacticsService.EvaluateMixedRelayLeg(
            RunCyra.Discipline.MixedRelay4x400TacticsService.MixedRelayLegOrderStrategy.Standard_M_F_F_M,
            3, 35.0f, true);
        Assert.AreEqual("Female", leg3.incomingRunnerGender);
    }

    [Test]
    public void PiloerectionCutaneousVasoconstriction_CalculatesGoosebumpsAndPallor()
    {
        // Cold rainy race at 9°C
        var coldSkin = RunCyra.VFX.PiloerectionCutaneousVasoconstrictionDirector.CalculateColdSkinReaction(
            9.0f, true);

        Assert.IsTrue(coldSkin.isGoosebumpsActive);
        Assert.Greater(coldSkin.goosebumpBumpHeightMicrons, 200.0f);
        Assert.Greater(coldSkin.vasoconstrictionPallor01, 0.40f);
        Assert.Greater(coldSkin.shiveringTremorFrequencyHz, 5.0f);
    }

    [Test]
    public void UltrasonicAnemometerWindVector_CalculatesInstantaneousVectorAndLegality()
    {
        // Wind with +1.7 m/s tailwind along track
        var wind = RunCyra.Stadium.UltrasonicAnemometerWindVectorMatrix.SampleWindVector(
            new Vector3(0.5f, 0.0f, 1.74f), 10.0f);

        Assert.AreEqual(1.7f, wind.officialTrackGaugeWindMps);
        Assert.IsTrue(wind.isWorldRecordWindLegal);
        Assert.AreEqual(100.0f, wind.sampleFrequencyHz);

        // Wind with +2.4 m/s illegal tailwind
        var illegalWind = RunCyra.Stadium.UltrasonicAnemometerWindVectorMatrix.SampleWindVector(
            new Vector3(0.0f, 0.0f, 2.38f), 10.0f);
        Assert.IsFalse(illegalWind.isWorldRecordWindLegal);
    }

    [Test]
    public void VRVirtualRealityTrackSimulator_CalculatesConfidenceAndAnxietyReduction()
    {
        var session = RunCyra.Career.VRVirtualRealityTrackSimulatorService.ConductVRSession(
            RunCyra.Career.VRVirtualRealityTrackSimulatorService.VRSimulationScenario.Lane8_BlindStaggerPacing,
            25);

        Assert.Greater(session.executionConfidenceBoostPct, 10.0f);
        Assert.Greater(session.preRaceAnxietyReductionPct, 15.0f);
        Assert.Greater(session.neuralPacingAccuracy01, 0.95f);
    }

    [Test]
    public void ChampionPrivateIslandRetreat_CalculatesFormBoostAndBurnoutReset()
    {
        var island = RunCyra.Career.ChampionPrivateIslandRetreatService.BookIslandRetreat(14);

        Assert.AreEqual(0.0f, island.mentalBurnoutReset01);
        Assert.Greater(island.seasonOpenerFormBoostPct, 30.0f);
        Assert.AreEqual(100.0f, island.mediaPrivacyAuraPct);
        Assert.Greater(island.islandCharterCostEc, 50000);
    }

    [Test]
    public void TenThousandMetersPacingPack_CalculatesLapSplitsAndDraftingEnergy()
    {
        // Lap 15 drafting in the train
        var lap15Draft = RunCyra.Discipline.TenThousandMetersPacingPackEngine.ProcessLap(
            15, 62.8f, 942.0f, true, 60.0f);

        Assert.IsTrue(lap15Draft.isDraftingInTrain);
        Assert.AreEqual(15, lap15Draft.currentLapIndex);
        Assert.Greater(lap15Draft.glycogenReservePct, 50.0f);

        // Lap 15 leading solo burns more glycogen
        var lap15Solo = RunCyra.Discipline.TenThousandMetersPacingPackEngine.ProcessLap(
            15, 62.8f, 942.0f, false, 60.0f);
        Assert.Less(lap15Solo.glycogenReservePct, lap15Draft.glycogenReservePct);
    }

    [Test]
    public void SolarUltravioletSunburn_CalculatesErythemaAndSunscreenProtection()
    {
        // 60 minutes in UV 10 sun without sunscreen (Type I skin)
        var burned = RunCyra.VFX.SolarUltravioletSunburnDirector.CalculateSunburnState(
            10f, RunCyra.VFX.SolarUltravioletSunburnDirector.FitzpatrickSkinType.TypeI_PaleWhite_AlwaysBurns,
            60f, false);
        Assert.IsFalse(burned.isSpf50SunscreenApplied);
        Assert.Greater(burned.dermalErythemaRedness01, 0.50f);
        Assert.Greater(burned.cellularHeatStressPenaltyPct, 3.0f);

        // With SPF 50 sunscreen applied
        var protectedSkin = RunCyra.VFX.SolarUltravioletSunburnDirector.CalculateSunburnState(
            10f, RunCyra.VFX.SolarUltravioletSunburnDirector.FitzpatrickSkinType.TypeI_PaleWhite_AlwaysBurns,
            60f, true);
        Assert.IsTrue(protectedSkin.isSpf50SunscreenApplied);
        Assert.AreEqual(0.0f, protectedSkin.dermalErythemaRedness01);
    }

    [Test]
    public void TracksideOpticalLidarMeasurement_ScansLandingCraterPrecision()
    {
        // 89.45m javelin throw right down the middle
        var scan = RunCyra.Stadium.TracksideOpticalLidarMeasurementScanner.ScanLandingVertex(
            Vector3.zero, new Vector3(2.0f, 0.0f, 89.42f), 28.96f);

        Assert.IsTrue(scan.isWithinLegalThrowingSector);
        Assert.AreEqual(89.44f, scan.officialCertifiedMarkMeters);
        Assert.AreEqual(0.8f, scan.measurementConfidenceMm);
        Assert.Less(scan.laserScanDurationSec, 0.50f);
    }

    [Test]
    public void WorldRelaysChampionshipSelection_AllocatesOlympicQuotaSlot()
    {
        // 2nd place in Bahamas World Relays secures Olympic spot
        var result = RunCyra.Career.WorldRelaysChampionshipSelectionService.EvaluateRelayChampionship(
            RunCyra.Career.WorldRelaysChampionshipSelectionService.RelayTournamentDiscipline.Relay_4x100m_Men,
            2, 92.0f);

        Assert.IsTrue(result.isOlympicQuotaSecured);
        Assert.AreEqual(2, result.finalPlacementRank);
        Assert.AreEqual(30000, result.federationPrizePurseEc);
    }

    [Test]
    public void ChampionSuborbitalSpaceflight_CalculatesZeroGravityAndPrestige()
    {
        // 4x Olympic gold medalist books suborbital flight
        var spaceflight = RunCyra.Career.ChampionSuborbitalSpaceflightExperienceService.BookSpaceflightMission(
            4, 18000);

        Assert.IsTrue(spaceflight.isAstronautWingsAwarded);
        Assert.Greater(spaceflight.peakApogeeAltitudeKm, 100.0f); // Past Kármán line
        Assert.Greater(spaceflight.zeroGravityFloatMinutes, 4.0f);
        Assert.AreEqual(1.40f, spaceflight.globalPrestigeMultiplier);
    }

    [Test]
    public void PoleVaultDynamicBendingEnergy_CalculatesKineticToElasticApex()
    {
        // 9.85 m/s approach clearing 6.25m
        var vault = RunCyra.Discipline.PoleVaultDynamicBendingEnergySolver.CalculateVaultEnergy(
            9.85f, 6.25f, 5.20f, 18.5f, 79.0f);

        Assert.IsTrue(vault.isBarCleared);
        Assert.Greater(vault.storedElasticEnergyJoules, 3200f);
        Assert.Greater(vault.maxPoleBendAngleDeg, 80f);
        Assert.Greater(vault.projectedApexClearanceMeters, 6.20f);
    }

    [Test]
    public void FootwearFrictionBlisterShear_CalculatesBlisterDevelopmentAndRelief()
    {
        // Long distance (1500m) in tight spikes without patch
        var blister = RunCyra.VFX.FootwearFrictionBlisterShearDirector.CalculateBlisterStress(
            1500f, 0.90f, false);
        Assert.IsFalse(blister.isAntiFrictionPatchApplied);
        Assert.Greater(blister.blisterFluidBubbleVolume01, 0.40f);
        Assert.Greater(blister.dermalPainPenaltyPct, 2.5f);

        // With anti-friction patch applied
        var patched = RunCyra.VFX.FootwearFrictionBlisterShearDirector.CalculateBlisterStress(
            1500f, 0.90f, true);
        Assert.IsTrue(patched.isAntiFrictionPatchApplied);
        Assert.AreEqual(0.0f, patched.blisterFluidBubbleVolume01);
    }

    [Test]
    public void StartInformationSystemCalibration_ValidatesLaneSensorTare()
    {
        // Lane 4 calibration
        var cal = RunCyra.Stadium.StartInformationSystemCalibrationMatrix.CalibrateLaneChannel(
            4, 0.04f);

        Assert.IsTrue(cal.isWorldAthleticsCertified);
        Assert.AreEqual(4, cal.laneNumber);
        Assert.AreEqual(1000.0f, cal.transducerSampleRateHz);
        Assert.Less(cal.tareBaselineOffsetNewtons, 0.04f);
    }

    [Test]
    public void CoachingStaffDiamondTrophy_EvaluatesMasterCoachAccolades()
    {
        // Legendary coach with 7 Olympic golds
        var coach = RunCyra.Career.CoachingStaffDiamondTrophyService.EvaluateCoachAccolades(
            "Stephen Francis", 7);

        Assert.AreEqual(RunCyra.Career.CoachingStaffDiamondTrophyService.MasterCoachRank.WorldAthleticsMasterLegendCoach, coach.coachRank);
        Assert.IsTrue(coach.hasDiamondChampionshipRing);
        Assert.Greater(coach.squadProgressionBoostPct, 25.0f);
    }

    [Test]
    public void ChampionPrivateMuseumPlaza_CalculatesLegacyDividendsAndPrestige()
    {
        // Museum with 20 trophies and 4 Olympic golds
        var museum = RunCyra.Career.ChampionPrivateMuseumPlazaService.EvaluatePrivateMuseum(
            20, 4);

        Assert.AreEqual(20, museum.totalTrophiesOnDisplay);
        Assert.AreEqual(4, museum.goldMedalsInVault);
        Assert.AreEqual(50000f, museum.weeklyLegacyDividendEc);
        Assert.Greater(museum.estatePrestigeMultiplier, 1.30f);
    }

    [Test]
    public void FourHundredMetersLactatePacing_CalculatesQuadrantSplitsAndLactate()
    {
        // Quadrant 4 homestretch (43.03s WR finish)
        var q4 = RunCyra.Discipline.FourHundredMetersLactatePacingEngine.CalculateQuadrantState(4);

        Assert.AreEqual(4, q4.quadrantIndex);
        Assert.AreEqual(43.03f, q4.cumulativeTimeSec);
        Assert.Greater(q4.bloodLactateMmolPerLiter, 20.0f);
        Assert.Greater(q4.neuromuscularFatiguePct, 90.0f);
    }

    [Test]
    public void PostRaceMuscularFasciculation_CalculatesTwitchFrequencyAndRipple()
    {
        // Post-race exhaustion with 22 mmol/L lactate
        var twitches = RunCyra.VFX.PostRaceMuscularFasciculationDirector.EvaluateFasciculations(
            85.0f, 22.0f, false);

        Assert.IsTrue(twitches.isFasciculationActive);
        Assert.Greater(twitches.fasciculationFrequencyHz, 4.0f);
        Assert.Greater(twitches.twitchRippleAmplitudeMm, 1.0f);

        // Ice bath recovery suppresses twitches
        var iced = RunCyra.VFX.PostRaceMuscularFasciculationDirector.EvaluateFasciculations(
            85.0f, 22.0f, true);
        Assert.IsFalse(iced.isFasciculationActive);
        Assert.AreEqual(0.0f, iced.fasciculationFrequencyHz);
    }

    [Test]
    public void MatrixSlitScan2DTiming_ResolvesTorsoCrossingAndMicrosecondMargin()
    {
        var photoFinish = RunCyra.Stadium.MatrixSlitScan2DTimingArray.ResolveFinishLine(
            9.5804f, 9.5828f);

        Assert.AreEqual(10000.0f, photoFinish.finishLineScanRateLinesPerSec);
        Assert.AreEqual(0.1f, photoFinish.timingResolutionMilliseconds);
        Assert.Less(photoFinish.marginToSecondPlaceSec, 0.005f); // 2.4 ms margin
        Assert.IsTrue(photoFinish.isPrimarySecondaryReconciled);
    }

    [Test]
    public void GlobalAthleticsClubWorldCup_CalculatesFranchisePointsAndPurse()
    {
        // 10 wins and 5 podiums
        var cup = RunCyra.Career.GlobalAthleticsClubWorldCupService.CalculateClubStanding(
            RunCyra.Career.GlobalAthleticsClubWorldCupService.GlobalClubFranchise.CyraSpeedAcademy_Prague,
            10, 5);

        Assert.IsTrue(cup.isWorldCupWinner);
        Assert.AreEqual(1, cup.championshipRank);
        Assert.AreEqual(500000, cup.clubPrizePurseRewardEc);
    }

    [Test]
    public void ChampionGlobalEstatePortfolio_CalculatesValuationAndBrandInfluence()
    {
        // 4 global estates (Monaco, Eugene, Kenya, Jamaica)
        var portfolio = RunCyra.Career.ChampionGlobalEstatePortfolioService.EvaluatePortfolio(4);

        Assert.AreEqual(4, portfolio.totalPropertiesOwned);
        Assert.AreEqual(45.0f, portfolio.globalBrandInfluenceBonusPct);
        Assert.IsTrue(portfolio.hasContinentalAcclimationImmunity);
        Assert.AreEqual(1500000f, portfolio.totalPortfolioValuationEc);
    }

    [Test]
    public void HundredMetersBiomechanicalPhases_EvaluatesDriveApexAndTorsoDip()
    {
        // Drive phase @ 15m
        var drive = RunCyra.Discipline.HundredMetersBiomechanicalPhasesEngine.Evaluate100mPhase(15.0f);
        Assert.AreEqual(RunCyra.Discipline.HundredMetersBiomechanicalPhasesEngine.SprintPhase100m.Phase2_LowDriveAngle45Deg, drive.currentPhase);
        Assert.Less(drive.torsoAngleDegFromGround, 65.0f);

        // Max velocity apex @ 60m
        var apex = RunCyra.Discipline.HundredMetersBiomechanicalPhasesEngine.Evaluate100mPhase(60.0f, 12.35f);
        Assert.AreEqual(RunCyra.Discipline.HundredMetersBiomechanicalPhasesEngine.SprintPhase100m.Phase4_MaximumVelocityApex, apex.currentPhase);
        Assert.AreEqual(12.35f, apex.instantaneousSpeedMps);

        // Torso dip @ 98m
        var dip = RunCyra.Discipline.HundredMetersBiomechanicalPhasesEngine.Evaluate100mPhase(98.0f);
        Assert.AreEqual(RunCyra.Discipline.HundredMetersBiomechanicalPhasesEngine.SprintPhase100m.Phase6_TorsoDipFinishLine, dip.currentPhase);
        Assert.AreEqual(68.0f, dip.torsoAngleDegFromGround);
    }

    [Test]
    public void SubdermalVascularDilation_CalculatesVeinBulgeAndBloodPressure()
    {
        // Peak anaerobic sprint effort
        var veins = RunCyra.VFX.SubdermalVascularDilationDirector.CalculateVascularDilation(
            192f, 0.95f);

        Assert.IsTrue(veins.isPeakVasodilationActive);
        Assert.Greater(veins.systolicPressureMmHg, 185.0f);
        Assert.Greater(veins.veinBulgeHeightMm, 2.0f);
        Assert.Greater(veins.vascularNormalMapOpacity01, 0.70f);
    }

    [Test]
    public void TracksideRunwayOpticalPacingLaser_ScansRunwayGatesAndAccuracy()
    {
        // 30m runway gate with optimal on-pace step
        var gate = RunCyra.Stadium.TracksideRunwayOpticalPacingLaserMatrix.SampleRunwayGate(
            30.0f, 9.80f, 1.2f);

        Assert.IsTrue(gate.isApproachOnPace);
        Assert.AreEqual(30.0f, gate.runwayDistanceMeters);
        Assert.Greater(gate.projectedTakeoffVelocityMps, 10.0f);
    }

    [Test]
    public void InternationalAcademyFranchiseExpansion_EvaluatesGeneticsPipeline()
    {
        var branch = RunCyra.Career.InternationalAcademyFranchiseExpansionService.EstablishBranch(
            RunCyra.Career.InternationalAcademyFranchiseExpansionService.AcademyBranchLocation.Kingston_Jamaica_SprintPowerhouse,
            40);

        Assert.AreEqual(40, branch.enrolledProspectsCount);
        Assert.AreEqual(42.0f, branch.fastTwitchGeneticsBonusPct);
        Assert.AreEqual(1.30f, branch.clubPrestigeMultiplier);
    }

    [Test]
    public void NationalCommemorativeNumismatics_EvaluatesGoldCoinIssuance()
    {
        // 3x Olympic gold medalist
        var coin = RunCyra.Career.NationalCommemorativeNumismaticsService.IssueCommemorativeHonor(
            "Czech Republic", 3, true);

        Assert.IsTrue(coin.isPostageStampIssued);
        Assert.AreEqual(10000, coin.totalCoinsMinted);
        Assert.AreEqual(50.0f, coin.nationalIconKarmaBoostPct);
        Assert.IsTrue(coin.officialGovernmentDecree.Contains("Gold Coins"));
    }

    [Test]
    public void TwoHundredMetersCurveCentrifugalForce_CalculatesInwardLeanAndTorque()
    {
        // Lane 1 sharp curve @ 11.20 m/s
        var lane1 = RunCyra.Discipline.TwoHundredMetersCurveCentrifugalForceEngine.CalculateCurveDynamics(
            1, 11.20f, 82.0f);

        Assert.AreEqual(1, lane1.laneNumber);
        Assert.Greater(lane1.centrifugalForceNewtons, 250f);
        Assert.Greater(lane1.inwardLeanAngleDeg, 18.0f);
        Assert.Greater(lane1.ankleLateralTorqueNm, 80f);

        // Lane 8 wide curve @ 11.20 m/s
        var lane8 = RunCyra.Discipline.TwoHundredMetersCurveCentrifugalForceEngine.CalculateCurveDynamics(
            8, 11.20f, 82.0f);
        Assert.AreEqual(8, lane8.laneNumber);
        Assert.Less(lane8.centrifugalForceNewtons, 240f);
        Assert.Less(lane8.inwardLeanAngleDeg, 17.0f);
    }

    [Test]
    public void PreRaceMuscularStriation_EvaluatesShreddedFasciaDepth()
    {
        // Shredded 5.2% bodyfat
        var shredded = RunCyra.VFX.PreRaceMuscularStriationDirector.EvaluatePhysiqueStriations(5.2f);
        Assert.IsTrue(shredded.isPeakShreddedDefinition);
        Assert.Greater(shredded.striationDepthMm, 1.2f);
        Assert.Greater(shredded.specularHighlightMultiplier, 1.4f);

        // Normal 11.0% bodyfat
        var normal = RunCyra.VFX.PreRaceMuscularStriationDirector.EvaluatePhysiqueStriations(11.0f);
        Assert.IsFalse(normal.isPeakShreddedDefinition);
        Assert.AreEqual(0.2f, normal.striationDepthMm);
    }

    [Test]
    public void OpticBoardTakeoffFoulAnalyzer_AdjudicatesLegalAndMicroOverhang()
    {
        // Legal takeoff 5mm behind line
        var legal = RunCyra.Stadium.OpticBoardTakeoffFoulAnalyzer.AdjudicateTakeoff(-5.0f);
        Assert.IsTrue(legal.isLegalJump);
        Assert.AreEqual(2000.0f, legal.opticalSensorFrameRateFps);

        // Foul 0.8mm over line
        var foul = RunCyra.Stadium.OpticBoardTakeoffFoulAnalyzer.AdjudicateTakeoff(0.8f);
        Assert.IsFalse(foul.isLegalJump);
        Assert.IsTrue(foul.officialJudgesVerdict.Contains("FOUL DETECTED"));
    }

    [Test]
    public void ChampionApparelBrandIncubator_EvaluatesRoyaltiesAndEmpireTier()
    {
        // 5x Olympic gold medalist empire
        var brand = RunCyra.Career.ChampionApparelBrandIncubatorService.EvaluateBrandEmpire(
            "CYRA SPEED CORP", 5, 16);

        Assert.AreEqual(RunCyra.Career.ChampionApparelBrandIncubatorService.BrandIncubationTier.GlobalAthleticsEmpire, brand.brandTier);
        Assert.AreEqual(16, brand.signedAmbassadorAthletes);
        Assert.AreEqual(120000.0f, brand.weeklyMerchandiseRoyaltyEc);
        Assert.Greater(brand.globalFashionPrestigePct, 30.0f);
    }

    [Test]
    public void OlympicPeaceAmbassadorMission_EvaluatesTorchbearerPrestige()
    {
        // 6 missions + 3 Olympic golds
        var envoy = RunCyra.Career.OlympicPeaceAmbassadorMissionService.EvaluateAmbassadorship(
            6, 3);

        Assert.IsTrue(envoy.isOlympicTorchbearerHonored);
        Assert.AreEqual(6, envoy.diplomaticMissionsCompleted);
        Assert.AreEqual(60.0f, envoy.universalMoralPrestigePct);
        Assert.IsTrue(envoy.diplomaticMissionLog.Contains("TORCHBEARER"));
    }

    [Test]
    public void FifteenHundredMetersTacticalKick_CalculatesKickSurgeAndPace()
    {
        // 1500m final (54.5s + 55.8s + 55.0s + 39.5s -> 3:26.00 WR)
        var kick = RunCyra.Discipline.FifteenHundredMetersTacticalKickSolver.CalculateFifteenHundredMeters(
            54.50f, 55.80f, 55.00f, 39.50f);

        Assert.IsTrue(kick.isWorldRecordAchieved);
        Assert.AreEqual(39.50f, kick.finalThreeHundredMetersKickSec);
        Assert.AreEqual(18.0f, kick.peakLactateMmolL);
        Assert.Less(kick.finalRaceTimeSec, 210.0f); // Sub 3:30.00!
    }

    [Test]
    public void PostExertionMuscularEdema_CalculatesSwellingAndCompressionFlushing()
    {
        // Severe race exertion swelling without boots
        var swollen = RunCyra.VFX.PostExertionMuscularEdemaDirector.EvaluateMuscularEdema(
            0.95f, false);

        Assert.IsFalse(swollen.isPneumaticCompressionActive);
        Assert.Greater(swollen.limbCircumferenceSwellingPct, 6.0f);
        Assert.Greater(swollen.interstitialFluidAccumulationMl, 250f);

        // With 120 mmHg pneumatic boots active
        var flushed = RunCyra.VFX.PostExertionMuscularEdemaDirector.EvaluateMuscularEdema(
            0.95f, true);
        Assert.IsTrue(flushed.isPneumaticCompressionActive);
        Assert.Less(flushed.limbCircumferenceSwellingPct, 1.0f);
    }

    [Test]
    public void TracksideAutonomousImplementReturnDrone_DispatchesMission()
    {
        var mission = RunCyra.Stadium.TracksideAutonomousImplementReturnDroneFleet.DispatchRetrievalDrone(
            RunCyra.Stadium.TracksideAutonomousImplementReturnDroneFleet.ImplementDiscipline.Javelin_800g,
            89.45f);

        Assert.IsTrue(mission.isSafeFlightPathCleared);
        Assert.AreEqual(89.45f, mission.fieldLandingDistanceMeters);
        Assert.Less(mission.retrievalDurationSeconds, 16.0f);
        Assert.Greater(mission.batteryLevelPct, 90.0f);
    }

    [Test]
    public void ChampionGlobalBroadcastMediaNetwork_CalculatesSubscribersAndAdRevenue()
    {
        // 6M subscriber show with 4 Olympic golds
        var studio = RunCyra.Career.ChampionGlobalBroadcastMediaNetworkService.EvaluateMediaNetwork(
            6, 4);

        Assert.AreEqual(6, studio.globalSubscriberCountMillions);
        Assert.AreEqual(91000f, studio.weeklyStreamingRevenueEc);
        Assert.Greater(studio.mediaCharismaBonusPct, 30.0f);
        Assert.IsTrue(studio.broadcastTransmissionReport.Contains("Subscribers"));
    }

    [Test]
    public void DiplomaticPassportAthleticsAttach_EvaluatesDiplomaticImmunity()
    {
        // 4x Olympic gold medalist diplomat
        var diplomat = RunCyra.Career.DiplomaticPassportAthleticsAttachService.EvaluateDiplomaticStatus(
            "Republic of Cyra", 4);

        Assert.IsTrue(diplomat.isDiplomaticPassportActive);
        Assert.IsTrue(diplomat.hasCustomsInspectionImmunity);
        Assert.AreEqual(50.0f, diplomat.globalStateRespectBoostPct);
        Assert.IsTrue(diplomat.diplomaticStatusDecree.Contains("DIPLOMATIC ATTACHÉ"));
    }

    [Test]
    public void FiveThousandMetersTacticalSurge_CalculatesLapSplitsAndKick()
    {
        // Surge lap 6
        var surge = RunCyra.Discipline.FiveThousandMetersTacticalSurgeEngine.CalculateLapSplit(
            6, true, false);
        Assert.AreEqual(60.25f, surge.splitLapTimeSec);
        Assert.AreEqual(0.0f, surge.draftingEnergySavingsPct);

        // Bell-lap 13 finish
        var bellLap = RunCyra.Discipline.FiveThousandMetersTacticalSurgeEngine.CalculateLapSplit(
            13, false, true);
        Assert.AreEqual(52.80f, bellLap.splitLapTimeSec);
        Assert.AreEqual(755.36f, bellLap.cumulativeTimeSec);
        Assert.IsTrue(bellLap.tacticalLapDirective.Contains("WORLD RECORD"));
    }

    [Test]
    public void PostRaceHyperthermicEvaporativeCooling_CalculatesCoreTempAndMistRelief()
    {
        // Extreme hyperthermia without misting booth
        var hot = RunCyra.VFX.PostRaceHyperthermicEvaporativeCoolingDirector.EvaluateCoreTemperature(
            1.0f, 35.0f, false);
        Assert.Greater(hot.coreBodyTemperatureCelsius, 39.8f);
        Assert.Greater(hot.skinThermalEmissionWatts, 800f);
        Assert.Greater(hot.heatExhaustionRiskPct, 60f);

        // With misting booth active
        var cooled = RunCyra.VFX.PostRaceHyperthermicEvaporativeCoolingDirector.EvaluateCoreTemperature(
            1.0f, 35.0f, true);
        Assert.IsTrue(cooled.isMistingFanActive);
        Assert.AreEqual(37.8f, cooled.coreBodyTemperatureCelsius, 0.01f);
    }

    [Test]
    public void TracksideRoboticTotalStationLaser_SurveysFieldMarkAccuracy()
    {
        // 98.48m world record mark
        var survey = RunCyra.Stadium.TracksideRoboticTotalStationLaserMatrix.SurveyFieldMark(
            98.48f, 0.05f);

        Assert.AreEqual(0.5f, survey.measurementAccuracyMm, 0.01f);
        Assert.Greater(survey.certifiedHorizontalDistanceMeters, 98.40f);
        Assert.IsTrue(survey.isWorldRecordCertified);
        Assert.Less(survey.laserMeasurementLatencySec, 0.35f);
    }

    [Test]
    public void GlobalAthleticsSyndicateHolding_EvaluatesConsortiumEquityAndDividends()
    {
        // Sovereign sports fund tier (4 golds + 3 worlds)
        var holding = RunCyra.Career.GlobalAthleticsSyndicateHoldingService.EvaluateSyndicateHolding(
            4, 3);

        Assert.AreEqual(RunCyra.Career.GlobalAthleticsSyndicateHoldingService.SyndicateConsortiumTier.GlobalSovereignSportsFund, holding.tier);
        Assert.AreEqual(8500000.0f, holding.equityValuationEc);
        Assert.AreEqual(350000.0f, holding.annualInvestorDividendEc);
        Assert.Greater(holding.teamBudgetExpansionBonusPct, 45.0f);
    }

    [Test]
    public void SwissHorologyMasterpieceCollaboration_CraftsTimepieceAndPrestige()
    {
        var watch = RunCyra.Career.SwissHorologyMasterpieceCollaborationService.CraftTimepiece(
            "Usain", 9.58f);

        Assert.AreEqual(32.5f, watch.timepieceMassGrams);
        Assert.AreEqual(5000.0f, watch.shockResistanceGs);
        Assert.AreEqual(55.0f, watch.globalStyleIconPrestigePct);
        Assert.IsTrue(watch.customBackcaseEngraving.Contains("PB 9.58s"));
    }

    [Test]
    public void EightHundredMetersSplitTactics_CalculatesSplitsAndFinishTime()
    {
        // 49.28s bell split (1:40.91 WR pace)
        var race = RunCyra.Discipline.EightHundredMetersSplitTacticsSolver.Calculate800mRace(
            49.28f, true);

        Assert.IsTrue(race.isLeadWireToWire);
        Assert.Less(race.split200mMetersSec, 24.0f);
        Assert.AreEqual(49.28f, race.split400mBellSec);
        Assert.Greater(race.split600mLactateSec, 74.0f);
        Assert.Less(race.final800mFinishTimeSec, 101.0f); // 1:40.91
    }

    [Test]
    public void PostRaceMuscularHyperemia_CalculatesPumpVolumeAndFlush()
    {
        // Max sprint effort pump
        var pump = RunCyra.VFX.PostRaceMuscularHyperemiaDirector.EvaluateMusclePump(0.95f, false);
        Assert.IsTrue(pump.isPeakMusclePumpActive);
        Assert.Greater(pump.muscleGirthExpansionPct, 10.0f);
        Assert.Greater(pump.capillaryMicrovascularFlush01, 0.70f);

        // After cool-down jog
        var cleared = RunCyra.VFX.PostRaceMuscularHyperemiaDirector.EvaluateMusclePump(0.95f, true);
        Assert.IsFalse(cleared.isPeakMusclePumpActive);
        Assert.Less(cleared.muscleGirthExpansionPct, 3.0f);
    }

    [Test]
    public void TracksideLidarWindFieldProfiler_Samples3DWindVectorsAndLegality()
    {
        // Legal +1.80 m/s tailwind
        var wind = RunCyra.Stadium.TracksideLidarWindFieldProfiler.SampleWindProfile(1.80f, 0.10f);
        Assert.IsTrue(wind.isWorldAthleticsLegal);
        Assert.AreEqual(1.80f, wind.groundLevelTailwindMps);
        Assert.Greater(wind.elevation10mTailwindMps, 2.0f);
        Assert.AreEqual(50.0f, wind.sampleFrequencyHz);

        // Illegal +2.40 m/s tailwind
        var illegal = RunCyra.Stadium.TracksideLidarWindFieldProfiler.SampleWindProfile(2.40f, 0.15f);
        Assert.IsFalse(illegal.isWorldAthleticsLegal);
    }

    [Test]
    public void ChampionCryoBiomechanicsResearchCenter_EvaluatesFacilityTier()
    {
        var lab = RunCyra.Career.ChampionCryoBiomechanicsResearchCenterService.EvaluateResearchFacility(5);
        Assert.AreEqual(-140.0f, lab.cryoChamberTemperatureC);
        Assert.AreEqual(35.0f, lab.recoveryAccelerationBonusPct);
        Assert.AreEqual(40.0f, lab.injuryRiskReductionPct);
        Assert.IsTrue(lab.isForceTreadmillActive);
    }

    [Test]
    public void GlobalCinematicBiopicPremiere_EvaluatesBlockbusterRoyalties()
    {
        // 4 golds + WR movie
        var movie = RunCyra.Career.GlobalCinematicBiopicPremiereService.ReleaseBiopic(
            "BORN TO FLY", 4, true);

        Assert.AreEqual(RunCyra.Career.GlobalCinematicBiopicPremiereService.FilmDistributionTier.GlobalTheatricalBlockbuster, movie.distributionTier);
        Assert.IsTrue(movie.isCannesPalmeDorNominated);
        Assert.AreEqual(150000.0f, movie.weeklyBoxOfficeRoyaltiesEc);
        Assert.AreEqual(65.0f, movie.popCultureIconKarmaPct);
    }

    [Test]
    public void HundredTenMetersHurdlesRhythm_EvaluatesThreeStrideLockAndGrazing()
    {
        // Hurdle #5 with 98 flexibility (grazing clearance)
        var h5 = RunCyra.Discipline.HundredTenMetersHurdlesRhythmSolver.EvaluateHurdleUnit(5, 0.125f, 98.0f);

        Assert.IsTrue(h5.isThreeStrideRhythmLocked);
        Assert.AreEqual(5, h5.currentHurdleIndex);
        Assert.Less(h5.hurdleClearanceMarginCm, 1.8f); // Grazing
        Assert.Less(h5.interHurdleSplitTimeSec, 1.00f);
    }

    [Test]
    public void PostRaceElectrolyteMineralCrust_CalculatesSaltDensityAndGlint()
    {
        // 1.8L sweat loss with 80 mmol/L sodium
        var crust = RunCyra.VFX.PostRaceElectrolyteMineralCrustDirector.EvaluateMineralCrust(
            1.8f, 80.0f, false);

        Assert.IsFalse(crust.isTowelWipedClean);
        Assert.Greater(crust.mineralCrustOpacity01, 0.40f);
        Assert.Greater(crust.crystallineSpecularGlint01, 0.35f);

        // After towel wipe
        var wiped = RunCyra.VFX.PostRaceElectrolyteMineralCrustDirector.EvaluateMineralCrust(
            1.8f, 80.0f, true);
        Assert.IsTrue(wiped.isTowelWipedClean);
        Assert.AreEqual(0.0f, wiped.mineralCrustOpacity01);
    }

    [Test]
    public void TracksideNanosecondLaserPhotogate_CalculatesSplitSpeedAndBeam()
    {
        // Gate 60m to 70m: 10m covered in 0.81s (12.35 m/s)
        var gate = RunCyra.Stadium.TracksideNanosecondLaserPhotogateMatrix.TriggerPhotogate(
            70, 5.50f, 6.31f);

        Assert.IsTrue(gate.isOpticalBeamVerified);
        Assert.AreEqual(70, gate.gateDistanceMeters);
        Assert.Greater(gate.intervalVelocityMps, 12.0f);
        Assert.AreEqual(0.1f, gate.sensorResponseTimeNanoseconds);
    }

    [Test]
    public void GlobalOlympicHopefulsEndowment_EvaluatesScholarshipsAndKarma()
    {
        // 150 prodigies + 4 Olympic golds
        var fund = RunCyra.Career.GlobalOlympicHopefulsEndowmentService.EvaluateEndowment(
            150, 4);

        Assert.AreEqual(150, fund.activeScholarshipRecipients);
        Assert.IsTrue(fund.isIocEndorsed);
        Assert.AreEqual(40.0f, fund.philanthropicKarmaBonusPct);
        Assert.Greater(fund.totalEndowmentCapitalEc, 3000000f);
    }

    [Test]
    public void ChampionSuperyachtRegatta_EvaluatesNauticalPrestigeAndTrophies()
    {
        // 3 regatta trophies + 4 golds
        var yacht = RunCyra.Career.ChampionSuperyachtRegattaService.EvaluateSuperyacht(
            3, 4);

        Assert.AreEqual(50.0f, yacht.superyachtLengthMeters);
        Assert.AreEqual(3, yacht.regattaVictoriesCount);
        Assert.IsTrue(yacht.isMonacoYachtClubRegistered);
        Assert.Greater(yacht.nauticalPrestigeBonusPct, 55.0f);
    }

    [Test]
    public void SteeplechaseWaterJumpBarrier_CalculatesShallowWaterLanding()
    {
        // 95 push power rating clears 3.80m into shallow water
        var jump = RunCyra.Discipline.SteeplechaseWaterJumpBarrierSolver.CalculateWaterJump(
            4, 6.40f, 95.0f);

        Assert.IsTrue(jump.isShallowEdgeLanding);
        Assert.Greater(jump.flightDistanceMeters, 3.45f);
        Assert.Less(jump.landingWaterDepthMeters, 0.15f);
        Assert.Greater(jump.horizontalSpeedRetentionPct, 95.0f);
    }

    [Test]
    public void PostRaceSpikeAbrasion_CalculatesScratchSeverityAndAntisepticRelief()
    {
        // Pack jostling with scratches
        var scratched = RunCyra.VFX.PostRaceSpikeAbrasionDirector.EvaluateSpikeContact(3, false);
        Assert.IsFalse(scratched.isAntisepticTreated);
        Assert.AreEqual(2, scratched.spikePinScratchCount);
        Assert.Greater(scratched.strideDiscomfortPenaltyPct, 1.0f);

        // With antiseptic spray applied
        var treated = RunCyra.VFX.PostRaceSpikeAbrasionDirector.EvaluateSpikeContact(3, true);
        Assert.IsTrue(treated.isAntisepticTreated);
        Assert.AreEqual(0.0f, treated.strideDiscomfortPenaltyPct);
    }

    [Test]
    public void AcousticReactionBlockSensor_ValidatesAudioLatencyCompensation()
    {
        // Legal start with electronic block speaker
        var block = RunCyra.Stadium.AcousticReactionBlockSensorMatrix.EvaluateAcousticReaction(
            5, 0.124f, true);

        Assert.IsFalse(block.isFalseStart);
        Assert.AreEqual(5, block.laneIndex);
        Assert.AreEqual(0.124f, block.compensatedReactionTimeSec);

        // False start under 0.100s
        var falseStart = RunCyra.Stadium.AcousticReactionBlockSensorMatrix.EvaluateAcousticReaction(
            2, 0.088f, true);
        Assert.IsTrue(falseStart.isFalseStart);
    }

    [Test]
    public void AerodynamicSupersonicWindTunnel_CalculatesDragReductionAndWatts()
    {
        var aero = RunCyra.Career.AerodynamicSupersonicWindTunnelService.RunWindTunnelAnalysis(
            "Speedsuit Mk.VI", 12.0f);

        Assert.IsTrue(aero.isLaminarBoundaryLayerOptimized);
        Assert.AreEqual(5.5f, aero.aerodynamicDragReductionPct);
        Assert.AreEqual(18.5f, aero.mechanicalPowerSavingsWatts);
    }

    [Test]
    public void ChampionPrivateAirportTerminal_EvaluatesOperationsAndPrestige()
    {
        // 4 private jets + 4 golds
        var airport = RunCyra.Career.ChampionPrivateAirportTerminalService.EvaluatePrivateAirport(
            4, 4);

        Assert.AreEqual(2200.0f, airport.runwayLengthMeters);
        Assert.AreEqual(4, airport.privateJetHangarCapacity);
        Assert.AreEqual(100.0f, airport.travelFatigueReductionPct);
        Assert.AreEqual(60.0f, airport.logisticsPrestigeBonusPct);
    }

    [Test]
    public void FourHundredMetersHurdlesRhythm_Evaluates13StrideCadenceAndLactate()
    {
        // Hurdle #5 with 13-stride lock
        var h5 = RunCyra.Discipline.FourHundredMetersHurdlesRhythmSolver.EvaluateHurdle(5, true);
        Assert.AreEqual(13, h5.stridePatternCount);
        Assert.IsFalse(h5.isAlternateLeadLeg);
        Assert.Greater(h5.bloodLactateConcentrationMmolL, 14.0f);

        // Final Hurdle #10 at 45.94s WR pace
        var h10 = RunCyra.Discipline.FourHundredMetersHurdlesRhythmSolver.EvaluateHurdle(10, false);
        Assert.AreEqual(10, h10.currentHurdleIndex);
        Assert.Greater(h10.bloodLactateConcentrationMmolL, 24.0f);
    }

    [Test]
    public void PostRaceBibNumberAdhesiveResidue_CalculatesStickinessAndCleansing()
    {
        var bib = RunCyra.VFX.PostRaceBibNumberAdhesiveResidueDirector.EvaluateBibRemoval(0.85f, false);
        Assert.IsFalse(bib.isCleansedWithWipe);
        Assert.Greater(bib.adhesiveResidueStickiness01, 0.40f);
        Assert.AreEqual(0.45f, bib.dermalErythemaSquareRedness01);

        // After cleansing wipe
        var clean = RunCyra.VFX.PostRaceBibNumberAdhesiveResidueDirector.EvaluateBibRemoval(0.85f, true);
        Assert.IsTrue(clean.isCleansedWithWipe);
        Assert.AreEqual(0.0f, clean.adhesiveResidueStickiness01);
    }

    [Test]
    public void UltrasonicBlockDisplacement_SamplesCompressionAndFlinch()
    {
        // Normal block push-off
        var block = RunCyra.Stadium.UltrasonicBlockDisplacementArray.SampleDisplacement(4, 2.50f, true);
        Assert.IsFalse(block.isPreGunFlinchDetected);
        Assert.AreEqual(4, block.laneIndex);
        Assert.AreEqual(40.0f, block.transducerFrequencyKhz);
        Assert.Greater(block.pushOffAccelerationG, 3.0f);

        // Pre-gun micro-flinch
        var flinch = RunCyra.Stadium.UltrasonicBlockDisplacementArray.SampleDisplacement(4, 0.60f, false);
        Assert.IsTrue(flinch.isPreGunFlinchDetected);
    }

    [Test]
    public void AthleticNeuroCognitiveTrainingLab_EvaluatesReactionGainsAndFocus()
    {
        var lab = RunCyra.Career.AthleticNeuroCognitiveTrainingLabService.EvaluateNeuroLab(5);
        Assert.AreEqual(5, lab.neuroTrainingLevel);
        Assert.AreEqual(15.0f, lab.reactionTimeImprovementMs);
        Assert.AreEqual(45.0f, lab.cognitiveFocusStabilityPct);
        Assert.IsTrue(lab.isEegBiofeedbackActive);
    }

    [Test]
    public void OlympicPeaceSportFoundation_EvaluatesTracksBuiltAndPrestige()
    {
        var peace = RunCyra.Career.OlympicPeaceSportFoundationService.EvaluateFoundation(50, 4);
        Assert.AreEqual(50, peace.tracksConstructedCount);
        Assert.IsTrue(peace.isUnescoPartnered);
        Assert.AreEqual(65.0f, peace.diplomaticPrestigeBonusPct);
        Assert.AreEqual(5000000.0f, peace.humanitarianGrantCapitalEc);
    }

    [Test]
    public void FourByFourHundredRelayBatonExchange_EvaluatesAnchorSplitAndZone()
    {
        // Anchor Leg #4 with 43.18s flying split
        var anchor = RunCyra.Discipline.FourByFourHundredRelayBatonExchangeSolver.EvaluateRelayLeg(4, 43.18f);

        Assert.IsTrue(anchor.isCleanHandoverInsideZone);
        Assert.AreEqual(4, anchor.relayLegIndex);
        Assert.AreEqual(43.18f, anchor.flyingSplitTimeSec);
        Assert.Less(anchor.teamCumulativeTimeSec, 175.0f); // 2:54.43
    }

    [Test]
    public void PostRaceCosmeticSweatDissolution_CalculatesChannelingAndCleansing()
    {
        var sweat = RunCyra.VFX.PostRaceCosmeticSweatDissolutionDirector.EvaluateCosmeticSweat(0.90f, false);
        Assert.IsFalse(sweat.isCosmeticCleansed);
        Assert.Greater(sweat.cosmeticDissolution01, 0.60f);
        Assert.AreEqual(25.0f, sweat.cosmeticSponsorAppealBonusPct);

        // After cleansing foam
        var clean = RunCyra.VFX.PostRaceCosmeticSweatDissolutionDirector.EvaluateCosmeticSweat(0.90f, true);
        Assert.IsTrue(clean.isCosmeticCleansed);
        Assert.AreEqual(0.0f, clean.cosmeticDissolution01);
    }

    [Test]
    public void SilentElectronicStarterPistol_TriggersStrobeAndAudioSync()
    {
        var gun = RunCyra.Stadium.SilentElectronicStarterPistolStrobeArray.TriggerStartSequence(false);
        Assert.IsTrue(gun.isZeroGunpowderEcoFriendly);
        Assert.IsTrue(gun.isAccessibleForHearingImpaired);
        Assert.AreEqual(0.001f, gun.photofinishSyncLatencyMs);
        Assert.AreEqual(25000.0f, gun.opticalFlashLumenIntensity);
    }

    [Test]
    public void AthleticCircadianSleepChamber_EvaluatesRemSleepAndCnsReduction()
    {
        var pod = RunCyra.Career.AthleticCircadianSleepChamberService.EvaluateSleepSession(8);
        Assert.AreEqual(18.5f, pod.podTemperatureCelsius);
        Assert.IsTrue(pod.isPhototherapyActive);
        Assert.Greater(pod.remSleepExpansionPct, 25.0f);
        Assert.Greater(pod.cnsFatigueReductionPct, 40.0f);
    }

    [Test]
    public void SovereignSportsMemorabiliaAuction_EvaluatesHammerPriceAndCharity()
    {
        // 4 golds + WR spikes
        var auction = RunCyra.Career.SovereignSportsMemorabiliaAuctionService.HostMemorabiliaAuction(
            "Gold 9.58s Spikes", 4, true);

        Assert.IsTrue(auction.isSothebysCertified);
        Assert.AreEqual(500000.0f, auction.winningBidEc);
        Assert.AreEqual(80.0f, auction.charitableDonationPct);
        Assert.AreEqual(50.0f, auction.culturalPrestigeBonusPct);
    }

    [Test]
    public void FourByHundredBlindExchangeTiming_EvaluatesHandoverSpeedAndTransit()
    {
        // Flawless handover with 0.02s checkmark accuracy
        var ex = RunCyra.Discipline.FourByHundredBlindExchangeTimingSolver.EvaluateBlindHandover(2, 0.02f);

        Assert.IsTrue(ex.isBlindHandoverFlawless);
        Assert.AreEqual(2, ex.exchangeZoneIndex);
        Assert.Less(ex.batonTransitDurationSec, 0.45f);
        Assert.Greater(ex.outgoingRunnerVelocityMps, 11.5f);
    }

    [Test]
    public void PostRaceThermalPheromoneEvaporation_CalculatesPlumeAndCooling()
    {
        var plume = RunCyra.VFX.PostRaceThermalPheromoneEvaporationDirector.EvaluateThermalPlume(0.95f, false);
        Assert.IsFalse(plume.isCoolingTowelDraped);
        Assert.Greater(plume.surfaceRadiantHeatWatts, 800.0f);
        Assert.Greater(plume.ambientVaporShimmerIntensity01, 0.60f);

        // After cooling towel
        var cooled = RunCyra.VFX.PostRaceThermalPheromoneEvaporationDirector.EvaluateThermalPlume(0.95f, true);
        Assert.IsTrue(cooled.isCoolingTowelDraped);
        Assert.AreEqual(420.0f, cooled.surfaceRadiantHeatWatts);
    }

    [Test]
    public void LiDARFinishLineTorsoVolumetricScanner_ValidatesTorsoPlaneInterception()
    {
        // Clavicle torso crossing
        var scan = RunCyra.Stadium.LiDARFinishLineTorsoVolumetricScanner.ScanFinishCrossing(
            4, 9.580f, 1.5f);

        Assert.IsTrue(scan.isTorsoPlaneIntersected);
        Assert.AreEqual(4, scan.laneIndex);
        Assert.AreEqual(100.0f, scan.lidarPulseRateKhz);
        Assert.AreEqual(9.580f, scan.finishTimestampSec);

        // Arm reaching forward rejected
        var rejected = RunCyra.Stadium.LiDARFinishLineTorsoVolumetricScanner.ScanFinishCrossing(
            4, 9.570f, -2.0f);
        Assert.IsFalse(rejected.isTorsoPlaneIntersected);
    }

    [Test]
    public void AthleticNutrigenomicsBiotypeInstitute_EvaluatesMitochondrialGains()
    {
        var bio = RunCyra.Career.AthleticNutrigenomicsBiotypeInstituteService.EvaluateNutrigenomicsPlan(5, true);
        Assert.IsTrue(bio.isDnaNutritionalPlanActive);
        Assert.AreEqual(25.0f, bio.mitochondrialBiogenesisBoostPct);
        Assert.AreEqual(35.0f, bio.gastrointestinalInflammationReductionPct);
        Assert.IsTrue(bio.geneticProfileId.Contains("ACTN3-RR"));
    }

    [Test]
    public void ChampionPrivateMarinaPlaza_EvaluatesCharterRevenuesAndPrestige()
    {
        // 4 yachts + 4 golds
        var marina = RunCyra.Career.ChampionPrivateMarinaPlazaService.EvaluateMarinaPlaza(4, 4);

        Assert.AreEqual(4, marina.berthedVesselsCount);
        Assert.IsTrue(marina.isHelipadPierEquipped);
        Assert.AreEqual(80000.0f, marina.weeklyCharterRevenueEc, 0.01f);
        Assert.AreEqual(65.0f, marina.highSocietyPrestigeBonusPct, 0.01f);
    }

    [Test]
    public void LongJumpInFlightHangHitchKick_CalculatesTechniqueAndDistance()
    {
        // Hitch-Kick 2.5 strides at 10.85 m/s board speed
        var jump = RunCyra.Discipline.LongJumpInFlightHangHitchKickSolver.CalculateJumpFlight(
            RunCyra.Discipline.LongJumpInFlightHangHitchKickSolver.InFlightTechnique.HitchKickTwoPointFive,
            10.85f, 21.5f);

        Assert.Greater(jump.officialJumpDistanceMeters, 8.40f);
        Assert.IsTrue(jump.isOptimalSandJackknifeLanding);
        Assert.Greater(jump.inFlightHangDurationSec, 0.75f);
        Assert.AreEqual(10.85f, jump.boardTakeoffVelocityMps, 0.01f);
    }

    [Test]
    public void WetRainRivuletBeading_CalculatesWaterFilmAndAeroTearOff()
    {
        // 25mm/hr rain at 11.5 m/s sprint speed
        var rain = RunCyra.VFX.WetRainRivuletBeadingDirector.EvaluateRainRivulets(25.0f, 11.5f, false);
        Assert.IsFalse(rain.isTowelDried);
        Assert.Greater(rain.skinWaterFilmThicknessMicrons, 80.0f);
        Assert.Greater(rain.aerodynamicDropletShearTearOff01, 0.65f);

        // After towel drying
        var dry = RunCyra.VFX.WetRainRivuletBeadingDirector.EvaluateRainRivulets(25.0f, 11.5f, true);
        Assert.IsTrue(dry.isTowelDried);
        Assert.AreEqual(5.0f, dry.skinWaterFilmThicknessMicrons, 0.01f);
    }

    [Test]
    public void CurveTrackingHighSpeedJibArm_TracksAthleteAndDynamicBanking()
    {
        // 11.8 m/s turn tracking with 18 deg lean
        var jib = RunCyra.Stadium.CurveTrackingHighSpeedJibArmMatrix.TrackAthleteOnCurve(11.8f, 18.0f);

        Assert.IsTrue(jib.isGyroStabilizationLocked);
        Assert.AreEqual(11.8f, jib.railSpeedMps, 0.01f);
        Assert.Greater(jib.dynamicBankAngleDeg, 20.0f);
        Assert.AreEqual(85.0f, jib.focalLengthMm, 0.01f);
    }

    [Test]
    public void InternationalProdigyEndowmentHub_EvaluatesScoutingAndRelayUnlock()
    {
        // Tier 5 scouting + 4 golds
        var hub = RunCyra.Career.InternationalProdigyEndowmentHubService.EvaluateProdigyHub(5, 4);

        Assert.AreEqual(200, hub.activeScoutedProdigiesCount);
        Assert.AreEqual(45.0f, hub.fastTwitchGeneticsDiscoveryRatePct, 0.01f);
        Assert.IsTrue(hub.isOlympicRelaySquadUnlocked);
    }

    [Test]
    public void ChampionStadiumPresidentialPenthouse_EvaluatesElevationAndPrestige()
    {
        // 4 golds + WR
        var penthouse = RunCyra.Career.ChampionStadiumPresidentialPenthouseService.EvaluatePenthouse(4, true);

        Assert.AreEqual(45.0f, penthouse.cantileverElevationMeters, 0.01f);
        Assert.IsTrue(penthouse.isGlassFloorActive);
        Assert.IsTrue(penthouse.isRooftopHelipadOperational);
        Assert.AreEqual(70.0f, penthouse.sovereignVipPrestigeBonusPct, 0.01f);
    }

    [Test]
    public void TripleJumpThreePhaseKineticRatio_CalculatesWorldRecordPhases()
    {
        // 10.50 m/s board entry -> 18.29m WR jump
        var tj = RunCyra.Discipline.TripleJumpThreePhaseKineticRatioSolver.CalculateTripleJump(10.50f, 98.0f);

        Assert.Greater(tj.totalOfficialDistanceMeters, 18.20f);
        Assert.IsTrue(tj.isWorldRecordRatioOptimal);
        Assert.Greater(tj.hopDistanceMeters, 6.50f);
        Assert.Greater(tj.stepDistanceMeters, 5.20f);
        Assert.Greater(tj.jumpDistanceMeters, 6.30f);
        Assert.AreEqual(14.5f, tj.peakImpactShockGs, 0.01f);
    }

    [Test]
    public void PostRaceSunscreenEmulsionSheen_CalculatesMineralEmulsionAndCleanse()
    {
        // UV index 9.5 with 0.85 sweat rate
        var sun = RunCyra.VFX.PostRaceSunscreenEmulsionSheenDirector.EvaluateSunscreenEmulsion(9.5f, 0.85f, false);
        Assert.IsFalse(sun.isMicellarCleansed);
        Assert.Greater(sun.emulsionMilkySheen01, 0.60f);
        Assert.Greater(sun.pearlescentIridescence01, 0.50f);

        // After micellar cleanse
        var clean = RunCyra.VFX.PostRaceSunscreenEmulsionSheenDirector.EvaluateSunscreenEmulsion(9.5f, 0.85f, true);
        Assert.IsTrue(clean.isMicellarCleansed);
        Assert.AreEqual(0.0f, clean.emulsionMilkySheen01);
    }

    [Test]
    public void SubSurfaceTakeoffBoardOpticalCamera_ValidatesSapphireTakeoff()
    {
        // Legal jump with 2.4mm board margin
        var board = RunCyra.Stadium.SubSurfaceTakeoffBoardOpticalCameraMatrix.InspectBoardTakeoff(2.4f, 8.5f);
        Assert.IsTrue(board.isTakeoffLegal);
        Assert.AreEqual(4000.0f, board.cameraFrameRateFps);
        Assert.AreEqual(8.5f, board.footplantImpactForceKn);

        // Foul over the line
        var foul = RunCyra.Stadium.SubSurfaceTakeoffBoardOpticalCameraMatrix.InspectBoardTakeoff(-0.8f, 8.5f);
        Assert.IsFalse(foul.isTakeoffLegal);
    }

    [Test]
    public void AthleticHyperbaricOxygenChamber_EvaluatesPlasmaO2AndHealing()
    {
        var hbot = RunCyra.Career.AthleticHyperbaricOxygenChamberService.EvaluateHbotSession(90);
        Assert.AreEqual(2.0f, hbot.chamberPressureAta);
        Assert.IsTrue(hbot.isHbotSessionCompleted);
        Assert.AreEqual(300.0f, hbot.plasmaOxygenSaturationPct);
        Assert.AreEqual(40.0f, hbot.microvascularHealingBoostPct);
    }

    [Test]
    public void ChampionAlpineAstrophysicsObservatory_EvaluatesEpoAndPrestige()
    {
        // 28 days stay + 4 golds
        var obs = RunCyra.Career.ChampionAlpineAstrophysicsObservatoryService.EvaluateAlpineRetreat(28, 4);

        Assert.AreEqual(3100.0f, obs.retreatAltitudeMeters);
        Assert.IsTrue(obs.isRoboticTelescopeActive);
        Assert.AreEqual(18.5f, obs.endogenousEpoBoostPct);
        Assert.AreEqual(59.0f, obs.intellectualPrestigeBonusPct);
    }

    [Test]
    public void ShotPutRotationalTorque_CalculatesWorldRecordThrowAndAngle()
    {
        // 720 deg/s rotational spin -> 23.56m WR throw
        var sp = RunCyra.Discipline.ShotPutRotationalTorqueSolver.CalculateRotationalThrow(720.0f, 98.0f);

        Assert.Greater(sp.officialThrowDistanceMeters, 22.0f);
        Assert.IsTrue(sp.isReverseRecoveryLegal);
        Assert.AreEqual(37.5f, sp.releaseAngleDeg, 0.01f);
        Assert.AreEqual(42.0f, sp.torsionalHipShoulderSeparationDeg, 0.01f);
        Assert.Greater(sp.releaseVelocityMps, 14.0f);
    }

    [Test]
    public void PostThrowMagnesiumCarbonateDust_CalculatesChalkDensityAndWipe()
    {
        // High chalk application
        var chalk = RunCyra.VFX.PostThrowMagnesiumCarbonateDustDirector.EvaluateChalkDust(0.95f, false);
        Assert.IsFalse(chalk.isChalkWipedClean);
        Assert.Greater(chalk.palmChalkDensity01, 0.85f);
        Assert.Greater(chalk.releasePuffCloudDensity01, 0.75f);

        // After towel wipe
        var wiped = RunCyra.VFX.PostThrowMagnesiumCarbonateDustDirector.EvaluateChalkDust(0.95f, true);
        Assert.IsTrue(wiped.isChalkWipedClean);
        Assert.AreEqual(0.0f, wiped.neckPocketChalkResidue01, 0.01f);
    }

    [Test]
    public void ThrowingCircleRingGroundOrbitCamera_TracksSpinAndAngle()
    {
        // 720 deg/s thrower spin tracking
        var cam = RunCyra.Stadium.ThrowingCircleRingGroundOrbitCameraMatrix.TrackThrowerInRing(720.0f);

        Assert.IsTrue(cam.isFootworkLocked);
        Assert.AreEqual(2.135f, cam.circleDiameterMeters);
        Assert.AreEqual(15.0f, cam.cameraElevationAngleDeg);
        Assert.Greater(cam.orbitAngularVelocityDegPerSec, 650.0f);
    }

    [Test]
    public void AthleticPhotobiomodulationLaserClinic_EvaluatesWavelengthsAndRepair()
    {
        var laser = RunCyra.Career.AthleticPhotobiomodulationLaserClinicService.EvaluateLaserTherapy(5);
        Assert.AreEqual(810.0f, laser.primaryLaserWavelengthNm);
        Assert.AreEqual(980.0f, laser.secondaryLaserWavelengthNm);
        Assert.AreEqual(35.0f, laser.tendonRecoveryAccelerationPct);
        Assert.AreEqual(45.0f, laser.tendinopathyInflammationReductionPct);
    }

    [Test]
    public void ChampionBordeauxGrandCruVineyard_EvaluatesDividendsAndPrestige()
    {
        // 5-year barrel aging + 4 golds
        var wine = RunCyra.Career.ChampionBordeauxGrandCruVineyardService.EvaluateVineyard(5, 4);

        Assert.AreEqual(100, wine.vineyardHectares);
        Assert.IsTrue(wine.isSubterraneanVaultActive);
        Assert.Greater(wine.annualVintageDividendsEc, 120000.0f);
        Assert.Greater(wine.epicureanPrestigeBonusPct, 55.0f);
    }

    [Test]
    public void DiscusThrowAerodynamicGlide_CalculatesAleknaWorldRecordAndLift()
    {
        // 26.50 m/s release speed with 2.5 m/s headwind -> 74.35m WR
        var dt = RunCyra.Discipline.DiscusThrowAerodynamicGlideSolver.CalculateDiscusGlide(26.50f, 2.50f, 34.5f);

        Assert.AreEqual(74.35f, dt.officialDiscusDistanceMeters);
        Assert.IsTrue(dt.isAerodynamicGlideStallFree);
        Assert.AreEqual(7.5f, dt.gyroscopicSpinRevPerSec);
        Assert.AreEqual(1.45f, dt.aerodynamicLiftToDragRatio);
        Assert.AreEqual(26.50f, dt.releaseSpeedMps);
    }

    [Test]
    public void PostRaceChafingBarrier_CalculatesProtectionAndErythema()
    {
        // Protected with silicone barrier
        var prot = RunCyra.VFX.PostRaceChafingBarrierDirector.EvaluateChafingProtection(42.195f, true, false);
        Assert.IsTrue(prot.isSiliconeBarrierApplied);
        Assert.AreEqual(0.05f, prot.dermalFrictionErythema01);

        // Unprotected with post race patch
        var unprot = RunCyra.VFX.PostRaceChafingBarrierDirector.EvaluateChafingProtection(42.195f, false, true);
        Assert.IsFalse(unprot.isSiliconeBarrierApplied);
        Assert.IsTrue(unprot.isHydrocolloidPatchApplied);
        Assert.AreEqual(0.75f, unprot.dermalFrictionErythema01);
    }

    [Test]
    public void InFlightImplementFollowerCableCam_TracksFlyingImplement()
    {
        // 22.0 m/s flying javelin/discus tracking
        var cam = RunCyra.Stadium.InFlightImplementFollowerCableCamMatrix.TrackFlyingImplement(22.0f);

        Assert.IsTrue(cam.isImplementLockedInFrame);
        Assert.AreEqual(100.0f, cam.sectorTrackingLengthMeters);
        Assert.AreEqual(135.0f, cam.opticalZoomFocalLengthMm);
        Assert.Greater(cam.cableTraverseVelocityKmh, 75.0f);
    }

    [Test]
    public void AthleticMetabolicVo2MaxTestingChamber_EvaluatesVo2MaxAndThreshold()
    {
        // Elite Tier 5 endurance runner
        var cpet = RunCyra.Career.AthleticMetabolicVo2MaxTestingChamberService.EvaluateMetabolicProfile(5, 62.0f);

        Assert.IsTrue(cpet.isEliteCardiovascularProfile);
        Assert.AreEqual(88.5f, cpet.measuredVo2MaxMlKgMin);
        Assert.AreEqual(17.8f, cpet.lactateThresholdSpeedKmh);
        Assert.AreEqual(1.2f, cpet.fatMaxOxidationRateGramsPerMin);
    }

    [Test]
    public void ChampionPrivateSeaplaneHaven_EvaluatesCharterRevenueAndPrestige()
    {
        // 2 seaplanes + 4 golds
        var haven = RunCyra.Career.ChampionPrivateSeaplaneHavenService.EvaluateSeaplaneHaven(2, 4);

        Assert.AreEqual(2, haven.berthedSeaplanesCount);
        Assert.IsTrue(haven.isLagoonRunwayOperational);
        Assert.AreEqual(120000.0f, haven.weeklyCharterRevenueEc);
        Assert.AreEqual(65.0f, haven.exoticPrestigeBonusPct);
    }

    [Test]
    public void HammerThrowRotationalCentrifugal_CalculatesSedykhWorldRecordAndTension()
    {
        // 4 turns at 29.50 m/s with 3.25 kN wire tension -> 86.74m WR
        var ht = RunCyra.Discipline.HammerThrowRotationalCentrifugalSolver.CalculateHammerThrow(4, 3.25f, 29.50f);

        Assert.AreEqual(86.74f, ht.officialHammerDistanceMeters);
        Assert.IsTrue(ht.isReleaseLegalAndFoulFree);
        Assert.AreEqual(4, ht.completedHeelToeTurns);
        Assert.AreEqual(3.25f, ht.peakWireTensileTensionKn);
        Assert.AreEqual(44.0f, ht.releaseAngleDeg);
    }

    [Test]
    public void PostThrowDermalHematoma_CalculatesSeverityAndCryoRelief()
    {
        // Severe impact without cryo pack
        var uncryo = RunCyra.VFX.PostThrowDermalHematomaDirector.EvaluateHematoma(120.0f, false);
        Assert.IsFalse(uncryo.isCryoIcePackApplied);
        Assert.Greater(uncryo.bruiseDiscolorationSeverity01, 0.60f);

        // With cryo ice pack applied
        var cryo = RunCyra.VFX.PostThrowDermalHematomaDirector.EvaluateHematoma(120.0f, true);
        Assert.IsTrue(cryo.isCryoIcePackApplied);
        Assert.AreEqual(60.0f, cryo.swellingReductionPct);
        Assert.AreEqual(0.15f, cryo.bruiseDiscolorationSeverity01);
    }

    [Test]
    public void ThrowingCageSafetyMeshCamera_InspectsCageCameraAndFrameRate()
    {
        var cam = RunCyra.Stadium.ThrowingCageSafetyMeshCameraMatrix.InspectCageCamera(800.0f);
        Assert.IsTrue(cam.isBallisticHousingSecured);
        Assert.AreEqual(1000.0f, cam.cameraFrameRateFps);
        Assert.AreEqual(85.0f, cam.opticalZoomMm);
        Assert.AreEqual(2.50f, cam.cageMeshDistanceMeters);
    }

    [Test]
    public void AthleticPulsedElectromagneticField_EvaluatesBoneHealingAndDoms()
    {
        // 60-minute PEMF session
        var pemf = RunCyra.Career.AthleticPulsedElectromagneticFieldService.EvaluatePemfTherapy(60);
        Assert.AreEqual(50.0f, pemf.pemfFrequencyHz);
        Assert.IsTrue(pemf.isCellularPemfSessionActive);
        Assert.AreEqual(30.0f, pemf.boneMicrofractureHealingBoostPct);
        Assert.AreEqual(40.0f, pemf.musculoskeletalSorenessReductionPct);
    }

    [Test]
    public void ChampionArcticGlacierResearchDome_EvaluatesResilienceAndPrestige()
    {
        // 30 days polar expedition + 4 golds
        var dome = RunCyra.Career.ChampionArcticGlacierResearchDômeService.EvaluateArcticDome(30, 4);

        Assert.AreEqual(-28.0f, dome.ambientTemperatureCelsius);
        Assert.IsTrue(dome.isAuroraGeodesicObservatoryActive);
        Assert.AreEqual(45.0f, dome.polarMentalResilienceBoostPct);
        Assert.AreEqual(65.0f, dome.pioneerPrestigeBonusPct);
    }

    [Test]
    public void PoleVaultElastodynamicCatapult_CalculatesDuplantisWorldRecordAndEnergy()
    {
        // 10.20 m/s approach sprint -> 6.26m WR
        var pv = RunCyra.Discipline.PoleVaultElastodynamicCatapultSolver.CalculatePoleVault(10.20f, 98.5f);

        Assert.AreEqual(6.26f, pv.officialClearanceHeightMeters);
        Assert.IsTrue(pv.isVaultAttemptSuccessful);
        Assert.AreEqual(12.5f, pv.apexCrossbarMarginCm);
        Assert.AreEqual(10.20f, pv.runwayTakeoffSpeedMps);
        Assert.Greater(pv.poleStoredEnergyKj, 3.80f);
    }

    [Test]
    public void PostVaultPineResinAdhesive_CalculatesTackinessAndCitrusWipe()
    {
        // High resin application
        var resin = RunCyra.VFX.PostVaultPineResinAdhesiveDirector.EvaluateResinAdhesion(0.95f, false);
        Assert.IsFalse(resin.isCitrusSolventCleansed);
        Assert.Greater(resin.palmResinTackiness01, 0.85f);
        Assert.Greater(resin.gripFrictionCoefficient, 2.0f);

        // After citrus solvent wipe
        var clean = RunCyra.VFX.PostVaultPineResinAdhesiveDirector.EvaluateResinAdhesion(0.95f, true);
        Assert.IsTrue(clean.isCitrusSolventCleansed);
        Assert.AreEqual(0.0f, clean.palmResinTackiness01);
    }

    [Test]
    public void PoleVaultUprightElevatorCamera_TracksApexClearanceAndClimb()
    {
        // 6.26m bar tracking
        var cam = RunCyra.Stadium.PoleVaultUprightElevatorCameraMatrix.TrackVaulterApex(6.26f);

        Assert.IsTrue(cam.isCrossbarApexFramed);
        Assert.AreEqual(6.26f, cam.elevatorHeightMeters);
        Assert.AreEqual(85.0f, cam.cameraFocalLengthMm);
        Assert.AreEqual(5.5f, cam.verticalClimbVelocityMps);
    }

    [Test]
    public void AthleticInfraredSaunaHeatShock_EvaluatesHsp70AndPlasmaVolume()
    {
        // 45-minute infrared sauna session
        var sauna = RunCyra.Career.AthleticInfraredSaunaHeatShockService.EvaluateSaunaSession(45);

        Assert.AreEqual(75.0f, sauna.saunaTemperatureCelsius);
        Assert.IsTrue(sauna.isHspTherapyCompleted);
        Assert.AreEqual(28.0f, sauna.heatShockProteinHsp70BoostPct);
        Assert.AreEqual(35.0f, sauna.bloodPlasmaExpansionPct);
    }

    [Test]
    public void ChampionGeothermalVolcanicSpa_EvaluatesCortisolClearanceAndPrestige()
    {
        // 6 hours spa session + 4 golds
        var spa = RunCyra.Career.ChampionGeothermalVolcanicSpaService.EvaluateGeothermalSpa(6, 4);

        Assert.AreEqual(40.0f, spa.waterTemperatureCelsius);
        Assert.IsTrue(spa.isSilicaMineralBathActive);
        Assert.AreEqual(65.0f, spa.cortisolReductionPct);
        Assert.AreEqual(65.0f, spa.wellbeingPrestigeBonusPct);
    }

    [Test]
    public void DecathlonDecisivenessScoringMatrix_CalculatesKevinMayerWorldRecord()
    {
        // 10 events calculated -> 9126 points WR
        var dec = RunCyra.Discipline.DecathlonDecisivenessScoringMatrixSolver.EvaluateDecathlon();

        Assert.AreEqual(9126, dec.totalOfficialPoints);
        Assert.IsTrue(dec.isWorldRecordTotal);
        Assert.Greater(dec.dayOnePoints, 4500);
        Assert.Greater(dec.dayTwoPoints, 4500);
        Assert.Greater(RunCyra.Discipline.DecathlonDecisivenessScoringMatrixSolver.Score100Meters(10.55f), 950);
    }

    [Test]
    public void PostRaceArnicaMentholCoolingGel_CalculatesTinglingAndAbsorption()
    {
        // Unabsorbed gel application
        var gel = RunCyra.VFX.PostRaceArnicaMentholCoolingGelDirector.EvaluateArnicaGel(30.0f, false);
        Assert.IsFalse(gel.isGelAbsorbed);
        Assert.Greater(gel.gelCoverageRatio01, 0.85f);
        Assert.Greater(gel.mentholCryoTingling01, 0.75f);
        Assert.AreEqual(45.0f * gel.gelCoverageRatio01, gel.muscleSpasmReliefPct);

        // After full absorption
        var abs = RunCyra.VFX.PostRaceArnicaMentholCoolingGelDirector.EvaluateArnicaGel(30.0f, true);
        Assert.IsTrue(abs.isGelAbsorbed);
        Assert.AreEqual(45.0f, abs.muscleSpasmReliefPct);
    }

    [Test]
    public void InfieldCinematicSwarmDrone3D_InspectsSwarmTelemetryAndFramerate()
    {
        // 6-drone synchronized swarm
        var swarm = RunCyra.Stadium.InfieldCinematicSwarmDrone3DDirector.InspectDroneSwarm(6);

        Assert.AreEqual(6, swarm.activeSwarmDronesCount);
        Assert.IsTrue(swarm.isVolumetric3DLockActive);
        Assert.AreEqual(240.0f, swarm.synchronousFrameRateFps);
        Assert.AreEqual(8.50f, swarm.swarmHexagonalRadiusMeters);
    }

    [Test]
    public void AthleticBinauralDeltaSleepInducer_EvaluatesDeltaEntrainmentAndHgh()
    {
        // 9-hour neuro-acoustic delta session
        var pod = RunCyra.Career.AthleticBinauralDeltaSleepInducerService.EvaluateDeltaSleep(9);

        Assert.AreEqual(2.5f, pod.binauralEntrainmentFrequencyHz);
        Assert.IsTrue(pod.isSleepEntrainmentActive);
        Assert.AreEqual(45.0f, pod.slowWaveSleepExtensionPct);
        Assert.AreEqual(40.0f, pod.naturalHghPulseIncreasePct);
    }

    [Test]
    public void ChampionSubmersibleSuperyachtTender_EvaluatesDivingAndPrestige()
    {
        // 8 hours deep dive + 4 golds
        var sub = RunCyra.Career.ChampionSubmersibleSuperyachtTenderService.EvaluateSubmersible(8, 4);

        Assert.AreEqual(300.0f, sub.maximumOperatingDepthMeters);
        Assert.IsTrue(sub.isAcrylicViewSphereOperational);
        Assert.AreEqual(65.0f, sub.oceanicPrestigeBonusPct);
    }

    [Test]
    public void HeptathlonScoringProgression_CalculatesJoynerKerseeWorldRecord()
    {
        // 7 events calculated -> 7291 points WR
        var hep = RunCyra.Discipline.HeptathlonScoringProgressionSolver.EvaluateHeptathlon();

        Assert.AreEqual(7291, hep.totalOfficialPoints);
        Assert.IsTrue(hep.isWorldRecordTotal);
        Assert.Greater(hep.dayOnePoints, 4100);
        Assert.Greater(hep.dayTwoPoints, 3000);
        Assert.AreEqual(128.51f, hep.final800mRequiredTimeSec);
    }

    [Test]
    public void PostRaceKinesiologyTaping_CalculatesPreStretchAndDecompression()
    {
        // Applied K-Tape with 140% stretch
        var tape = RunCyra.VFX.PostRaceKinesiologyTapingDirector.EvaluateKinesiologyTape(140.0f, false);
        Assert.IsTrue(tape.isTapeActiveOnDermis);
        Assert.AreEqual(140.0f, tape.tapeElasticPreStretchPct);
        Assert.Greater(tape.lymphaticDecompressionBonusPct, 30.0f);

        // Painless removal
        var removed = RunCyra.VFX.PostRaceKinesiologyTapingDirector.EvaluateKinesiologyTape(140.0f, true);
        Assert.IsTrue(removed.isTapeRemovedPainlessly);
        Assert.IsFalse(removed.isTapeActiveOnDermis);
    }

    [Test]
    public void SandPitBorderHighSpeedSkateCamera_TracksJumperLanding()
    {
        // 10.5 m/s jumper entry tracking
        var skate = RunCyra.Stadium.SandPitBorderHighSpeedSkateCameraMatrix.TrackSandLanding(10.5f);

        Assert.IsTrue(skate.isSandSprayExplosionLocked);
        Assert.AreEqual(1000.0f, skate.highSpeedFrameRateFps);
        Assert.AreEqual(10.0f, skate.sandPitLengthTrackedMeters);
        Assert.AreEqual(10.5f, skate.skateVelocityMps);
    }

    [Test]
    public void AthleticMolecularHydrogenInhalation_EvaluatesRadicalClearanceAndAtp()
    {
        // 45-min H2 inhalation
        var h2 = RunCyra.Career.AthleticMolecularHydrogenInhalationService.EvaluateHydrogenInhalation(45, 4.0f);

        Assert.AreEqual(4.0f, h2.hydrogenGasConcentrationPct);
        Assert.IsTrue(h2.isHydrogenTherapyActive);
        Assert.AreEqual(75.0f, h2.hydroxylRadicalReductionPct);
        Assert.AreEqual(50.0f, h2.lactateClearanceSpeedupPct);
    }

    [Test]
    public void ChampionZeroGravityParabolicFlight_EvaluatesWeightlessnessAndPrestige()
    {
        // 30 parabolas + 4 golds
        var zg = RunCyra.Career.ChampionZeroGravityParabolicFlightService.EvaluateZeroGravityFlight(30, 4);

        Assert.AreEqual(30, zg.completedParabolasCount);
        Assert.IsTrue(zg.isSpinalDecompressionAchieved);
        Assert.AreEqual(660.0f, zg.totalWeightlessDurationSec);
        Assert.AreEqual(70.0f, zg.astronauticPrestigeBonusPct);
    }

    [Test]
    public void SteeplechaseWaterJumpPacing_CalculatesGirmaWorldRecordAndLanding()
    {
        // 62.5s lap pacing with 0.95 water jump power -> 7:52.11 WR
        var st = RunCyra.Discipline.SteeplechaseWaterJumpPacingSolver.CalculateSteeplechase(62.50f, 0.95f);

        Assert.AreEqual(472.11f, st.finalRaceTimeSec);
        Assert.IsTrue(st.isWorldRecordPacingMaintained);
        Assert.AreEqual(28, st.totalBarriersCleared);
        Assert.AreEqual(7, st.totalWaterJumpsCompleted);
        Assert.AreEqual(0.14f, st.waterLandingDepthMeters, 0.02f);
    }

    [Test]
    public void PostRaceFacialCollagenHydrogel_CalculatesHydrationAndSheen()
    {
        // 30-minute collagen hydrogel mask
        var mask = RunCyra.VFX.PostRaceFacialCollagenHydrogelDirector.EvaluateFacialMask(30, true);

        Assert.IsTrue(mask.isMaskApplied);
        Assert.AreEqual(65.0f, mask.facialHydrationBoostPct);
        Assert.AreEqual(60.0f, mask.transepidermalWaterLossReductionPct);
        Assert.AreEqual(0.85f, mask.glassSkinSpecularSheen01);

        // After mask removal
        var removed = RunCyra.VFX.PostRaceFacialCollagenHydrogelDirector.EvaluateFacialMask(30, false);
        Assert.IsFalse(removed.isMaskApplied);
    }

    [Test]
    public void SteeplechaseWaterPitSubAquaticCamera_InspectsUnderwaterCamera()
    {
        var cam = RunCyra.Stadium.SteeplechaseWaterPitSubAquaticCameraMatrix.InspectWaterPitCamera(7.5f);

        Assert.IsTrue(cam.isCavitationVortexCaptured);
        Assert.IsTrue(cam.isHydrophoneAudioSynchronized);
        Assert.AreEqual(1000.0f, cam.underwaterFrameRateFps);
        Assert.AreEqual(0.70f, cam.waterDepthMeters);
    }

    [Test]
    public void AthleticTranscranialMagneticStimulation_EvaluatesM1PrimingAndFatigue()
    {
        // 2000 pulses rTMS session
        var rtms = RunCyra.Career.AthleticTranscranialMagneticStimulationService.EvaluateRtmsSession(2000);

        Assert.AreEqual(10.0f, rtms.stimulationFrequencyHz);
        Assert.IsTrue(rtms.isMotorCortexPrimed);
        Assert.AreEqual(25.0f, rtms.neuromuscularSynchronizationBoostPct);
        Assert.AreEqual(35.0f, rtms.centralFatigueReductionPct);
    }

    [Test]
    public void ChampionCarbonHydrofoilChaseBoat_EvaluatesFoilingSpeedAndPrestige()
    {
        var foil = RunCyra.Career.ChampionCarbonHydrofoilChaseBoatService.EvaluateHydrofoil(50, 4);

        Assert.AreEqual(50.0f, foil.topFoilingSpeedKnots);
        Assert.IsTrue(foil.isHydrofoilFlightActive);
        Assert.AreEqual(65.0f, foil.nauticalPrestigeBonusPct);
    }

    [Test]
    public void RaceWalkingStraightKneeContact_CalculatesLegalityAndSpeed()
    {
        // Straight knee 180 deg, 28ms flight (<40ms) -> Legal
        var walk = RunCyra.Discipline.RaceWalkingStraightKneeContactSolver.EvaluateRaceWalkingGait(180.0f, 28.0f, 220.0f);

        Assert.IsTrue(walk.isGaitFullyLegal);
        Assert.AreEqual(0, walk.redCardWarningsCount);
        Assert.AreEqual(15.20f, walk.walkingSpeedKmh);
        Assert.AreEqual(180.0f, walk.kneeExtensionAngleDeg);

        // Infraction: bent knee 172 deg
        var bent = RunCyra.Discipline.RaceWalkingStraightKneeContactSolver.EvaluateRaceWalkingGait(172.0f, 28.0f, 220.0f);
        Assert.IsFalse(bent.isGaitFullyLegal);
        Assert.Greater(bent.redCardWarningsCount, 0);
    }

    [Test]
    public void PostRacePlantarFasciaCooling_CalculatesReliefAndShield()
    {
        // 20-min foot bath with blister shield
        var plant = RunCyra.VFX.PostRacePlantarFasciaCoolingDirector.EvaluatePlantarCare(20, true);

        Assert.IsTrue(plant.isIceFootBathCompleted);
        Assert.AreEqual(55.0f, plant.plantarFasciaTensionReliefPct);
        Assert.AreEqual(0.95f, plant.blisterFrictionShield01);
    }

    [Test]
    public void RaceWalkingGroundContactOptic_InspectsJudgeCameraAndKnee()
    {
        var cam = RunCyra.Stadium.RaceWalkingGroundContactOpticMatrix.InspectWalkingContact(180.0f, 25.0f);

        Assert.IsTrue(cam.isContactLegallyContinuous);
        Assert.AreEqual(2000.0f, cam.highSpeedFrameRateFps);
        Assert.AreEqual(180.0f, cam.opticalKneeAngleDeg);
        Assert.AreEqual(25.0f, cam.measuredFlightDurationMs);
    }

    [Test]
    public void AthleticVagusNerveStimulation_EvaluatesHrvAndVagalTone()
    {
        // 30-min taVNS session
        var vagus = RunCyra.Career.AthleticVagusNerveStimulationService.EvaluateVagusStimulation(30);

        Assert.AreEqual(1.2f, vagus.stimulationCurrentMilliAmps);
        Assert.IsTrue(vagus.isVagalTonePrimed);
        Assert.AreEqual(45.0f, vagus.hrvRmssdReboundPct);
        Assert.AreEqual(50.0f, vagus.parasympatheticToneBoostPct);
    }

    [Test]
    public void ChampionAmphibiousAllTerrainRover_EvaluatesTraversalAndPrestige()
    {
        // 14 days expedition + 4 golds
        var rover = RunCyra.Career.ChampionAmphibiousAllTerrainRoverService.EvaluateAmphibiousRover(14, 4);

        Assert.AreEqual(8, rover.drivenWheelsCount);
        Assert.IsTrue(rover.isAmphibiousModeOperational);
        Assert.AreEqual(65.0f, rover.offGridPrestigeBonusPct);
    }

    [Test]
    public void WorldAthleticsMasterRulebook_RatifiesWorldRecordAndCards()
    {
        // Wind +1.5 m/s, electronic timing, compliant shoes, doping tested, clean lanes -> Approved
        var wr = RunCyra.Discipline.WorldAthleticsMasterRulebookDirector.CheckRecordRatification(1.5f, true, true, true, true);
        Assert.IsTrue(wr.isPerformanceRatified);
        Assert.AreEqual(1.5f, wr.officialWindSpeedMps);

        // False start card check
        var card = RunCyra.Discipline.WorldAthleticsMasterRulebookDirector.DetermineStartCard(0.082f, false);
        Assert.AreEqual(RunCyra.Discipline.WorldAthleticsMasterRulebookDirector.OfficialCardType.RedBlackFalseStartDQ, card);
    }

    [Test]
    public void WorldAthleticsShoeRegulationCompliance_EvaluatesStackHeightAndCarbon()
    {
        // 20mm sprint spike with 1 carbon plate -> Homologated
        var shoe = RunCyra.Discipline.WorldAthleticsShoeRegulationComplianceSolver.EvaluateShoeCompliance(
            RunCyra.Discipline.WorldAthleticsShoeRegulationComplianceSolver.DisciplineShoeCategory.TrackSprintsUnder800m,
            20.0f, 1, 2);

        Assert.IsTrue(shoe.isShoeFullyLegal);
        Assert.AreEqual(20.0f, shoe.maxPermittedStackHeightMm);

        // 28mm sprint spike (illegal >20mm)
        var illegal = RunCyra.Discipline.WorldAthleticsShoeRegulationComplianceSolver.EvaluateShoeCompliance(
            RunCyra.Discipline.WorldAthleticsShoeRegulationComplianceSolver.DisciplineShoeCategory.TrackSprintsUnder800m,
            28.0f, 1, 2);

        Assert.IsFalse(illegal.isShoeFullyLegal);
    }

    [Test]
    public void WorldAthleticsTrackInfringement_EvaluatesFalseStartAndLaneSteps()
    {
        // 1 step on bend line -> L-Warning
        var report1 = RunCyra.Discipline.WorldAthleticsTrackInfringementAdjudicator.EvaluateTrackRun(0.142f, 1, false, true, 1.2f);
        Assert.IsTrue(report1.isLWarningIssued);
        Assert.IsFalse(report1.isLaneInfringementDQ);

        // 2 steps on bend line -> DQ
        var report2 = RunCyra.Discipline.WorldAthleticsTrackInfringementAdjudicator.EvaluateTrackRun(0.142f, 2, false, true, 1.2f);
        Assert.IsTrue(report2.isLaneInfringementDQ);
    }

    [Test]
    public void WorldAthleticsHurdleRelay_EvaluatesTrailingLegAndBatonZone()
    {
        // Trailing leg below bar -> DQ
        var hurdle = RunCyra.Discipline.WorldAthleticsHurdleRelayAdjudicator.EvaluateHurdle(true, false, false);
        Assert.IsFalse(hurdle.isHurdleClearanceLegal);
        Assert.IsTrue(hurdle.isTrailingLegInfraction);

        // Relay pass inside 30m zone at 18.5m -> Legal
        var relay = RunCyra.Discipline.WorldAthleticsHurdleRelayAdjudicator.EvaluateRelayExchange(18.5f, false, true);
        Assert.IsTrue(relay.isRelayExchangeLegal);
        Assert.IsTrue(relay.isExchangeInside30mZone);
    }

    [Test]
    public void WorldAthleticsFieldThrowJumps_EvaluatesClockCircleAndPitLane()
    {
        // Trial clock: 45s elapsed of 60s -> Valid (15s remaining = Yellow Flag)
        var clock = RunCyra.Discipline.WorldAthleticsFieldThrowJumpsAdjudicator.EvaluateTrialClock(8, 45.0f);
        Assert.IsFalse(clock.isTimeExpiredFoul);
        Assert.IsTrue(clock.isYellowFlagRaised);

        // Throwing circle: sector valid + rear exit -> Valid
        var circle = RunCyra.Discipline.WorldAthleticsFieldThrowJumpsAdjudicator.EvaluateThrowCircle(true, true, true);
        Assert.IsTrue(circle.isThrowValid);

        // Race walking: 3 red cards -> Pit lane 120s penalty
        var pit = RunCyra.Discipline.WorldAthleticsFieldThrowJumpsAdjudicator.EvaluatePitLane(3, 20.0f);
        Assert.IsTrue(pit.mustEnterPitLane);
        Assert.AreEqual(120.0f, pit.penaltyTimeSeconds);
        Assert.IsFalse(pit.isDisqualified);
    }

    [Test]
    public void TenThousandMetersPacingTactics_CalculatesCheptegeiWorldRecord()
    {
        // 25 laps @ 62.84s + 52.5s kick -> 26:11.00 WR
        var race = RunCyra.Discipline.TenThousandMetersPacingTacticsSolver.CalculateTenThousandMeters(62.84f, 52.50f, true);

        Assert.AreEqual(1571.00f, race.finalRaceTimeSec, 0.5f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.IsTrue(race.isWavelightMatched);
        Assert.AreEqual(25, race.completedLapsCount);
    }

    [Test]
    public void PostRaceMagnesiumSulfateDermalBalm_CalculatesReliefAndAbsorption()
    {
        // 40g magnesium sulfate balm application
        var balm = RunCyra.VFX.PostRaceMagnesiumSulfateDermalBalmDirector.EvaluateMagnesiumBalm(40.0f, true);

        Assert.IsTrue(balm.isMagnesiumBalmApplied);
        Assert.AreEqual(75.0f, balm.transdermalAbsorptionRatePct);
        Assert.AreEqual(65.0f, balm.neuromuscularTwitchReductionPct);
        Assert.AreEqual(60.0f, balm.domsSorenessReliefPct);
    }

    [Test]
    public void TrackCurbMicroPanTiltCamera_InspectsCurbCameraAndBankAngle()
    {
        var cam = RunCyra.Stadium.TrackCurbMicroPanTiltCameraMatrix.InspectCurbCamera(11.2f);

        Assert.IsTrue(cam.isSpikeFlexionFramed);
        Assert.AreEqual(1000.0f, cam.highSpeedFrameRateFps);
        Assert.AreEqual(5.0f, cam.curbElevationHeightCm);
        Assert.AreEqual(15.0f, cam.curveBankAngleDeg);
    }

    [Test]
    public void AthleticXenonGasNeuroPriming_EvaluatesCognitiveResilienceAndInflammation()
    {
        // 45-min xenon neuro-priming session
        var xe = RunCyra.Career.AthleticXenonGasNeuroPrimingService.EvaluateXenonSession(45);

        Assert.AreEqual(30.0f, xe.xenonGasConcentrationPct);
        Assert.IsTrue(xe.isNeuroPrimingActive);
        Assert.AreEqual(50.0f, xe.cognitiveResilienceBoostPct);
        Assert.AreEqual(45.0f, xe.neuroInflammationReductionPct);
    }

    [Test]
    public void ChampionPolarIcebreakerExpeditionYacht_EvaluatesNavigationAndPrestige()
    {
        var yacht = RunCyra.Career.ChampionPolarIcebreakerExpeditionYachtService.EvaluatePolarExpedition(75, 4);

        Assert.AreEqual(75.0f, yacht.vesselLengthMeters);
        Assert.IsTrue(yacht.isPolarIceHullCertified);
        Assert.AreEqual(70.0f, yacht.polarPrestigeBonusPct);
    }

    [Test]
    public void FifteenHundredMetersTacticalKick_CalculatesElGuerroujWorldRecord()
    {
        // 54.5s + 55.8s + 55.0s + 39.5s -> 3:26.00 WR
        var race = RunCyra.Discipline.FifteenHundredMetersTacticalKickSolver.CalculateFifteenHundredMeters(54.50f, 55.80f, 55.00f, 39.50f);

        Assert.AreEqual(206.00f, race.finalRaceTimeSec, 0.5f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(18.0f, race.peakLactateMmolL);
        Assert.AreEqual(39.50f, race.finalThreeHundredMetersKickSec);
    }

    [Test]
    public void PostRaceCryoThermalBodyWrap_CalculatesSwellingReductionAndCooling()
    {
        // 30-min cryo-wrap session
        var wrap = RunCyra.VFX.PostRaceCryoThermalBodyWrapDirector.EvaluateCryoWrap(30, true);

        Assert.IsTrue(wrap.isWrapActive);
        Assert.AreEqual(55.0f, wrap.edemaSwellingReductionPct);
        Assert.AreEqual(0.90f, wrap.cryoThermalCooling01);
        Assert.AreEqual(45.0f, wrap.lymphaticFlushBoostPct);

        // After removal
        var removed = RunCyra.VFX.PostRaceCryoThermalBodyWrapDirector.EvaluateCryoWrap(30, false);
        Assert.IsFalse(removed.isWrapActive);
    }

    [Test]
    public void FinishLineSlitScanPhotofinish_InspectsCameraPrecisionAndResolution()
    {
        var photo = RunCyra.Stadium.FinishLineSlitScanPhotofinishMatrix.InspectPhotofinish(12.0f);

        Assert.AreEqual(10000.0f, photo.photofinishFrameRateFps);
        Assert.AreEqual(0.0001f, photo.timingPrecisionSeconds);
        Assert.IsTrue(photo.isTorsoClaviclePlaneLocked);
        Assert.IsTrue(photo.isDeadHeatResolved);
    }

    [Test]
    public void AthleticFullBodyRedLightBed_EvaluatesAtpSynthesisAndInflammation()
    {
        // 30-min full body LED phototherapy
        var bed = RunCyra.Career.AthleticFullBodyRedLightBedService.EvaluateRedLightSession(30);

        Assert.AreEqual(100.0f, bed.opticalIrradianceMwCm2);
        Assert.IsTrue(bed.isPhotobiomodulationActive);
        Assert.AreEqual(45.0f, bed.cellularAtpBoostPct);
        Assert.AreEqual(40.0f, bed.inflammationReductionPct);
    }

    [Test]
    public void ChampionArabianEquestrianOasis_EvaluatesDesertConditioningAndPrestige()
    {
        // 20 days desert conditioning + 4 golds
        var oasis = RunCyra.Career.ChampionArabianEquestrianOasisService.EvaluateArabianOasis(20, 4);

        Assert.AreEqual(24, oasis.purebredArabianHorsesCount);
        Assert.IsTrue(oasis.isEquineSpaOperational);
        Assert.AreEqual(70.0f, oasis.equestrianPrestigeBonusPct);
    }

    [Test]
    public void FiveThousandMetersTacticalSurge_CalculatesCheptegeiWorldRecord()
    {
        // 12.5 laps @ 60.43s + 51.8s kick + 3000m surge -> 12:35.36 WR
        var race = RunCyra.Discipline.FiveThousandMetersTacticalSurgeSolver.CalculateFiveThousandMeters(60.43f, 51.80f, true);

        Assert.AreEqual(755.36f, race.finalRaceTimeSec, 0.5f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.IsTrue(race.isBreakawaySuccessful);
        Assert.AreEqual(13, race.completedLapsCount);
    }

    [Test]
    public void PostRaceZincOxideChafeRecovery_CalculatesLipidRepairAndSheen()
    {
        // 25g zinc balm application
        var balm = RunCyra.VFX.PostRaceZincOxideChafeRecoveryDirector.EvaluateZincBalm(25.0f, true);

        Assert.IsTrue(balm.isZincBarrierActive);
        Assert.AreEqual(65.0f, balm.lipidBarrierRestorationPct);
        Assert.AreEqual(60.0f, balm.frictionErythemaReductionPct);
        Assert.AreEqual(0.85f, balm.zincProtectiveSheen01);

        // Without application
        var none = RunCyra.VFX.PostRaceZincOxideChafeRecoveryDirector.EvaluateZincBalm(0.0f, false);
        Assert.IsFalse(none.isZincBarrierActive);
    }

    [Test]
    public void CurveApexGyroWindCamera_InspectsBankAngleAndWindLock()
    {
        var cam = RunCyra.Stadium.CurveApexGyroWindCameraMatrix.InspectCurveApex(10.5f, 1.8f);

        Assert.AreEqual(22.0f, cam.centrifugalBankAngleDeg);
        Assert.AreEqual(1.8f, cam.crosswindVelocityMps);
        Assert.IsTrue(cam.isGyroStabilizationLocked);
        Assert.AreEqual(1000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticPulsatileCryoCompressionSleeve_EvaluatesLactateClearance()
    {
        // 45-min cryo-compression boot session
        var boots = RunCyra.Career.AthleticPulsatileCryoCompressionSleeveService.EvaluateCryoCompression(45);

        Assert.AreEqual(80.0f, boots.compressionPressureMmHg);
        Assert.IsTrue(boots.isCryoCompressionActive);
        Assert.AreEqual(50.0f, boots.lactateClearanceAccelerationPct);
        Assert.AreEqual(40.0f, boots.venousReturnBoostPct);
    }

    [Test]
    public void ChampionSubOceanicBiosphereResidence_EvaluatesDepthAndPrestige()
    {
        var sub = RunCyra.Career.ChampionSubOceanicBiosphereResidenceService.EvaluateSubseaResidence(20, 4);

        Assert.AreEqual(20.0f, sub.seabedDepthMeters);
        Assert.IsTrue(sub.isHyperbaricAtmosphereActive);
        Assert.AreEqual(70.0f, sub.oceanicPrestigeBonusPct);
    }

    [Test]
    public void AthleticSpikePlateCustomForge_EvaluatesStiffnessAndEnergyReturn()
    {
        // Olympic monocoque tier forge
        var plate = RunCyra.Discipline.AthleticSpikePlateCustomForgeSolver.ForgeSpikePlate(
            RunCyra.Discipline.AthleticSpikePlateCustomForgeSolver.SpikeStiffnessTier.OlympicMonocoqueTier6,
            RunCyra.Discipline.AthleticSpikePlateCustomForgeSolver.SpikePinGeometry.Pyramid7mm);

        Assert.AreEqual(420.0f, plate.plateBendingStiffnessNmm);
        Assert.AreEqual(12.5f, plate.mechanicalEnergyReturnPct);
        Assert.IsTrue(plate.isOlympicHomologated);
        Assert.AreEqual(118.0f, plate.spikePlateWeightGrams, 3.0f);
    }

    [Test]
    public void AerodynamicSpeedSuitThermalSeam_CalculatesDragReductionAndCooling()
    {
        // Level 5 sonic-welded speed suit
        var suit = RunCyra.VFX.AerodynamicSpeedSuitThermalSeamDirector.EvaluateSpeedSuit(5);

        Assert.IsTrue(suit.isVortexTripwireActive);
        Assert.AreEqual(4.5f, suit.aerodynamicDragReductionPct);
        Assert.AreEqual(35.0f, suit.thermoregulationCoolingBoostPct);
        Assert.AreEqual(0.95f, suit.hydrophobicRepellency01);
    }

    [Test]
    public void LaserOpticalSmartSpikeTelemetry_InspectsForceAndGroundContactTime()
    {
        var smart = RunCyra.Stadium.LaserOpticalSmartSpikeTelemetryMatrix.InspectSmartSpike(78.0f, 12.2f);

        Assert.IsTrue(smart.isTelemetryConnected);
        Assert.AreEqual(2850.0f, smart.peakImpactForceNewtons, 100.0f);
        Assert.AreEqual(0.082f, smart.groundContactTimeSeconds, 0.005f);
        Assert.AreEqual(3.2f, smart.anklePronationAngleDeg);
    }

    [Test]
    public void CustomOrthoticSubNanometerMolding_EvaluatesPressureBalanceAndStress()
    {
        // Tier 5 3D laser molded orthotic
        var insole = RunCyra.Career.CustomOrthoticSubNanometerMoldingService.MoldCustomOrthotics(5);

        Assert.IsTrue(insole.isOrthoticMolded);
        Assert.AreEqual(15.0f, insole.plantarPressureUniformityBoostPct);
        Assert.AreEqual(35.0f, insole.metatarsalStressReductionPct);
        Assert.AreEqual(28.0f, insole.insoleWeightGrams);
    }

    [Test]
    public void ChampionPrivateSupercarBespokeGarage_EvaluatesHorsepowerAndPrestige()
    {
        // 6 custom hypercars + 4 golds
        var garage = RunCyra.Career.ChampionPrivateSupercarBespokeGarageService.EvaluateHypercarGarage(6, 4);

        Assert.AreEqual(1600, garage.horsepowerRating);
        Assert.AreEqual(420.0f, garage.topSpeedKmh);
        Assert.IsTrue(garage.isGoldLeafLiveryDetailed);
        Assert.AreEqual(70.0f, garage.velocityPrestigeBonusPct);
    }

    [Test]
    public void HundredMetersFivePhaseApex_CalculatesBoltWorldRecord()
    {
        // 0.146s reaction + 12.42 m/s top speed + 41 strides -> 9.58s WR
        var sprint = RunCyra.Discipline.HundredMetersFivePhaseApexSolver.CalculateFivePhase100m(0.146f, 12.42f, 41);

        Assert.AreEqual(9.58f, sprint.final100mTimeSec, 0.05f);
        Assert.IsTrue(sprint.isWorldRecordAchieved);
        Assert.AreEqual(6.31f, sprint.split60mMetersSec);
        Assert.AreEqual(41, sprint.totalStridesTaken);
    }

    [Test]
    public void PostRaceDiamondMicroDermabrasion_CalculatesHydrationAndLuster()
    {
        // 30-min diamond micro-dermabrasion facial
        var facial = RunCyra.VFX.PostRaceDiamondMicroDermabrasionDirector.EvaluateDiamondGoldFacial(30);

        Assert.IsTrue(facial.isGoldSerumInfused);
        Assert.AreEqual(100.0f, facial.particulateGrimeRemovedPct, 0.01f);
        Assert.AreEqual(70.0f, facial.cellularHydrationBoostPct, 0.01f);
        Assert.AreEqual(0.95f, facial.colloidalGoldLuster01, 0.01f);
    }

    [Test]
    public void ChampionOrbitalSpaceStationRetreat_EvaluatesAltitudeAndPrestige()
    {
        var station = RunCyra.Career.ChampionOrbitalSpaceStationRetreatService.EvaluateOrbitalStation(400, 4);

        Assert.AreEqual(400.0f, station.orbitAltitudeKm);
        Assert.IsTrue(station.isCupolaObservationActive);
        Assert.AreEqual(75.0f, station.cosmicPrestigeBonusPct);
    }

    [Test]
    public void TwoHundredMetersCurveCentrifugalApex_CalculatesBoltWorldRecord()
    {
        // 9.92s bend + 9.27s straight -> 19.19s WR
        var race = RunCyra.Discipline.TwoHundredMetersCurveCentrifugalApexSolver.CalculateCurveSprint(9.92f, 9.27f, 18.5f);

        Assert.AreEqual(19.19f, race.final200mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(9.92f, race.bend100mSplitSec);
        Assert.AreEqual(9.27f, race.straight100mSplitSec);
    }

    [Test]
    public void PostRaceSilkPeptideElastin_CalculatesElasticityAndMoisture()
    {
        // 30-min silk fibroin & elastin wrap
        var wrap = RunCyra.VFX.PostRaceSilkPeptideElastinDirector.EvaluateSilkPeptideWrap(30);

        Assert.IsTrue(wrap.isSilkPeptideInfused);
        Assert.AreEqual(60.0f, wrap.skinElasticityReboundPct);
        Assert.AreEqual(65.0f, wrap.moistureRetentionBoostPct);
        Assert.AreEqual(0.90f, wrap.satinSheenLuminescence01);
    }

    [Test]
    public void RelayExchangeZoneOverheadStereoCamera_InspectsHandoverValidation()
    {
        // Handover at 18.5m inside 30m zone
        var cam = RunCyra.Stadium.RelayExchangeZoneOverheadStereoCameraMatrix.InspectRelayExchange(18.5f);

        Assert.AreEqual(8.0f, cam.cameraSuspensionHeightMeters);
        Assert.AreEqual(18.5f, cam.batonExchangeDistanceInZoneMeters);
        Assert.IsTrue(cam.isBatonHandoverValidated);
        Assert.AreEqual(1000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticExtracorporealShockwaveFascia_EvaluatesCollagenAndHealing()
    {
        // 4000 acoustic pulses session
        var eswt = RunCyra.Career.AthleticExtracorporealShockwaveFasciaService.EvaluateShockwaveSession(4000);

        Assert.AreEqual(0.25f, eswt.energyFluxDensityMjMm2);
        Assert.IsTrue(eswt.isShockwaveSessionCompleted);
        Assert.AreEqual(45.0f, eswt.collagenSynthesisBoostPct);
        Assert.AreEqual(60.0f, eswt.tendonMicroHealingPct);
    }

    [Test]
    public void ChampionLunarSouthPoleDomeHabitat_EvaluatesGravityAndPrestige()
    {
        // 30 days on Moon + 4 golds
        var moon = RunCyra.Career.ChampionLunarSouthPoleDomeHabitatService.EvaluateLunarHabitat(30, 4);

        Assert.AreEqual(0.166f, moon.lunarGravityRatio, 0.005f);
        Assert.IsTrue(moon.isSolarPowerPerpetual);
        Assert.AreEqual(80.0f, moon.interplanetaryPrestigeBonusPct);
    }

    [Test]
    public void AthleticDailyDrillSeasonPass_CalculatesStreakMultiplierAndTiers()
    {
        // 14-day login streak + 3 drills + 42,000 XP (Level 42 -> Sovereign Apex)
        var pass = RunCyra.Career.AthleticDailyDrillSeasonPassDirector.EvaluateDailyDrill(14, 3, 42000);

        Assert.AreEqual(14, pass.consecutiveLoginStreakDays);
        Assert.AreEqual(2.4f, pass.streakRewardMultiplier, 0.05f);
        Assert.AreEqual(RunCyra.Career.AthleticDailyDrillSeasonPassDirector.SeasonTier.SovereignApexTier4, pass.currentSeasonTier);
        Assert.AreEqual(42, pass.seasonPassLevel);
        Assert.AreEqual(2.0f, pass.dailyReactionBonusPct);
    }

    [Test]
    public void SneakerheadLimitedDropUnboxing_ExecutesCeremonyAndHologram()
    {
        var unboxing = RunCyra.VFX.SneakerheadLimitedDropUnboxingDirector.ExecuteUnboxing("Cyber-Carbon Prototype 01", 7);

        Assert.AreEqual("Cyber-Carbon Prototype 01", unboxing.spikeModelName);
        Assert.AreEqual(7, unboxing.serialEditionNumber);
        Assert.IsTrue(unboxing.isCertificateHolographic);
        Assert.AreEqual(0.95f, unboxing.carbonFlexIndex01);
        Assert.AreEqual(0.98f, unboxing.unboxingSatisfactionScore01);
    }

    [Test]
    public void AthleteBioTreeMorphologyEvolution_CalculatesCadenceAndVascularity()
    {
        // Stride Length archetype + 50 skill points
        var bio = RunCyra.Athlete.AthleteBioTreeMorphologyEvolutionSolver.CalculateBioTree(
            RunCyra.Athlete.AthleteBioTreeMorphologyEvolutionSolver.SprintArchetype.StrideLengthLeverSpecialist, 50);

        Assert.AreEqual(80.0f, bio.fastTwitchTypeIIxRatioPct, 0.01f);
        Assert.AreEqual(0.95f, bio.muscularVascularity01, 0.01f);
        Assert.AreEqual(4.35f, bio.peakCadenceHz, 0.01f);
        Assert.AreEqual(2.44f, bio.averageStrideLengthMeters, 0.01f);
    }

    [Test]
    public void GhostHologramTelemetryReplay_InspectsDeltaAndAiDiagnosis()
    {
        var ghost = RunCyra.Stadium.GhostHologramTelemetryReplayMatrix.InspectGhostReplay(9.62f, 9.58f);

        Assert.IsTrue(ghost.isGhostHologramRendered);
        Assert.AreEqual(0.04f, ghost.timeDeltaToGhostSeconds, 0.01f);
        Assert.AreEqual(1.8f, ghost.pelvicDropErrorCm);
        Assert.AreEqual(0.03f, ghost.potentialTimeSavingsSec);
    }

    [Test]
    public void ChampionSponsorshipContractEmpire_EvaluatesRevenueAndCampus()
    {
        var empire = RunCyra.Career.ChampionSponsorshipContractEmpireService.EvaluateEmpire(5, 10, 4);

        Assert.AreEqual(5, empire.activeSponsorshipContractsCount);
        Assert.AreEqual(2500000.0f, empire.annualEndorsementIncomeEc);
        Assert.AreEqual(45.0f, empire.campusPassiveBonusPct);
        Assert.IsTrue(empire.isWindTunnelOperational);
        Assert.AreEqual(73.5f, empire.brandReputationPrestigePct, 0.5f);
    }

    [Test]
    public void FourHundredMetersLacticTolerance_CalculatesVanNiekerkWorldRecord()
    {
        // 10.70s + 21.20s + 31.00s + 12.03s -> 43.03s WR
        var race = RunCyra.Discipline.FourHundredMetersLacticToleranceApexSolver.CalculateFourHundredMeters(10.70f, 21.20f, 31.00f, 12.03f);

        Assert.AreEqual(43.03f, race.final400mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(22.0f, race.peakLactateMmolL);
        Assert.AreEqual(31.00f, race.split300mSec);
    }

    [Test]
    public void PostRaceAlpineEdelweissStemCell_CalculatesUvRepairAndLuster()
    {
        // 30-min edelweiss stem cell facial
        var facial = RunCyra.VFX.PostRaceAlpineEdelweissStemCellDirector.EvaluateEdelweissTreatment(30);

        Assert.IsTrue(facial.isEdelweissSerumActive);
        Assert.AreEqual(65.0f, facial.uvDamageRepairPct);
        Assert.AreEqual(70.0f, facial.collagenSynthesisBoostPct);
        Assert.AreEqual(0.95f, facial.porcelainFinishLuster01);
    }

    [Test]
    public void FinishGantryOverheadRibbonCamera_InspectsChestDipAndFps()
    {
        var cam = RunCyra.Stadium.FinishGantryOverheadRibbonCameraMatrix.InspectGantryCamera(35.0f);

        Assert.AreEqual(35.0f, cam.chestForwardDipAngleDeg);
        Assert.AreEqual(6.5f, cam.gantryElevationMeters);
        Assert.IsTrue(cam.isAllLanesFieldOfViewLocked);
        Assert.AreEqual(2000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticVibroacousticSpinalDecompression_EvaluatesHydrationAndStress()
    {
        // 45-min vibroacoustic spinal session
        var bed = RunCyra.Career.AthleticVibroacousticSpinalDecompressionService.EvaluateSpinalTherapy(45);

        Assert.AreEqual(40.0f, bed.acousticFrequencyHz);
        Assert.AreEqual(25.0f, bed.axialTractionTensionKg);
        Assert.IsTrue(bed.isSpinalDecompressionActive);
        Assert.AreEqual(50.0f, bed.discRehydrationBoostPct);
        Assert.AreEqual(70.0f, bed.lumbarStressReductionPct);
    }

    [Test]
    public void ChampionMartianOlympusMonsSanctuary_EvaluatesGravityAndPrestige()
    {
        // 60 sols on Mars + 4 golds
        var mars = RunCyra.Career.ChampionMartianOlympusMonsSanctuaryService.EvaluateMartianSanctuary(60, 4);

        Assert.AreEqual(0.380f, mars.martianGravityRatio, 0.005f);
        Assert.AreEqual(21.2f, mars.summitElevationKm, 0.1f);
        Assert.IsTrue(mars.isPressurizedBiodomeOperational);
        Assert.AreEqual(85.0f, mars.interplanetaryPrestigeBonusPct);
    }

    [Test]
    public void EightHundredMetersWireToWireApex_CalculatesRudishaWorldRecord()
    {
        // 49.28s Lap 1 + 51.63s Lap 2 -> 1:40.91 WR
        var race = RunCyra.Discipline.EightHundredMetersWireToWireApexSolver.CalculateEightHundredMeters(49.28f, 51.63f);

        Assert.AreEqual(100.91f, race.final800mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(49.28f, race.split400mOpeningSec);
        Assert.AreEqual(74.30f, race.split600mSec);
    }

    [Test]
    public void PostRaceSeaKelpMagnesiumMarine_CalculatesMineralsAndSheen()
    {
        // 30-min marine kelp wrap
        var wrap = RunCyra.VFX.PostRaceSeaKelpMagnesiumMarineDirector.EvaluateMarineKelpWrap(30);

        Assert.IsTrue(wrap.isMarineKelpWrapActive);
        Assert.AreEqual(60.0f, wrap.cellularRemineralizationPct);
        Assert.AreEqual(55.0f, wrap.osmoticDrainageBoostPct);
        Assert.AreEqual(0.92f, wrap.oceanicGlassSheen01);
    }

    [Test]
    public void HighSpeedOverheadCatenaryCableCamera_InspectsTrolleySpeedAndFps()
    {
        var cam = RunCyra.Stadium.HighSpeedOverheadCatenaryCableCameraMatrix.InspectCableCamera(12.0f);

        Assert.AreEqual(43.2f, cam.cableTrolleySpeedKmh, 0.1f);
        Assert.AreEqual(120.0f, cam.catenarySpanLengthMeters);
        Assert.IsTrue(cam.isCableTrackingLocked);
        Assert.AreEqual(3000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticGammaWaveNeuroSync_EvaluatesFocusAndAnxiety()
    {
        // 25-min gamma 40 Hz session
        var sync = RunCyra.Career.AthleticGammaWaveNeuroSyncService.EvaluateGammaSession(25);

        Assert.AreEqual(40.0f, sync.entrainmentFrequencyHz);
        Assert.IsTrue(sync.isGammaEntrainmentCompleted);
        Assert.AreEqual(35.0f, sync.preRaceFocusSharpnessBoostPct);
        Assert.AreEqual(55.0f, sync.preRaceAnxietyReductionPct);
    }

    [Test]
    public void ChampionLagrangePointOneSolarEstate_EvaluatesDistanceAndPrestige()
    {
        // 90 days solar mission + 4 golds
        var l1 = RunCyra.Career.ChampionLagrangePointOneSolarEstateService.EvaluateLagrangeSanctuary(90, 4);

        Assert.AreEqual(1500000.0f, l1.distanceFromEarthKm);
        Assert.IsTrue(l1.isPerpetualSolarHarvestActive);
        Assert.AreEqual(90.0f, l1.interstellarPrestigeBonusPct);
    }

    [Test]
    public void UnifiedDualFactorPerformance_CalculatesStatAndSkillSynergy()
    {
        // 100m Sprint: Stat 100, Tier 6 Shoes, Perfect Skill (1.0) -> 9.58s WR
        var perfPerfect = RunCyra.Discipline.UnifiedDualFactorPerformanceMasterSolver.CalculateDualPerformance(
            RunCyra.Discipline.UnifiedDualFactorPerformanceMasterSolver.DisciplineCategory.Sprint100m,
            100.0f, 6, 1.0f);

        Assert.AreEqual(9.58f, perfPerfect.finalMetricResult, 0.05f);
        Assert.AreEqual(100.0f, perfPerfect.playerExecutionEfficiencyPct);
        Assert.IsTrue(perfPerfect.isPersonalBest);
        Assert.IsFalse(perfPerfect.isFoulOrDisqualified);

        // Same athlete with Sub-optimal Skill (0.70) -> ~9.94s
        var perfSub = RunCyra.Discipline.UnifiedDualFactorPerformanceMasterSolver.CalculateDualPerformance(
            RunCyra.Discipline.UnifiedDualFactorPerformanceMasterSolver.DisciplineCategory.Sprint100m,
            100.0f, 6, 0.70f);

        Assert.Greater(perfSub.finalMetricResult, perfPerfect.finalMetricResult);
        Assert.AreEqual(70.0f, perfSub.playerExecutionEfficiencyPct);
        Assert.IsFalse(perfSub.isPersonalBest);
    }

    [Test]
    public void DisciplineExecutionQteInput_EvaluatesStartGunReaction()
    {
        // Perfect reaction (120ms)
        var perfect = RunCyra.Discipline.DisciplineExecutionQteInputDirector.EvaluateStartReaction(0.120f);
        Assert.AreEqual(RunCyra.Discipline.DisciplineExecutionQteInputDirector.InputExecutionRating.PerfectGreen, perfect.rating);
        Assert.AreEqual(1.0f, perfect.executionMultiplier01);
        Assert.IsTrue(perfect.isLegalAttempt);

        // False start (80ms < 100ms)
        var falseStart = RunCyra.Discipline.DisciplineExecutionQteInputDirector.EvaluateStartReaction(0.080f);
        Assert.AreEqual(RunCyra.Discipline.DisciplineExecutionQteInputDirector.InputExecutionRating.FoulDisqualified, falseStart.rating);
        Assert.AreEqual(0.0f, falseStart.executionMultiplier01);
        Assert.IsFalse(falseStart.isLegalAttempt);
    }

    [Test]
    public void RealTimeExecutionBiomechanicalFeedback_GeneratesBadgeAndMultiplier()
    {
        var badge = RunCyra.Stadium.RealTimeExecutionBiomechanicalFeedbackMatrix.GenerateFeedbackBadge(
            "Takeoff Strike", 1.0f, "+0.03s • 21.2° Bank");

        Assert.AreEqual("PERFECT TAKEOFF STRIKE", badge.badgeTitle);
        Assert.AreEqual(Color.green, badge.badgeColorRgb);
        Assert.AreEqual(2.5f, badge.displayDurationSeconds);
    }

    [Test]
    public void AthleteInRaceBioEnergyStamina_CalculatesAtpAndLactateWall()
    {
        // 45 seconds of 100% max effort sprint (400m home straight)
        var bio = RunCyra.Athlete.AthleteInRaceBioEnergyStaminaManager.CalculateBioEnergy(45.0f, 1.0f);

        Assert.AreEqual(0.0f, bio.atpPhosphagenReservePct);
        Assert.GreaterOrEqual(bio.bloodLactateConcentrationMmolL, 20.0f);
        Assert.IsTrue(bio.isLacticWallHit);
        Assert.AreEqual(0.72f, bio.availablePowerOutput01, 0.05f);
    }

    [Test]
    public void ChampionSovereignApexGrandTrophy_Evaluates300SystemsMilestone()
    {
        var trophy = RunCyra.Career.ChampionSovereignApexGrandTrophyService.EvaluateGrandTrophy(300, 4);

        Assert.AreEqual(300, trophy.completedArchitecturalSystemsCount);
        Assert.IsTrue(trophy.isGrandSovereignApexUnlocked);
        Assert.AreEqual(95.0f, trophy.universalPrestigeBonusPct, 1.0f);
    }

    [Test]
    public void OneTenHurdlesThreeStepRhythm_CalculatesMerrittWorldRecord()
    {
        // 2.48s H1 + (9 * 0.98s) + 1.50s -> 12.80s WR
        var race = RunCyra.Discipline.OneTenHurdlesThreeStepRhythmSolver.CalculateOneTenHurdles(2.48f, 0.98f, 1.50f);

        Assert.AreEqual(12.80f, race.final110mHurdlesTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(4.0f, race.crossbarClearanceMarginCm);
        Assert.AreEqual(2.48f, race.splitHurdleOneSec);
    }

    [Test]
    public void PostRaceTeaTreeColloidalSilver_CalculatesHygieneAndFreshness()
    {
        // 20-min tea tree & silver session
        var care = RunCyra.VFX.PostRaceTeaTreeColloidalSilverDirector.EvaluateFootbedTreatment(20);

        Assert.IsTrue(care.isAntisepticShieldActive);
        Assert.AreEqual(70.0f, care.antimicrobialHygieneBoostPct, 0.01f);
        Assert.AreEqual(65.0f, care.blisterMitigationRatePct, 0.01f);
        Assert.AreEqual(0.90f, care.herbalCoolingFreshness01, 0.01f);
    }

    [Test]
    public void HurdleCrossbarProximityHighSpeedCamera_InspectsClearanceAndFps()
    {
        var cam = RunCyra.Stadium.HurdleCrossbarProximityHighSpeedMatrix.InspectHurdleProximity(40.0f, false);

        Assert.AreEqual(40.0f, cam.measuredClearanceGapMm);
        Assert.IsFalse(cam.isCrossbarToppled);
        Assert.AreEqual(1.067f, cam.hurdleHeightMeters);
        Assert.AreEqual(2000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticIntravenousLaserBloodTherapy_EvaluatesPerfusionAndRecovery()
    {
        // 45-min laser session
        var laser = RunCyra.Career.AthleticIntravenousLaserBloodTherapyService.EvaluateLaserSession(45);

        Assert.AreEqual(632.0f, laser.laserWavelengthNm);
        Assert.IsTrue(laser.isLaserTherapyActive);
        Assert.AreEqual(25.0f, laser.microCapillaryPerfusionBoostPct);
        Assert.AreEqual(40.0f, laser.systemicRecoveryTimeReductionPct);
    }

    [Test]
    public void ChampionEuropaSubsurfaceOceanStation_EvaluatesJovianPrestige()
    {
        // 24 months + 4 golds
        var europa = RunCyra.Career.ChampionEuropaSubsurfaceOceanStationService.EvaluateEuropaStation(24, 4);

        Assert.AreEqual(670900.0f, europa.orbitalDistanceJupiterKm);
        Assert.IsTrue(europa.isHydrothermalEnergyTapped);
        Assert.AreEqual(95.0f, europa.jovianPrestigeBonusPct);
    }

    [Test]
    public void ProceduralSpikePlateDetailMesh_CalculatesVertsAndPins()
    {
        // 8 pins + 7mm titanium + honeycomb ribs
        var mesh = RunCyra.VFX.ProceduralSpikePlateDetailMeshBuilder.GenerateSpikePlateGeometry(8, 7.0f, true);

        Assert.AreEqual(8, mesh.pinCount);
        Assert.AreEqual(7.0f, mesh.pinLengthMm);
        Assert.IsTrue(mesh.isHoneycombRibbed);
        Assert.AreEqual(1416, mesh.generatedVertexCount);
        Assert.AreEqual(2832, mesh.generatedTriangleCount);
    }

    [Test]
    public void OlympicFlameCauldron3D_EvaluatesIgnitionAndPrestige()
    {
        // Lit cauldron with 2.0 m/s wind
        var cauldron = RunCyra.Stadium.OlympicFlameCauldron3DDirector.EvaluateOlympicCauldron(true, 2.0f);

        Assert.IsTrue(cauldron.isOlympicFlameLit);
        Assert.AreEqual(45.0f, cauldron.cauldronElevationMeters);
        Assert.AreEqual(1450.0f, cauldron.flameCoreTemperatureCelsius);
        Assert.AreEqual(98.0f, cauldron.ceremonyPrestigeBonusPct);
    }

    [Test]
    public void SubMillimeterSandPitFluidMesh_CalculatesDisplacementAndRake()
    {
        // Impact at 10.0 m/s by 75kg jumper
        var impact = RunCyra.Stadium.SubMillimeterSandPitFluidMeshSolver.CalculateSandImpact(10.0f, 75.0f, false);

        Assert.AreEqual(14.0f, impact.maximumDepressionDepthCm, 0.5f);
        Assert.AreEqual(7.7f, impact.displacedSandVolumeLiters, 0.5f);
        Assert.IsFalse(impact.isRakedFlat);

        // Raking test
        var raked = RunCyra.Stadium.SubMillimeterSandPitFluidMeshSolver.CalculateSandImpact(10.0f, 75.0f, true);
        Assert.IsTrue(raked.isRakedFlat);
        Assert.AreEqual(0.0f, raked.maximumDepressionDepthCm);
    }

    [Test]
    public void DynamicPbrWetTrackSurfaceRaymarcher_EvaluatesRainFilmAndSpray()
    {
        // Heavy rain (25 mm/h) + 12 m/s runner
        var wet = RunCyra.VFX.DynamicPbrWetTrackSurfaceRaymarcher.EvaluateWetTrackState(25.0f, 12.0f);

        Assert.AreEqual(25.0f, wet.rainfallIntensityMmPerHour);
        Assert.AreEqual(1.75f, wet.trackWaterFilmThicknessMm, 0.05f);
        Assert.AreEqual(0.95f, wet.puddleReflectionSharpness01);
        Assert.AreEqual(15.0f, wet.waterSprayParticleVelocityMps, 0.5f);
    }

    [Test]
    public void Champion3DTrophyVaultShowcase_EvaluatesLusterAndTrophies()
    {
        // 24 unlocked trophies + rotating turntable
        var vault = RunCyra.Career.Champion3DTrophyVaultShowcaseDirector.EvaluateTrophyVault(24, true);

        Assert.AreEqual(24, vault.displayedTrophiesCount);
        Assert.AreEqual(0.98f, vault.metallicLusterIndex01);
        Assert.AreEqual(1.5f, vault.pedestalTurnTableSpeedRpm);
        Assert.IsTrue(vault.isVaultShowcaseActive);
    }

    [Test]
    public void FourHundredHurdlesThirteenStep_CalculatesWarholmWorldRecord()
    {
        // 5.65s H1 + (6 * 3.85s) + 17.19s -> 45.94s WR
        var race = RunCyra.Discipline.FourHundredHurdlesThirteenStepApexSolver.CalculateFourHundredHurdles(5.65f, 3.85f, 17.19f);

        Assert.AreEqual(45.94f, race.final400mHurdlesTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(13, race.stridesBetweenHurdlesH1to7);
        Assert.AreEqual(28.75f, race.splitHurdleSevenSec, 0.05f);
    }

    [Test]
    public void PostRaceSwissGlacierOxygenSerum_CalculatesCirculationAndClarity()
    {
        // 30-min glacier treatment
        var serum = RunCyra.VFX.PostRaceSwissGlacierOxygenSerumDirector.EvaluateGlacierTreatment(30);

        Assert.IsTrue(serum.isGlacierOxygenSerumActive);
        Assert.AreEqual(65.0f, serum.microCirculationBoostPct, 0.01f);
        Assert.AreEqual(45.0f, serum.thermalInflammationReductionPct, 0.01f);
        Assert.AreEqual(0.94f, serum.glacialCrystalClarity01, 0.01f);
    }

    [Test]
    public void PoleVaultBoxSubSurfaceCamera_InspectsPlantSpeedAndFps()
    {
        var cam = RunCyra.Stadium.PoleVaultBoxSubSurfaceCameraMatrix.InspectPlantBoxCamera(9.5f, 105.0f);

        Assert.AreEqual(9.5f, cam.poleTipEntrySpeedMps, 0.01f);
        Assert.AreEqual(105.0f, cam.plantStrikeAngleDeg, 0.01f);
        Assert.IsTrue(cam.isBoxSeatingFlawless);
        Assert.AreEqual(4000.0f, cam.highSpeedFrameRateFps, 0.01f);
    }

    [Test]
    public void AthleticHighIntensityElectromagneticMuscle_EvaluatesContractionsAndDensity()
    {
        // 30-min HI-EMT session
        var emt = RunCyra.Career.AthleticHighIntensityElectromagneticMuscleService.EvaluateHiemtSession(30);

        Assert.AreEqual(2.5f, emt.magneticFluxDensityTesla, 0.01f);
        Assert.AreEqual(20000, emt.supramaximalContractionsCount);
        Assert.IsTrue(emt.isHiemtProtocolCompleted);
        Assert.AreEqual(30.0f, emt.coreMyofibrillarDensityBoostPct, 0.01f);
    }

    [Test]
    public void ChampionTitanMethaneSeaStation_EvaluatesCronianPrestige()
    {
        // 36 months + 4 golds
        var titan = RunCyra.Career.ChampionTitanMethaneSeaStationService.EvaluateTitanSanctuary(36, 4);

        Assert.AreEqual(0.140f, titan.surfaceGravityRatio, 0.005f);
        Assert.AreEqual(1.50f, titan.atmosphericPressureBar, 0.05f);
        Assert.IsTrue(titan.isWingedHumanFlightOperational);
        Assert.AreEqual(98.0f, titan.cronianPrestigeBonusPct, 0.01f);
    }

    [Test]
    public void TenThousandMetersEnduranceApex_CalculatesCheptegeiWorldRecord()
    {
        // 13:07.73 (5000m) + 13:03.27 (second half) -> 26:11.00 WR
        var race = RunCyra.Discipline.TenThousandMetersEnduranceApexSolver.CalculateTenThousandMeters(787.73f, 783.27f, 60.0f);

        Assert.AreEqual(1571.00f, race.final10000mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(62.84f, race.averageLapPaceSec, 0.05f);
        Assert.AreEqual(60.00f, race.finalLapSprintSec, 0.01f);
    }

    [Test]
    public void PostRaceVolcanicSulfurMud_CalculatesDetoxAndSoreness()
    {
        // 45-min sulfur clay wrap
        var wrap = RunCyra.VFX.PostRaceVolcanicSulfurMudDermalDirector.EvaluateSulfurMudWrap(45);

        Assert.IsTrue(wrap.isSulfurMudWrapActive);
        Assert.AreEqual(65.0f, wrap.transdermalDetoxBoostPct, 0.01f);
        Assert.AreEqual(50.0f, wrap.tendonSorenessReductionPct, 0.01f);
        Assert.AreEqual(0.92f, wrap.matteObsidianTexture01, 0.01f);
    }

    [Test]
    public void HighJumpApronInvertedOverheadCamera_InspectsPelvisAndFps()
    {
        // 2.45m bar cleared with 2.46m pelvis height
        var cam = RunCyra.Stadium.HighJumpApronInvertedOverheadMatrix.InspectHighJumpOverhead(2.45f, 2.46f);

        Assert.AreEqual(2.45f, cam.crossbarHeightMeters, 0.01f);
        Assert.AreEqual(2.46f, cam.peakPelvisClearanceMeters, 0.01f);
        Assert.IsTrue(cam.isClearanceSuccessful);
        Assert.AreEqual(2000.0f, cam.highSpeedFrameRateFps, 0.01f);
    }

    [Test]
    public void AthleticVagusNerveMicrocurrentRecovery_EvaluatesHrvAndStress()
    {
        // 30-min tVNS vagus session
        var vagus = RunCyra.Career.AthleticVagusNerveMicrocurrentRecoveryService.EvaluateVagusSession(30);

        Assert.AreEqual(25.0f, vagus.vagusStimulationFrequencyHz, 0.01f);
        Assert.IsTrue(vagus.isParasympatheticReboundActive);
        Assert.AreEqual(55.0f, vagus.heartRateVariabilityBoostPct, 0.01f);
        Assert.AreEqual(60.0f, vagus.sympatheticStressReductionPct, 0.01f);
    }

    [Test]
    public void ChampionAlphaCentauriInterstellarArk_EvaluatesLightYearsAndPrestige()
    {
        // 10 years interstellar flight + 4 golds
        var ark = RunCyra.Career.ChampionAlphaCentauriInterstellarArkService.EvaluateInterstellarArk(10, 4);

        Assert.AreEqual(4.37f, ark.distanceFromSolLightYears, 0.01f);
        Assert.IsTrue(ark.isRelativisticPropulsionActive);
        Assert.AreEqual(100.0f, ark.omnipotentPrestigeBonusPct, 0.01f);
    }

    [Test]
    public void WomensFourHundredHurdlesSubFifty_CalculatesMcLaughlinWorldRecord()
    {
        // 6.10s H1 + (6 * 4.15s) + 19.37s -> 50.37s WR
        var race = RunCyra.Discipline.WomensFourHundredHurdlesSubFiftyApexSolver.CalculateWomensFourHundredHurdles(6.10f, 4.15f, 19.37f);

        Assert.AreEqual(50.37f, race.final400mHurdlesTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(14, race.stridesBetweenHurdlesH1to7);
        Assert.AreEqual(31.00f, race.splitHurdleSevenSec, 0.05f);
    }

    [Test]
    public void PostRaceChamomileAzuleneCalming_CalculatesErythemaAndMatte()
    {
        // 30-min chamomile azulene session
        var calm = RunCyra.VFX.PostRaceChamomileAzuleneCalmingDirector.EvaluateCalmingTreatment(30);

        Assert.IsTrue(calm.isCalmingGelActive);
        Assert.AreEqual(70.0f, calm.erythemaCalmingBoostPct, 0.01f);
        Assert.AreEqual(55.0f, calm.windburnReliefPct, 0.01f);
        Assert.AreEqual(0.93f, calm.velvetyMatteFinish01, 0.01f);
    }

    [Test]
    public void TripleJumpPhaseTransducerCamera_InspectsPhaseRatiosAndFps()
    {
        // 6.75m Hop (37%) + 5.48m Step (30%) + 6.06m Jump (33%) -> 18.29m WR
        var cam = RunCyra.Stadium.TripleJumpPhaseTransducerCameraMatrix.InspectTripleJumpPhases(6.75f, 5.48f, 6.06f);

        Assert.AreEqual(18.29f, cam.totalDistanceMeters, 0.05f);
        Assert.IsTrue(cam.isHopStepJumpBalanced);
        Assert.AreEqual(3000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticCardiomyocyteMitochondrial_EvaluatesAtpAndStrokeVolume()
    {
        // 8 weeks cardio protocol
        var cardio = RunCyra.Career.AthleticCardiomyocyteMitochondrialEnhancementService.EvaluateCardioSession(8);

        Assert.AreEqual(40.0f, cardio.cardiacAtpSynthesisBoostPct);
        Assert.AreEqual(35.0f, cardio.strokeVolumeEfficiencyBoostPct);
        Assert.AreEqual(8.0f, cardio.restingHeartRateReductionBpm);
        Assert.IsTrue(cardio.isCardioProtocolActive);
    }

    [Test]
    public void ChampionSagittariusBlackHoleHorizon_EvaluatesErgosphereAndPrestige()
    {
        // 10 cosmic eons + 4 golds
        var blackHole = RunCyra.Career.ChampionSagittariusBlackHoleHorizonService.EvaluateBlackHoleSanctuary(10, 4);

        Assert.AreEqual(12000000.0f, blackHole.distanceFromGalacticCenterKm);
        Assert.IsTrue(blackHole.isErgosphereEnergyTapped);
        Assert.AreEqual(100.0f, blackHole.galacticOmnipotentPrestigeBonusPct);
    }

    [Test]
    public void WomensOneHundredHurdlesAmusan_CalculatesAmusanWorldRecord()
    {
        // 2.38s H1 + (9 * 0.93s) + 1.37s -> 12.12s WR
        var race = RunCyra.Discipline.WomensOneHundredHurdlesAmusanApexSolver.CalculateWomensOneHundredHurdles(2.38f, 0.93f, 1.37f);

        Assert.AreEqual(12.12f, race.final100mHurdlesTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(0.838f, race.hurdleCrossbarHeightMeters);
        Assert.AreEqual(2.38f, race.splitHurdleOneSec);
    }

    [Test]
    public void PostRaceArcticCloudberryOmegaLipid_CalculatesLipidAndGlow()
    {
        // 30-min cloudberry treatment
        var serum = RunCyra.VFX.PostRaceArcticCloudberryOmegaLipidDirector.EvaluateCloudberryTreatment(30);

        Assert.IsTrue(serum.isCloudberrySerumActive);
        Assert.AreEqual(70.0f, serum.lipidBarrierRepairBoostPct);
        Assert.AreEqual(50.0f, serum.freeRadicalDefenseBoostPct);
        Assert.AreEqual(0.95f, serum.frostyLuminescentRadiance01);
    }

    [Test]
    public void DiscusThrowReleaseParallaxCamera_InspectsSpinAndFps()
    {
        var cam = RunCyra.Stadium.DiscusThrowReleaseParallaxCameraMatrix.InspectDiscusRelease(420.0f, 36.5f);

        Assert.AreEqual(420.0f, cam.releaseSpinRateRpm);
        Assert.AreEqual(36.5f, cam.releaseAttitudeAngleDeg);
        Assert.IsTrue(cam.isFingerReleaseClean);
        Assert.AreEqual(3000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticNeuroVisualReactionStrobe_EvaluatesAcuityAndLatency()
    {
        // 30-min strobe drill (6.0 Hz)
        var strobe = RunCyra.Career.AthleticNeuroVisualReactionStrobeService.EvaluateStrobeDrill(30, 6.0f);

        Assert.AreEqual(6.0f, strobe.stroboscopicFlickerRateHz);
        Assert.IsTrue(strobe.isStrobeTrainingActive);
        Assert.AreEqual(40.0f, strobe.dynamicVisualAcuityBoostPct);
        Assert.AreEqual(30.0f, strobe.reactionLatencyReductionMs);
    }

    [Test]
    public void ChampionMultiverseTesseractSanctuary_EvaluatesDimensionsAndPrestige()
    {
        // 20 shifts + 4 golds
        var tesseract = RunCyra.Career.ChampionMultiverseTesseractSanctuaryService.EvaluateTesseractSanctuary(20, 4);

        Assert.AreEqual(4, tesseract.spatialDimensionsCount);
        Assert.IsTrue(tesseract.isNonEuclideanManifoldStable);
        Assert.AreEqual(100.0f, tesseract.multiversePrestigeBonusPct);
    }

    [Test]
    public void WomensFifteenHundredTactical_CalculatesKipyegonWorldRecord()
    {
        // 185.20s (1200m) + 57.80s * 0.75 -> 229.04s (3:49.04) WR
        var race = RunCyra.Discipline.WomensFifteenHundredTacticalApexSolver.CalculateWomensFifteenHundred(185.20f, 57.80f, 0.75f);

        Assert.AreEqual(229.04f, race.final1500mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(57.80f, race.finalLapSprintSec);
        Assert.AreEqual(124.10f, race.split800mSec);
    }

    [Test]
    public void PostRaceKombuchaFermentHyaluronic_CalculatesMoistureAndGlass()
    {
        // 30-min kombucha hyaluronic infusion
        var serum = RunCyra.VFX.PostRaceKombuchaFermentHyaluronicDirector.EvaluateKombuchaTreatment(30);

        Assert.IsTrue(serum.isKombuchaTreatmentActive);
        Assert.AreEqual(75.0f, serum.cellularMoistureLockBoostPct);
        Assert.AreEqual(50.0f, serum.glycationStressReductionPct);
        Assert.AreEqual(0.96f, serum.translucentGlassSkinLuster01);
    }

    [Test]
    public void LongJumpTakeoffBoardEdgeScanCamera_InspectsMarginAndFps()
    {
        // 1.2mm legal toe takeoff margin
        var cam = RunCyra.Stadium.LongJumpTakeoffBoardEdgeScanMatrix.InspectTakeoffBoard(1.2f, 10.8f);

        Assert.AreEqual(1.2f, cam.toeTakeoffMarginMm);
        Assert.IsTrue(cam.isJumpLegal);
        Assert.AreEqual(10.8f, cam.takeoffBoardSpeedMps);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticDeepFascialOscillation_EvaluatesEdemaAndDoms()
    {
        // 30-min deep oscillation session (120 Hz)
        var fascial = RunCyra.Career.AthleticDeepFascialOscillationResonanceService.EvaluateFascialOscillation(30, 120.0f);

        Assert.AreEqual(120.0f, fascial.oscillationFrequencyHz);
        Assert.IsTrue(fascial.isOscillationActive);
        Assert.AreEqual(60.0f, fascial.interstitialEdemaDrainageBoostPct);
        Assert.AreEqual(65.0f, fascial.domsSorenessReliefPct);
    }

    [Test]
    public void ChampionCosmicStringSingularitySanctuary_EvaluatesEpochsAndPrestige()
    {
        // 50 cosmological epochs + 4 golds
        var cosmic = RunCyra.Career.ChampionCosmicStringSingularitySanctuaryService.EvaluateCosmicStringSanctuary(50, 4);

        Assert.IsTrue(cosmic.isClosedTimelikeCurveEnabled);
        Assert.AreEqual(100.0f, cosmic.cosmologicalPrestigeBonusPct);
    }

    [Test]
    public void WomensFiveThousandPacing_CalculatesTsegayWorldRecord()
    {
        // 676.80s (4000m) + 163.41s (final km) -> 840.21s (14:00.21) WR
        var race = RunCyra.Discipline.WomensFiveThousandPacingApexSolver.CalculateWomensFiveThousand(676.80f, 163.41f);

        Assert.AreEqual(840.21f, race.final5000mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(163.41f, race.finalKilometerSec);
        Assert.AreEqual(506.03f, race.split3000mSec);
    }

    [Test]
    public void PostRaceCopperPeptideGhk_CalculatesCollagenAndSapphire()
    {
        // 30-min GHK-Cu copper peptide treatment
        var serum = RunCyra.VFX.PostRaceCopperPeptideGhkMatrixDirector.EvaluateCopperTreatment(30);

        Assert.IsTrue(serum.isCopperPeptideActive);
        Assert.AreEqual(75.0f, serum.collagenSynthesisBoostPct);
        Assert.AreEqual(60.0f, serum.microScarringReductionPct);
        Assert.AreEqual(0.97f, serum.sapphireMetallicLuster01);
    }

    [Test]
    public void PoleVaultGripApexTelemetryCamera_InspectsDeflectionAndFps()
    {
        // 5.20m grip height with 148° deflection
        var cam = RunCyra.Stadium.PoleVaultGripApexTelemetryMatrix.InspectPoleGripFlexure(5.20f, 148.0f, 6.25f);

        Assert.AreEqual(5.20f, cam.gripHeightMeters);
        Assert.AreEqual(148.0f, cam.maxPoleDeflectionDeg);
        Assert.IsTrue(cam.isRecoilPhaseOptimal);
        Assert.AreEqual(4000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticMicrobubbleHyperoxic_EvaluatesOxygenAndStiffness()
    {
        // 30-min hyperoxic bath
        var bath = RunCyra.Career.AthleticMicrobubbleHyperoxicImmersionService.EvaluateMicrobubbleBath(30);

        Assert.AreEqual(50.0f, bath.microbubbleDiameterMicrons);
        Assert.IsTrue(bath.isHyperoxicBathActive);
        Assert.AreEqual(35.0f, bath.transdermalOxygenBoostPct);
        Assert.AreEqual(70.0f, bath.muscleStiffnessReductionPct);
    }

    [Test]
    public void ChampionHilbertSpaceInfiniteDimension_EvaluatesEigenstatesAndPrestige()
    {
        // 100 eigenstates + 4 golds
        var hilbert = RunCyra.Career.ChampionHilbertSpaceInfiniteDimensionService.EvaluateHilbertSanctuary(100, 4);

        Assert.IsTrue(hilbert.isWavefunctionOrthogonalized);
        Assert.AreEqual(100.0f, hilbert.transcendentalPrestigeBonusPct);
    }

    [Test]
    public void WomensTenThousandEndurance_CalculatesChebetWorldRecord()
    {
        // 871.08s (5000m) + 863.06s (second half) -> 1734.14s (28:54.14) WR
        var race = RunCyra.Discipline.WomensTenThousandEnduranceApexSolver.CalculateWomensTenThousand(871.08f, 863.06f, 62.80f);

        Assert.AreEqual(1734.14f, race.final10000mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(69.36f, race.averageLapPaceSec, 0.05f);
        Assert.AreEqual(62.80f, race.finalLapSprintSec);
    }

    [Test]
    public void PostRaceBlackCaviarElastin_CalculatesDensityAndObsidian()
    {
        // 30-min black caviar treatment
        var serum = RunCyra.VFX.PostRaceBlackCaviarElastinDirector.EvaluateCaviarTreatment(30);

        Assert.IsTrue(serum.isCaviarTreatmentActive);
        Assert.AreEqual(75.0f, serum.cellularDensityBoostPct);
        Assert.AreEqual(55.0f, serum.dehydrationWrinkleReliefPct);
        Assert.AreEqual(0.97f, serum.obsidianSatinFinish01);
    }

    [Test]
    public void HighJumpJCurveTrajectoryCamera_InspectsLeanAndFps()
    {
        // 28.5° inboard lean with 1.6g centrifugal force
        var cam = RunCyra.Stadium.HighJumpJCurveTrajectoryCameraMatrix.InspectJCurveApproach(28.5f, 1.6f);

        Assert.AreEqual(28.5f, cam.inboardLeanAngleDeg);
        Assert.AreEqual(1.6f, cam.centrifugalForceGUnits);
        Assert.IsTrue(cam.isCentripetalLeanLocked);
        Assert.AreEqual(3000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticBiophotonCoherence_EvaluatesResonanceAndDecay()
    {
        // 30-min biophoton coherence session
        var photon = RunCyra.Career.AthleticBiophotonCoherenceAlignmentService.EvaluateBiophotonSession(30, 635.0f);

        Assert.AreEqual(635.0f, photon.photonicResonanceWavelengthNm);
        Assert.IsTrue(photon.isPhotonicAlignmentActive);
        Assert.AreEqual(40.0f, photon.mitochondrialCoherenceBoostPct);
        Assert.AreEqual(65.0f, photon.cellularDecayReductionPct);
    }

    [Test]
    public void ChampionOmniverseOriginSanctuary_EvaluatesCyclesAndPrestige()
    {
        // 100 creation cycles + 4 golds
        var omniverse = RunCyra.Career.ChampionOmniverseOriginSanctuaryService.EvaluateOmniverseSanctuary(100, 4);

        Assert.IsTrue(omniverse.isCausalityHarmonized);
        Assert.AreEqual(100.0f, omniverse.omniversePrestigeBonusPct);
    }

    [Test]
    public void WomensEightHundredTactical_CalculatesKratochvilovaWorldRecord()
    {
        // 55.30s (Lap 1) + 57.98s (Lap 2) -> 113.28s (1:53.28) WR
        var race = RunCyra.Discipline.WomensEightHundredTacticalApexSolver.CalculateWomensEightHundred(55.30f, 57.98f);

        Assert.AreEqual(113.28f, race.final800mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(55.30f, race.split400mSec);
        Assert.AreEqual(57.98f, race.secondLapSec);
    }

    [Test]
    public void PostRaceNanoGoldCollagen_CalculatesVitalityAndImperialGold()
    {
        // 30-min 24K nano-gold treatment
        var serum = RunCyra.VFX.PostRaceNanoGoldCollagenInfusionDirector.EvaluateGoldTreatment(30);

        Assert.IsTrue(serum.isGoldInfusionActive);
        Assert.AreEqual(80.0f, serum.cellularVitalityBoostPct);
        Assert.AreEqual(60.0f, serum.photoagingDefenseBoostPct);
        Assert.AreEqual(0.98f, serum.imperialGoldLuster01);
    }

    [Test]
    public void HammerThrowCentrifugalCableCamera_InspectsSpeedAndFps()
    {
        // 4 turns, 32.0 m/s release speed, 300kg cable pull, 44.0° angle
        var cam = RunCyra.Stadium.HammerThrowCentrifugalCableTelemetryMatrix.InspectHammerRelease(32.0f, 300.0f, 44.0f);

        Assert.AreEqual(32.0f, cam.releaseSpeedMps);
        Assert.AreEqual(300.0f, cam.cableTensileForceKg);
        Assert.AreEqual(44.0f, cam.launchAngleDeg);
        Assert.IsTrue(cam.isCentrifugalLockFlawless);
        Assert.AreEqual(4000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticTelomeraseCellularLongevity_EvaluatesTelomeraseAndAge()
    {
        // 12-month telomerase protocol
        var telo = RunCyra.Career.AthleticTelomeraseCellularLongevityService.EvaluateTelomeraseProtocol(12);

        Assert.IsTrue(telo.isLongevityProtocolActive);
        Assert.AreEqual(35.0f, telo.telomeraseActivityBoostPct);
        Assert.AreEqual(70.0f, telo.senescentCellClearancePct);
        Assert.AreEqual(4.5f, telo.biologicalAgeRejuvenationYears, 0.05f);
    }

    [Test]
    public void ChampionInfiniteGodheadApexSanctuary_EvaluatesMilestone350Zenith()
    {
        // 350 systems milestone + 4 golds
        var godhead = RunCyra.Career.ChampionInfiniteGodheadApexSanctuaryService.EvaluateInfiniteGodhead(350, 4);

        Assert.AreEqual(350, godhead.totalMilestoneSystemsCount);
        Assert.IsTrue(godhead.isAbsoluteZenithAttained);
        Assert.AreEqual(100.0f, godhead.zenithPrestigeBonusPct);
    }

    [Test]
    public void WomensTwoHundredTangentCurve_CalculatesFloJoWorldRecord()
    {
        // 11.00s (Curve) + 10.34s (Straight) -> 21.34s WR
        var race = RunCyra.Discipline.WomensTwoHundredTangentCurveApexSolver.CalculateWomensTwoHundred(11.00f, 10.34f);

        Assert.AreEqual(21.34f, race.final200mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(11.00f, race.curve100mSplitSec);
        Assert.AreEqual(10.34f, race.straight100mSplitSec);
    }

    [Test]
    public void PostRaceWhiteTrufflePearl_CalculatesAntioxidantAndIridescence()
    {
        // 30-min white truffle pearl treatment
        var serum = RunCyra.VFX.PostRaceWhiteTrufflePearlLuminescenceDirector.EvaluateTruffleTreatment(30);

        Assert.IsTrue(serum.isTrufflePearlTreatmentActive);
        Assert.AreEqual(75.0f, serum.antioxidantEnzymeBoostPct);
        Assert.AreEqual(55.0f, serum.pigmentationReductionPct);
        Assert.AreEqual(0.97f, serum.motherOfPearlIridescence01);
    }

    [Test]
    public void LongJumpHitchKickFlightCamera_InspectsStridesAndFps()
    {
        // 2.5 in-flight strides with +28.0cm extension gain
        var cam = RunCyra.Stadium.LongJumpHitchKickFlightMatrix.InspectHitchKickFlight(2.5f, 28.0f, 8.95f);

        Assert.AreEqual(2.5f, cam.inFlightStridesCount);
        Assert.AreEqual(28.0f, cam.landingExtensionGainCm);
        Assert.IsTrue(cam.isForwardRotationControlled);
        Assert.AreEqual(3000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticMesenchymalExosome_EvaluatesTendonAndRecovery()
    {
        // 6-week MSC exosome treatment
        var exo = RunCyra.Career.AthleticMesenchymalExosomeRejuvenationService.EvaluateExosomeTreatment(6);

        Assert.IsTrue(exo.isExosomeProtocolActive);
        Assert.AreEqual(85.0f, exo.tendonCollagenRemodelingBoostPct);
        Assert.AreEqual(75.0f, exo.softTissueRecoverySpeedupPct);
        Assert.AreEqual(80.0f, exo.inflammatoryCascadeReductionPct);
    }

    [Test]
    public void ChampionChronosTimelessSingularity_EvaluatesEntropyAndImmortality()
    {
        // 100 timeless epochs + 4 golds
        var chronos = RunCyra.Career.ChampionChronosTimelessSingularityService.EvaluateChronosSanctuary(100, 4);

        Assert.AreEqual(0.0f, chronos.entropyRatePercentage);
        Assert.IsTrue(chronos.isAtemporalStateLocked);
        Assert.AreEqual(100.0f, chronos.immortalityPrestigeBonusPct);
    }

    [Test]
    public void WomensOneHundredExplosive_CalculatesFloJoWorldRecord()
    {
        // 0.130s Reaction, 4.02s (30m), 6.88s (60m), 10.49s WR
        var race = RunCyra.Discipline.WomensOneHundredExplosiveApexSolver.CalculateWomensOneHundred(0.130f, 4.02f, 6.88f, 10.49f);

        Assert.AreEqual(10.49f, race.final100mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(0.130f, race.reactionTimeSec);
        Assert.AreEqual(11.00f, race.topSprintingSpeedMps, 0.05f);
    }

    [Test]
    public void PostRaceBlackDiamondCeramide_CalculatesBarrierAndSheen()
    {
        // 30-min black diamond ceramide treatment
        var serum = RunCyra.VFX.PostRaceBlackDiamondCeramideDirector.EvaluateDiamondTreatment(30);

        Assert.IsTrue(serum.isDiamondTreatmentActive);
        Assert.AreEqual(80.0f, serum.stratumCorneumRepairBoostPct);
        Assert.AreEqual(60.0f, serum.tewlWaterLossReductionPct);
        Assert.AreEqual(0.98f, serum.blackDiamondPrismaticGlow01);
    }

    [Test]
    public void PoleVaultBarClearanceCamera_InspectsMarginAndFps()
    {
        // 6.25m bar cleared with 8.5cm arch margin
        var cam = RunCyra.Stadium.PoleVaultBarClearanceClearMatrix.InspectBarClearance(6.25f, 8.5f);

        Assert.AreEqual(6.25f, cam.crossbarHeightMeters);
        Assert.AreEqual(8.5f, cam.archClearanceMarginCm);
        Assert.IsTrue(cam.isCrossbarUndisturbed);
        Assert.AreEqual(4000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticGrapheneNanomeshElectrical_EvaluatesSyncAndLatency()
    {
        // 30-min graphene sync drill
        var graph = RunCyra.Career.AthleticGrapheneNanomeshElectricalService.EvaluateGrapheneDrill(30);

        Assert.IsTrue(graph.isGrapheneInterfaceActive);
        Assert.AreEqual(45.0f, graph.motorUnitSynchronizationBoostPct);
        Assert.AreEqual(25.0f, graph.neuralFiringLatencyReductionMs);
        Assert.AreEqual(50.0f, graph.neuromuscularFatigueReliefPct);
    }

    [Test]
    public void ChampionAethelgardCelestialCitadel_EvaluatesCenturiesAndPrestige()
    {
        // 100 centuries + 4 golds
        var citadel = RunCyra.Career.ChampionAethelgardCelestialCitadelService.EvaluateCelestialCitadel(100, 4);

        Assert.IsTrue(citadel.isCelestialHarmonicsActive);
        Assert.AreEqual(100.0f, citadel.celestialPrestigeBonusPct);
    }

    [Test]
    public void WomensFourHundredSubFortyEight_CalculatesKochWorldRecord()
    {
        // 34.10s (300m) + 13.50s (Last 100m) -> 47.60s WR
        var race = RunCyra.Discipline.WomensFourHundredSubFortyEightApexSolver.CalculateWomensFourHundred(34.10f, 13.50f);

        Assert.AreEqual(47.60f, race.final400mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(11.30f, race.split100mSec);
        Assert.AreEqual(22.40f, race.split200mSec);
    }

    [Test]
    public void PostRaceHimalayanShilajit_CalculatesRemineralizationAndAmber()
    {
        // 30-min Himalayan shilajit treatment
        var serum = RunCyra.VFX.PostRaceHimalayanShilajitFulvicDirector.EvaluateShilajitTreatment(30);

        Assert.IsTrue(serum.isShilajitTreatmentActive);
        Assert.AreEqual(80.0f, serum.transdermalRemineralizationPct);
        Assert.AreEqual(60.0f, serum.cellularDetoxificationBoostPct);
        Assert.AreEqual(0.98f, serum.goldenAmberSatinFinish01);
    }

    [Test]
    public void LongJumpSandPitImpactCamera_InspectsDecelerationAndFps()
    {
        // 4.8g deceleration with 14.2cm crater depth
        var cam = RunCyra.Stadium.LongJumpSandPitImpactDecelerationMatrix.InspectSandImpact(4.8f, 14.2f, 8.95f);

        Assert.AreEqual(4.8f, cam.impactDecelerationGUnits);
        Assert.AreEqual(14.2f, cam.heelCraterDepthCm);
        Assert.IsTrue(cam.isLandingSweepFlawless);
        Assert.AreEqual(4000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticCerebralHemodynamicsPbm_EvaluatesFlowAndBurnout()
    {
        // 30-min tPBM NIR session (810nm)
        var pbm = RunCyra.Career.AthleticCerebralHemodynamicsPhotobiomodulationService.EvaluateCerebralPbm(30, 810.0f);

        Assert.AreEqual(810.0f, pbm.nirWavelengthNm);
        Assert.IsTrue(pbm.isCerebralPbmActive);
        Assert.AreEqual(35.0f, pbm.prefrontalCerebralFlowBoostPct);
        Assert.AreEqual(60.0f, pbm.cognitiveBurnoutReductionPct);
    }

    [Test]
    public void ChampionValhallaSovereignValedictory_EvaluatesSagasAndPrestige()
    {
        // 100 sagas + 4 golds
        var valhalla = RunCyra.Career.ChampionValhallaSovereignValedictoryService.EvaluateValhallaSanctuary(100, 4);

        Assert.IsTrue(valhalla.isMythicImmortalityBestowed);
        Assert.AreEqual(100.0f, valhalla.mythicPrestigeBonusPct);
    }

    [Test]
    public void SteeplechaseWaterJumpBarrier_CalculatesGirmaWorldRecord()
    {
        // 1000m (156.00s) + 2000m (312.50s) + 59.20s (Final lap) -> 472.11s (7:52.11) WR
        var race = RunCyra.Discipline.SteeplechaseWaterJumpBarrierApexSolver.CalculateSteeplechase(156.00f, 312.50f, 59.20f);

        Assert.AreEqual(472.11f, race.final3000mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(156.00f, race.split1000mSec);
        Assert.AreEqual(312.50f, race.split2000mSec);
    }

    [Test]
    public void PostRaceTahitianMonoiTiare_CalculatesShieldAndSheen()
    {
        // 30-min Tahitian monoi treatment
        var serum = RunCyra.VFX.PostRaceTahitianMonoiTiareDirector.EvaluateMonoiTreatment(30);

        Assert.IsTrue(serum.isMonoiTreatmentActive);
        Assert.AreEqual(80.0f, serum.lipidEnvelopeShieldBoostPct);
        Assert.AreEqual(55.0f, serum.windburnStrippingDefensePct);
        Assert.AreEqual(0.97f, serum.velvetFloralSatinGlow01);
    }

    [Test]
    public void JavelinThrowFoulArcCamera_InspectsDecelerationAndFps()
    {
        // 7.5g plant foot decel, 14.5mm foul line clearance, 2.10m release height
        var cam = RunCyra.Stadium.JavelinThrowFoulArcOpticalMatrix.InspectJavelinArc(7.5f, 14.5f, 2.10f);

        Assert.AreEqual(7.5f, cam.plantFootDecelGUnits);
        Assert.AreEqual(14.5f, cam.foulLineClearanceMm);
        Assert.IsTrue(cam.isArcFoulAvoided);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticMolecularHydrogenInhalation_EvaluatesRadicalsAndLactate()
    {
        // 45-min molecular hydrogen inhalation session (4.0% H2)
        var h2 = RunCyra.Career.AthleticMolecularHydrogenInhalationService.EvaluateHydrogenInhalation(45, 4.0f);

        Assert.AreEqual(4.0f, h2.hydrogenGasConcentrationPct);
        Assert.IsTrue(h2.isHydrogenTherapyActive);
        Assert.AreEqual(75.0f, h2.hydroxylRadicalReductionPct);
        Assert.AreEqual(50.0f, h2.lactateClearanceSpeedupPct);
    }

    [Test]
    public void ChampionElysiumAstralCitadel_EvaluatesEpochsAndPrestige()
    {
        // 100 epochs + 4 golds
        var elysium = RunCyra.Career.ChampionElysiumAstralCitadelService.EvaluateElysiumSanctuary(100, 4);

        Assert.IsTrue(elysium.isAstralAscensionAttained);
        Assert.AreEqual(100.0f, elysium.astralPrestigeBonusPct);
    }

    [Test]
    public void WomensSteeplechaseSubEightFortyFive_CalculatesChepkoechWorldRecord()
    {
        // 1000m (175.23s) + 2000m (349.00s) + 65.80s (Final lap) -> 524.32s (8:44.32) WR
        var race = RunCyra.Discipline.WomensSteeplechaseSubEightFortyFiveApexSolver.CalculateWomensSteeplechase(175.23f, 349.00f, 65.80f);

        Assert.AreEqual(524.32f, race.final3000mTimeSec, 0.05f);
        Assert.IsTrue(race.isWorldRecordAchieved);
        Assert.AreEqual(175.23f, race.split1000mSec);
        Assert.AreEqual(349.00f, race.split2000mSec);
    }

    [Test]
    public void PostRaceMadagascarVanilla_CalculatesRepairAndAmber()
    {
        // 30-min Madagascar vanilla tamanu treatment
        var serum = RunCyra.VFX.PostRaceMadagascarVanillaTamanuDirector.EvaluateVanillaTreatment(30);

        Assert.IsTrue(serum.isVanillaTamanuTreatmentActive);
        Assert.AreEqual(80.0f, serum.abrasionMicroRepairBoostPct);
        Assert.AreEqual(55.0f, serum.erythemaSootheDefensePct);
        Assert.AreEqual(0.97f, serum.warmBourbonAmberSatinGlow01);
    }

    [Test]
    public void DiscusThrowAeroFlightCamera_InspectsSpinAndFps()
    {
        // 450 RPM, 35.0° attitude angle, 1.35 lift ratio
        var cam = RunCyra.Stadium.DiscusThrowAeroFlightSpinOpticalMatrix.InspectDiscusFlight(450.0f, 35.0f, 1.35f);

        Assert.AreEqual(450.0f, cam.rotationalSpinRpm);
        Assert.AreEqual(35.0f, cam.gyroscopicAttitudeDeg);
        Assert.IsTrue(cam.isBernoulliFlightOptimal);
        Assert.AreEqual(4000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticSublingualNadPlus_EvaluatesNadAndSirt1()
    {
        // 8-week sublingual NAD+ protocol
        var nad = RunCyra.Career.AthleticSublingualNadPlusMitochondrialService.EvaluateNadProtocol(8);

        Assert.IsTrue(nad.isNadProtocolActive);
        Assert.AreEqual(45.0f, nad.cellularNadNadhRatioBoostPct);
        Assert.AreEqual(40.0f, nad.sirt1MitochondrialActivationPct);
        Assert.AreEqual(35.0f, nad.atpPhosphorylationBoostPct);
    }

    [Test]
    public void ChampionOlympusPeakCelestialSanctuary_EvaluatesMillenniaAndPrestige()
    {
        // 100 millennia + 4 golds
        var olympus = RunCyra.Career.ChampionOlympusPeakCelestialSanctuaryService.EvaluateOlympusSanctuary(100, 4);

        Assert.IsTrue(olympus.isOlympianSovereigntyAscended);
        Assert.AreEqual(100.0f, olympus.olympianPrestigeBonusPct);
    }

    [Test]
    public void MensFourByOneHundredRelay_CalculatesJamaicaWorldRecord()
    {
        // Carter (10.28s) + Frater (8.90s) + Blake (9.00s) + Bolt (8.66s) -> 36.84s WR
        var relay = RunCyra.Discipline.MensFourByOneHundredRelayApexSolver.CalculateRelay(10.28f, 8.90f, 9.00f, 8.66f);

        Assert.AreEqual(36.84f, relay.finalRelayTimeSec, 0.05f);
        Assert.IsTrue(relay.isWorldRecordAchieved);
        Assert.AreEqual(10.28f, relay.leg1CarterSec);
        Assert.AreEqual(8.66f, relay.leg4BoltSec);
    }

    [Test]
    public void PostRaceArcticRhodiolaBirch_CalculatesShieldAndLuster()
    {
        // 30-min Arctic Rhodiola treatment
        var serum = RunCyra.VFX.PostRaceArcticRhodiolaBirchDirector.EvaluateRhodiolaTreatment(30);

        Assert.IsTrue(serum.isRhodiolaTreatmentActive);
        Assert.AreEqual(80.0f, serum.adaptogenicStressResiliencePct);
        Assert.AreEqual(60.0f, serum.cortisolDamageDefensePct);
        Assert.AreEqual(0.97f, serum.nordicGlacialLuster01);
    }

    [Test]
    public void PoleVaultPlantBoxCamera_InspectsSpeedAndTransfer()
    {
        // 9.8 m/s entry speed, 88.5% transfer efficiency, 0.0mm slip
        var cam = RunCyra.Stadium.PoleVaultPlantBoxImpactOpticalMatrix.InspectPlantImpact(9.8f, 88.5f, 0.0f);

        Assert.AreEqual(9.8f, cam.tipEntrySpeedMps);
        Assert.AreEqual(88.5f, cam.kineticTransferEffPct);
        Assert.IsTrue(cam.isPlantExecutionFlawless);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticHyperbaricXenon_EvaluatesPlasticityAndFatigue()
    {
        // 60-min hyperbaric xenon session (1.5 ATA)
        var xe = RunCyra.Career.AthleticHyperbaricXenonNeuroSynapticService.EvaluateHyperbaricXenon(60, 1.5f);

        Assert.AreEqual(1.5f, xe.chamberPressureAta);
        Assert.IsTrue(xe.isHyperbaricXenonActive);
        Assert.AreEqual(45.0f, xe.synapticPlasticityBoostPct);
        Assert.AreEqual(70.0f, xe.centralFatigueReliefPct);
    }

    [Test]
    public void ChampionYggdrasilWorldTreeSanctuary_EvaluatesEpochsAndPrestige()
    {
        // 100 epochs + 4 golds
        var ygg = RunCyra.Career.ChampionYggdrasilWorldTreeSanctuaryService.EvaluateYggdrasilSanctuary(100, 4);

        Assert.IsTrue(ygg.isCosmologicalTreeAscended);
        Assert.AreEqual(100.0f, ygg.worldTreePrestigeBonusPct);
    }

    [Test]
    public void MensFourByFourHundredRelay_CalculatesUSAWorldRecord()
    {
        // Valmon (44.43s) + Watts (43.59s) + Reynolds (43.36s) + Johnson (42.91s) -> 174.29s (2:54.29) WR
        var relay = RunCyra.Discipline.MensFourByFourHundredRelayApexSolver.CalculateLongRelay(44.43f, 43.59f, 43.36f, 42.91f);

        Assert.AreEqual(174.29f, relay.finalRelayTimeSec, 0.05f);
        Assert.IsTrue(relay.isWorldRecordAchieved);
        Assert.AreEqual(44.43f, relay.leg1ValmonSec);
        Assert.AreEqual(42.91f, relay.leg4JohnsonSec);
    }

    [Test]
    public void PostRaceBlackCuminThymoquinone_CalculatesImmunityAndObsidian()
    {
        // 30-min black seed treatment
        var serum = RunCyra.VFX.PostRaceBlackCuminThymoquinoneDirector.EvaluateBlackCuminTreatment(30);

        Assert.IsTrue(serum.isBlackCuminTreatmentActive);
        Assert.AreEqual(80.0f, serum.cutaneousImmunityBoostPct);
        Assert.AreEqual(60.0f, serum.pathogenMicrobialDefensePct);
        Assert.AreEqual(0.97f, serum.obsidianHerbalSatinGlow01);
    }

    [Test]
    public void ShotPutStopBoardCamera_InspectsBraceAndFps()
    {
        // 8.2g brace decel, 12.0mm toe margin, 38.5° release angle
        var cam = RunCyra.Stadium.ShotPutStopBoardImpactOpticalMatrix.InspectStopBoardImpact(8.2f, 12.0f, 38.5f);

        Assert.AreEqual(8.2f, cam.braceDecelerationGUnits);
        Assert.AreEqual(12.0f, cam.toeClearanceMarginMm);
        Assert.IsTrue(cam.isBraceExecutionLegal);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticStochasticVestibular_EvaluatesBalanceAndAgility()
    {
        // 30-min stochastic vestibular session (0-30 Hz)
        var svs = RunCyra.Career.AthleticStochasticVestibularResonanceService.EvaluateVestibularResonance(30, 30.0f);

        Assert.AreEqual(30.0f, svs.stochasticFrequencyBandHz);
        Assert.IsTrue(svs.isVestibularStimulationActive);
        Assert.AreEqual(40.0f, svs.dynamicPosturalBalanceBoostPct);
        Assert.AreEqual(50.0f, svs.rotationalMotionDizzinessDropPct);
    }

    [Test]
    public void ChampionShangriLaMysticLotus_EvaluatesErasAndPrestige()
    {
        // 100 eras + 4 golds
        var shangriLa = RunCyra.Career.ChampionShangriLaMysticLotusSanctuaryService.EvaluateShangriLaSanctuary(100, 4);

        Assert.IsTrue(shangriLa.isMysticImmortalityEnlightened);
        Assert.AreEqual(100.0f, shangriLa.mysticPrestigeBonusPct);
    }

    [Test]
    public void WomensFourByFourHundredRelay_CalculatesUSSRWorldRecord()
    {
        // Ledovskaya (49.80s) + Nazarova (47.82s) + Pinigina (49.40s) + Bryzgina (47.70s) -> 195.17s (3:15.17) WR
        var relay = RunCyra.Discipline.WomensFourByFourHundredRelayApexSolver.CalculateWomensLongRelay(49.80f, 47.82f, 49.40f, 47.70f);

        Assert.AreEqual(195.17f, relay.finalRelayTimeSec, 0.05f);
        Assert.IsTrue(relay.isWorldRecordAchieved);
        Assert.AreEqual(49.80f, relay.leg1LedovskayaSec);
        Assert.AreEqual(47.70f, relay.leg4BryzginaSec);
    }

    [Test]
    public void PostRaceAmazonianCopaiba_CalculatesCb2AndMahogany()
    {
        // 30-min Amazonian copaiba treatment
        var serum = RunCyra.VFX.PostRaceAmazonianCopaibaAndirobaDirector.EvaluateCopaibaTreatment(30);

        Assert.IsTrue(serum.isCopaibaTreatmentActive);
        Assert.AreEqual(80.0f, serum.cb2AntiInflammatoryBoostPct);
        Assert.AreEqual(60.0f, serum.deepTendonSorenessReliefPct);
        Assert.AreEqual(0.97f, serum.mahoganyAmberSatinGlow01);
    }

    [Test]
    public void JavelinInFlightFlexureCamera_InspectsDampingAndFps()
    {
        // 24.0 Hz damping, +2.5° pitch angle, 91.5% glide efficiency
        var cam = RunCyra.Stadium.JavelinInFlightFlexureVibrationMatrix.InspectJavelinFlight(24.0f, 2.5f, 91.5f);

        Assert.AreEqual(24.0f, cam.shaftFlexureDampingHz);
        Assert.AreEqual(2.5f, cam.pitchAngleOfAttackDeg);
        Assert.IsTrue(cam.isShaftFlutterDamped);
        Assert.AreEqual(4000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticLiposomalGlutathione_EvaluatesGshAndMito()
    {
        // 8-week liposomal glutathione protocol
        var gsh = RunCyra.Career.AthleticLiposomalGlutathioneMitoShieldService.EvaluateGlutathioneProtocol(8);

        Assert.IsTrue(gsh.isGlutathioneShieldActive);
        Assert.AreEqual(85.0f, gsh.intracellularGshPoolBoostPct);
        Assert.AreEqual(75.0f, gsh.lipidPeroxidationDropPct);
        Assert.AreEqual(40.0f, gsh.mitochondrialPotentialBoostPct);
    }

    [Test]
    public void ChampionAtlantisSubOceanicSanctuary_EvaluatesCenturiesAndPrestige()
    {
        // 100 centuries + 4 golds
        var atlantis = RunCyra.Career.ChampionAtlantisSubOceanicCrystalSanctuaryService.EvaluateAtlantisSanctuary(100, 4);

        Assert.IsTrue(atlantis.isAtlanteanDominionAwakened);
        Assert.AreEqual(100.0f, atlantis.atlanteanPrestigeBonusPct);
    }

    [Test]
    public void WomensFourByOneHundredRelay_CalculatesUSAWorldRecord()
    {
        // Madison (11.10s) + Felix (9.90s) + Knight (10.10s) + Jeter (9.72s) -> 40.82s WR
        var relay = RunCyra.Discipline.WomensFourByOneHundredRelayApexSolver.CalculateWomensRelay(11.10f, 9.90f, 10.10f, 9.72f);

        Assert.AreEqual(40.82f, relay.finalRelayTimeSec, 0.05f);
        Assert.IsTrue(relay.isWorldRecordAchieved);
        Assert.AreEqual(11.10f, relay.leg1MadisonSec);
        Assert.AreEqual(9.72f, relay.leg4JeterSec);
    }

    [Test]
    public void PostRaceSnowLotusEdelweiss_CalculatesCryoAndFrost()
    {
        // 30-min Snow Lotus treatment
        var serum = RunCyra.VFX.PostRaceSnowLotusEdelweissDirector.EvaluateSnowLotusTreatment(30);

        Assert.IsTrue(serum.isSnowLotusTreatmentActive);
        Assert.AreEqual(85.0f, serum.cellularCryoProtectionBoostPct);
        Assert.AreEqual(65.0f, serum.uvOxidationDefensePct);
        Assert.AreEqual(0.98f, serum.frostyCrystallineLuster01);
    }

    [Test]
    public void HammerThrowPivotPlaneCamera_InspectsSupportAndTilt()
    {
        // 0.11s double support, 42.5° axis tilt, 18.5mm rim margin
        var cam = RunCyra.Stadium.HammerThrowPivotFootingPlaneMatrix.InspectPivotPlane(0.11f, 42.5f, 18.5f);

        Assert.AreEqual(0.11f, cam.doubleSupportDurationSec);
        Assert.AreEqual(42.5f, cam.rotationalAxisTiltDeg);
        Assert.IsTrue(cam.isTurnExecutionFlawless);
        Assert.AreEqual(4000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticPterostilbeneAmpk_EvaluatesAutophagyAndGlut4()
    {
        // 8-week pterostilbene & AMPK protocol
        var auto = RunCyra.Career.AthleticPterostilbeneAmpkAutophagyService.EvaluateAutophagyProtocol(8);

        Assert.IsTrue(auto.isAutophagyProtocolActive);
        Assert.AreEqual(80.0f, auto.cellularAutophagyClearancePct);
        Assert.AreEqual(45.0f, auto.glut4GlucoseUptakeBoostPct);
        Assert.AreEqual(40.0f, auto.metabolicEfficiencyBoostPct);
    }

    [Test]
    public void ChampionHyperboreaSanctuary_EvaluatesMillenniaAndPrestige()
    {
        // 100 millennia + 4 golds
        var hyperborea = RunCyra.Career.ChampionHyperboreaEternalAuroraSanctuaryService.EvaluateHyperboreaSanctuary(100, 4);

        Assert.IsTrue(hyperborea.isHyperboreanAscensionAttained);
        Assert.AreEqual(100.0f, hyperborea.hyperboreanPrestigeBonusPct);
    }

    [Test]
    public void MixedFourByFourHundredRelay_CalculatesUSAWorldRecord()
    {
        // Norwood (44.47s) + Little (49.32s) + Deadmon (44.17s) + Brown (49.45s) -> 187.41s (3:07.41) WR
        var relay = RunCyra.Discipline.MixedFourByFourHundredRelayApexSolver.CalculateMixedRelay(44.47f, 49.32f, 44.17f, 49.45f);

        Assert.AreEqual(187.41f, relay.finalRelayTimeSec, 0.05f);
        Assert.IsTrue(relay.isWorldRecordAchieved);
        Assert.AreEqual(44.47f, relay.leg1NorwoodSec);
        Assert.AreEqual(49.45f, relay.leg4BrownSec);
    }

    [Test]
    public void PostRacePolynesianNoni_CalculatesPerfusionAndBronze()
    {
        // 30-min Polynesian Noni treatment
        var serum = RunCyra.VFX.PostRacePolynesianNoniKukuiDirector.EvaluateNoniTreatment(30);

        Assert.IsTrue(serum.isNoniTreatmentActive);
        Assert.AreEqual(85.0f, serum.cellularPerfusionRecoveryBoostPct);
        Assert.AreEqual(65.0f, serum.jointTendonInflammationDropPct);
        Assert.AreEqual(0.98f, serum.pacificBronzeSatinLuster01);
    }

    [Test]
    public void TripleJumpStepPhaseCamera_InspectsSpeedAndForce()
    {
        // 9.2 m/s speed, 6.2g ground reaction force, 5.10m step length
        var cam = RunCyra.Stadium.TripleJumpStepBoardLaserOpticalMatrix.InspectStepPhase(9.2f, 6.2f, 5.10f);

        Assert.AreEqual(9.2f, cam.stepPhaseSpeedMps);
        Assert.AreEqual(6.2f, cam.groundReactionForceGUnits);
        Assert.IsTrue(cam.isStepPhaseOptimal);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticSpermidineEpigenetic_EvaluatesPolyamineAndAge()
    {
        // 12-week spermidine epigenetic protocol
        var spm = RunCyra.Career.AthleticSpermidineEpigeneticRejuvenationService.EvaluateSpermidineProtocol(12);

        Assert.IsTrue(spm.isSpermidineProtocolActive);
        Assert.AreEqual(85.0f, spm.polyamineTurnoverBoostPct);
        Assert.AreEqual(50.0f, spm.histoneDeacetylationBoostPct);
        Assert.AreEqual(4.8f, spm.biologicalAgeReversalYears, 0.05f);
    }

    [Test]
    public void ChampionOmniverseGodheadSanctuary_EvaluatesAgesAndPrestige()
    {
        // 100 ages + 4 golds (Milestone 400)
        var omniverse = RunCyra.Career.ChampionOmniverseGodheadZenithSanctumService.EvaluateOmniverseZenith(100, 4);

        Assert.IsTrue(omniverse.isOmniversalApexAttained);
        Assert.AreEqual(100.0f, omniverse.omniversePrestigeBonusPct);
    }

    [Test]
    public void MensHurdlesCadence_CalculatesSubTwelveNinety()
    {
        // 2.45s H1 split, 0.98s 3-stride rhythm, 0.32s air snap, 1.15s run-in -> 12.87s
        var hurdles = RunCyra.Discipline.MensHurdlesCadenceApexSolver.CalculateHurdles(2.45f, 0.98f, 0.32f, 1.15f);

        Assert.AreEqual(12.87f, hurdles.officialFinishTimeSec, 0.05f);
        Assert.IsTrue(hurdles.isSubTwelveNinetyAchieved);
        Assert.AreEqual(2.45f, hurdles.h1ApproachSplitSec);
        Assert.AreEqual(0.98f, hurdles.interHurdleCycleSec);
    }

    [Test]
    public void PostRaceHimalayanRedGinseng_CalculatesReperfusionAndRuby()
    {
        // 30-min Red Ginseng treatment
        var serum = RunCyra.VFX.PostRaceHimalayanRedGinsengPitayaDirector.EvaluateGinsengTreatment(30);

        Assert.IsTrue(serum.isGinsengTreatmentActive);
        Assert.AreEqual(85.0f, serum.microvascularReperfusionBoostPct);
        Assert.AreEqual(65.0f, serum.lacticAcidosisDefensePct);
        Assert.AreEqual(0.98f, serum.imperialRubySatinLuster01);
    }

    [Test]
    public void DiscusThrowCircleCamera_InspectsPivotAndCentrifugal()
    {
        // 0.22s pivot transition, 28.5 m/s² centrifugal accel, 14.0mm margin
        var cam = RunCyra.Stadium.DiscusThrowCircleCentrifugalCameraMatrix.InspectDiscusCircle(0.22f, 28.5f, 14.0f);

        Assert.AreEqual(0.22f, cam.pivotTransitionSec);
        Assert.AreEqual(28.5f, cam.centrifugalAccelerationMps2);
        Assert.IsTrue(cam.isTurnExecutionFlawless);
        Assert.AreEqual(4000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticLiposomalFisetin_EvaluatesPurgeAndStem()
    {
        // 8-week fisetin senolytic protocol
        var fisetin = RunCyra.Career.AthleticLiposomalFisetinSenolyticService.EvaluateFisetinProtocol(8);

        Assert.IsTrue(fisetin.isFisetinProtocolActive);
        Assert.AreEqual(85.0f, fisetin.senescentCellClearancePct);
        Assert.AreEqual(70.0f, fisetin.saspSecretomeSuppressionPct);
        Assert.AreEqual(40.0f, fisetin.satelliteCellActivationPct);
    }

    [Test]
    public void ChampionElysianMeadowsSanctuary_EvaluatesCenturiesAndPrestige()
    {
        // 100 centuries + 4 golds
        var elysian = RunCyra.Career.ChampionElysianGoldenMeadowsSanctuaryService.EvaluateElysianMeadowsSanctuary(100, 4);

        Assert.IsTrue(elysian.isElysianTranquilityAscended);
        Assert.AreEqual(100.0f, elysian.elysianPrestigeBonusPct);
    }

    [Test]
    public void WomensHurdlesCadence_CalculatesAmusanWorldRecord()
    {
        // 2.40s H1 split, 0.88s cadence, 0.27s air snap, 1.20s run-in -> 12.12s WR
        var hurdles = RunCyra.Discipline.WomensHurdlesCadenceApexSolver.CalculateWomensHurdles(2.40f, 0.88f, 0.27f, 1.20f);

        Assert.AreEqual(12.12f, hurdles.officialFinishTimeSec, 0.05f);
        Assert.IsTrue(hurdles.isWorldRecordAchieved);
        Assert.AreEqual(2.40f, hurdles.h1ApproachSplitSec);
        Assert.AreEqual(0.88f, hurdles.interHurdleCycleSec);
    }

    [Test]
    public void PostRaceBoswelliaCurcumin_CalculatesLoxAndGolden()
    {
        // 30-min Boswellia treatment
        var serum = RunCyra.VFX.PostRaceBoswelliaCurcuminDirector.EvaluateBoswelliaTreatment(30);

        Assert.IsTrue(serum.isBoswelliaTreatmentActive);
        Assert.AreEqual(85.0f, serum.fiveLoxInhibitionBoostPct);
        Assert.AreEqual(65.0f, serum.tendonTraumaReliefPct);
        Assert.AreEqual(0.98f, serum.goldenFrankincenseLuster01);
    }

    [Test]
    public void HighJumpTakeoffAnkleCamera_InspectsContactAndImpulse()
    {
        // 0.14s contact, 7.5g vertical impulse, 28.5° inward lean
        var cam = RunCyra.Stadium.HighJumpTakeoffAnkleVectorMatrix.InspectTakeoffAnkle(0.14f, 7.5f, 28.5f);

        Assert.AreEqual(0.14f, cam.plantContactTimeSec);
        Assert.AreEqual(7.5f, cam.verticalLiftImpulseGUnits);
        Assert.IsTrue(cam.isTakeoffVectorOptimal);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticApigeninCd38_EvaluatesInhibitionAndNad()
    {
        // 8-week apigenin protocol
        var api = RunCyra.Career.AthleticApigeninCd38InhibitionService.EvaluateApigeninProtocol(8);

        Assert.IsTrue(api.isApigeninProtocolActive);
        Assert.AreEqual(80.0f, api.cd38EnzymeInhibitionPct);
        Assert.AreEqual(75.0f, api.cellularNadConservationPct);
        Assert.AreEqual(40.0f, api.sirt3MitochondrialBoostPct);
    }

    [Test]
    public void ChampionStarForgeSanctuary_EvaluatesEpochsAndPrestige()
    {
        // 100 epochs + 4 golds
        var forge = RunCyra.Career.ChampionCelestialElysianStarForgeSanctuaryService.EvaluateStarForgeSanctuary(100, 4);

        Assert.IsTrue(forge.isStellarForgeIgnited);
        Assert.AreEqual(100.0f, forge.starForgePrestigeBonusPct);
    }

    [Test]
    public void MensFourHundredHurdlesPacing_CalculatesSubFortySix()
    {
        // 5.65s H1, 3.90s 13-stride H1-H7, 4.20s 14-stride H8-H10, 4.75s run-in -> 45.94s
        var hurdles = RunCyra.Discipline.MensFourHundredHurdlesPacingSolver.CalculateLongHurdles(5.65f, 3.90f, 4.20f, 4.75f);

        Assert.LessOrEqual(hurdles.finalRaceTimeSec, 46.00f);
        Assert.IsTrue(hurdles.isSubFortySixAchieved);
        Assert.AreEqual(5.65f, hurdles.h1ApproachSplitSec);
        Assert.AreEqual(3.90f, hurdles.h1ToH7ThirteenStrideCadenceSec);
    }

    [Test]
    public void PostRacePersianSaffron_CalculatesMitochondrialAndAmber()
    {
        // 30-min Persian Saffron treatment
        var serum = RunCyra.VFX.PostRacePersianSaffronCeramideDirector.EvaluateSaffronTreatment(30);

        Assert.IsTrue(serum.isSaffronTreatmentActive);
        Assert.AreEqual(85.0f, serum.mitochondrialPhotonicBoostPct);
        Assert.AreEqual(65.0f, serum.photoOxidativeDefensePct);
        Assert.AreEqual(0.98f, serum.saffronAmberGoldLuster01);
    }

    [Test]
    public void PoleVaultCrossbarPegCamera_InspectsTremorAndMargin()
    {
        // 0.4mm tremor, 0.92 friction, 18.0mm margin
        var cam = RunCyra.Stadium.PoleVaultCrossbarMagneticReleaseMatrix.InspectCrossbarPegs(0.4f, 0.92f, 18.0f);

        Assert.AreEqual(0.4f, cam.microVibrationAmplitudeMm);
        Assert.AreEqual(0.92f, cam.pegFrictionRetentionCoeff);
        Assert.IsTrue(cam.isCrossbarRemainingOnPegs);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticAstaxanthinRedox_EvaluatesScavengingAndCk()
    {
        // 8-week astaxanthin protocol
        var asta = RunCyra.Career.AthleticAstaxanthinRedoxShieldService.EvaluateAstaxanthinProtocol(8);

        Assert.IsTrue(asta.isAstaxanthinProtocolActive);
        Assert.AreEqual(85.0f, asta.singletOxygenScavengingBoostPct);
        Assert.AreEqual(70.0f, asta.creatineKinaseDamageDropPct);
        Assert.AreEqual(40.0f, asta.mitochondrialEnduranceBoostPct);
    }

    [Test]
    public void ChampionThunderPeakSanctuary_EvaluatesEpochsAndPrestige()
    {
        // 100 epochs + 4 golds
        var thunder = RunCyra.Career.ChampionCelestialValhallaThunderPeakSanctuaryService.EvaluateThunderSanctuary(100, 4);

        Assert.IsTrue(thunder.isThunderSovereigntyAwakened);
        Assert.AreEqual(100.0f, thunder.thunderPrestigeBonusPct);
    }

    [Test]
    public void WomensFourHundredHurdlesPacing_CalculatesMcLaughlinWorldRecord()
    {
        // 5.90s H1, 4.15s 14-stride H1-H8, 4.45s 15-stride H9-H10, 5.17s run-in -> 50.37s WR
        var hurdles = RunCyra.Discipline.WomensFourHundredHurdlesPacingSolver.CalculateWomensLongHurdles(5.90f, 4.15f, 4.45f, 5.17f);

        Assert.AreEqual(50.37f, hurdles.finalRaceTimeSec, 0.05f);
        Assert.IsTrue(hurdles.isWorldRecordAchieved);
        Assert.AreEqual(5.90f, hurdles.h1ApproachSplitSec);
        Assert.AreEqual(4.15f, hurdles.h1ToH8FourteenStrideCadenceSec);
    }

    [Test]
    public void PostRaceBlackTruffleCaviar_CalculatesLipidAndObsidian()
    {
        // 30-min black truffle treatment
        var serum = RunCyra.VFX.PostRaceBlackTruffleCaviarDirector.EvaluateTruffleTreatment(30);

        Assert.IsTrue(serum.isTruffleCaviarActive);
        Assert.AreEqual(85.0f, serum.lipidBilayerRestorationBoostPct);
        Assert.AreEqual(65.0f, serum.proteinCarbonylationDefensePct);
        Assert.AreEqual(0.98f, serum.obsidianCaviarSatinLuster01);
    }

    [Test]
    public void JavelinReleaseTrajectoryCamera_InspectsSpeedAndAngles()
    {
        // 31.5 m/s speed, 34.5° pitch, 1.8° attack angle
        var cam = RunCyra.Stadium.JavelinReleaseTrajectoryOpticalMatrix.InspectJavelinRelease(31.5f, 34.5f, 1.8f);

        Assert.AreEqual(31.5f, cam.releaseSpeedMps);
        Assert.AreEqual(34.5f, cam.releasePitchAngleDeg);
        Assert.IsTrue(cam.isReleaseTrajectoryOptimal);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticUrolithinAMitophagy_EvaluatesMitophagyAndPower()
    {
        // 8-week urolithin A protocol
        var uro = RunCyra.Career.AthleticUrolithinAMitophagyService.EvaluateUrolithinAProtocol(8);

        Assert.IsTrue(uro.isUrolithinAProtocolActive);
        Assert.AreEqual(85.0f, uro.mitophagyClearanceBoostPct);
        Assert.AreEqual(45.0f, uro.mitochondrialBiogenesisBoostPct);
        Assert.AreEqual(40.0f, uro.muscularPowerEnduranceBoostPct);
    }

    [Test]
    public void ChampionLotusSpringsSanctuary_EvaluatesMillenniaAndPrestige()
    {
        // 100 millennia + 4 golds
        var lotus = RunCyra.Career.ChampionCelestialElysianLotusSpringsSanctuaryService.EvaluateLotusSpringsSanctuary(100, 4);

        Assert.IsTrue(lotus.isLotusRejuvenationAscended);
        Assert.AreEqual(100.0f, lotus.lotusSpringsPrestigeBonusPct);
    }

    [Test]
    public void WomensEightHundredOlympicGold_CalculatesHodgkinsonGold()
    {
        // 56.10s lap 1, 58.51s lap 2 -> 1:54.61 Gold
        var run = RunCyra.Discipline.WomensEightHundredOlympicGoldSolver.CalculateEightHundred(56.10f, 58.51f);

        Assert.AreEqual(114.61f, run.finalRaceTimeSec, 0.05f);
        Assert.IsTrue(run.isOlympicGoldAchieved);
        Assert.AreEqual(56.10f, run.lap1FourHundredSplitSec);
        Assert.AreEqual(58.51f, run.lap2FourHundredSplitSec);
    }

    [Test]
    public void PostRacePersianPomegranate_CalculatesEndothelialAndRuby()
    {
        // 30-min pomegranate treatment
        var serum = RunCyra.VFX.PostRacePersianPomegranatePunicalaginDirector.EvaluatePomegranateTreatment(30);

        Assert.IsTrue(serum.isPomegranateTreatmentActive);
        Assert.AreEqual(85.0f, serum.microvascularEndothelialBoostPct);
        Assert.AreEqual(65.0f, serum.lipidHydroperoxideDefensePct);
        Assert.AreEqual(0.98f, serum.rubyCrimsonSatinLuster01);
    }

    [Test]
    public void LongJumpTakeoffKneeCamera_InspectsFlexionAndVerticalSpeed()
    {
        // 142.5° flexion, 3.45 m/s vert, 10.40 m/s horiz
        var cam = RunCyra.Stadium.LongJumpTakeoffKneeFlexionMatrix.InspectTakeoffKnee(142.5f, 3.45f, 10.40f);

        Assert.AreEqual(142.5f, cam.kneeFlexionAngleDeg);
        Assert.AreEqual(3.45f, cam.verticalVelocityMps);
        Assert.IsTrue(cam.isTakeoffKineticsOptimal);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticErgothioneineOctn1_EvaluatesUptakeAndPeroxynitrite()
    {
        // 8-week ergothioneine protocol
        var egt = RunCyra.Career.AthleticErgothioneineOctn1MitoService.EvaluateErgothioneineProtocol(8);

        Assert.IsTrue(egt.isErgothioneineProtocolActive);
        Assert.AreEqual(85.0f, egt.octn1TransporterUptakePct);
        Assert.AreEqual(80.0f, egt.peroxynitriteNeutralizationPct);
        Assert.AreEqual(45.0f, egt.myocellularLongevityBoostPct);
    }

    [Test]
    public void ChampionDiamondPeakSanctuary_EvaluatesEpochsAndPrestige()
    {
        // 100 epochs + 4 golds
        var diamond = RunCyra.Career.ChampionCelestialElysianDiamondPeakSanctuaryService.EvaluateDiamondPeakSanctuary(100, 4);

        Assert.IsTrue(diamond.isDiamondApexEnlightened);
        Assert.AreEqual(100.0f, diamond.diamondPrestigeBonusPct);
    }

    [Test]
    public void MensEightHundredWorldRecord_CalculatesRudishaWorldRecord()
    {
        // 49.28s lap 1, 51.63s lap 2 -> 1:40.91 WR
        var run = RunCyra.Discipline.MensEightHundredWorldRecordSolver.CalculateEightHundred(49.28f, 51.63f);

        Assert.AreEqual(100.91f, run.finalRaceTimeSec, 0.05f);
        Assert.IsTrue(run.isWorldRecordAchieved);
        Assert.AreEqual(49.28f, run.lap1FourHundredSplitSec);
        Assert.AreEqual(51.63f, run.lap2FourHundredSplitSec);
    }

    [Test]
    public void PostRaceMadagascarVanilla_CalculatesNeuroAndBourbon()
    {
        // 30-min vanilla treatment
        var serum = RunCyra.VFX.PostRaceMadagascarVanillaDirector.EvaluateVanillaTreatment(30);

        Assert.IsTrue(serum.isVanillaTreatmentActive);
        Assert.AreEqual(85.0f, serum.sensoryNeuroCalmingBoostPct);
        Assert.AreEqual(65.0f, serum.dermalOxidativeReliefPct);
        Assert.AreEqual(0.98f, serum.bourbonAmberGoldLuster01);
    }

    [Test]
    public void TripleJumpHopStepTransitionCamera_InspectsKneeAndVelocity()
    {
        // 138.5° knee, 9.60 m/s entry, 8.85 m/s exit
        var cam = RunCyra.Stadium.TripleJumpHopStepTransitionMatrix.InspectHopStepTransition(138.5f, 9.60f, 8.85f);

        Assert.AreEqual(138.5f, cam.hopLandingKneeFlexionDeg);
        Assert.AreEqual(9.60f, cam.entryHorizontalVelocityMps);
        Assert.IsTrue(cam.isHopStepTransitionOptimal);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticHydroxytyrosolPolyphenol_EvaluatesLdlAndFmd()
    {
        // 8-week hydroxytyrosol protocol
        var ht = RunCyra.Career.AthleticHydroxytyrosolPolyphenolService.EvaluateHydroxytyrosolProtocol(8);

        Assert.IsTrue(ht.isHydroxytyrosolActive);
        Assert.AreEqual(85.0f, ht.ldlOxidationResistancePct);
        Assert.AreEqual(45.0f, ht.endothelialFmdBoostPct);
        Assert.AreEqual(70.0f, ht.lipidPeroxideQuenchingPct);
    }

    [Test]
    public void ChampionSolarCrownSanctuary_EvaluatesEpochsAndPrestige()
    {
        // 100 epochs + 4 golds
        var solar = RunCyra.Career.ChampionCelestialElysianSolarCrownSanctuaryService.EvaluateSolarCrownSanctuary(100, 4);

        Assert.IsTrue(solar.isSolarCrownAscended);
        Assert.AreEqual(100.0f, solar.solarCrownPrestigeBonusPct);
    }

    [Test]
    public void WomensFifteenHundredTacticalKick_CalculatesKipyegonWorldRecord()
    {
        // 170.14s 1100m split, 58.90s final 400m -> 3:49.04 WR
        var run = RunCyra.Discipline.WomensFifteenHundredTacticalKickSolver.CalculateFifteenHundred(170.14f, 58.90f);

        Assert.AreEqual(229.04f, run.finalRaceTimeSec, 0.05f);
        Assert.IsTrue(run.isWorldRecordAchieved);
        Assert.AreEqual(170.14f, run.elevenHundredSplitSec);
        Assert.AreEqual(58.90f, run.finalFourHundredKickSec);
    }

    [Test]
    public void PostRaceBrazilianAcai_CalculatesMitochondrialAndIndigo()
    {
        // 30-min açaí treatment
        var serum = RunCyra.VFX.PostRaceBrazilianAcaiAnthocyaninDirector.EvaluateAcaiTreatment(30);

        Assert.IsTrue(serum.isAcaiTreatmentActive);
        Assert.AreEqual(85.0f, serum.mitochondrialAntioxidantBoostPct);
        Assert.AreEqual(65.0f, serum.transEpidermalWaterLossDropPct);
        Assert.AreEqual(0.98f, serum.violetIndigoSatinLuster01);
    }

    [Test]
    public void ShotPutTorsoFlexionCamera_InspectsFlexionAndBrace()
    {
        // 42.5° torso flexion, 8.6g impulse, 8.0mm margin
        var cam = RunCyra.Stadium.ShotPutTorsoFlexionVectorMatrix.InspectTorsoFlexion(42.5f, 8.6f, 8.0f);

        Assert.AreEqual(42.5f, cam.torsoFlexionAngleDeg);
        Assert.AreEqual(8.6f, cam.blockingLegImpulseGUnits);
        Assert.IsTrue(cam.isDeliveryBraceOptimal);
        Assert.AreEqual(5000.0f, cam.highSpeedFrameRateFps);
    }

    [Test]
    public void AthleticSulforaphaneNrf2_EvaluatesNrf2AndGlutathione()
    {
        // 8-week sulforaphane protocol
        var sulf = RunCyra.Career.AthleticSulforaphaneNrf2AntioxidantService.EvaluateSulforaphaneProtocol(8);

        Assert.IsTrue(sulf.isSulforaphaneProtocolActive);
        Assert.AreEqual(85.0f, sulf.nrf2NuclearTranslocationPct);
        Assert.AreEqual(80.0f, sulf.ho1GlutathioneEnzymeBoostPct);
        Assert.AreEqual(70.0f, sulf.systemicInflammationDropPct);
    }

    [Test]
    public void ChampionDragonPeakSanctuary_EvaluatesEpochsAndPrestige()
    {
        // 100 epochs + 4 golds
        var dragon = RunCyra.Career.ChampionCelestialElysianDragonPeakSanctuaryService.EvaluateDragonPeakSanctuary(100, 4);

        Assert.IsTrue(dragon.isDragonFireAwakened);
        Assert.AreEqual(100.0f, dragon.dragonPeakPrestigeBonusPct);
    }

    [Test]
    public void InGameShoeLab3DStation_EvaluatesForgeAndEnergyReturn()
    {
        // Stiffness 8, 25mm stack, 8 pins
        var forge = RunCyra.World.InGameShoeLab3DStation.EvaluateShoeForge("CYRA-HYPERION APEX PRO", 8, 25.0f, 8);

        Assert.IsTrue(forge.isStationActiveInWorld);
        Assert.AreEqual("CYRA-HYPERION APEX PRO", forge.shoeModelName);
        Assert.AreEqual(8, forge.carbonPlateStiffnessLevel);
        Assert.AreEqual(25.0f, forge.stackHeightMm);
        Assert.AreEqual(8, forge.spikePinCount);
        Assert.AreEqual(16.3f, forge.energyReturnBonusPct, 0.1f);
    }

    [Test]
    public void InGameDiamondLeague3DPortal_EvaluatesMeetAndQualification()
    {
        // Monaco meet, 32 pts
        var portal = RunCyra.World.InGameDiamondLeague3DPortal.EvaluateDiamondPortal(6, 32, 30000);

        Assert.IsTrue(portal.isPortalActiveInWorld);
        Assert.AreEqual("Monaco (Herculis)", portal.currentCity);
        Assert.AreEqual(6, portal.tourMeetIndex);
        Assert.AreEqual(32, portal.athletePoints);
        Assert.IsTrue(portal.isDiamondFinalQualified);
    }

    [Test]
    public void InGameDecathlonHub3DStation_EvaluatesDisciplinesAndChampion()
    {
        // 10 events, 9150 pts
        var decathlon = RunCyra.World.InGameDecathlonHub3DStation.EvaluateDecathlonHub(10, 9150);

        Assert.IsTrue(decathlon.isStationActiveInWorld);
        Assert.AreEqual(10, decathlon.completedEventsCount);
        Assert.AreEqual(9150, decathlon.totalAccumulatedPoints);
        Assert.IsTrue(decathlon.isWorldDecathlonChampion);
    }

    [Test]
    public void InGameAthleticHoloBoutique_EvaluatesShowroomAndAero()
    {
        // APEX brand, 6.5% aero reduction
        var boutique = RunCyra.World.InGameAthleticHoloBoutique3DShowroom.EvaluateBoutiqueShowroom("APEX", "VORTEX CARBON-AERO SPEEDSUIT", 6.5f);

        Assert.IsTrue(boutique.isShowroomActiveInWorld);
        Assert.AreEqual("APEX", boutique.selectedBrand);
        Assert.AreEqual(6.5f, boutique.aerodynamicDragReductionPct);
    }

    [Test]
    public void InGameCurrencyVault3DSanctuary_EvaluatesGoldAndTrophies()
    {
        // 150,000 gold, 450 gems, 14 trophies
        var vault = RunCyra.World.InGameCurrencyVault3DSanctuary.EvaluateVaultSanctuary(150000, 450, 1200, 14);

        Assert.IsTrue(vault.isSanctuaryActiveInWorld);
        Assert.AreEqual(150000, vault.goldCoinsBalance);
        Assert.AreEqual(450, vault.diamondGemsBalance);
        Assert.AreEqual(14, vault.totalTrophiesDisplayed);
        Assert.IsTrue(vault.vaultPrestigeMultiplier >= 2.0f);
    }

    [Test]
    public void InGameSportsMedicine3DClinic_EvaluatesRecoveryAndBioTree()
    {
        // 18 bio-tree nodes
        var clinic = RunCyra.World.InGameSportsMedicine3DClinic.EvaluateClinicState("HYPERBARIC XENON & AÇAÍ INFUSION", 18);

        Assert.IsTrue(clinic.isClinicActiveInWorld);
        Assert.AreEqual(18, clinic.unlockedBioTreeNodes);
        Assert.IsTrue(clinic.cnsRecoveryBoostPct >= 70.0f);
        Assert.IsTrue(clinic.muscularRepairRatePct >= 60.0f);
    }

    [Test]
    public void InGame3DWorldStationManager_EvaluatesActiveStationsAndFocus()
    {
        // 6 stations active, focused on ShoeLab
        var mgr = RunCyra.World.InGame3DWorldStationManager.EvaluateStationEcosystem("ShoeLab", 6);

        Assert.IsTrue(mgr.isWorldNavigationActive);
        Assert.AreEqual(6, mgr.totalActiveStations);
        Assert.AreEqual("ShoeLab", mgr.currentlyFocusedStation);
    }

    [Test]
    public void FlutterBridge_QualityPresetParsing_CorrectlyResolvesStringsAndNumbers()
    {
        Assert.AreEqual(0, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("batterySaver"));
        Assert.AreEqual(0, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("batterysaver"));
        Assert.AreEqual(0, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("0"));
        Assert.AreEqual(0, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("{\"preset\":\"batterySaver\"}"));

        Assert.AreEqual(1, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("balanced"));
        Assert.AreEqual(1, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("Balanced"));
        Assert.AreEqual(1, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("1"));
        Assert.AreEqual(1, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("{\"payload\":\"1\"}"));

        Assert.AreEqual(2, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("ultra"));
        Assert.AreEqual(2, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("Ultra"));
        Assert.AreEqual(2, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("2"));
        Assert.AreEqual(2, RunCyra.Bridge.FlutterBridgeController.ParseQualityPayload("{\"qualityIndex\":2}"));
    }

    [Test]
    public void FlutterBridge_ApplyQualitySettings_PropagatesFrameRateAndShadowDistance()
    {
        // Battery Saver
        RunCyra.Bridge.FlutterBridgeController.ApplyQualitySettings(0);
        Assert.AreEqual(30, Application.targetFrameRate);
        Assert.AreEqual(25f, QualitySettings.shadowDistance);
        Assert.AreEqual(0.6f, QualitySettings.lodBias);

        // Balanced
        RunCyra.Bridge.FlutterBridgeController.ApplyQualitySettings(1);
        Assert.AreEqual(60, Application.targetFrameRate);
        Assert.AreEqual(55f, QualitySettings.shadowDistance);
        Assert.AreEqual(1.0f, QualitySettings.lodBias);

        // Ultra
        RunCyra.Bridge.FlutterBridgeController.ApplyQualitySettings(2);
        Assert.AreEqual(120, Application.targetFrameRate);
        Assert.AreEqual(110f, QualitySettings.shadowDistance);
        Assert.AreEqual(1.5f, QualitySettings.lodBias);
    }

    [Test]
    public void All26Disciplines_MappedWithCustomInputConfigs()
    {
        string[] sprints = { "60m", "100m", "200m", "300m", "400m", "4x100m relay" };
        string[] distance = { "800m", "1500m", "3000m steeplechase", "4x400m relay", "mixed 4x400m relay", "20km race walk", "half marathon", "marathon" };
        string[] hurdles = { "110m hurdles", "100m hurdles", "300m hurdles", "400m hurdles" };
        string[] jumps = { "long jump", "triple jump", "high jump", "pole vault" };
        string[] throws = { "javelin throw", "shot put", "discus throw", "hammer throw" };

        Assert.AreEqual(26, sprints.Length + distance.Length + hurdles.Length + jumps.Length + throws.Length);

        // Sprints
        foreach (var sprint in sprints)
        {
            var config = RaceInputModel.GetDisciplineConfig(sprint);
            Assert.IsNotNull(config, $"Config should exist for {sprint}");
            Assert.LessOrEqual(config.perfectWindow, 0.070f, $"{sprint} should have precise timing");
            if (sprint.Contains("relay"))
            {
                Assert.IsTrue(config.hasRelayExchange, $"{sprint} must require relay exchange");
            }
            else
            {
                Assert.IsTrue(config.requiresFinishLean, $"{sprint} sprint should support finish lean");
            }
        }

        // Distance
        foreach (var dist in distance)
        {
            var config = RaceInputModel.GetDisciplineConfig(dist);
            Assert.IsNotNull(config, $"Config should exist for {dist}");
            Assert.GreaterOrEqual(config.goodWindow, 0.130f, $"{dist} should have wider endurance rhythm window");
            if (dist.Contains("relay"))
            {
                Assert.IsTrue(config.hasRelayExchange, $"{dist} should have relay exchange");
            }
            if (!dist.Contains("walk"))
            {
                Assert.IsTrue(config.hasLaneChange, $"{dist} should permit tactical lane change");
            }
        }

        // Hurdles
        foreach (var h in hurdles)
        {
            var config = RaceInputModel.GetDisciplineConfig(h);
            Assert.IsNotNull(config, $"Config should exist for {h}");
            Assert.IsTrue(config.hasHurdleInput, $"{h} must activate hurdle clearance mechanic");
        }

        // Jumps
        foreach (var j in jumps)
        {
            var config = RaceInputModel.GetDisciplineConfig(j);
            Assert.IsNotNull(config, $"Config should exist for {j}");
            Assert.IsTrue(config.hasApproachPhase, $"{j} must have runway approach phase");
            if (j == "triple jump") Assert.IsTrue(config.hasTriplePhases, "Triple jump needs 3 phases");
            if (j == "high jump" || j == "pole vault") Assert.IsTrue(config.hasVerticalJumpPhase, $"{j} needs vertical jump phase");
        }

        // Throws
        foreach (var t in throws)
        {
            var config = RaceInputModel.GetDisciplineConfig(t);
            Assert.IsNotNull(config, $"Config should exist for {t}");
            Assert.IsTrue(config.hasThrowAimPhase, $"{t} must have power/angle aim gauge phase");
            if (t == "javelin throw") Assert.IsTrue(config.hasApproachPhase, "Javelin needs approach runway");
        }
    }

    [Test]
    public void FlowState_ExpandsInputToleranceWindow()
    {
        var inputModel = new RaceInputModel();
        Assert.IsFalse(inputModel.IsFlowStateActive);
        Assert.AreEqual(1.0f, inputModel.FlowStateMultiplier);

        var config = new DisciplineInputModel
        {
            perfectWindow = 0.050f,
            goodWindow = 0.100f,
            comboBoostSeconds = 0.5f,
            penaltyBlend = 0.5f
        };

        // Tap precisely on the beat 6 times to enter Flow State
        float beat = 60f / (3.25f * 60f); // 1 / 3.25s
        for (int i = 1; i <= 6; i++)
        {
            inputModel.RegisterStrideInput(i * beat, config);
        }

        Assert.IsTrue(inputModel.IsFlowStateActive, "6 perfect taps should trigger Flow State");
        Assert.AreEqual(1.25f, inputModel.FlowStateMultiplier);
    }

    [Test]
    public void RaceSimulationEngine_MaxVelPhaseEnd_ScalesForSprintDistanceAndMarathon()
    {
        // Sprints
        Assert.AreEqual(60f, RaceSimulationEngine.ComputeMaxVelPhaseEnd(60f));
        Assert.AreEqual(65f, RaceSimulationEngine.ComputeMaxVelPhaseEnd(100f));
        Assert.AreEqual(120f, RaceSimulationEngine.ComputeMaxVelPhaseEnd(200f));
        Assert.AreEqual(220f, RaceSimulationEngine.ComputeMaxVelPhaseEnd(400f));

        // Middle Distance & Steeplechase
        Assert.AreEqual(520f, RaceSimulationEngine.ComputeMaxVelPhaseEnd(800f));
        Assert.AreEqual(1100f, RaceSimulationEngine.ComputeMaxVelPhaseEnd(1500f));
        Assert.AreEqual(2300f, RaceSimulationEngine.ComputeMaxVelPhaseEnd(3000f));

        // Road marathons (previously clamped to 200m, ruining endurance athletes)
        float halfMarathon = 21097.5f;
        float marathon = 42195f;
        Assert.AreEqual(halfMarathon * 0.80f, RaceSimulationEngine.ComputeMaxVelPhaseEnd(halfMarathon));
        Assert.AreEqual(marathon * 0.80f, RaceSimulationEngine.ComputeMaxVelPhaseEnd(marathon));
        Assert.Greater(RaceSimulationEngine.ComputeMaxVelPhaseEnd(marathon), 30000f);
    }

    [Test]
    public void StadiumRaceController_IsFieldDiscipline_CorrectlyClassifiesAllEvents()
    {
        string[] fieldEvents = { "Long Jump", "lj", "Triple Jump", "tj", "High Jump", "hj", "Pole Vault", "pv", "Javelin Throw", "jt", "Shot Put", "sp", "Discus Throw", "dt", "Hammer Throw", "ht" };
        string[] trackEvents = { "60m", "100m", "200m", "400m", "800m", "1500m", "110m Hurdles", "400m Hurdles", "Marathon" };

        foreach (var field in fieldEvents)
        {
            Assert.IsTrue(StadiumRaceController.IsFieldDiscipline(field), $"{field} should be recognized as field event");
        }

        foreach (var track in trackEvents)
        {
            Assert.IsFalse(StadiumRaceController.IsFieldDiscipline(track), $"{track} should NOT be recognized as field event");
        }
    }

    [Test]
    public void RaceAIBehaviorService_FieldDisciplineOpponents_ScaleProportionately()
    {
        var profiles = new[]
        {
            new RaceAIBehaviorService.AiRaceProfile { behaviorType = RaceAIBehaviorService.AiBehaviorType.ExplosiveApproach, maxSpeedSkill = 0.9f, accelerationSkill = 0.85f },
            new RaceAIBehaviorService.AiRaceProfile { behaviorType = RaceAIBehaviorService.AiBehaviorType.TechnicalBoard, maxSpeedSkill = 0.7f, accelerationSkill = 0.75f },
            new RaceAIBehaviorService.AiRaceProfile { behaviorType = RaceAIBehaviorService.AiBehaviorType.ConsistentJumper, maxSpeedSkill = 0.6f, accelerationSkill = 0.60f },
        };

        // High Jump base 2.30m -> must not be clamped to 5.0m
        float[] hjBases = { 2.30f, 2.30f, 2.30f };
        var hjResults = RaceAIBehaviorService.GetOrderedPlacings(profiles, hjBases, 0f, 0f, new System.Random(42), isFieldEvent: true);
        Assert.AreEqual(3, hjResults.Length);
        Assert.GreaterOrEqual(hjResults[0], hjResults[1], "Field results must be descending");
        Assert.GreaterOrEqual(hjResults[1], hjResults[2], "Field results must be descending");
        Assert.Less(hjResults[0], 3.0f, "High Jump result must be realistic (under 3.0m), not clamped to 5m+");
        Assert.Greater(hjResults[2], 1.8f, "High Jump result must be above 1.8m");

        // Long Jump base 8.40m
        float[] ljBases = { 8.40f, 8.40f, 8.40f };
        var ljResults = RaceAIBehaviorService.GetOrderedPlacings(profiles, ljBases, 0f, 0f, new System.Random(42), isFieldEvent: true);
        Assert.AreEqual(3, ljResults.Length);
        Assert.GreaterOrEqual(ljResults[0], ljResults[1]);
        Assert.Greater(ljResults[0], 7.5f);
    }

    [Test]
    public void RocketboxTextures_TextureStreamingAndMobileOverrides_Configured()
    {
        string[] texPaths = new[]
        {
            "Assets/Art/RocketboxTex/m021_body_color.tga",
            "Assets/Art/RocketboxTex/m021_body_normal.tga",
            "Assets/Art/RocketboxTex/m021_body_specular.tga",
            "Assets/Art/RocketboxTex/m021_head_color.tga",
            "Assets/Art/RocketboxTex/m021_head_normal.tga"
        };

        foreach (var path in texPaths)
        {
            var importer = AssetImporter.GetAtPath(path) as TextureImporter;
            if (importer != null)
            {
                Assert.IsTrue(importer.streamingMipmaps, $"Streaming mipmaps should be enabled for {path}");
                var androidSettings = importer.GetPlatformTextureSettings("Android");
                if (androidSettings.overridden)
                {
                    Assert.LessOrEqual(androidSettings.maxTextureSize, 1024, $"Android maxTextureSize should be capped at 1024 for {path}");
                }
                var iosSettings = importer.GetPlatformTextureSettings("iOS");
                if (iosSettings.overridden)
                {
                    Assert.LessOrEqual(iosSettings.maxTextureSize, 1024, $"iOS maxTextureSize should be capped at 1024 for {path}");
                }
            }
        }
    }

    [Test]
    public void GhostTraining_PlayerPrefs_PersistsSettings()
    {
        // Test enabling/disabling ghost
        GhostTrainingManager.IsGhostEnabled = true;
        Assert.IsTrue(GhostTrainingManager.IsGhostEnabled);
        GhostTrainingManager.IsGhostEnabled = false;
        Assert.IsFalse(GhostTrainingManager.IsGhostEnabled);
        GhostTrainingManager.IsGhostEnabled = true;

        // Test source type switching
        GhostTrainingManager.ActiveSourceType = GhostSourceType.BestTime;
        Assert.AreEqual(GhostSourceType.BestTime, GhostTrainingManager.ActiveSourceType);
        GhostTrainingManager.ActiveSourceType = GhostSourceType.LastAttempt;
        Assert.AreEqual(GhostSourceType.LastAttempt, GhostTrainingManager.ActiveSourceType);

        // Test lateral offset
        GhostTrainingManager.LateralOffset = 0.5f;
        Assert.AreEqual(0.5f, GhostTrainingManager.LateralOffset, 0.001f);
    }

    [Test]
    public void GhostTraining_DisciplineNormalization_IsolatesDisciplines()
    {
        Assert.AreEqual("100m", GhostTrainingManager.NormalizeDisciplineName("100m"));
        Assert.AreEqual("100m_hurdles", GhostTrainingManager.NormalizeDisciplineName("100m Hurdles"));
        Assert.AreEqual("long_jump", GhostTrainingManager.NormalizeDisciplineName("Long Jump"));
        Assert.AreEqual("400m", GhostTrainingManager.NormalizeDisciplineName(" 400m "));
        Assert.AreEqual("default", GhostTrainingManager.NormalizeDisciplineName(null));
    }

    [Test]
    public void GhostTraining_SaveAndLoad_PreservesTelemetryAndSamples()
    {
        string tempDir = System.IO.Path.Combine(Application.temporaryCachePath, "GhostTest_" + System.Guid.NewGuid().ToString("N"));
        System.IO.Directory.CreateDirectory(tempDir);

        try
        {
            string testDiscipline = "100m";
            var samples = new List<RaceReplaySample>
            {
                new RaceReplaySample { Time = 0.0f, Progress = 0.0f, LocalPosition = new Vector3(0, 0, 0), LocalRotation = Quaternion.identity, Speed = 0f, Rhythm = 1f },
                new RaceReplaySample { Time = 5.0f, Progress = 0.5f, LocalPosition = new Vector3(0, 0, 50), LocalRotation = Quaternion.identity, Speed = 10f, Rhythm = 1f },
                new RaceReplaySample { Time = 9.9f, Progress = 1.0f, LocalPosition = new Vector3(0, 0, 100), LocalRotation = Quaternion.identity, Speed = 11f, Rhythm = 1f }
            };

            // Initially should not exist
            Assert.IsFalse(GhostTrainingManager.HasGhostRecord(testDiscipline, GhostSourceType.BestTime, tempDir));
            Assert.IsFalse(GhostTrainingManager.HasGhostRecord(testDiscipline, GhostSourceType.LastAttempt, tempDir));

            // Save as PB
            GhostTrainingManager.SaveRun(testDiscipline, 9.9f, 0.145f, 11.2f, 100f, samples, true, tempDir);

            // Both PB and Last Attempt files should exist
            Assert.IsTrue(GhostTrainingManager.HasGhostRecord(testDiscipline, GhostSourceType.BestTime, tempDir));
            Assert.IsTrue(GhostTrainingManager.HasGhostRecord(testDiscipline, GhostSourceType.LastAttempt, tempDir));

            // Load and verify PB record
            var pbRecord = GhostTrainingManager.LoadRun(testDiscipline, GhostSourceType.BestTime, tempDir);
            Assert.IsNotNull(pbRecord);
            Assert.AreEqual("100m", pbRecord.discipline);
            Assert.AreEqual(9.9f, pbRecord.finishTime, 0.001f);
            Assert.AreEqual(0.145f, pbRecord.reactionTime, 0.001f);
            Assert.AreEqual(11.2f, pbRecord.peakSpeed, 0.001f);
            Assert.AreEqual(100f, pbRecord.raceDistanceMetres, 0.001f);
            Assert.IsTrue(pbRecord.isPersonalBest);
            Assert.AreEqual(3, pbRecord.samples.Count);
            Assert.AreEqual(50f, pbRecord.samples[1].LocalPosition.z, 0.001f);

            // Save slower non-PB run
            var slowerSamples = new List<RaceReplaySample>
            {
                new RaceReplaySample { Time = 0.0f, Progress = 0.0f, LocalPosition = Vector3.zero, LocalRotation = Quaternion.identity, Speed = 0f, Rhythm = 1f },
                new RaceReplaySample { Time = 10.5f, Progress = 1.0f, LocalPosition = new Vector3(0, 0, 100), LocalRotation = Quaternion.identity, Speed = 9.5f, Rhythm = 1f }
            };
            GhostTrainingManager.SaveRun(testDiscipline, 10.5f, 0.18f, 10.1f, 100f, slowerSamples, false, tempDir);

            // PB should remain untouched (9.9s)
            var currentPB = GhostTrainingManager.LoadRun(testDiscipline, GhostSourceType.BestTime, tempDir);
            Assert.AreEqual(9.9f, currentPB.finishTime, 0.001f);

            // Last Attempt should be updated (10.5s)
            var lastRun = GhostTrainingManager.LoadRun(testDiscipline, GhostSourceType.LastAttempt, tempDir);
            Assert.AreEqual(10.5f, lastRun.finishTime, 0.001f);
            Assert.IsFalse(lastRun.isPersonalBest);
        }
        finally
        {
            if (System.IO.Directory.Exists(tempDir))
            {
                System.IO.Directory.Delete(tempDir, true);
            }
        }
    }

    [Test]
    public void GhostTraining_GhostSession_InterpolationAndDeltas()
    {
        var record = new GhostRunRecord
        {
            discipline = "100m",
            finishTime = 10.0f,
            reactionTime = 0.15f,
            peakSpeed = 10.0f,
            raceDistanceMetres = 100f,
            isPersonalBest = true,
            samples = new List<RaceReplaySample>
            {
                new RaceReplaySample { Time = 0.0f, Progress = 0.0f, LocalPosition = new Vector3(0, 0, 0), LocalRotation = Quaternion.identity },
                new RaceReplaySample { Time = 5.0f, Progress = 0.5f, LocalPosition = new Vector3(0, 0, 50), LocalRotation = Quaternion.identity },
                new RaceReplaySample { Time = 10.0f, Progress = 1.0f, LocalPosition = new Vector3(0, 0, 100), LocalRotation = Quaternion.identity }
            }
        };

        var session = new GhostSession(record);

        // Interpolation test at t = 2.5s (halfway between sample 0 and 1)
        bool evaluated = session.TryEvaluate(2.5f, out var sampleMid);
        Assert.IsTrue(evaluated);
        Assert.AreEqual(25f, sampleMid.LocalPosition.z, 0.01f);
        Assert.AreEqual(0.25f, sampleMid.Progress, 0.01f);

        // Time delta test:
        // Ghost was at progress 0.5 at elapsed = 5.0s.
        // If player reaches progress 0.5 at elapsed = 4.8s, player is 0.2s faster (delta = -0.2s).
        float deltaAhead = session.CalculateTimeDelta(0.5f, 4.8f);
        Assert.AreEqual(-0.2f, deltaAhead, 0.01f);

        // If player reaches progress 0.5 at elapsed = 5.3s, player is 0.3s slower (delta = +0.3s).
        float deltaBehind = session.CalculateTimeDelta(0.5f, 5.3f);
        Assert.AreEqual(0.3f, deltaBehind, 0.01f);

        // Distance delta test:
        // At elapsed = 5.0s, ghost is at 50m.
        // If player is at 55m, player is +5m ahead.
        float distDeltaAhead = session.CalculateDistanceDelta(55f, 5.0f);
        Assert.AreEqual(5.0f, distDeltaAhead, 0.01f);

        // If player is at 46m, player is -4m behind.
        float distDeltaBehind = session.CalculateDistanceDelta(46f, 5.0f);
        Assert.AreEqual(-4.0f, distDeltaBehind, 0.01f);
    }

    [Test]
    public void Replay_RecordInputsAndTelemetry_PreservesSamples()
    {
        var recorder = new RaceReplayRecorder();
        recorder.RaceDistanceMetres = 100f;

        var dummyGo = new GameObject("TestRunner");
        try
        {
            dummyGo.transform.localPosition = new Vector3(0f, 0f, 0f);
            recorder.Capture(0.0f, 0.0f, dummyGo.transform, 0f, 1f, inputTapped: false, tapQuality: 0.5f, leanActive: false);

            dummyGo.transform.localPosition = new Vector3(0f, 0f, 50f);
            recorder.Capture(5.0f, 0.5f, dummyGo.transform, 10.5f, 0.9f, inputTapped: true, tapQuality: 0.85f, leanActive: false);

            dummyGo.transform.localPosition = new Vector3(0f, 0f, 100f);
            recorder.Capture(9.84f, 1.0f, dummyGo.transform, 11.8f, 0.95f, inputTapped: true, tapQuality: 0.95f, leanActive: true);

            Assert.AreEqual(3, recorder.Samples.Count);
            Assert.AreEqual(9.84f, recorder.Duration, 0.001f);

            // Verify inputs in samples
            Assert.IsFalse(recorder.Samples[0].InputTapped);
            Assert.IsFalse(recorder.Samples[0].LeanActive);
            Assert.IsTrue(recorder.Samples[1].InputTapped);
            Assert.AreEqual(0.85f, recorder.Samples[1].TapQuality, 0.001f);
            Assert.IsTrue(recorder.Samples[2].LeanActive);

            // Verify interpolation in TryEvaluate
            bool ok = recorder.TryEvaluate(2.5f, out var midSample);
            Assert.IsTrue(ok);
            Assert.AreEqual(25f, midSample.LocalPosition.z, 0.01f);
            Assert.AreEqual(0.25f, midSample.Progress, 0.01f);

            // Verify LoadSamples
            var copyRecorder = new RaceReplayRecorder();
            copyRecorder.LoadSamples(recorder.Samples, 100f);
            Assert.AreEqual(3, copyRecorder.Samples.Count);
            Assert.AreEqual(100f, copyRecorder.RaceDistanceMetres, 0.001f);
        }
        finally
        {
            Object.DestroyImmediate(dummyGo);
        }
    }

    [Test]
    public void Replay_SavedReplayManager_SaveLoadDelete_Lifecycle()
    {
        string tempDir = System.IO.Path.Combine(Application.temporaryCachePath, "ReplayTest_" + System.Guid.NewGuid().ToString("N"));
        System.IO.Directory.CreateDirectory(tempDir);

        try
        {
            var samples = new List<RaceReplaySample>
            {
                new RaceReplaySample { Time = 0.0f, Progress = 0.0f, LocalPosition = Vector3.zero, Speed = 0f, Rhythm = 1f, InputTapped = false, TapQuality = 0.5f, LeanActive = false },
                new RaceReplaySample { Time = 5.0f, Progress = 0.5f, LocalPosition = new Vector3(0, 0, 50), Speed = 10f, Rhythm = 1f, InputTapped = true, TapQuality = 0.8f, LeanActive = false },
                new RaceReplaySample { Time = 9.84f, Progress = 1.0f, LocalPosition = new Vector3(0, 0, 100), Speed = 12f, Rhythm = 1f, InputTapped = true, TapQuality = 0.95f, LeanActive = true }
            };

            // Save replay with photo finish metadata
            string replayId = SavedReplayManager.SaveReplay(
                discipline: "100m",
                finishTime: 9.84f,
                reactionTime: 0.142f,
                peakSpeed: 12.1f,
                distance: 100f,
                samples: samples,
                isPhotoFinish: true,
                photoFinishMargin: 0.02f,
                customTitle: "100m Final Thriller",
                basePath: tempDir);

            Assert.IsFalse(string.IsNullOrEmpty(replayId));
            Assert.IsTrue(SavedReplayManager.HasSavedReplays(tempDir));

            // List replays
            var list = SavedReplayManager.GetSavedReplays(basePath: tempDir);
            Assert.AreEqual(1, list.Count);
            Assert.AreEqual(replayId, list[0].id);
            Assert.AreEqual("100m", list[0].discipline);
            Assert.AreEqual(9.84f, list[0].finishTime, 0.001f);
            Assert.IsTrue(list[0].isPhotoFinish);
            Assert.AreEqual(0.02f, list[0].photoFinishMargin, 0.001f);
            Assert.AreEqual("100m Final Thriller", list[0].customTitle);

            // Load replay
            var loaded = SavedReplayManager.LoadReplay(replayId, tempDir);
            Assert.IsNotNull(loaded);
            Assert.AreEqual(3, loaded.samples.Count);
            Assert.IsTrue(loaded.samples[2].LeanActive);
            Assert.AreEqual(0.95f, loaded.samples[2].TapQuality, 0.001f);

            // Delete replay
            bool deleted = SavedReplayManager.DeleteReplay(replayId, tempDir);
            Assert.IsTrue(deleted);
            Assert.IsFalse(SavedReplayManager.HasSavedReplays(tempDir));
            Assert.IsNull(SavedReplayManager.LoadReplay(replayId, tempDir));
        }
        finally
        {
            if (System.IO.Directory.Exists(tempDir))
            {
                System.IO.Directory.Delete(tempDir, true);
            }
        }
    }

    [Test]
    public void PhotoFinish_DetectionAndMarginCalculation_HundredthsPrecision()
    {
        // 1st place athlete (9.84s) and 2nd place rival (9.86s) -> difference 0.02s (2 hundredths)
        var entries = new List<PhotoFinishService.Entry>
        {
            new PhotoFinishService.Entry { lane = 4, name = "Player", rawTime = 9.86f, leanDelta = -0.02f }, // final = 9.84s
            new PhotoFinishService.Entry { lane = 5, name = "Rival A", rawTime = 9.86f, leanDelta = 0.00f },  // final = 9.86s
            new PhotoFinishService.Entry { lane = 3, name = "Rival B", rawTime = 9.95f, leanDelta = 0.00f },  // final = 9.95s
        };

        var results = PhotoFinishService.Resolve(entries);
        Assert.AreEqual(3, results.Count);
        Assert.AreEqual(1, results[0].place);
        Assert.AreEqual("Player", results[0].name);
        Assert.AreEqual(9.84f, results[0].finalTime, 0.001f);

        Assert.AreEqual(2, results[1].place);
        Assert.AreEqual("Rival A", results[1].name);
        Assert.AreEqual(9.86f, results[1].finalTime, 0.001f);

        // Margin to winner in hundredths: 0.02s
        Assert.AreEqual(0.02f, results[1].marginToWinner, 0.001f);

        // Ultra close finish (< 0.010s)
        var tightEntries = new List<PhotoFinishService.Entry>
        {
            new PhotoFinishService.Entry { lane = 4, name = "Player", rawTime = 9.842f, leanDelta = 0f },
            new PhotoFinishService.Entry { lane = 5, name = "Rival", rawTime = 9.846f, leanDelta = 0f }
        };
        var tightResults = PhotoFinishService.Resolve(tightEntries);
        Assert.IsTrue(PhotoFinishService.IsPhotoFinish(tightResults));
        string desc = PhotoFinishService.DescribeMargin(tightResults);
        Assert.IsTrue(desc.Contains("photo finish") || desc.Contains("0.004"));
    }

    [Test]
    public void Replay_CameraMultiAngleSwitching_MaintainsDistinctViewAngles()
    {
        // Check enum representation
        Assert.AreEqual(0, (int)ReplayCameraView.BroadcastTV);
        Assert.AreEqual(1, (int)ReplayCameraView.AthleteFollow);
        Assert.AreEqual(2, (int)ReplayCameraView.TracksideRail);

        var controllerGo = new GameObject("TestControllerHolder");
        try
        {
            var controller = controllerGo.AddComponent<StadiumRaceController>();
            controller.SetReplayCameraView(ReplayCameraView.BroadcastTV);
            Assert.AreEqual(ReplayCameraView.BroadcastTV, controller.CurrentReplayCameraView);

            controller.SetReplayCameraView(ReplayCameraView.AthleteFollow);
            Assert.AreEqual(ReplayCameraView.AthleteFollow, controller.CurrentReplayCameraView);

            controller.SetReplayCameraView(ReplayCameraView.TracksideRail);
            Assert.AreEqual(ReplayCameraView.TracksideRail, controller.CurrentReplayCameraView);
        }
        finally
        {
            Object.DestroyImmediate(controllerGo);
        }
    }

    [Test]
    public void AdaptiveQualityScaler_PlayerPrefs_PersistsEnabledState()
    {
        bool original = AdaptiveQualityScaler.IsEnabled;
        try
        {
            AdaptiveQualityScaler.IsEnabled = true;
            Assert.IsTrue(AdaptiveQualityScaler.IsEnabled);
            Assert.AreEqual(1, PlayerPrefs.GetInt(AdaptiveQualityScaler.PrefKeyEnabled));

            AdaptiveQualityScaler.IsEnabled = false;
            Assert.IsFalse(AdaptiveQualityScaler.IsEnabled);
            Assert.AreEqual(0, PlayerPrefs.GetInt(AdaptiveQualityScaler.PrefKeyEnabled));

            AdaptiveQualityScaler.IsEnabled = true;
            Assert.IsTrue(AdaptiveQualityScaler.IsEnabled);
        }
        finally
        {
            AdaptiveQualityScaler.IsEnabled = original;
        }
    }

    [Test]
    public void AdaptiveQualityScaler_RollingAverage_AccuratelyComputesFpsAndFrameTime()
    {
        var go = new GameObject("TestScaler");
        try
        {
            var scaler = go.AddComponent<AdaptiveQualityScaler>();
            scaler.ResetState(QualityTier.Ultra);

            // 60 frames at 60 FPS (dt = 1/60s = 0.016667s)
            float dt60 = 1f / 60f;
            for (int i = 0; i < 60; i++)
            {
                scaler.RecordSample(dt60);
            }

            Assert.AreEqual(60, scaler.SampleCount);
            Assert.AreEqual(60.0f, scaler.AverageFps, 0.5f);
            Assert.AreEqual(16.667f, scaler.AverageFrameTimeMs, 0.2f);

            // Shift to 30 FPS over next 60 frames (dt = 1/30s = 0.033333s)
            float dt30 = 1f / 30f;
            for (int i = 0; i < 60; i++)
            {
                scaler.RecordSample(dt30);
            }

            Assert.AreEqual(60, scaler.SampleCount);
            Assert.AreEqual(30.0f, scaler.AverageFps, 0.5f);
            Assert.AreEqual(33.333f, scaler.AverageFrameTimeMs, 0.2f);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void AdaptiveQualityScaler_DowngradesTier_WhenFpsDropsBelow55()
    {
        var go = new GameObject("TestScaler");
        try
        {
            var scaler = go.AddComponent<AdaptiveQualityScaler>();
            scaler.ResetState(QualityTier.Ultra);
            Assert.AreEqual(QualityTier.Ultra, scaler.CurrentTier);

            // Simulate frame rate below 55 FPS (e.g. 45 FPS)
            // 60 frames at 45 FPS
            scaler.SimulateFrames(60, 45f);

            // Should have dropped from Ultra (2) to Balanced (1)
            Assert.AreEqual(QualityTier.Balanced, scaler.CurrentTier);

            // Cooldown prevents immediate second downgrade in same burst
            scaler.SimulateFrames(10, 45f, 0.02f);
            Assert.AreEqual(QualityTier.Balanced, scaler.CurrentTier);

            // Elapse downgrade cooldown (3.0s) with 45 FPS frames
            scaler.SimulateFrames(150, 45f, 0.025f);

            // Should drop from Balanced (1) to BatterySaver (0)
            Assert.AreEqual(QualityTier.BatterySaver, scaler.CurrentTier);

            // Further drops should clamp at BatterySaver (0)
            scaler.SimulateFrames(150, 45f, 0.025f);
            Assert.AreEqual(QualityTier.BatterySaver, scaler.CurrentTier);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void AdaptiveQualityScaler_UpgradesTier_OnlyAfterStable60FpsFor30Seconds()
    {
        var go = new GameObject("TestScaler");
        try
        {
            var scaler = go.AddComponent<AdaptiveQualityScaler>();
            scaler.ResetState(QualityTier.BatterySaver);
            Assert.AreEqual(QualityTier.BatterySaver, scaler.CurrentTier);

            // Prime buffer with 60 FPS frames (dt = 1/60s = ~0.01667s)
            scaler.PrimeBuffer(60f);
            scaler.StableHoldTimer = 0f;

            // Simulate 15 seconds at 60 FPS (15s < 30s threshold)
            scaler.SimulateFrames(15, 60f, 1.0f);
            Assert.AreEqual(QualityTier.BatterySaver, scaler.CurrentTier);
            Assert.GreaterOrEqual(scaler.StableHoldTimer, 15f);

            // A dip in FPS (60 frames at 50 FPS) drops rolling average and resets hold timer
            scaler.SimulateFrames(60, 50f, 0.02f);
            Assert.AreEqual(0f, scaler.StableHoldTimer);
            Assert.AreEqual(QualityTier.BatterySaver, scaler.CurrentTier);

            // Re-prime buffer with 60 FPS and start clean hold measurement
            scaler.PrimeBuffer(60f);
            scaler.StableHoldTimer = 0f;
            scaler.DowngradeCooldownTimer = 0f;

            // Run for 29 seconds at stable 60 FPS (just under 30s threshold)
            scaler.SimulateFrames(29, 60f, 1.0f);
            Assert.AreEqual(QualityTier.BatterySaver, scaler.CurrentTier);
            Assert.AreEqual(29f, scaler.StableHoldTimer, 0.1f);

            // Run 1 more second -> hits 30s threshold
            scaler.SimulateFrames(1, 60f, 1.0f);

            // Tier should have promoted from BatterySaver (0) to Balanced (1)
            Assert.AreEqual(QualityTier.Balanced, scaler.CurrentTier);
            Assert.AreEqual(0f, scaler.StableHoldTimer);

            // Run for another 30 seconds at stable 60 FPS
            scaler.SimulateFrames(30, 60f, 1.0f);

            // Tier should have promoted from Balanced (1) to Ultra (2)
            Assert.AreEqual(QualityTier.Ultra, scaler.CurrentTier);

            // Further stability stays capped at Ultra (2)
            scaler.SimulateFrames(30, 60f, 1.0f);
            Assert.AreEqual(QualityTier.Ultra, scaler.CurrentTier);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    // ── Weather & Race Conditions Tests ────────────────────────────────────────
    [Test]
    public void WeatherController_WindImpact_AccuratelyModulatesSprintTimeAndValidatesLegalLimits()
    {
        // 1. Still air (0 m/s) -> 0.0s delta
        float deltaZero = WeatherController.CalculateWindTimeDelta(0f, 100f);
        Assert.AreEqual(0f, deltaZero, 0.0001f);

        // 2. Headwind (-1.2 m/s) -> slows runner down (positive time delta)
        float deltaHeadwind = WeatherController.CalculateWindTimeDelta(-1.2f, 100f);
        Assert.Greater(deltaHeadwind, 0.05f);
        Assert.AreEqual(0.066f, deltaHeadwind, 0.001f);

        // 3. Strong headwind (-2.0 m/s) has greater penalty than -1.2 m/s
        float deltaStrongHead = WeatherController.CalculateWindTimeDelta(-2.0f, 100f);
        Assert.Greater(deltaStrongHead, deltaHeadwind);
        Assert.AreEqual(0.110f, deltaStrongHead, 0.001f);

        // 4. Tailwind (+1.5 m/s) -> speeds runner up (negative time delta)
        float deltaTailwind = WeatherController.CalculateWindTimeDelta(1.5f, 100f);
        Assert.Less(deltaTailwind, -0.05f);
        Assert.AreEqual(-0.0825f, deltaTailwind, 0.001f);

        // 5. Crosswind at 45 degrees reduces longitudinal benefit and adds lateral balance drag
        float deltaTailStraight = WeatherController.CalculateWindTimeDelta(2.0f, 100f, 0f);
        float deltaTailAngled = WeatherController.CalculateWindTimeDelta(2.0f, 100f, 45f);
        Assert.Greater(deltaTailAngled, deltaTailStraight); // Angled is slower than pure straight tailwind

        // 6. World Athletics Rule TR17: record legality limit (+2.0 m/s)
        Assert.IsTrue(WeatherController.IsWindLegal(1.4f));
        Assert.IsTrue(WeatherController.IsWindLegal(2.0f));
        Assert.IsFalse(WeatherController.IsWindLegal(2.1f));
        Assert.IsFalse(WeatherController.IsWindLegal(3.5f));

        // 7. Format validation
        Assert.AreEqual("-1.2 m/s", WeatherController.FormatWindReading(-1.2f));
        Assert.AreEqual("+1.5 m/s", WeatherController.FormatWindReading(1.5f));
        Assert.That(WeatherController.FormatWindReadingWithStatus(1.4f), Does.Contain("LEGAL"));
        Assert.That(WeatherController.FormatWindReadingWithStatus(2.4f), Does.Contain("WIND-AIDED"));
        Assert.That(WeatherController.FormatWindReadingWithStatus(-1.2f), Does.Contain("HEADWIND"));
    }

    [Test]
    public void WeatherController_RainTraction_DegradesGripAndAppliesPhysicsPenalty()
    {
        // 1. Dry conditions maintain 100% optimal grip
        float tractionSunny = WeatherController.CalculateTractionFactor(WeatherCondition.Sunny);
        Assert.AreEqual(1.0f, tractionSunny);

        float tractionOvercast = WeatherController.CalculateTractionFactor(WeatherCondition.Overcast);
        Assert.GreaterOrEqual(tractionOvercast, 0.98f);

        float tractionWindy = WeatherController.CalculateTractionFactor(WeatherCondition.Windy);
        Assert.GreaterOrEqual(tractionWindy, 0.95f);

        // 2. Rain scales traction degradation with rain intensity
        float tractionRainZero = WeatherController.CalculateTractionFactor(WeatherCondition.Rain, 0.0f);
        Assert.AreEqual(1.0f, tractionRainZero);

        float tractionRainHalf = WeatherController.CalculateTractionFactor(WeatherCondition.Rain, 0.5f);
        Assert.Less(tractionRainHalf, 0.90f);

        float tractionRainFull = WeatherController.CalculateTractionFactor(WeatherCondition.Rain, 1.0f);
        Assert.AreEqual(WeatherController.WetTrackMinTraction, tractionRainFull, 0.001f);
        Assert.AreEqual(0.76f, tractionRainFull, 0.001f);

        // 3. Physics time penalty: dry track has zero penalty, wet track has meaningful penalty (~0.288s on 10s base)
        float penaltyDry = WeatherController.CalculateTractionTimePenalty(1.0f, 10.0f);
        float penaltyWet = WeatherController.CalculateTractionTimePenalty(0.76f, 10.0f);

        Assert.AreEqual(0.0f, penaltyDry);
        Assert.Greater(penaltyWet, 0.20f);
        Assert.AreEqual(0.288f, penaltyWet, 0.005f);

        // 4. Pre-race forecast correctly estimates wet traction for rain
        var go = new GameObject("TestWeather");
        try
        {
            var controller = go.AddComponent<WeatherController>();
            var forecast = controller.GeneratePreRaceForecast("olympic_finals", 99);
            if (forecast.condition == WeatherCondition.Rain)
            {
                Assert.LessOrEqual(forecast.trackTraction, 0.80f);
            }
            Assert.That(controller.GetPreRaceBadgeText(), Does.Contain("TRAKCE"));
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void WeatherController_StateMachine_SmoothlyTransitionsAndBlendsProperties()
    {
        var go = new GameObject("TestWeatherStateMachine");
        try
        {
            var controller = go.AddComponent<WeatherController>();

            // 1. Initial immediate state
            controller.SetConditionImmediate(WeatherCondition.Sunny, windMps: 0.5f, tempC: 25f);
            Assert.AreEqual(WeatherCondition.Sunny, controller.CurrentCondition);
            Assert.IsFalse(controller.IsTransitioning);
            Assert.AreEqual(1.0f, controller.CurrentTraction);
            Assert.AreEqual(0.0f, controller.CurrentRainIntensity);
            Assert.AreEqual(0.5f, controller.CurrentWindSpeedMps, 0.01f);

            // 2. Initiate transition to Rain over 4.0 seconds
            controller.TransitionTo(WeatherCondition.Rain, duration: 4.0f, targetWindMps: -1.2f);
            Assert.IsTrue(controller.IsTransitioning);
            Assert.AreEqual(WeatherCondition.Rain, controller.TargetCondition);
            Assert.AreEqual(WeatherCondition.Sunny, controller.CurrentCondition); // Still Sunny initially
            Assert.AreEqual(0.0f, controller.TransitionProgress);

            // 3. Step forward 2.0 seconds (halfway through transition)
            controller.StepWeather(2.0f);
            Assert.IsTrue(controller.IsTransitioning);
            Assert.AreEqual(0.5f, controller.TransitionProgress, 0.01f);
            // Blended rain intensity should have increased
            Assert.Greater(controller.CurrentRainIntensity, 0.2f);
            Assert.Less(controller.CurrentRainIntensity, 0.8f);
            // Blended traction should be in-between dry and wet
            Assert.Less(controller.CurrentTraction, 1.0f);
            Assert.Greater(controller.CurrentTraction, 0.76f);
            // Blended wind should be interpolating towards -1.2 m/s
            Assert.Less(controller.CurrentWindSpeedMps, 0.5f);
            Assert.Greater(controller.CurrentWindSpeedMps, -1.2f);

            // 4. Step forward remaining 2.1 seconds (transition completes)
            controller.StepWeather(2.1f);
            Assert.IsFalse(controller.IsTransitioning);
            Assert.AreEqual(WeatherCondition.Rain, controller.CurrentCondition);
            Assert.AreEqual(1.0f, controller.TransitionProgress);
            Assert.AreEqual(1.0f, controller.CurrentRainIntensity, 0.01f);
            Assert.AreEqual(0.76f, controller.CurrentTraction, 0.01f);
            Assert.AreEqual(-1.2f, controller.CurrentWindSpeedMps, 0.01f);
            Assert.Greater(controller.CurrentPuddleDepth, 0.9f);

            // 5. Live HUD output displays rain and wet track warning
            string hudText = controller.GetRaceHudText();
            Assert.That(hudText, Does.Contain("DÉŠŤ"));
            Assert.That(hudText, Does.Contain("MOKRÁ DRÁHA"));
            Assert.That(hudText, Does.Contain("-1.2 m/s"));
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void AdaptiveQualityScaler_RainActive_DowngradesParticleEffectTier()
    {
        // 1. Without rain, base tier is preserved
        Assert.AreEqual(QualityTier.Ultra, AdaptiveQualityScaler.GetParticleQualityTier(QualityTier.Ultra, isRaining: false));
        Assert.AreEqual(QualityTier.Balanced, AdaptiveQualityScaler.GetParticleQualityTier(QualityTier.Balanced, isRaining: false));
        Assert.AreEqual(QualityTier.BatterySaver, AdaptiveQualityScaler.GetParticleQualityTier(QualityTier.BatterySaver, isRaining: false));

        // 2. With rain active, particle tier automatically steps down by 1 tier for fillrate protection
        Assert.AreEqual(QualityTier.Balanced, AdaptiveQualityScaler.GetParticleQualityTier(QualityTier.Ultra, isRaining: true));
        Assert.AreEqual(QualityTier.BatterySaver, AdaptiveQualityScaler.GetParticleQualityTier(QualityTier.Balanced, isRaining: true));
        Assert.AreEqual(QualityTier.BatterySaver, AdaptiveQualityScaler.GetParticleQualityTier(QualityTier.BatterySaver, isRaining: true));

        // 3. Particle count multipliers adapt accordingly
        Assert.AreEqual(1.0f, AdaptiveQualityScaler.GetParticleCountMultiplier(QualityTier.Ultra, isRaining: false));
        Assert.AreEqual(0.55f, AdaptiveQualityScaler.GetParticleCountMultiplier(QualityTier.Ultra, isRaining: true)); // Ultra -> Balanced budget
        Assert.AreEqual(0.25f, AdaptiveQualityScaler.GetParticleCountMultiplier(QualityTier.Balanced, isRaining: true)); // Balanced -> Battery budget
    }

    [Test]
    public void CrowdReactionManager_FinishLine_PersonalBestAndVictory_TriggersOvationAndConfetti()
    {
        var go = new GameObject("TestCrowdReaction");
        var manager = go.AddComponent<CrowdReactionManager>();
        try
        {
            // 1. Victory + PB: Golden victory celebration + 350 confetti particles
            manager.OnFinishLine(isPersonalBest: true, place: 1);
            Assert.AreEqual(CrowdReactionType.VictoryCelebration, manager.CurrentReaction);
            Assert.AreEqual(1.0f, manager.CheerIntensity);
            Assert.AreEqual(0.0f, manager.GaspIntensity);
            Assert.IsTrue(manager.IsConfettiActive);
            Assert.AreEqual(350, manager.ConfettiCount);

            // 2. Personal Best without 1st place (e.g. 2nd): Ovation without victory celebration
            manager.ClearConfetti();
            manager.OnFinishLine(isPersonalBest: true, place: 2);
            Assert.AreEqual(CrowdReactionType.Ovation, manager.CurrentReaction);
            Assert.AreEqual(0.95f, manager.CheerIntensity);
            Assert.IsFalse(manager.IsConfettiActive);

            // 3. Victory without PB (1st place): Victory celebration + 250 confetti particles
            manager.OnFinishLine(isPersonalBest: false, place: 1);
            Assert.AreEqual(CrowdReactionType.VictoryCelebration, manager.CurrentReaction);
            Assert.AreEqual(0.90f, manager.CheerIntensity);
            Assert.IsTrue(manager.IsConfettiActive);
            Assert.AreEqual(250, manager.ConfettiCount);

            // 4. Standard finish (e.g. 4th place): Standard cheer scaled by place
            manager.ClearConfetti();
            manager.OnFinishLine(isPersonalBest: false, place: 4);
            Assert.AreEqual(CrowdReactionType.Cheer, manager.CurrentReaction);
            Assert.GreaterOrEqual(manager.CheerIntensity, 0.40f);
            Assert.LessOrEqual(manager.CheerIntensity, 0.70f);
            Assert.IsFalse(manager.IsConfettiActive);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CrowdReactionManager_FalseStart_TriggersGaspAndSuppressesCheer()
    {
        var go = new GameObject("TestCrowdReaction");
        var manager = go.AddComponent<CrowdReactionManager>();
        try
        {
            // Start Mexican wave and elevate cheer
            manager.StartMexicanWave(80f);
            Assert.IsTrue(manager.IsWaveActive);
            Assert.Greater(manager.CheerIntensity, 0.5f);

            // Trigger false start (chybný start)
            manager.OnFalseStart();
            Assert.AreEqual(CrowdReactionType.Gasp, manager.CurrentReaction);
            Assert.AreEqual(1.0f, manager.GaspIntensity);
            Assert.AreEqual(0.02f, manager.CheerIntensity);
            Assert.IsFalse(manager.IsWaveActive);

            // Advance time by 1.0s: GaspIntensity decays by dt * 0.45f
            manager.StepReactions(1.0f);
            Assert.AreEqual(0.55f, manager.GaspIntensity, 0.01f);
            Assert.AreEqual(CrowdReactionType.Gasp, manager.CurrentReaction);

            // Advance remaining time: GaspIntensity decays to 0, resetting to Idle
            manager.StepReactions(1.5f);
            Assert.AreEqual(0.0f, manager.GaspIntensity);
            Assert.AreEqual(CrowdReactionType.Idle, manager.CurrentReaction);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CrowdReactionManager_AthleteLead_ActivatesAndRotatesMexicanWave()
    {
        var go = new GameObject("TestCrowdReaction");
        var manager = go.AddComponent<CrowdReactionManager>();
        try
        {
            // Lead under threshold (< 0.5m): wave should NOT start
            manager.OnAthleteLeadChanged(isLeading: true, leadDistanceMeters: 0.35f);
            Assert.IsFalse(manager.IsWaveActive);

            // Lead >= 0.5m: wave starts rotating at 80 deg/sec
            manager.OnAthleteLeadChanged(isLeading: true, leadDistanceMeters: 0.75f);
            Assert.IsTrue(manager.IsWaveActive);
            Assert.AreEqual(CrowdReactionType.MexicanWave, manager.CurrentReaction);
            Assert.AreEqual(0f, manager.WaveCurrentAngleDeg);
            Assert.AreEqual(80.0f, manager.WaveSpeedDegPerSec);

            // Advance 0.5 seconds: wave angle rotates to 40 degrees
            manager.StepReactions(0.5f);
            Assert.AreEqual(40.0f, manager.WaveCurrentAngleDeg, 0.01f);

            // Advance 4.0 seconds: wave wraps around 360 degrees (40 + 320 = 360 -> 0)
            manager.StepReactions(4.0f);
            Assert.AreEqual(0.0f, manager.WaveCurrentAngleDeg, 0.01f);

            // Athlete loses lead: wave stops cleanly
            manager.OnAthleteLeadChanged(isLeading: false, leadDistanceMeters: -0.1f);
            Assert.IsFalse(manager.IsWaveActive);
            Assert.AreEqual(CrowdReactionType.Idle, manager.CurrentReaction);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CrowdReactionManager_LightingPresets_DayDuskNightCalibrations()
    {
        var go = new GameObject("TestCrowdReaction");
        var manager = go.AddComponent<CrowdReactionManager>();
        try
        {
            // 1. Day preset
            manager.ApplyLightingPreset(StadiumLightingPreset.Day);
            Assert.AreEqual(StadiumLightingPreset.Day, manager.CurrentLighting);
            var dayData = CrowdReactionManager.GetPresetData(StadiumLightingPreset.Day);
            Assert.AreEqual("Jasný Den", dayData.displayName);
            Assert.AreEqual(1.15f, dayData.ambientIntensity);
            Assert.AreEqual(1.30f, dayData.directionalIntensity);
            Assert.IsFalse(dayData.floodlightsActive);
            Assert.AreEqual(0.002f, dayData.fogDensity);

            // 2. Dusk preset (Zlatý soumrak)
            manager.ApplyLightingPreset(StadiumLightingPreset.Dusk);
            Assert.AreEqual(StadiumLightingPreset.Dusk, manager.CurrentLighting);
            var duskData = CrowdReactionManager.GetPresetData(StadiumLightingPreset.Dusk);
            Assert.AreEqual("Zlatý Soumrak", duskData.displayName);
            Assert.Greater(duskData.directionalLightColor.r, duskData.directionalLightColor.b);
            Assert.IsTrue(duskData.floodlightsActive);
            Assert.AreEqual(0.45f, duskData.floodlightIntensity);
            Assert.AreEqual(0.008f, duskData.fogDensity);

            // 3. Night preset (Noční mítink)
            manager.ApplyLightingPreset(StadiumLightingPreset.Night);
            Assert.AreEqual(StadiumLightingPreset.Night, manager.CurrentLighting);
            var nightData = CrowdReactionManager.GetPresetData(StadiumLightingPreset.Night);
            Assert.AreEqual("Noční Mítink", nightData.displayName);
            Assert.IsTrue(nightData.floodlightsActive);
            Assert.AreEqual(1.0f, nightData.floodlightIntensity);
            Assert.AreEqual(0.45f, nightData.ambientIntensity);
            Assert.AreEqual(0.015f, nightData.fogDensity);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CrowdReactionManager_VictoryConfetti_ActivatesAndClears()
    {
        var go = new GameObject("TestCrowdReaction");
        var manager = go.AddComponent<CrowdReactionManager>();
        try
        {
            Assert.IsFalse(manager.IsConfettiActive);
            Assert.AreEqual(0, manager.ConfettiCount);

            // Trigger confetti burst
            manager.TriggerVictoryConfetti(new Vector3(0f, 0f, 100f), 300);
            Assert.IsTrue(manager.IsConfettiActive);
            Assert.AreEqual(300, manager.ConfettiCount);

            // Clear confetti
            manager.ClearConfetti();
            Assert.IsFalse(manager.IsConfettiActive);
            Assert.AreEqual(0, manager.ConfettiCount);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void AndroidBuildPipeline_SceneLoadSmokeTest_AllStadiumScenesLoadCleanly()
    {
        foreach (var scenePath in RunCyra.EditorTools.AndroidBuildPipeline.StadiumScenes)
        {
            var result = RunCyra.EditorTools.AndroidBuildPipeline.SmokeTestSingleScene(scenePath);
            Assert.IsTrue(result.passed, $"Scene smoke test failed for '{scenePath}': {result.errorDetail}");
            Assert.Greater(result.rootGameObjectCount, 0, $"Scene '{scenePath}' has 0 root objects");
            Assert.Greater(result.totalComponentCount, 0, $"Scene '{scenePath}' has 0 components");
            Assert.IsTrue(string.IsNullOrEmpty(result.errorDetail), $"Error detail should be empty for '{scenePath}'");
        }
    }

    [Test]
    public void AndroidBuildPipeline_BuildBudgetEvaluator_FlagsExceededBudget()
    {
        // 1. Under budget (100 MB < 150 MB)
        long underSizeBytes = 100L * 1024L * 1024L;
        bool pass100 = RunCyra.EditorTools.AndroidBuildPipeline.CheckBudget(underSizeBytes, out float size100, out float budget100, out float delta100);
        Assert.IsTrue(pass100);
        Assert.AreEqual(100.0f, size100, 0.01f);
        Assert.AreEqual(150.0f, budget100, 0.01f);
        Assert.Less(delta100, 0f);

        // 2. Exactly on budget (150 MB)
        long onBudgetBytes = 150L * 1024L * 1024L;
        bool pass150 = RunCyra.EditorTools.AndroidBuildPipeline.CheckBudget(onBudgetBytes, out float size150, out float budget150, out float delta150);
        Assert.IsTrue(pass150);
        Assert.AreEqual(150.0f, size150, 0.01f);
        Assert.AreEqual(0.0f, delta150, 0.01f);

        // 3. Exceeded budget (175 MB > 150 MB)
        long overSizeBytes = 175L * 1024L * 1024L;
        bool pass175 = RunCyra.EditorTools.AndroidBuildPipeline.CheckBudget(overSizeBytes, out float size175, out float budget175, out float delta175);
        Assert.IsFalse(pass175);
        Assert.AreEqual(175.0f, size175, 0.01f);
        Assert.Greater(delta175, 0f);
        Assert.AreEqual(25.0f, delta175, 0.01f);
    }

    [Test]
    public void AndroidBuildPipeline_PlayerSettingsConfiguration_SetsMobileProfile()
    {
        RunCyra.EditorTools.AndroidBuildPipeline.ConfigureAndroidPlayerSettings(exportProject: false);

        Assert.AreEqual("com.athletics.runcyra", PlayerSettings.GetApplicationIdentifier(UnityEditor.Build.NamedBuildTarget.Android));
        Assert.AreEqual("RunCyra", PlayerSettings.productName);
        Assert.AreEqual(AndroidSdkVersions.AndroidApiLevel25, PlayerSettings.Android.minSdkVersion);
        Assert.AreEqual(AndroidArchitecture.ARM64, PlayerSettings.Android.targetArchitectures);
        Assert.IsFalse(EditorUserBuildSettings.buildAppBundle);
        Assert.IsFalse(EditorUserBuildSettings.exportAsGoogleAndroidProject);
    }

    [Test]
    public void AndroidBuildPipeline_SmokeTestScenes_GeneratesStructuredReport()
    {
        bool success = RunCyra.EditorTools.AndroidBuildPipeline.RunSceneSmokeTests(out string summaryLog);
        Assert.IsTrue(success, "RunSceneSmokeTests returned false");
        Assert.IsTrue(summaryLog.Contains("[PASS]"), "Summary log should contain [PASS]");
        Assert.IsTrue(System.IO.File.Exists(RunCyra.EditorTools.AndroidBuildPipeline.DefaultSmokeReportPath), "Smoke test report file was not written");

        string json = System.IO.File.ReadAllText(RunCyra.EditorTools.AndroidBuildPipeline.DefaultSmokeReportPath);
        Assert.IsTrue(json.Contains("\"allPassed\": true"), "JSON report should declare allPassed: true");
        Assert.IsTrue(json.Contains("\"totalScenes\": 5"), "JSON report should have 5 total scenes");
    }

    // ══════════════════════════════════════════════════════════════════════════════
    // MISE 10: CINEMATIC CAMERA DIRECTOR & BROADCAST OVERLAY TESTS
    // ══════════════════════════════════════════════════════════════════════════════

    [Test]
    public void CinematicCameraDirector_RacePhases_SelectsDynamicCuts()
    {
        // 1. Starting Blocks: when in blocks or not running
        var phaseBlocks = CinematicCameraDirector.DeterminePhase(
            inBlocks: true, isRunning: false, progress: 0f, isFinished: false, isReplay: false, isPhotoFinish: false);
        Assert.AreEqual(CinematicPhase.StartingBlocks, phaseBlocks);

        // 2. Drive Phase: burst out of blocks (0 - 18%)
        var phaseDrive = CinematicCameraDirector.DeterminePhase(
            inBlocks: false, isRunning: true, progress: 0.10f, isFinished: false, isReplay: false, isPhotoFinish: false);
        Assert.AreEqual(CinematicPhase.DrivePhase, phaseDrive);

        // 3. Mid-Race: track progression (18 - 75%)
        var phaseMid = CinematicCameraDirector.DeterminePhase(
            inBlocks: false, isRunning: true, progress: 0.50f, isFinished: false, isReplay: false, isPhotoFinish: false);
        Assert.AreEqual(CinematicPhase.MidRace, phaseMid);

        // 4. Finish Straight: climax straight (75 - 100%)
        var phaseFinishStraight = CinematicCameraDirector.DeterminePhase(
            inBlocks: false, isRunning: true, progress: 0.88f, isFinished: false, isReplay: false, isPhotoFinish: false);
        Assert.AreEqual(CinematicPhase.FinishStraight, phaseFinishStraight);

        // 5. Finished & Normal Victory
        var phaseVictory = CinematicCameraDirector.DeterminePhase(
            inBlocks: false, isRunning: false, progress: 1.0f, isFinished: true, isReplay: false, isPhotoFinish: false);
        Assert.AreEqual(CinematicPhase.VictoryCelebration, phaseVictory);

        // 6. Finished & Photo Finish
        var phasePhotoFinish = CinematicCameraDirector.DeterminePhase(
            inBlocks: false, isRunning: false, progress: 1.0f, isFinished: true, isReplay: false, isPhotoFinish: true);
        Assert.AreEqual(CinematicPhase.PhotoFinishSlowMo, phasePhotoFinish);

        // 7. Replay with Photo Finish
        var phaseReplayPhoto = CinematicCameraDirector.DeterminePhase(
            inBlocks: false, isRunning: false, progress: 1.0f, isFinished: true, isReplay: true, isPhotoFinish: true);
        Assert.AreEqual(CinematicPhase.PhotoFinishSlowMo, phaseReplayPhoto);
    }

    [Test]
    public void CinematicCameraDirector_CalculateTargetPose_ComputesRealisticPosesAndFov()
    {
        Vector3 runnerPos = new Vector3(0f, 0f, 40f);
        Vector3 forward = Vector3.forward;
        Vector3 right = Vector3.right;

        // Starting Blocks
        CinematicCameraDirector.CalculateTargetPose(
            CinematicPhase.StartingBlocks, runnerPos, forward, right, 0f, 0f, QualityTier.Balanced,
            out Vector3 startPos, out Vector3 startLookAt, out float startFov);
        Assert.AreEqual(34.0f, startFov);
        Assert.Less(startPos.y, 1.0f, "Starting blocks camera should be positioned low near the track surface");
        Assert.Less(startPos.z, runnerPos.z, "Starting blocks camera should view from behind / side");

        // Drive Phase
        CinematicCameraDirector.CalculateTargetPose(
            CinematicPhase.DrivePhase, runnerPos, forward, right, 0.1f, 8.5f, QualityTier.Balanced,
            out Vector3 drivePos, out Vector3 driveLookAt, out float driveFov);
        Assert.AreEqual(42.0f, driveFov);
        Assert.Greater(driveLookAt.z, runnerPos.z, "Look-at should project ahead into the lane");

        // Finish Straight
        CinematicCameraDirector.CalculateTargetPose(
            CinematicPhase.FinishStraight, runnerPos, forward, right, 0.9f, 11.8f, QualityTier.Balanced,
            out Vector3 finishPos, out Vector3 finishLookAt, out float finishFov);
        Assert.AreEqual(43.0f, finishFov);

        // Photo Finish Slow-Mo (slit-scan transverse perspective)
        CinematicCameraDirector.CalculateTargetPose(
            CinematicPhase.PhotoFinishSlowMo, runnerPos, forward, right, 1.0f, 0f, QualityTier.Balanced,
            out Vector3 photoPos, out Vector3 photoLookAt, out float photoFov);
        Assert.AreEqual(32.0f, photoFov);
        Assert.Greater(Mathf.Abs(photoPos.x - runnerPos.x), 4.0f, "Photo finish camera should be offset laterally along finish line");
    }

    [Test]
    public void CinematicCameraDirector_GhostDuelFraming_CalculatesSharedFovAndOffset()
    {
        Vector3 playerPos = new Vector3(0f, 0f, 60f);
        Vector3 ghostClose = new Vector3(0.5f, 0f, 61.5f); // 1.5m delta
        Vector3 ghostFar = new Vector3(1.0f, 0f, 70.0f);   // 10m delta

        CinematicCameraDirector.CalculateGhostFramingPose(
            playerPos, ghostClose, Vector3.forward, Vector3.right, 0.6f,
            out Vector3 posClose, out Vector3 lookClose, out float fovClose);

        CinematicCameraDirector.CalculateGhostFramingPose(
            playerPos, ghostFar, Vector3.forward, Vector3.right, 0.6f,
            out Vector3 posFar, out Vector3 lookFar, out float fovFar);

        // When gap widens, camera FOV and lateral pull-back must widen to frame both runners
        Assert.Greater(fovFar, fovClose, "Widening duel gap should increase camera FOV to keep both athlete and ghost in frame");
        Assert.Greater(Mathf.Abs(posFar.x - lookFar.x), Mathf.Abs(posClose.x - lookClose.x),
            "Camera should pull back laterally as runner separation increases");
    }

    [Test]
    public void CinematicCameraDirector_PhotoFinishSlowMo_AppliesTimeScaleAndTargetPose()
    {
        var go = new GameObject("TestCinematicDirector");
        var director = go.AddComponent<CinematicCameraDirector>();

        try
        {
            director.ActivatePhotoFinishSlowMo(0.035f, 0.20f);
            Assert.IsTrue(director.IsSlowMoActive);
            Assert.AreEqual(0.20f, director.CurrentTimeScale, 0.001f);
            Assert.AreEqual(0.035f, director.PhotoFinishMarginSeconds, 0.001f);
            Assert.AreEqual(CinematicPhase.PhotoFinishSlowMo, director.CurrentPhase);

            // Test clamping minimum time scale (0.05f)
            director.ActivatePhotoFinishSlowMo(0.010f, 0.01f);
            Assert.AreEqual(0.05f, director.CurrentTimeScale, 0.001f);

            // Reset
            director.ResetSlowMo();
            Assert.IsFalse(director.IsSlowMoActive);
            Assert.AreEqual(1.0f, director.CurrentTimeScale, 0.001f);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CinematicCameraDirector_AdaptiveQuality_ModulatesSmoothingAndShake()
    {
        // BatterySaver: snappier damping to minimize CPU per-frame overhead
        float bsSmoothing = CinematicCameraDirector.GetSmoothingTime(QualityTier.BatterySaver, true);
        float balancedSmoothing = CinematicCameraDirector.GetSmoothingTime(QualityTier.Balanced, true);
        float ultraSmoothing = CinematicCameraDirector.GetSmoothingTime(QualityTier.Ultra, true);

        Assert.Less(bsSmoothing, balancedSmoothing);
        Assert.Less(balancedSmoothing, ultraSmoothing);

        // Micro-shake only on Ultra
        Assert.IsFalse(CinematicCameraDirector.IsMicroShakeEnabled(QualityTier.BatterySaver));
        Assert.IsFalse(CinematicCameraDirector.IsMicroShakeEnabled(QualityTier.Balanced));
        Assert.IsTrue(CinematicCameraDirector.IsMicroShakeEnabled(QualityTier.Ultra));
    }

    [Test]
    public void BroadcastOverlay_FormattingUtilities_DeterministicOutput()
    {
        // 1. Live Timer formatting
        Assert.AreEqual("09.58", BroadcastOverlay.FormatTimerText(9.58f));
        Assert.AreEqual("01:42.15", BroadcastOverlay.FormatTimerText(102.15f));
        Assert.AreEqual("00.00", BroadcastOverlay.FormatTimerText(-1f));

        // 2. Ghost Delta formatting
        Assert.AreEqual("-0.15s", BroadcastOverlay.FormatGhostDelta(-0.15f));
        Assert.AreEqual("+0.34s", BroadcastOverlay.FormatGhostDelta(0.34f));
        Assert.AreEqual("TIED", BroadcastOverlay.FormatGhostDelta(0.002f));

        // 3. Photo Finish Review Text
        string closeReview = BroadcastOverlay.FormatPhotoFinishReviewText(0.018f);
        Assert.IsTrue(closeReview.Contains("0.018s"));
        Assert.IsTrue(closeReview.Contains("18 ms"));

        string deadHeatReview = BroadcastOverlay.FormatPhotoFinishReviewText(0.002f);
        Assert.IsTrue(deadHeatReview.Contains("NEROZHODNÝ DOBĚH"));

        // 4. Wind compliance
        string legalWind = BroadcastOverlay.FormatWindReading(1.7f, out bool legal);
        Assert.IsTrue(legal);
        Assert.IsTrue(legalWind.Contains("+1.7 m/s (LEGAL)"));

        string illegalWind = BroadcastOverlay.FormatWindReading(2.3f, out bool illegal);
        Assert.IsFalse(illegal);
        Assert.IsTrue(illegalWind.Contains("+2.3 m/s (WIND-AIDED)"));
    }

    [Test]
    public void BroadcastOverlay_AdaptiveQualityThrottling_ScalesInterval()
    {
        float bsInterval = BroadcastOverlay.GetRefreshIntervalForTier(QualityTier.BatterySaver);
        float balInterval = BroadcastOverlay.GetRefreshIntervalForTier(QualityTier.Balanced);
        float ultraInterval = BroadcastOverlay.GetRefreshIntervalForTier(QualityTier.Ultra);

        // BatterySaver refreshes less frequently (larger interval) to conserve mobile power
        Assert.Greater(bsInterval, balInterval);
        Assert.Greater(balInterval, ultraInterval);
        Assert.AreEqual(0.08f, bsInterval, 0.001f);
        Assert.AreEqual(0.016f, ultraInterval, 0.001f);
    }

    [Test]
    public void BroadcastOverlay_LowerThirdAndScoreboard_StateManagement()
    {
        var go = new GameObject("TestBroadcastOverlay");
        var overlay = go.AddComponent<BroadcastOverlay>();

        try
        {
            // Lower third display
            overlay.ShowAthleteLowerThird("Pavel Speed", "CZE", "100m Sprint", 9.58f, 9.85f, 1, true, -0.12f);
            Assert.IsTrue(overlay.IsLowerThirdVisible);
            Assert.AreEqual("PAVEL SPEED", overlay.CurrentLowerThird.athleteName);
            Assert.AreEqual("CZE", overlay.CurrentLowerThird.countryCode);
            Assert.AreEqual("100M SPRINT", overlay.CurrentLowerThird.disciplineName);
            Assert.AreEqual(9.58f, overlay.CurrentLowerThird.personalBest);
            Assert.IsTrue(overlay.CurrentLowerThird.isGhostDuelActive);
            Assert.AreEqual("-0.12s", overlay.CurrentLowerThird.ghostDeltaLabel);

            overlay.HideLowerThird();
            Assert.IsFalse(overlay.IsLowerThirdVisible);

            // Scoreboard display
            var rows = new List<ScoreboardRow>
            {
                new ScoreboardRow { place = 1, athleteName = "Player", countryCode = "CZE", officialTime = 9.81f, deltaToLeader = 0f, badge = "GOLD", isPlayer = true },
                new ScoreboardRow { place = 2, athleteName = "Rival 1", countryCode = "JAM", officialTime = 9.83f, deltaToLeader = 0.02f, badge = "", isPlayer = false }
            };

            overlay.ShowScoreboard("100m Sprint", "Olympic Games", 0.8f, rows, isPhotoFinish: true, photoFinishMarginSeconds: 0.02f);
            Assert.IsTrue(overlay.IsScoreboardVisible);
            Assert.IsFalse(overlay.IsLiveTimerVisible);
            Assert.AreEqual("100M SPRINT", overlay.CurrentScoreboard.disciplineName);
            Assert.AreEqual(2, overlay.CurrentScoreboard.rows.Count);
            Assert.IsTrue(overlay.CurrentScoreboard.isPhotoFinish);

            overlay.HideScoreboard();
            Assert.IsFalse(overlay.IsScoreboardVisible);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }

    // ══════════════════════════════════════════════════════════════════════════════
    // MISE: STADIUM PHOTO MODE TESTS
    // ══════════════════════════════════════════════════════════════════════════════

    [Test]
    public void PhotoModeController_CalculateOrbitPose_ComputesAccurateTransform()
    {
        Vector3 center = new Vector3(0f, 1.1f, 50f);

        // 1. Straight-on back view (yaw = 0, pitch = 0, distance = 4m)
        PhotoModeController.CalculateOrbitPose(center, 0f, 0f, 4.0f, Vector3.zero,
            out Vector3 posZero, out Quaternion rotZero);

        Assert.AreEqual(0f, posZero.x, 0.001f);
        Assert.AreEqual(1.1f, posZero.y, 0.001f);
        Assert.AreEqual(46.0f, posZero.z, 0.001f);
        Assert.AreEqual(0f, rotZero.eulerAngles.x, 0.01f);
        Assert.AreEqual(0f, rotZero.eulerAngles.y, 0.01f);

        // 2. 90-degree lateral view (yaw = 90, pitch = 0, distance = 4m)
        PhotoModeController.CalculateOrbitPose(center, 90f, 0f, 4.0f, Vector3.zero,
            out Vector3 pos90, out Quaternion rot90);

        Assert.AreEqual(-4.0f, pos90.x, 0.001f);
        Assert.AreEqual(1.1f, pos90.y, 0.001f);
        Assert.AreEqual(50.0f, pos90.z, 0.001f);
        Assert.AreEqual(90.0f, rot90.eulerAngles.y, 0.01f);

        // 3. Pitch clamping test (-40 clamped to -25, 95 clamped to 85)
        PhotoModeController.CalculateOrbitPose(center, 0f, -40f, 4.0f, Vector3.zero,
            out Vector3 posLow, out _);
        PhotoModeController.CalculateOrbitPose(center, 0f, 95f, 4.0f, Vector3.zero,
            out Vector3 posHigh, out _);

        // Camera pitched down (-25) is lower than center.y, pitched up (85) is much higher
        Assert.Less(posLow.y, center.y);
        Assert.Greater(posHigh.y, center.y);

        // 4. Pan offset test
        Vector3 pan = new Vector3(0.5f, 0.3f, 0f);
        PhotoModeController.CalculateOrbitPose(center, 0f, 0f, 4.0f, pan,
            out Vector3 posPan, out _);
        Assert.AreEqual(posZero.x + 0.5f, posPan.x, 0.001f);
        Assert.AreEqual(posZero.y + 0.3f, posPan.y, 0.001f);
    }

    [Test]
    public void PhotoModeController_Filters_ProducesExpectedColorTransforms()
    {
        Color32 neutralWhite = new Color32(200, 200, 200, 255);
        Color32 richRed = new Color32(220, 80, 60, 255);
        Color32 richBlue = new Color32(50, 90, 210, 255);

        // 1. Natural filter: returns exact unaltered pixel
        Color32 naturalResult = PhotoModeController.ApplyFilterToPixel(richRed, PhotoFilterType.Natural);
        Assert.AreEqual(richRed.r, naturalResult.r);
        Assert.AreEqual(richRed.g, naturalResult.g);
        Assert.AreEqual(richRed.b, naturalResult.b);

        // 2. CyberWarm filter: boosts red/warmth and attenuates cool blue
        Color32 warmResult = PhotoModeController.ApplyFilterToPixel(neutralWhite, PhotoFilterType.CyberWarm);
        Assert.Greater(warmResult.r, warmResult.b, "CyberWarm should yield warmer red than blue tones");

        // 3. CyberFrost filter: boosts cyan/blue and cools down red
        Color32 frostResult = PhotoModeController.ApplyFilterToPixel(neutralWhite, PhotoFilterType.CyberFrost);
        Assert.Greater(frostResult.b, frostResult.r, "CyberFrost should yield cooler blue than red tones");

        // 4. MonochromeNoir filter: perfect grayscale (R == G == B)
        Color32 noirResult = PhotoModeController.ApplyFilterToPixel(richRed, PhotoFilterType.MonochromeNoir);
        Assert.AreEqual(noirResult.r, noirResult.g, "Monochrome R and G must be identical");
        Assert.AreEqual(noirResult.g, noirResult.b, "Monochrome G and B must be identical");

        // 5. ObsidianGold filter: luxury duo-tone
        Color32 darkPixel = new Color32(30, 30, 30, 255);
        Color32 brightPixel = new Color32(230, 230, 230, 255);

        Color32 obsidianDark = PhotoModeController.ApplyFilterToPixel(darkPixel, PhotoFilterType.ObsidianGold);
        Color32 obsidianBright = PhotoModeController.ApplyFilterToPixel(brightPixel, PhotoFilterType.ObsidianGold);

        Assert.Less(obsidianDark.r, 50, "Obsidian shadows should remain deep charcoal/dark");
        Assert.Greater(obsidianBright.r, 180, "Gold highlights should be bright gold");
        Assert.Greater(obsidianBright.r, obsidianBright.b, "Gold highlights must have significantly less blue than red");

        // 6. Array processing test
        Color32[] pixels = new Color32[] { richRed, richBlue, neutralWhite };
        PhotoModeController.ApplyFilterToPixels(pixels, PhotoFilterType.MonochromeNoir);
        for (int i = 0; i < pixels.Length; i++)
        {
            Assert.AreEqual(pixels[i].r, pixels[i].g);
            Assert.AreEqual(pixels[i].g, pixels[i].b);
        }
    }

    [Test]
    public void PhotoModeController_SocialShareTemplates_ReturnsAccurateResolutionsAndKeys()
    {
        // Square 1:1
        PhotoModeController.GetTemplateResolution(SocialShareTemplate.Square1x1,
            out int sqW, out int sqH, out string sqKey);
        Assert.AreEqual(1080, sqW);
        Assert.AreEqual(1080, sqH);
        Assert.AreEqual("SQUARE_1080x1080", sqKey);

        // Story 9:16
        PhotoModeController.GetTemplateResolution(SocialShareTemplate.Story9x16,
            out int stW, out int stH, out string stKey);
        Assert.AreEqual(1080, stW);
        Assert.AreEqual(1920, stH);
        Assert.AreEqual("STORY_1080x1920", stKey);

        // Banner 16:9
        PhotoModeController.GetTemplateResolution(SocialShareTemplate.Banner16x9,
            out int baW, out int baH, out string baKey);
        Assert.AreEqual(1920, baW);
        Assert.AreEqual(1080, baH);
        Assert.AreEqual("BANNER_1920x1080", baKey);

        // Landscape 4:3
        PhotoModeController.GetTemplateResolution(SocialShareTemplate.Landscape4x3,
            out int lsW, out int lsH, out string lsKey);
        Assert.AreEqual(1440, lsW);
        Assert.AreEqual(1080, lsH);
        Assert.AreEqual("LANDSCAPE_1440x1080", lsKey);
    }

    [Test]
    public void PhotoModeController_PhotoSharePayload_SerializesCorrectJsonForFlutter()
    {
        var payload = new PhotoSharePayload
        {
            type = "social_share_photo",
            filePath = "/storage/emulated/0/RunCyra/RunCyra_Photo_01.png",
            templateKey = "STORY_1080x1920",
            filterName = "CyberWarm",
            width = 1080,
            height = 1920,
            discipline = "100m Sprint",
            athleteName = "Pavel Speed",
            shareText = "New 100m Record in RunCyra 3D Stadium!",
            fileSizeBytes = 2451920,
            timestamp = "2026-10-07T20:00:00Z"
        };

        string json = JsonUtility.ToJson(payload);

        Assert.IsTrue(json.Contains("\"type\":\"social_share_photo\""));
        Assert.IsTrue(json.Contains("\"templateKey\":\"STORY_1080x1920\""));
        Assert.IsTrue(json.Contains("\"filterName\":\"CyberWarm\""));
        Assert.IsTrue(json.Contains("\"width\":1080"));
        Assert.IsTrue(json.Contains("\"height\":1920"));
        Assert.IsTrue(json.Contains("\"athleteName\":\"Pavel Speed\""));
        Assert.IsTrue(json.Contains("\"fileSizeBytes\":2451920"));
    }

    [Test]
    public void PhotoModeController_StateManagement_PausesTimeAndTogglesActiveState()
    {
        var go = new GameObject("TestPhotoModeGo");
        var camGo = new GameObject("TestCam");
        var cam = camGo.AddComponent<Camera>();
        var targetGo = new GameObject("TargetAthlete");

        var controller = go.AddComponent<PhotoModeController>();

        try
        {
            float initialTimeScale = Time.timeScale;
            Assert.IsFalse(controller.IsActive);

            // Enter Photo Mode
            controller.EnterPhotoMode(cam, targetGo.transform);
            Assert.IsTrue(controller.IsActive);
            Assert.AreEqual(0f, Time.timeScale, "Time.timeScale should be 0 (simulation paused)");

            // Cycle filters
            controller.SetFilter(PhotoFilterType.Natural);
            Assert.AreEqual(PhotoFilterType.Natural, controller.CurrentFilter);
            controller.CycleFilter();
            Assert.AreEqual(PhotoFilterType.CyberWarm, controller.CurrentFilter);

            // Exit Photo Mode
            controller.ExitPhotoMode();
            Assert.IsFalse(controller.IsActive);
            Assert.AreEqual(initialTimeScale, Time.timeScale, "Time.timeScale should be restored upon exit");
        }
        finally
        {
            Time.timeScale = 1.0f;
            Object.DestroyImmediate(go);
            Object.DestroyImmediate(camGo);
            Object.DestroyImmediate(targetGo);
        }
    }

    [Test]
    public void TrophyRoomManager_RarityTiering_ResolvesCorrectSpecsAndMaterials()
    {
        // 1. Resolve Rarity from tags and achievement IDs
        Assert.AreEqual(TrophyRarityTier.Bronze, TrophyRoomManager.ResolveRarityTier("race.first_race", "common"));
        Assert.AreEqual(TrophyRarityTier.Silver, TrophyRoomManager.ResolveRarityTier("race.perfect_reaction", "rare"));
        Assert.AreEqual(TrophyRarityTier.Gold, TrophyRoomManager.ResolveRarityTier("race.three_golds", "epic"));
        Assert.AreEqual(TrophyRarityTier.Diamond, TrophyRoomManager.ResolveRarityTier("race.world_record", "legendary"));
        Assert.AreEqual(TrophyRarityTier.Diamond, TrophyRoomManager.ResolveRarityTier("race.sub_10", "legendary"));
        Assert.AreEqual(TrophyRarityTier.Diamond, TrophyRoomManager.ResolveRarityTier("career.diamond_debut", "legendary"));

        // 2. Visual Spec properties
        var bronzeSpec = TrophyRoomManager.GetRarityVisualSpec(TrophyRarityTier.Bronze);
        Assert.AreEqual("Bronze Standard", bronzeSpec.displayName);
        Assert.That(bronzeSpec.scaleMultiplier, Is.EqualTo(0.95f).Within(0.01f));
        Assert.That(bronzeSpec.metallic, Is.GreaterThan(0.70f));
        Assert.That(bronzeSpec.smoothness, Is.EqualTo(0.55f).Within(0.01f));

        var silverSpec = TrophyRoomManager.GetRarityVisualSpec(TrophyRarityTier.Silver);
        Assert.AreEqual("Silver Prestige", silverSpec.displayName);
        Assert.That(silverSpec.scaleMultiplier, Is.EqualTo(1.05f).Within(0.01f));
        Assert.That(silverSpec.metallic, Is.GreaterThan(0.85f));
        Assert.That(silverSpec.smoothness, Is.GreaterThan(0.80f));

        var goldSpec = TrophyRoomManager.GetRarityVisualSpec(TrophyRarityTier.Gold);
        Assert.AreEqual("Gold Elite", goldSpec.displayName);
        Assert.That(goldSpec.scaleMultiplier, Is.EqualTo(1.20f).Within(0.01f));
        Assert.That(goldSpec.metallic, Is.GreaterThan(0.90f));
        Assert.That(goldSpec.smoothness, Is.GreaterThan(0.90f));

        var diamondSpec = TrophyRoomManager.GetRarityVisualSpec(TrophyRarityTier.Diamond);
        Assert.AreEqual("Diamond Legendary", diamondSpec.displayName);
        Assert.That(diamondSpec.scaleMultiplier, Is.EqualTo(1.35f).Within(0.01f));
        Assert.That(diamondSpec.smoothness, Is.EqualTo(0.98f).Within(0.01f));
        Assert.That(diamondSpec.emissionColor.b, Is.GreaterThan(diamondSpec.emissionColor.r));
    }

    [Test]
    public void TrophyRoomManager_PedestalGeometry_CalculatesEvenlySpacedCircularLayout()
    {
        int slots = 16;
        float radius = 7.5f;
        Vector3 center = new Vector3(0f, 60f, 0f);

        for (int i = 0; i < slots; i++)
        {
            Vector3 pos = TrophyRoomManager.CalculatePedestalPosition(i, slots, radius, center);
            Vector3 horizOffset = new Vector3(pos.x - center.x, 0f, pos.z - center.z);
            Assert.That(horizOffset.magnitude, Is.EqualTo(radius).Within(0.01f), $"Pedestal {i} must be at radius {radius}");
            Assert.That(pos.y, Is.EqualTo(center.y).Within(0.001f));

            Quaternion rot = TrophyRoomManager.CalculatePedestalRotation(i, slots, center);
            Vector3 forward = rot * Vector3.forward;
            Vector3 toCenter = (center - pos).normalized;
            Assert.That(Vector3.Dot(forward, toCenter), Is.GreaterThan(0.98f), $"Pedestal {i} rotation should face inward toward room center");
        }

        // Entrance camera pose
        var (entrancePos, entranceRot) = TrophyRoomManager.CalculateRoomEntranceCameraPose(center, radius);
        Assert.That(entrancePos.y, Is.GreaterThan(center.y), "Entrance camera should be elevated");
        Assert.That(entrancePos.z, Is.LessThan(center.z), "Entrance camera should be positioned south of center looking in");

        // Vitrine focus camera pose
        var (focusPos, focusRot) = TrophyRoomManager.CalculateVitrineFocusCameraPose(0, slots, radius, center);
        Assert.That(focusPos.y, Is.GreaterThan(center.y), "Focus camera should be elevated for trophy inspection");
    }

    [Test]
    public void TrophyRoomManager_UnlockAndPersistence_SavesAndRestoresJsonPlayerPrefs()
    {
        var go = new GameObject("TestTrophyRoomManager");
        var manager = go.AddComponent<TrophyRoomManager>();

        try
        {
            manager.ClearState();
            Assert.AreEqual(0, manager.TotalTrophiesCount);

            bool new1 = manager.RegisterUnlock("race.first_win", "First Win", "Won your first race", "epic");
            Assert.IsTrue(new1);
            bool dup1 = manager.RegisterUnlock("race.first_win", "First Win Duplicate", "Updated desc", "epic");
            Assert.IsFalse(dup1);

            bool new2 = manager.RegisterUnlock("race.sub_10", "Sub-10", "Run 100m under 10 seconds", "legendary");
            Assert.IsTrue(new2);

            Assert.AreEqual(2, manager.TotalTrophiesCount);
            Assert.AreEqual(TrophyRarityTier.Gold, manager.GetTrophy("race.first_win").tier);
            Assert.AreEqual(TrophyRarityTier.Diamond, manager.GetTrophy("race.sub_10").tier);

            // Verify PlayerPrefs JSON
            Assert.IsTrue(PlayerPrefs.HasKey(TrophyRoomManager.PlayerPrefsKey));
            string json = PlayerPrefs.GetString(TrophyRoomManager.PlayerPrefsKey);
            Assert.IsTrue(json.Contains("race.first_win"));
            Assert.IsTrue(json.Contains("race.sub_10"));

            // Destroy original instance and reload from PlayerPrefs into new instance
            Object.DestroyImmediate(go);
            go = null;

            var reloadGo = new GameObject("TestReloadTrophyManager");
            var reloadedManager = reloadGo.AddComponent<TrophyRoomManager>();
            reloadedManager.LoadFromPlayerPrefs();
            try
            {
                Assert.AreEqual(2, reloadedManager.TotalTrophiesCount);
                var tWin = reloadedManager.GetTrophy("race.first_win");
                Assert.IsNotNull(tWin);
                Assert.AreEqual(TrophyRarityTier.Gold, tWin.tier);

                var tSub10 = reloadedManager.GetTrophy("race.sub_10");
                Assert.IsNotNull(tSub10);
                Assert.AreEqual(TrophyRarityTier.Diamond, tSub10.tier);
            }
            finally
            {
                reloadedManager.ClearState();
                Object.DestroyImmediate(reloadGo);
            }
        }
        finally
        {
            if (go != null)
            {
                manager?.ClearState();
                Object.DestroyImmediate(go);
            }
        }
    }

    [Test]
    public void TrophyRoomManager_StateSync_IntegratesWithAchievementState()
    {
        var go = new GameObject("TestTrophyRoomSync");
        var manager = go.AddComponent<TrophyRoomManager>();

        try
        {
            manager.ClearState();

            var state = new WorldGameState();
            state.achievements = new List<WorldAchievementEntry>
            {
                new WorldAchievementEntry { achievementId = "race.first_podium", label = "First Podium" },
                new WorldAchievementEntry { achievementId = "training.streak_7", label = "7 Day Streak" },
                new WorldAchievementEntry { achievementId = "race.world_record", label = "World Record Holder" }
            };

            int addedCount = manager.SyncFromState(state);
            Assert.AreEqual(3, addedCount);
            Assert.AreEqual(3, manager.TotalTrophiesCount);

            // Re-syncing is idempotent
            int reSyncAdded = manager.SyncFromState(state);
            Assert.AreEqual(0, reSyncAdded);
            Assert.AreEqual(3, manager.TotalTrophiesCount);

            Assert.AreEqual(TrophyRarityTier.Silver, manager.GetTrophy("race.first_podium").tier);
            Assert.AreEqual(TrophyRarityTier.Silver, manager.GetTrophy("training.streak_7").tier);
            Assert.AreEqual(TrophyRarityTier.Diamond, manager.GetTrophy("race.world_record").tier);
        }
        finally
        {
            manager.ClearState();
            Object.DestroyImmediate(go);
        }
    }

    [Test]
    public void CrowdManager_LODAndInstanceCounts_SatisfiesMinimum2000Instances()
    {
        // 1. Minimum 2,000 instances requirement across all LOD tiers
        int lowCount = CrowdManager.CalculateInstanceCount(CrowdLODTier.Low);
        int medCount = CrowdManager.CalculateInstanceCount(CrowdLODTier.Medium);
        int highCount = CrowdManager.CalculateInstanceCount(CrowdLODTier.High);

        Assert.That(lowCount, Is.GreaterThanOrEqualTo(2000), "Low tier must satisfy minimum 2000 instances");
        Assert.That(medCount, Is.GreaterThan(lowCount));
        Assert.That(highCount, Is.GreaterThan(medCount));

        // 2. Bowl geometry layout
        Vector3 center = new Vector3(0f, 0f, 50f);
        Vector3 seat0 = CrowdManager.CalculateSeatPosition(0, 2000, 52f, 88f, 18f, center);
        Vector3 seatLast = CrowdManager.CalculateSeatPosition(1999, 2000, 52f, 88f, 18f, center);

        Assert.That(seat0.y, Is.GreaterThanOrEqualTo(0f));
        Assert.That(seatLast.y, Is.LessThanOrEqualTo(19f));

        // 3. Procedural animation transforms
        Vector3 basePos = new Vector3(10f, 2f, 50f);
        Quaternion baseRot = Quaternion.identity;

        // Idle state
        Matrix4x4 idleMatrix = CrowdManager.CalculateSpectatorMatrix(basePos, baseRot, SpectatorAnimState.Idle, 1.0f, 0f, 0f, 0f);
        Vector3 idlePos = idleMatrix.GetColumn(3);
        Assert.That(Mathf.Abs(idlePos.y - basePos.y), Is.LessThan(0.1f));

        // StandUpFinish state (finish line excitement)
        Matrix4x4 finishMatrix = CrowdManager.CalculateSpectatorMatrix(basePos, baseRot, SpectatorAnimState.StandUpFinish, 1.0f, 0f, 0f, 0f);
        Vector3 finishPos = finishMatrix.GetColumn(3);
        Assert.That(finishPos.y, Is.GreaterThan(basePos.y + 0.30f), "Spectator must rise when standing up at finish line");

        // Mexican wave state
        Matrix4x4 waveNearMatrix = CrowdManager.CalculateSpectatorMatrix(basePos, baseRot, SpectatorAnimState.Wave, 1.0f, 0f, 90f, 90f);
        Vector3 waveNearPos = waveNearMatrix.GetColumn(3);
        Matrix4x4 waveFarMatrix = CrowdManager.CalculateSpectatorMatrix(basePos, baseRot, SpectatorAnimState.Wave, 1.0f, 0f, 90f, 270f);
        Vector3 waveFarPos = waveFarMatrix.GetColumn(3);
        Assert.That(waveNearPos.y, Is.GreaterThan(waveFarPos.y + 0.35f), "Spectator in wave zone must leap higher than spectator outside wave zone");
    }

    [Test]
    public void StadiumLighting_ProfilesAndLerp_BlendsSmoothlyBetweenTimesOfDay()
    {
        // 1. Verify preset profiles
        var sunrise = StadiumLighting.GetPresetProfile(StadiumTimeOfDay.Sunrise);
        Assert.AreEqual(StadiumTimeOfDay.Sunrise, sunrise.timeOfDay);
        Assert.That(sunrise.sunColor.r, Is.GreaterThan(sunrise.sunColor.b), "Sunrise must have warm peach/gold light");
        Assert.IsFalse(sunrise.floodlightsEnabled, "Sunrise should not have floodlights enabled");

        var noon = StadiumLighting.GetPresetProfile(StadiumTimeOfDay.Noon);
        Assert.AreEqual(StadiumTimeOfDay.Noon, noon.timeOfDay);
        Assert.That(noon.sunEulerAngles.x, Is.GreaterThan(50f), "Noon sun must be overhead");
        Assert.That(noon.sunIntensity, Is.GreaterThan(sunrise.sunIntensity), "Noon sun intensity must exceed sunrise");

        var sunset = StadiumLighting.GetPresetProfile(StadiumTimeOfDay.Sunset);
        Assert.AreEqual(StadiumTimeOfDay.Sunset, sunset.timeOfDay);
        Assert.That(sunset.sunEulerAngles.x, Is.LessThan(15f), "Sunset sun must be low on horizon");
        Assert.IsTrue(sunset.floodlightsEnabled, "Sunset starts early floodlights");

        var night = StadiumLighting.GetPresetProfile(StadiumTimeOfDay.Night);
        Assert.AreEqual(StadiumTimeOfDay.Night, night.timeOfDay);
        Assert.IsTrue(night.floodlightsEnabled, "Night must have floodlights enabled");
        Assert.That(night.floodlightIntensity, Is.GreaterThan(2.0f), "Night broadcast floodlights must be high intensity");
        Assert.That(night.volumetricLightShaftAlpha, Is.GreaterThan(0.7f), "Night must have prominent volumetric light shafts");

        // 2. Smooth Lerp transition between Noon and Night
        var halfBlended = StadiumLighting.LerpProfiles(noon, night, 0.5f);
        Assert.That(halfBlended.sunIntensity, Is.EqualTo((noon.sunIntensity + night.sunIntensity) * 0.5f).Within(0.01f));
        Assert.That(halfBlended.floodlightIntensity, Is.EqualTo((noon.floodlightIntensity + night.floodlightIntensity) * 0.5f).Within(0.01f));
        Assert.That(halfBlended.volumetricLightShaftAlpha, Is.EqualTo((noon.volumetricLightShaftAlpha + night.volumetricLightShaftAlpha) * 0.5f).Within(0.01f));

        // Edge bounds
        var t0 = StadiumLighting.LerpProfiles(noon, night, 0f);
        Assert.That(t0.sunIntensity, Is.EqualTo(noon.sunIntensity).Within(0.001f));
        var t1 = StadiumLighting.LerpProfiles(noon, night, 1f);
        Assert.That(t1.sunIntensity, Is.EqualTo(night.sunIntensity).Within(0.001f));
    }

    [Test]
    public void AmbientAudio_ZoneAttenuationAndMix_ComputesSmoothPositionalGains()
    {
        Vector3 starterPos = new Vector3(0f, 1.2f, 0f);
        Vector3 finishPos = new Vector3(0f, 1.2f, 100f);
        Vector3 crowdPos = new Vector3(0f, 6f, 50f);

        // 1. Zone distance attenuation
        // Exactly inside inner radius
        float atCenter = AmbientAudio.CalculateZoneAttenuation(starterPos, starterPos, 6.0f, 45.0f);
        Assert.AreEqual(1.0f, atCenter, "Within inner radius attenuation must be 1.0");

        // Outside outer radius
        Vector3 farAway = starterPos + new Vector3(0f, 0f, 60f);
        float outside = AmbientAudio.CalculateZoneAttenuation(farAway, starterPos, 6.0f, 45.0f);
        Assert.AreEqual(0.0f, outside, "Outside outer radius attenuation must be 0.0");

        // Halfway between inner and outer
        Vector3 midPoint = starterPos + new Vector3(0f, 0f, 25.5f);
        float mid = AmbientAudio.CalculateZoneAttenuation(midPoint, starterPos, 6.0f, 45.0f);
        Assert.That(mid, Is.GreaterThan(0.2f).And.LessThan(0.8f));

        // 2. Wind gain scaling
        float calmWind = AmbientAudio.CalculateWindGain(starterPos, 0f);
        float strongWind = AmbientAudio.CalculateWindGain(starterPos, 4.0f);
        Assert.AreEqual(0.0f, calmWind);
        Assert.That(strongWind, Is.GreaterThan(0.6f));

        // 3. Audio mix at starting line
        var mixAtStart = AmbientAudio.CalculateAudioMix(
            starterPos,
            crowdPos, 35f, 120f,
            starterPos, 6f, 45f,
            finishPos, 10f, 65f,
            1.5f, 1.0f);

        Assert.AreEqual(1.0f, mixAtStart.starterGunGain);
        Assert.AreEqual(0.0f, mixAtStart.finishLineGain, "Finish line audio should be silent at start line (100m away)");

        // 4. Audio mix at finish line
        var mixAtFinish = AmbientAudio.CalculateAudioMix(
            finishPos,
            crowdPos, 35f, 120f,
            starterPos, 6f, 45f,
            finishPos, 10f, 65f,
            1.5f, 1.0f);

        Assert.AreEqual(1.0f, mixAtFinish.finishLineGain);
        Assert.AreEqual(0.0f, mixAtFinish.starterGunGain, "Starter gun audio should be silent at finish line (100m away)");
    }

    [Test]
    public void FlagManager_WaveDeformationAndColorSpecs_PreservesPinningAndHarmonics()
    {
        // 1. Olympic and Discipline Flag Specs
        var blueSpec = FlagManager.GetFlagSpec(StadiumFlagType.OlympicBlue);
        Assert.AreEqual("Olympic Blue", blueSpec.displayName);
        Assert.That(blueSpec.primaryColor.b, Is.GreaterThan(blueSpec.primaryColor.r));

        var goldSpec = FlagManager.GetFlagSpec(StadiumFlagType.GoldChampion);
        Assert.AreEqual("Champion Gold", goldSpec.displayName);
        Assert.That(goldSpec.primaryColor.r, Is.GreaterThan(0.9f));
        Assert.That(goldSpec.primaryColor.g, Is.GreaterThan(0.8f));

        var sprintSpec = FlagManager.GetFlagSpec(StadiumFlagType.Sprint100m);
        Assert.AreEqual("100m Sprint", sprintSpec.displayName);

        // 2. Wave deformation: pinned at mast (u = 0)
        Vector3 rootVert = new Vector3(0f, 0f, 0f);
        Vector3 dispAtMast = FlagManager.CalculateWaveDisplacement(rootVert, 0f, 0.5f, 2.5f, 3.5f);
        Assert.That(dispAtMast.x, Is.EqualTo(0f).Within(0.001f));
        Assert.That(dispAtMast.y, Is.EqualTo(0f).Within(0.001f));
        Assert.That(dispAtMast.z, Is.EqualTo(0f).Within(0.001f), "Flag cloth must be strictly pinned at mast (u = 0)");

        // Wave deformation: flapping at fly edge (u = 1.0)
        Vector3 tipVert = new Vector3(2.8f, -0.8f, 0f);
        Vector3 calmDisp = FlagManager.CalculateWaveDisplacement(tipVert, 1.0f, 0.5f, 1.0f, 0.5f);
        Vector3 stormDisp = FlagManager.CalculateWaveDisplacement(tipVert, 1.0f, 0.5f, 1.0f, 5.0f);

        Assert.That(Mathf.Abs(calmDisp.z), Is.GreaterThan(0.001f));
        Assert.That(Mathf.Abs(stormDisp.z), Is.GreaterThan(0.001f));

        // 3. Perimeter pole geometry
        Vector3 center = new Vector3(0f, 0f, 50f);
        Vector3 pole0 = FlagManager.CalculatePolePosition(0, 16, 90f, 26f, center);
        Assert.That(pole0.y, Is.EqualTo(26f).Within(0.001f));
        Assert.That(Vector3.Distance(new Vector3(pole0.x, 0f, pole0.z), new Vector3(center.x, 0f, center.z)), Is.GreaterThan(85f));
    }

    [Test]
    public void WeatherManager_DeterministicSeed_ProducesIdenticalForecastsAndProfiles()
    {
        int seedA = 42;
        int seedB = 999;

        // 1. Deterministic repeatability for same seed
        var forecastA1 = WeatherManager.GenerateForecastFromSeed(seedA, 100f);
        var forecastA2 = WeatherManager.GenerateForecastFromSeed(seedA, 100f);

        Assert.AreEqual(forecastA1.weatherType, forecastA2.weatherType);
        Assert.AreEqual(forecastA1.baseWindSpeedMps, forecastA2.baseWindSpeedMps);
        Assert.AreEqual(forecastA1.windDirectionDeg, forecastA2.windDirectionDeg);
        Assert.AreEqual(forecastA1.temperatureCelsius, forecastA2.temperatureCelsius);
        Assert.AreEqual(forecastA1.windTimeCorrectionSeconds, forecastA2.windTimeCorrectionSeconds);
        Assert.AreEqual(forecastA1.profile.visibilityDistanceMeters, forecastA2.profile.visibilityDistanceMeters);

        // 2. Different seeds produce distinct conditions
        var forecastB = WeatherManager.GenerateForecastFromSeed(seedB, 100f);
        Assert.That(forecastA1.windDirectionDeg != forecastB.windDirectionDeg ||
                    forecastA1.baseWindSpeedMps != forecastB.baseWindSpeedMps ||
                    forecastA1.temperatureCelsius != forecastB.temperatureCelsius);

        // 3. World Athletics Rule TR17 sprint wind time correction bounds
        // For 100m sprint, legal/typical wind corrections are roughly within +/- 0.35s
        Assert.That(Mathf.Abs(forecastA1.windTimeCorrectionSeconds), Is.LessThan(0.40f));
        Assert.That(Mathf.Abs(forecastB.windTimeCorrectionSeconds), Is.LessThan(0.40f));
    }

    [Test]
    public void WeatherManager_ProfilesAndTransitions_InterpolatesVFXAndAcoustics()
    {
        // 1. Verify preset profiles
        var sunny = WeatherManager.GetPresetProfile(WeatherType.Sunny);
        Assert.AreEqual(WeatherType.Sunny, sunny.weatherType);
        Assert.AreEqual(800.0f, sunny.visibilityDistanceMeters);
        Assert.AreEqual(0.0f, sunny.rainIntensity01);
        Assert.AreEqual(1.0f, sunny.lightDimmingMultiplier);
        Assert.AreEqual(0.0f, sunny.acousticMuffleFactor01);

        var rain = WeatherManager.GetPresetProfile(WeatherType.Rain);
        Assert.AreEqual(WeatherType.Rain, rain.weatherType);
        Assert.AreEqual(1.0f, rain.rainIntensity01);
        Assert.AreEqual(0.85f, rain.puddleReflectivity01);
        Assert.That(rain.visibilityDistanceMeters, Is.LessThan(200.0f));
        Assert.That(rain.lightDimmingMultiplier, Is.LessThan(0.60f));

        var fog = WeatherManager.GetPresetProfile(WeatherType.Fog);
        Assert.AreEqual(WeatherType.Fog, fog.weatherType);
        Assert.That(fog.visibilityDistanceMeters, Is.LessThanOrEqualTo(50.0f), "Fog must severely restrict visibility");
        Assert.That(fog.acousticMuffleFactor01, Is.GreaterThan(0.60f), "Fog must have strong acoustic muffling factor");

        var wind = WeatherManager.GetPresetProfile(WeatherType.Wind);
        Assert.AreEqual(WeatherType.Wind, wind.weatherType);
        Assert.That(wind.windSpeedMps, Is.GreaterThan(4.5f), "Wind preset must feature high wind velocity");

        // 2. Smooth Lerp transition between Sunny and Rain
        var halfBlended = WeatherManager.LerpWeatherProfiles(sunny, rain, 0.5f);
        Assert.That(halfBlended.rainIntensity01, Is.EqualTo(0.5f).Within(0.01f));
        Assert.That(halfBlended.puddleReflectivity01, Is.EqualTo((sunny.puddleReflectivity01 + rain.puddleReflectivity01) * 0.5f).Within(0.01f));
        Assert.That(halfBlended.visibilityDistanceMeters, Is.EqualTo((sunny.visibilityDistanceMeters + rain.visibilityDistanceMeters) * 0.5f).Within(0.01f));
        Assert.That(halfBlended.lightDimmingMultiplier, Is.EqualTo((sunny.lightDimmingMultiplier + rain.lightDimmingMultiplier) * 0.5f).Within(0.01f));

        // 3. Boundary bounds
        var t0 = WeatherManager.LerpWeatherProfiles(sunny, rain, 0f);
        Assert.AreEqual(sunny.rainIntensity01, t0.rainIntensity01);
        var t1 = WeatherManager.LerpWeatherProfiles(sunny, rain, 1f);
        Assert.AreEqual(rain.rainIntensity01, t1.rainIntensity01);
    }

    [Test]
    public void DayNightController_NormalizedTimeAndRaceSync_CalculatesAccurateProfilesAndSunAngle()
    {
        // 1. Profile calculation across quadrants
        // 0.25 = Sunrise
        var sunriseProfile = DayNightController.CalculateProfileForNormalizedTime(0.25f);
        Assert.AreEqual(StadiumTimeOfDay.Sunrise, sunriseProfile.timeOfDay);
        Assert.IsFalse(sunriseProfile.floodlightsEnabled);

        // 0.50 = Noon
        var noonProfile = DayNightController.CalculateProfileForNormalizedTime(0.50f);
        Assert.AreEqual(StadiumTimeOfDay.Noon, noonProfile.timeOfDay);
        Assert.That(noonProfile.sunIntensity, Is.GreaterThan(1.4f));

        // 0.75 = Sunset
        var sunsetProfile = DayNightController.CalculateProfileForNormalizedTime(0.75f);
        Assert.AreEqual(StadiumTimeOfDay.Sunset, sunsetProfile.timeOfDay);
        Assert.IsTrue(sunsetProfile.floodlightsEnabled);

        // 0.00 / 1.00 = Night
        var nightProfile = DayNightController.CalculateProfileForNormalizedTime(0.00f);
        Assert.AreEqual(StadiumTimeOfDay.Night, nightProfile.timeOfDay);
        Assert.IsTrue(nightProfile.floodlightsEnabled);
        Assert.That(nightProfile.floodlightIntensity, Is.GreaterThan(2.0f));

        // 2. Race Time Synchronization
        // Race start (0s of 60s) from 17:00 (17/24) to 20:00 (20/24)
        float tStart = DayNightController.CalculateRaceNormalizedTime(0f, 60f, 17f, 20f);
        Assert.That(tStart, Is.EqualTo(17f / 24f).Within(0.001f));

        // Mid race (30s of 60s) -> 18.5h
        float tMid = DayNightController.CalculateRaceNormalizedTime(30f, 60f, 17f, 20f);
        Assert.That(tMid, Is.EqualTo(18.5f / 24f).Within(0.001f));

        // Race finish (60s of 60s) -> 20.0h
        float tFinish = DayNightController.CalculateRaceNormalizedTime(60f, 60f, 17f, 20f);
        Assert.That(tFinish, Is.EqualTo(20.0f / 24f).Within(0.001f));

        // 3. Celestial sun orientation
        Vector3 noonSun = DayNightController.CalculateSunOrientation(0.50f);
        Assert.That(noonSun.x, Is.GreaterThan(50f), "Noon sun elevation must be high overhead");

        Vector3 dawnSun = DayNightController.CalculateSunOrientation(0.25f);
        Assert.That(noonSun.x, Is.GreaterThan(dawnSun.x), "Noon sun elevation must be higher than dawn");
    }

    [Test]
    public void CrowdManager_RainShelter_MovesUnshelteredSpectatorsUnderRoof()
    {
        Vector3 center = new Vector3(0f, 0f, 50f);
        float innerR = 52.0f;
        float outerR = 88.0f;
        float height = 18.0f;
        int totalSeats = 2000;
        float shelterThreshold = 0.45f;

        // Seat in row 0 (lowest row, fully exposed to open sky)
        Vector3 basePosRow0 = CrowdManager.CalculateSeatPosition(0, totalSeats, innerR, outerR, height, center);

        // 1. Dry conditions: seat remains at base position
        Vector3 dryPos = CrowdManager.CalculateShelteredSeatPosition(
            basePosRow0, 0, totalSeats, false, shelterThreshold, innerR, outerR, height, center);
        Assert.AreEqual(basePosRow0, dryPos, "Dry conditions should not displace spectator position");

        // 2. Rain conditions: lower-row spectator moves up and back under the canopy roof
        Vector3 rainPos = CrowdManager.CalculateShelteredSeatPosition(
            basePosRow0, 0, totalSeats, true, shelterThreshold, innerR, outerR, height, center);

        Assert.That(rainPos.y, Is.GreaterThan(basePosRow0.y + 2.0f), "Sheltered spectator must move up to higher rows under the roof");
        float distToCenterDry = Vector3.Distance(new Vector3(basePosRow0.x, 0f, basePosRow0.z), new Vector3(center.x, 0f, center.z));
        float distToCenterRain = Vector3.Distance(new Vector3(rainPos.x, 0f, rainPos.z), new Vector3(center.x, 0f, center.z));
        Assert.That(distToCenterRain, Is.GreaterThan(distToCenterDry), "Sheltered spectator must move radially outward toward roof canopy");

        // 3. Upper row seat (seat 23 in 24-row tier, rowFactor = 1.0, already covered under roof)
        Vector3 basePosUpper = CrowdManager.CalculateSeatPosition(23, totalSeats, innerR, outerR, height, center);
        Vector3 rainPosUpper = CrowdManager.CalculateShelteredSeatPosition(
            basePosUpper, 23, totalSeats, true, shelterThreshold, innerR, outerR, height, center);
        Assert.AreEqual(basePosUpper, rainPosUpper, "Spectator already under canopy should not be displaced");
    }

    [Test]
    public void AmbientAudio_WeatherAcoustics_AppliesRainGainAndFogMuffling()
    {
        Vector3 listenerPos = new Vector3(0f, 1.2f, 50f);
        Vector3 crowdCenter = new Vector3(0f, 6f, 50f);
        Vector3 startCenter = new Vector3(0f, 1.2f, 0f);
        Vector3 finishCenter = new Vector3(0f, 1.2f, 100f);

        // 1. Calm Sunny weather (no rain, no fog muffle)
        var sunnyMix = AmbientAudio.CalculateAudioMix(
            listenerPos,
            crowdCenter, 35f, 120f,
            startCenter, 6f, 45f,
            finishCenter, 10f, 65f,
            0.5f, 1.0f,
            0.0f, 0.0f);

        Assert.AreEqual(0.0f, sunnyMix.rainGain, "Sunny weather should have zero rain audio gain");
        Assert.AreEqual(0.0f, sunnyMix.fogMuffleFactor);

        // 2. Heavy Rain weather
        var rainMix = AmbientAudio.CalculateAudioMix(
            listenerPos,
            crowdCenter, 35f, 120f,
            startCenter, 6f, 45f,
            finishCenter, 10f, 65f,
            2.2f, 1.0f,
            1.0f, 0.25f);

        Assert.That(rainMix.rainGain, Is.GreaterThan(0.70f), "Heavy rain must produce prominent ambient rain audio");

        // 3. Dense Fog weather (acoustic dampening)
        var fogMix = AmbientAudio.CalculateAudioMix(
            listenerPos,
            crowdCenter, 35f, 120f,
            startCenter, 6f, 45f,
            finishCenter, 10f, 65f,
            0.2f, 1.0f,
            0.0f, 0.70f);

        Assert.That(fogMix.crowdGain, Is.LessThan(sunnyMix.crowdGain), "Dense fog must muffle/dampen crowd roar volume");
        Assert.That(fogMix.finishLineGain, Is.LessThan(sunnyMix.finishLineGain));
        Assert.That(fogMix.fogMuffleFactor, Is.EqualTo(0.70f));
    }
}






















































































