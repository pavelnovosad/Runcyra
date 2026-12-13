using NUnit.Framework;
using UnityEngine;
using System.Collections.Generic;
using System.Reflection;

[TestFixture]
public class CharacterEquipmentManagerTests
{
    private GameObject _rootObj;
    private CharacterEquipmentManager _manager;

    [SetUp]
    public void Setup()
    {
        _rootObj = new GameObject("Athlete_Test");
        _manager = _rootObj.AddComponent<CharacterEquipmentManager>();
    }

    [TearDown]
    public void Teardown()
    {
        if (_rootObj != null)
        {
            Object.DestroyImmediate(_rootObj);
        }
    }

    [Test]
    public void AutoPopulateFromChildren_FindsMatchingPrefixes()
    {
        var top1 = new GameObject("Top_Singlet_Red").AddComponent<SkinnedMeshRenderer>();
        top1.transform.SetParent(_rootObj.transform);
        var top2 = new GameObject("Top_LongSleeve_Black").AddComponent<SkinnedMeshRenderer>();
        top2.transform.SetParent(_rootObj.transform);

        var hair1 = new GameObject("Hair_ShortCrop_Dark").AddComponent<SkinnedMeshRenderer>();
        hair1.transform.SetParent(_rootObj.transform);

        _manager.AutoPopulateFromChildren();

        Assert.AreEqual(2, _manager.equipmentCategories.Count);
        var topCat = _manager.equipmentCategories.Find(c => c.slot == EquipmentSlot.Top);
        Assert.IsNotNull(topCat);
        Assert.AreEqual(2, topCat.variants.Count);

        var hairCat = _manager.equipmentCategories.Find(c => c.slot == EquipmentSlot.Hair);
        Assert.IsNotNull(hairCat);
        Assert.AreEqual(1, hairCat.variants.Count);
    }

    [Test]
    public void EquipVariant_ActivatesCorrectVariantAndHidesOthers()
    {
        var v0 = new GameObject("Top_0").AddComponent<SkinnedMeshRenderer>();
        var v1 = new GameObject("Top_1").AddComponent<SkinnedMeshRenderer>();
        v0.transform.SetParent(_rootObj.transform);
        v1.transform.SetParent(_rootObj.transform);

        var cat = new CharacterEquipmentManager.EquipmentCategory
        {
            slot = EquipmentSlot.Top,
            variants = new List<SkinnedMeshRenderer> { v0, v1 }
        };
        _manager.equipmentCategories.Add(cat);

        // Equip variant 0
        _manager.EquipVariant(EquipmentSlot.Top, 0);
        Assert.IsTrue(v0.gameObject.activeSelf);
        Assert.IsFalse(v1.gameObject.activeSelf);

        // Equip variant 1
        _manager.EquipVariant(EquipmentSlot.Top, 1);
        Assert.IsFalse(v0.gameObject.activeSelf);
        Assert.IsTrue(v1.gameObject.activeSelf);
    }

    [Test]
    public void CycleNext_LoopsThroughAllVariants()
    {
        var v0 = new GameObject("Hair_0").AddComponent<SkinnedMeshRenderer>();
        var v1 = new GameObject("Hair_1").AddComponent<SkinnedMeshRenderer>();
        v0.transform.SetParent(_rootObj.transform);
        v1.transform.SetParent(_rootObj.transform);

        var cat = new CharacterEquipmentManager.EquipmentCategory
        {
            slot = EquipmentSlot.Hair,
            variants = new List<SkinnedMeshRenderer> { v0, v1 }
        };
        _manager.equipmentCategories.Add(cat);

        _manager.EquipVariant(EquipmentSlot.Hair, 0);
        Assert.IsTrue(v0.gameObject.activeSelf);

        _manager.NextHair();
        Assert.IsFalse(v0.gameObject.activeSelf);
        Assert.IsTrue(v1.gameObject.activeSelf);

        _manager.NextHair(); // Should wrap around to 0
        Assert.IsTrue(v0.gameObject.activeSelf);
        Assert.IsFalse(v1.gameObject.activeSelf);
    }

    [Test]
    public void RuntimeEquipmentSystem_RemapsBonesAndHandlesUnequip()
    {
        var athleteObj = new GameObject("Athlete_Runtime_Test");
        var hips = new GameObject("Hips").transform;
        hips.SetParent(athleteObj.transform);
        var spine = new GameObject("Spine").transform;
        spine.SetParent(hips);

        var baseBodyRenderer = athleteObj.AddComponent<SkinnedMeshRenderer>();
        baseBodyRenderer.rootBone = hips;
        baseBodyRenderer.bones = new[] { hips, spine };

        var runtimeSystem = athleteObj.AddComponent<RuntimeEquipmentSystem>();
        runtimeSystem.baseBodyRenderer = baseBodyRenderer;
        runtimeSystem.rootBone = hips;
        runtimeSystem.InitializeBoneMap();

        // Create mock item prefab
        var itemPrefab = new GameObject("Mock_Top_Item");
        var itemHips = new GameObject("Hips").transform;
        itemHips.SetParent(itemPrefab.transform);
        var itemSpine = new GameObject("Spine").transform;
        itemSpine.SetParent(itemHips);

        var itemSmr = itemPrefab.AddComponent<SkinnedMeshRenderer>();
        itemSmr.rootBone = itemHips;
        itemSmr.bones = new[] { itemHips, itemSpine };
        var mockMesh = new Mesh();
        itemSmr.sharedMesh = mockMesh;

        var itemSO = ScriptableObject.CreateInstance<EquipmentItemSO>();
        itemSO.itemName = "TestSinglet";
        itemSO.slot = EquipmentSlot.Top;
        itemSO.itemPrefab = itemPrefab;

        runtimeSystem.EquipItem(itemSO);

        Assert.IsTrue(runtimeSystem.HasEquipped(EquipmentSlot.Top));
        var equippedRenderer = runtimeSystem.GetEquippedRenderer(EquipmentSlot.Top);
        Assert.IsNotNull(equippedRenderer);
        Assert.AreEqual(mockMesh, equippedRenderer.sharedMesh);
        Assert.AreEqual(hips, equippedRenderer.rootBone);
        Assert.AreEqual(hips, equippedRenderer.bones[0]);
        Assert.AreEqual(spine, equippedRenderer.bones[1]);

        // Unequip
        runtimeSystem.UnequipSlot(EquipmentSlot.Top);
        Assert.IsFalse(runtimeSystem.HasEquipped(EquipmentSlot.Top));

        // Cleanup
        Object.DestroyImmediate(itemPrefab);
        Object.DestroyImmediate(mockMesh);
        Object.DestroyImmediate(itemSO);
        Object.DestroyImmediate(athleteObj);
    }

    [Test]
    public void RuntimeEquipmentSystem_RecalculatesBodyShrinkBlendShapes_Correctly()
    {
        var athleteObj = new GameObject("Athlete_BlendShape_Test");
        var hips = new GameObject("Hips").transform;
        hips.SetParent(athleteObj.transform);

        // Body mesh with BlendShape frames added via reflection to keep netstandard compatibility
        var bodyMesh = new Mesh();
        var addFrameMethod = typeof(Mesh).GetMethod("AddBlendShapeFrame", new[] { typeof(string), typeof(float), typeof(Vector3[]), typeof(Vector3[]), typeof(Vector3[]) });
        if (addFrameMethod != null)
        {
            var deltas = new[] { Vector3.forward, Vector3.forward, Vector3.forward };
            addFrameMethod.Invoke(bodyMesh, new object[] { "Shrink_Torso", 100f, deltas, null, null });
            addFrameMethod.Invoke(bodyMesh, new object[] { "Shrink_Arms", 100f, deltas, null, null });
        }

        var baseBodyRenderer = athleteObj.AddComponent<SkinnedMeshRenderer>();
        baseBodyRenderer.sharedMesh = bodyMesh;
        baseBodyRenderer.rootBone = hips;
        baseBodyRenderer.bones = new[] { hips };

        var runtimeSystem = athleteObj.AddComponent<RuntimeEquipmentSystem>();
        runtimeSystem.baseBodyRenderer = baseBodyRenderer;
        runtimeSystem.rootBone = hips;
        runtimeSystem.InitializeBoneMap();
        runtimeSystem.InitializeBlendShapeMap();

        // 1. Mock item 1: Top with Shrink_Torso = 100 and Shrink_Arms = 50
        var item1Prefab = new GameObject("Item1");
        var item1Smr = item1Prefab.AddComponent<SkinnedMeshRenderer>();
        item1Smr.bones = new[] { item1Prefab.transform };
        item1Smr.sharedMesh = new Mesh();

        var item1SO = ScriptableObject.CreateInstance<EquipmentItemSO>();
        item1SO.itemName = "TopJersey";
        item1SO.slot = EquipmentSlot.Top;
        item1SO.itemPrefab = item1Prefab;
        item1SO.bodyShrinkRules = new List<BodyShrinkRule>
        {
            new BodyShrinkRule { blendShapeName = "Shrink_Torso", weight = 100f },
            new BodyShrinkRule { blendShapeName = "Shrink_Arms", weight = 50f }
        };

        runtimeSystem.EquipItem(item1SO);

        if (bodyMesh.blendShapeCount >= 2)
        {
            Assert.AreEqual(100f, baseBodyRenderer.GetBlendShapeWeight(0));
            Assert.AreEqual(50f, baseBodyRenderer.GetBlendShapeWeight(1));
        }

        // 2. Mock item 2: Accessory that also affects Shrink_Arms with higher weight 80f
        var item2Prefab = new GameObject("Item2");
        var item2Smr = item2Prefab.AddComponent<SkinnedMeshRenderer>();
        item2Smr.bones = new[] { item2Prefab.transform };
        item2Smr.sharedMesh = new Mesh();

        var item2SO = ScriptableObject.CreateInstance<EquipmentItemSO>();
        item2SO.itemName = "ArmWarmers";
        item2SO.slot = EquipmentSlot.Accessory;
        item2SO.itemPrefab = item2Prefab;
        item2SO.bodyShrinkRules = new List<BodyShrinkRule>
        {
            new BodyShrinkRule { blendShapeName = "Shrink_Arms", weight = 80f }
        };

        runtimeSystem.EquipItem(item2SO);

        if (bodyMesh.blendShapeCount >= 2)
        {
            Assert.AreEqual(100f, baseBodyRenderer.GetBlendShapeWeight(0));
            Assert.AreEqual(80f, baseBodyRenderer.GetBlendShapeWeight(1));
        }

        // 3. Unequip top: Shrink_Torso drops to 0, Shrink_Arms remains 80f
        runtimeSystem.UnequipSlot(EquipmentSlot.Top);
        if (bodyMesh.blendShapeCount >= 2)
        {
            Assert.AreEqual(0f, baseBodyRenderer.GetBlendShapeWeight(0));
            Assert.AreEqual(80f, baseBodyRenderer.GetBlendShapeWeight(1));
        }

        // 4. Unequip accessory: Shrink_Arms drops to 0
        runtimeSystem.UnequipSlot(EquipmentSlot.Accessory);
        if (bodyMesh.blendShapeCount >= 2)
        {
            Assert.AreEqual(0f, baseBodyRenderer.GetBlendShapeWeight(0));
            Assert.AreEqual(0f, baseBodyRenderer.GetBlendShapeWeight(1));
        }

        // Cleanup
        Object.DestroyImmediate(item1Prefab);
        Object.DestroyImmediate(item1Smr.sharedMesh);
        Object.DestroyImmediate(item1SO);
        Object.DestroyImmediate(item2Prefab);
        Object.DestroyImmediate(item2Smr.sharedMesh);
        Object.DestroyImmediate(item2SO);
        Object.DestroyImmediate(bodyMesh);
        Object.DestroyImmediate(athleteObj);
    }

    [Test]
    public void AthleteBodyCustomizer_SyncsMorphsToAllActiveMeshes()
    {
        var athleteObj = new GameObject("Athlete_Customizer_Test");
        var hips = new GameObject("Hips").transform;
        hips.SetParent(athleteObj.transform);

        var bodyMesh = new Mesh();
        var addFrameMethod = typeof(Mesh).GetMethod("AddBlendShapeFrame", new[] { typeof(string), typeof(float), typeof(Vector3[]), typeof(Vector3[]), typeof(Vector3[]) });
        if (addFrameMethod != null)
        {
            var deltas = new[] { Vector3.forward, Vector3.forward, Vector3.forward };
            addFrameMethod.Invoke(bodyMesh, new object[] { "Morph_Muscular", 100f, deltas, null, null });
            addFrameMethod.Invoke(bodyMesh, new object[] { "Morph_LeanRunner", 100f, deltas, null, null });
            addFrameMethod.Invoke(bodyMesh, new object[] { "Morph_BroadShoulders", 100f, deltas, null, null });
        }

        var baseBodyRenderer = athleteObj.AddComponent<SkinnedMeshRenderer>();
        baseBodyRenderer.sharedMesh = bodyMesh;
        baseBodyRenderer.rootBone = hips;
        baseBodyRenderer.bones = new[] { hips };

        var runtimeSystem = athleteObj.AddComponent<RuntimeEquipmentSystem>();
        runtimeSystem.baseBodyRenderer = baseBodyRenderer;
        runtimeSystem.rootBone = hips;

        var customizer = athleteObj.AddComponent<AthleteBodyCustomizer>();
        customizer.SetMuscularity(70f);
        customizer.SetLeanRunner(15f);
        customizer.SetBroadShoulders(85f);
        customizer.SetHeight(1.05f);

        Assert.AreEqual(70f, customizer.muscularity);
        Assert.AreEqual(15f, customizer.leanRunner);
        Assert.AreEqual(85f, customizer.broadShoulders);
        Assert.AreEqual(1.05f, customizer.heightMultiplier);

        customizer.ApplyBodyMorphsToAllMeshes();

        if (bodyMesh.blendShapeCount >= 3)
        {
            Assert.AreEqual(70f, baseBodyRenderer.GetBlendShapeWeight(0));
            Assert.AreEqual(15f, baseBodyRenderer.GetBlendShapeWeight(1));
            Assert.AreEqual(85f, baseBodyRenderer.GetBlendShapeWeight(2));
        }

        // Cleanup
        Object.DestroyImmediate(bodyMesh);
        Object.DestroyImmediate(athleteObj);
    }

    [Test]
    public void TrackAndFieldAthleteFX_SetupDisciplineAndReleaseThrownProp_SpawnsAndAppliesVelocity()
    {
        var athleteObj = new GameObject("Athlete_FX_Test");
        athleteObj.AddComponent<RuntimeEquipmentSystem>();
        var fx = athleteObj.AddComponent<TrackAndFieldAthleteFX>();

        var rightHandSocket = new GameObject("Prop_Hand.R").transform;
        rightHandSocket.SetParent(athleteObj.transform);
        fx.rightHandPropSocket = rightHandSocket;

        var javelinPrefab = new GameObject("JavelinPrefab");
        javelinPrefab.AddComponent<Rigidbody>();
        fx.javelinPrefab = javelinPrefab;

        // 1. Setup Javelin discipline
        fx.SetupDiscipline(TrackAndFieldAthleteFX.AthleticDiscipline.Javelin_Throw);
        Assert.AreEqual(1f, fx.chalkHandsLevel);
        Assert.IsNotNull(fx.CurrentSpawnedProp);
        Assert.AreEqual(rightHandSocket, fx.CurrentSpawnedProp.transform.parent);

        var spawnedProp = fx.CurrentSpawnedProp;
        var rb = spawnedProp.GetComponent<Rigidbody>();
        rb.isKinematic = true;

        // 2. Release thrown prop
        Vector3 throwVelocity = new Vector3(0f, 8f, 28f);
        fx.effortLevel = 1.0f;
        fx.ReleaseThrownProp(throwVelocity);

        Assert.IsNull(fx.CurrentSpawnedProp);
        Assert.AreEqual(0f, fx.effortLevel);
        Assert.IsNull(spawnedProp.transform.parent);
        Assert.IsFalse(rb.isKinematic);
        Assert.AreEqual(throwVelocity, rb.linearVelocity);

        // Cleanup
        Object.DestroyImmediate(spawnedProp);
        Object.DestroyImmediate(javelinPrefab);
        Object.DestroyImmediate(athleteObj);
    }

    [Test]
    public void TrackAndFieldAthleteFX_PhysiologyAndSandLanding_UpdatesValuesAndCleans()
    {
        var athleteObj = new GameObject("Athlete_FX_Physiology_Test");
        var runtimeSystem = athleteObj.AddComponent<RuntimeEquipmentSystem>();
        var fx = athleteObj.AddComponent<TrackAndFieldAthleteFX>();

        var bodySmr = athleteObj.AddComponent<SkinnedMeshRenderer>();
        var bodyMesh = new Mesh();
        var addFrameMethod = typeof(Mesh).GetMethod("AddBlendShapeFrame", new[] { typeof(string), typeof(float), typeof(Vector3[]), typeof(Vector3[]), typeof(Vector3[]) });
        if (addFrameMethod != null)
        {
            var deltas = new[] { Vector3.forward, Vector3.forward, Vector3.forward };
            addFrameMethod.Invoke(bodyMesh, new object[] { "Breath_Heavy", 100f, deltas, null, null });
            addFrameMethod.Invoke(bodyMesh, new object[] { "Flex_Effort", 100f, deltas, null, null });
        }
        bodySmr.sharedMesh = bodyMesh;
        runtimeSystem.baseBodyRenderer = bodySmr;

        // 1. Sand landing impact
        fx.OnSandPitLanding(0.65f);
        Assert.AreEqual(0.65f, fx.sandDirtLevel, 0.001f);

        fx.OnSandPitLanding(0.50f);
        Assert.AreEqual(1.0f, fx.sandDirtLevel, 0.001f); // Clamped at 1.0

        // 2. Breathing and flexing update
        fx.fatigueLevel = 0.8f;
        fx.effortLevel = 0.9f;
        fx.sweatLevel = 0.75f;
        fx.UpdateBreathingAndMuscleFlex();
        fx.UpdateSweatAndSandShaders();

        if (bodyMesh.blendShapeCount >= 2)
        {
            // Flex weight is effortLevel * 100 = 90
            Assert.AreEqual(90f, bodySmr.GetBlendShapeWeight(1), 0.01f);
        }

        // 3. Reset clean state
        fx.ResetCleanState();
        Assert.AreEqual(0f, fx.sweatLevel);
        Assert.AreEqual(0f, fx.fatigueLevel);
        Assert.AreEqual(0f, fx.effortLevel);
        Assert.AreEqual(0f, fx.sandDirtLevel);

        // Cleanup
        Object.DestroyImmediate(bodyMesh);
        Object.DestroyImmediate(athleteObj);
    }

    [Test]
    public void WorldAthleticsJudge_ValidLanding_MeasuresDistanceRoundedDown()
    {
        var judgeObj = new GameObject("Judge_Test");
        var judge = judgeObj.AddComponent<WorldAthleticsJudge>();
        judge.throwingEvent = WorldAthleticsJudge.ThrowingEvent.Javelin;
        judge.sectorForwardDirection = Vector3.forward;

        float measuredDistance = -1f;
        judge.onValidThrowMeasured.AddListener(d => measuredDistance = d);

        // 97.479 m from apex (0,0,0) along center line -> net = 97.479 - 8.000 = 89.479 m -> floor to cm = 89.47 m
        judge.RegisterLanding(new Vector3(0f, 0f, 97.479f), isTipFirstJavelinValid: true);

        Assert.AreEqual(89.47f, measuredDistance, 0.0001f);

        // Test Discus (R = 1.25 m)
        judge.throwingEvent = WorldAthleticsJudge.ThrowingEvent.Discus;
        measuredDistance = -1f;
        // 71.258 m -> net = 71.258 - 1.250 = 70.008 m -> floor to cm = 70.00 m
        judge.RegisterLanding(new Vector3(0f, 0f, 71.258f), isTipFirstJavelinValid: true);
        Assert.AreEqual(70.00f, measuredDistance, 0.0001f);

        // Test Shot Put (R = 1.0675 m)
        judge.throwingEvent = WorldAthleticsJudge.ThrowingEvent.ShotPut;
        measuredDistance = -1f;
        // 23.0675 m -> net = 22.0000 m -> floor to cm = 22.00 m
        judge.RegisterLanding(new Vector3(0f, 0f, 23.0675f), isTipFirstJavelinValid: true);
        Assert.AreEqual(22.00f, measuredDistance, 0.0001f);

        Object.DestroyImmediate(judgeObj);
    }

    [Test]
    public void WorldAthleticsJudge_Fouls_HandledCorrectly()
    {
        var judgeObj = new GameObject("Judge_Foul_Test");
        var judge = judgeObj.AddComponent<WorldAthleticsJudge>();
        judge.throwingEvent = WorldAthleticsJudge.ThrowingEvent.Javelin;

        string foulReason = null;
        judge.onFoulThrow.AddListener(r => foulReason = r);

        // 1. Outside sector (> 14.48 deg from center line)
        // At (40, 0, 40), angle is 45 degrees
        judge.RegisterLanding(new Vector3(40f, 0f, 40f), isTipFirstJavelinValid: true);
        Assert.IsNotNull(foulReason);
        Assert.IsTrue(foulReason.Contains("Dopad mimo výseč"));

        // 2. Javelin flat landing (not tip first)
        foulReason = null;
        judge.RegisterLanding(new Vector3(0f, 0f, 60f), isTipFirstJavelinValid: false);
        Assert.IsNotNull(foulReason);
        Assert.IsTrue(foulReason.Contains("špičkou"));

        // 3. Foot foul
        foulReason = null;
        judge.ReportFootFoul();
        judge.RegisterLanding(new Vector3(0f, 0f, 60f), isTipFirstJavelinValid: true);
        Assert.IsNotNull(foulReason);
        Assert.IsTrue(foulReason.Contains("Přešlap"));

        Object.DestroyImmediate(judgeObj);
    }

    [Test]
    public void WorldAthleticsProjectile_OfficialMassAndAerodynamics_SimulatesCorrectly()
    {
        var projObj = new GameObject("Projectile_Test");
        var proj = projObj.AddComponent<WorldAthleticsProjectile>();
        proj.implementType = WorldAthleticsProjectile.ImplementType.Javelin_800g;
        proj.ConfigureOfficialMassAndInertia();

        Assert.AreEqual(0.800f, proj.Rb.mass, 0.001f);
        Assert.AreEqual(0f, proj.Rb.linearDamping);

        var judgeObj = new GameObject("Judge_Test");
        var judge = judgeObj.AddComponent<WorldAthleticsJudge>();

        // Launch javelin
        proj.Launch(30f, 35f, 2f, Vector3.forward, judge);
        Assert.IsTrue(proj.IsInFlight);
        Assert.IsFalse(proj.HasLanded);
        Assert.Greater(proj.Rb.linearVelocity.magnitude, 25f);
        Assert.AreEqual(proj.transform.forward * 25f, proj.Rb.angularVelocity);

        // Simulate one aerodynamics step
        proj.stadiumWindVelocity = new Vector3(1f, 0f, 0f);
        proj.FixedUpdate();
        Assert.IsTrue(proj.IsInFlight);

        Object.DestroyImmediate(judgeObj);
        Object.DestroyImmediate(projObj);
    }

    [Test]
    public void WorldAthleticsProjectile_JavelinTipFirstLanding_SticksAndVibrates()
    {
        var judgeObj = new GameObject("Judge_Landing_Test");
        var judge = judgeObj.AddComponent<WorldAthleticsJudge>();
        float measured = -1f;
        judge.onValidThrowMeasured.AddListener(d => measured = d);

        var projObj = new GameObject("Javelin_Landing_Test");
        var visualMesh = new GameObject("VisualMesh").transform;
        visualMesh.SetParent(projObj.transform);

        var tip = new GameObject("Tip").transform;
        tip.SetParent(projObj.transform);
        tip.localPosition = new Vector3(0f, 0f, 1.06f);

        var proj = projObj.AddComponent<WorldAthleticsProjectile>();
        proj.implementType = WorldAthleticsProjectile.ImplementType.Javelin_800g;
        proj.javelinTipTransform = tip;
        proj.visualMeshTransform = visualMesh;

        // Launch pitching downward (towards landing)
        proj.Launch(25f, -15f, 0f, Vector3.forward, judge);

        Vector3 impact = tip.position;
        proj.ProcessLanding(impact);

        Assert.IsTrue(proj.HasLanded);
        Assert.IsFalse(proj.IsInFlight);
        Assert.IsTrue(proj.Rb.isKinematic);
        Assert.AreEqual(4.5f, proj.VibrationAmplitude, 0.001f);
        Assert.Greater(measured, 0f);

        Object.DestroyImmediate(judgeObj);
        Object.DestroyImmediate(projObj);
    }

    [Test]
    public void PoleVaultController_PlantAndBending_CalculatesEnergyAndRotatesBones()
    {
        var pvObj = new GameObject("PV_Controller_Test");
        var controller = pvObj.AddComponent<PoleVaultAndHighJumpController>();

        var athleteObj = new GameObject("Athlete");
        var athleteRb = athleteObj.AddComponent<Rigidbody>();
        athleteRb.mass = 80f;
        controller.athleteRb = athleteRb;

        var boxObj = new GameObject("PlantBox");
        controller.plantBoxSocket = boxObj.transform;

        // Create 8 bones
        var bones = new Transform[8];
        for (int i = 0; i < 8; i++)
        {
            var bObj = new GameObject($"Bone_{i}");
            bObj.transform.SetParent(pvObj.transform);
            bones[i] = bObj.transform;
        }
        controller.poleBones = bones;

        // Plant pole
        controller.PlantPoleAndTakeOff(9.8f, 1.0f);
        Assert.IsTrue(controller.IsPolePlanted);
        Assert.IsTrue(controller.AttemptActive);
        Assert.Greater(athleteRb.linearVelocity.y, 8.0f);

        // Advance vault timer
        controller.VaultDuration = 1.0f;
        // Simulate middle of vault
        var simField = typeof(PoleVaultAndHighJumpController).GetField("_vaultPhaseTimer", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        if (simField != null) simField.SetValue(controller, 0.5f);

        controller.Update();
        Assert.Greater(controller.CurrentBendFactor, 0.9f);

        controller.LateUpdate();
        // Bone 4 (middle) should have parabolic rotation
        Assert.Greater(bones[4].localEulerAngles.x, 5.0f);

        // Mat landing clearance
        float clearedHeight = -1f;
        controller.currentBarHeightMeters = 6.00f;
        controller.onBarCleared.AddListener(h => clearedHeight = h);
        controller.EvaluateMatLanding();
        Assert.AreEqual(6.00f, clearedHeight);

        Object.DestroyImmediate(boxObj);
        Object.DestroyImmediate(athleteObj);
        Object.DestroyImmediate(pvObj);
    }

    [Test]
    public void HorizontalJumpSystem_LongJumpAndTripleJump_ValidatesFootworkAndMeasures()
    {
        var jumpObj = new GameObject("Jump_Test");
        var system = jumpObj.AddComponent<HorizontalJumpSystem>();

        var boardObj = new GameObject("Board");
        system.foulLineOrigin = boardObj.transform;
        system.jumpDirection = Vector3.forward;
        system.windSpeedMs = 1.5f;

        var athleteObj = new GameObject("Athlete");
        var athleteRb = athleteObj.AddComponent<Rigidbody>();

        var leftToe = new GameObject("Toes.L").transform;
        leftToe.SetParent(athleteObj.transform);
        var rightToe = new GameObject("Toes.R").transform;
        rightToe.SetParent(athleteObj.transform);
        system.leftToeBone = leftToe;
        system.rightToeBone = rightToe;

        var heel = new GameObject("Heel").transform;
        heel.SetParent(athleteObj.transform);
        heel.position = new Vector3(0f, 0f, 8.428f); // 8.428 m
        system.bodyContactBones = new[] { heel };

        float measuredDist = -1f;
        float measuredWind = -1f;
        bool isLegal = false;
        system.onValidJumpMeasured.AddListener((d, w, l) => {
            measuredDist = d;
            measuredWind = w;
            isLegal = l;
        });

        // 1. Valid Long Jump takeoff (toe behind foul line)
        leftToe.position = new Vector3(0f, 0f, -0.02f);
        system.PerformTakeoff(athleteRb, 10.5f, 21f, isLeftFoot: true);
        Assert.IsFalse(system.HasFouledOnBoard);
        Assert.IsTrue(system.IsInFinalFlight);

        system.RegisterSandPitLanding();
        Assert.AreEqual(8.42f, measuredDist, 0.001f); // Floored to cm
        Assert.AreEqual(1.5f, measuredWind, 0.001f);
        Assert.IsTrue(isLegal);

        // 2. Triple Jump rule: Hop (L) -> Step (L) -> Jump (R)
        system.discipline = HorizontalJumpSystem.JumpDiscipline.TripleJump;
        string foulMsg = null;
        system.onFoulJump.AddListener(m => foulMsg = m);

        // Hop (L)
        system.PerformTakeoff(athleteRb, 10.0f, 15f, isLeftFoot: true);
        Assert.AreEqual(1, system.TripleJumpPhase);

        // Invalid Step: tried to use Right foot instead of Left foot
        system.PerformTakeoff(athleteRb, 9.5f, 14f, isLeftFoot: false);
        Assert.IsNotNull(foulMsg);
        Assert.IsTrue(foulMsg.Contains("STEJNÉ"));

        Object.DestroyImmediate(athleteObj);
        Object.DestroyImmediate(boardObj);
        Object.DestroyImmediate(jumpObj);
    }

    [Test]
    public void TrackSprintAndHurdles_ReactionAndPhotoCell_HandlesTR16Rules()
    {
        var sprintObj = new GameObject("Sprint_Test");
        var manager = sprintObj.AddComponent<TrackSprintAndHurdlesManager>();

        float validReaction = -1f;
        string dqReason = null;
        float finishTime = -1f;

        manager.onValidReactionTime.AddListener(r => validReaction = r);
        manager.onFalseStartDQ.AddListener(r => dqReason = r);
        manager.onFinishPhotoCell.AddListener(t => finishTime = t);

        // 1. False start before gun
        manager.currentState = TrackSprintAndHurdlesManager.RaceState.Set;
        manager.AthletePushFromBlocksWithReaction(0.050f);
        Assert.AreEqual(TrackSprintAndHurdlesManager.RaceState.Disqualified, manager.currentState);
        Assert.IsNotNull(dqReason);

        // 2. False start under 100 ms (TR16.8)
        dqReason = null;
        manager.FireStarterGun();
        manager.AthletePushFromBlocksWithReaction(0.088f); // 88 ms < 100 ms
        Assert.AreEqual(TrackSprintAndHurdlesManager.RaceState.Disqualified, manager.currentState);
        Assert.IsTrue(dqReason.Contains("0.100 s"));

        // 3. Valid reaction time
        manager.FireStarterGun();
        manager.AthletePushFromBlocksWithReaction(0.142f); // 142 ms >= 100 ms
        Assert.AreEqual(0.142f, validReaction, 0.0001f);
        Assert.IsTrue(manager.HasLaunchedFromBlocks);

        // 4. Hurdle knockdown penalty
        var athleteObj = new GameObject("Athlete");
        var rb = athleteObj.AddComponent<Rigidbody>();
        rb.linearVelocity = new Vector3(0f, 0f, 10.0f);
        manager.athleteRb = rb;
        manager.hurdleKnockdownPenaltyMs = 0.85f;
        manager.OnHurdleHit();
        Assert.AreEqual(9.15f, rb.linearVelocity.z, 0.01f);

        // 5. Photo-cell rounding UP to hundredth
        manager.TriggerFinishWithTime(9.581f);
        Assert.AreEqual(9.59f, finishTime, 0.001f);

        Object.DestroyImmediate(athleteObj);
        Object.DestroyImmediate(sprintObj);
    }

    [Test]
    public void WorldAthleticsDecathlonScorer_CalculatesPoints_Accurately()
    {
        // 100m: 10.35 s -> ~1011 pts
        int p100 = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.Sprint_100m, 10.35f);
        Assert.Greater(p100, 950);
        Assert.Less(p100, 1050);

        // Long Jump: 8.00 m -> ~1060 pts
        int pLj = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.LongJump, 8.00f);
        Assert.Greater(pLj, 1000);
        Assert.Less(pLj, 1100);

        // Shot Put: 16.00 m -> ~851 pts
        int pSp = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.ShotPut, 16.00f);
        Assert.Greater(pSp, 800);
        Assert.Less(pSp, 900);

        // High Jump: 2.10 m -> ~896 pts
        int pHj = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.HighJump, 2.10f);
        Assert.Greater(pHj, 850);
        Assert.Less(pHj, 950);

        // 400m: 48.00 s -> ~909 pts
        int p400 = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.Sprint_400m, 48.00f);
        Assert.Greater(p400, 850);
        Assert.Less(p400, 950);

        // 110m Hurdles: 14.00 s -> ~975 pts
        int pHurdles = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.Hurdles_110m, 14.00f);
        Assert.Greater(pHurdles, 920);
        Assert.Less(pHurdles, 1020);

        // Discus: 50.00 m -> ~870 pts
        int pDt = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.DiscusThrow, 50.00f);
        Assert.Greater(pDt, 820);
        Assert.Less(pDt, 920);

        // Pole Vault: 5.20 m -> ~972 pts
        int pPv = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.PoleVault, 5.20f);
        Assert.Greater(pPv, 920);
        Assert.Less(pPv, 1020);

        // Javelin: 68.00 m -> ~859 pts
        int pJt = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.JavelinThrow, 68.00f);
        Assert.Greater(pJt, 800);
        Assert.Less(pJt, 900);

        // 1500m: 260.0 s (4:20.00) -> ~812 pts
        int p1500 = WorldAthleticsDecathlonScorer.CalculatePoints(WorldAthleticsDecathlonScorer.DecathlonEvent.Run_1500m, 260.0f);
        Assert.Greater(p1500, 750);
        Assert.Less(p1500, 850);
    }

    [Test]
    public void PoleVaultPhysicsController_FivePhasesAndBoneBending_SimulatesCorrectly()
    {
        var pvObj = new GameObject("PV_Physics_Test");
        var controller = pvObj.AddComponent<PoleVaultPhysicsController>();

        var athleteObj = new GameObject("Athlete");
        var athleteRb = athleteObj.AddComponent<Rigidbody>();
        controller.athleteRigidbody = athleteRb;
        controller.athleteMassKg = 80f;

        // Setup 8 bones
        var bones = new Transform[8];
        for (int i = 0; i < 8; i++)
        {
            var b = new GameObject($"PoleBone_{i}").transform;
            b.SetParent(pvObj.transform);
            bones[i] = b;
        }
        controller.poleBones = bones;

        // 1. Plant pole
        controller.PlantPoleAndTakeOff(9.8f);
        Assert.AreEqual(PoleVaultPhysicsController.VaultPhase.PolePlanted_Bending, controller.currentPhase);
        Assert.Greater(controller.StoredElasticEnergyJoules, 4000f);

        // 2. Procedural bone bending
        controller.UpdateProceduralPoleBones(1.0f);
        // Angle per bone = 105 / 8 = 13.125 deg
        Assert.AreEqual(13.125f, bones[1].localEulerAngles.x, 0.01f);

        // 3. Fast-forward to unbending catapult
        controller.BendDuration = 0.1f;
        controller.VaultTimer = 0.15f;
        controller.Update();
        Assert.AreEqual(PoleVaultPhysicsController.VaultPhase.PoleUnbending_Catapult, controller.currentPhase);

        // 4. Fast-forward to release over crossbar
        controller.UnbendDuration = 0.1f;
        controller.VaultTimer = 0.15f;
        controller.Update();
        Assert.AreEqual(PoleVaultPhysicsController.VaultPhase.BarClearance_Freefall, controller.currentPhase);
        Assert.AreEqual(0f, controller.currentPoleBendNormalized);

        Object.DestroyImmediate(athleteObj);
        Object.DestroyImmediate(pvObj);
    }

    [Test]
    public void SprintAndHorizontalJumpsManager_BlockPushOffAndJumpEvaluation_OperatesAccurately()
    {
        var managerObj = new GameObject("Sprint_Jump_Manager_Test");
        var manager = managerObj.AddComponent<SprintAndHorizontalJumpsManager>();

        float validStartReaction = -1f;
        float falseStartReaction = 999f;
        float measuredJumpDist = -1f;
        float measuredJumpWind = -1f;
        string foulMsg = null;

        manager.onLegalSprintStart.AddListener(r => validStartReaction = r);
        manager.onFalseStartDisqualified.AddListener(r => falseStartReaction = r);
        manager.onValidJumpMeasured.AddListener((d, w) => {
            measuredJumpDist = d;
            measuredJumpWind = w;
        });
        manager.onJumpFoul.AddListener(f => foulMsg = f);

        // 1. Push before gun fired -> false start
        bool pushBeforeGun = manager.RegisterBlockPushOffWithReaction(-0.010f);
        Assert.IsFalse(pushBeforeGun);
        Assert.AreEqual(-0.050f, falseStartReaction);

        // 2. Push after gun but < 0.100s -> false start
        manager.FireStartingGun();
        bool earlyPush = manager.RegisterBlockPushOffWithReaction(0.082f);
        Assert.IsFalse(earlyPush);
        Assert.AreEqual(0.082f, falseStartReaction, 0.001f);

        // 3. Legal push >= 0.100s
        bool legalPush = manager.RegisterBlockPushOffWithReaction(0.138f);
        Assert.IsTrue(legalPush);
        Assert.AreEqual(0.138f, validStartReaction, 0.001f);

        // 4. Jump evaluation: Board foul (> 0.001m past board line)
        var boardObj = new GameObject("Board");
        boardObj.transform.position = Vector3.zero;
        manager.takeoffBoardLine = boardObj.transform;
        manager.jumpRunwayDirection = Vector3.forward;
        manager.windReadingMetersPerSec = 1.4f;

        Vector3 foulToe = new Vector3(0f, 0f, 0.015f); // 1.5 cm past board
        Vector3[] marks = new[] { new Vector3(0f, 0f, 8.50f) };
        manager.EvaluateHorizontalJump(foulToe, marks);
        Assert.IsNotNull(foulMsg);
        Assert.IsTrue(foulMsg.Contains("Přešlap"));

        // 5. Jump evaluation: Legal takeoff, nearest mark measured & floored to cm
        foulMsg = null;
        Vector3 legalToe = new Vector3(0f, 0f, -0.010f); // 1.0 cm behind line
        Vector3[] multiMarks = new[] {
            new Vector3(0.2f, 0f, 8.854f), // Hand dragged behind
            new Vector3(0.0f, 0f, 8.920f)  // Feet mark
        };
        manager.EvaluateHorizontalJump(legalToe, multiMarks);
        Assert.IsNull(foulMsg);
        Assert.AreEqual(8.85f, measuredJumpDist, 0.001f); // Nearest mark 8.854 floored to 8.85 m
        Assert.AreEqual(1.4f, measuredJumpWind, 0.001f);
        Assert.IsTrue(manager.IsWindLegalForRecord);

        Object.DestroyImmediate(boardObj);
        Object.DestroyImmediate(managerObj);
    }

    [Test]
    public void AthleteSkinAndJerseyCustomizer_AppliesIdentityAndKitColors()
    {
        var go = new GameObject("AthleteCustomizer_Test");
        var customizer = go.AddComponent<AthleteSkinAndJerseyCustomizer>();

        var bodyObj = new GameObject("Body");
        customizer.bodyRenderer = bodyObj.AddComponent<SkinnedMeshRenderer>();

        var topObj = new GameObject("Top");
        customizer.topRenderer = topObj.AddComponent<SkinnedMeshRenderer>();

        var bottomObj = new GameObject("Bottom");
        customizer.bottomRenderer = bottomObj.AddComponent<SkinnedMeshRenderer>();

        var shoesObj = new GameObject("Shoes");
        customizer.shoesRenderer = shoesObj.AddComponent<SkinnedMeshRenderer>();

        var nameObj = new GameObject("BibName");
        customizer.bibAthleteNameText = nameObj.AddComponent<TMPro.TextMeshPro>();

        var numberObj = new GameObject("BibNumber");
        customizer.bibNumberAndCountry = numberObj.AddComponent<TMPro.TextMeshPro>();

        // Apply Czech kit (index 0) with surname "Šebrle" and bib 9026
        customizer.ApplyAthleteIdentity(1, -1, 0, "Šebrle", 9026);

        Assert.AreEqual("ŠEBRLE", customizer.bibAthleteNameText.text);
        Assert.AreEqual("CZE   9026", customizer.bibNumberAndCountry.text);

        // Apply Jamaican kit (index 1) with surname "Bolt" and bib 100
        customizer.ApplyAthleteIdentity(5, -1, 1, "Bolt", 100);
        Assert.AreEqual("BOLT", customizer.bibAthleteNameText.text);
        Assert.AreEqual("JAM   100", customizer.bibNumberAndCountry.text);

        Object.DestroyImmediate(shoesObj);
        Object.DestroyImmediate(bottomObj);
        Object.DestroyImmediate(topObj);
        Object.DestroyImmediate(bodyObj);
        Object.DestroyImmediate(numberObj);
        Object.DestroyImmediate(nameObj);
        Object.DestroyImmediate(go);
    }

    [Test]
    public void AthleteBiomechanicsController_StepAlternationAndChestDip()
    {
        var go = new GameObject("Biomechanics_Test");
        go.AddComponent<CharacterController>();
        var bio = go.AddComponent<AthleteBiomechanicsController>();

        var spineObj = new GameObject("Spine");
        spineObj.transform.SetParent(go.transform);
        var chestObj = new GameObject("Chest");
        chestObj.transform.SetParent(spineObj.transform);

        bio.spineBone = spineObj.transform;
        bio.chestBone = chestObj.transform;

        Assert.AreEqual(0f, bio.currentStrideFrequencyHz);

        // Step 1: Left leg (correct alternation)
        bio.ProcessStep(true);
        float freqAfterLeft = bio.currentStrideFrequencyHz;
        Assert.Greater(freqAfterLeft, 0f);

        // Step 2: Right leg (correct alternation)
        bio.ProcessStep(false);
        float freqAfterRight = bio.currentStrideFrequencyHz;
        Assert.Greater(freqAfterRight, freqAfterLeft);

        // Step 3: Right leg again (error in alternation -> penalty)
        bio.ProcessStep(false);
        Assert.Less(bio.currentStrideFrequencyHz, freqAfterRight);

        // Hurdle jump sets vertical velocity to 4.1 m/s
        bio.TriggerHurdleClearance();
        var vertVelField = typeof(AthleteBiomechanicsController).GetField("_verticalVelocity", BindingFlags.NonPublic | BindingFlags.Instance);
        Assert.IsNotNull(vertVelField);
        float vVel = (float)vertVelField.GetValue(bio);
        Assert.AreEqual(4.1f, vVel, 0.01f);

        // Trigger finish chest dip and apply torso lean
        bio.TriggerChestDip();
        bio.distanceRunMeters = 100f; // Post-drive phase
        bio.currentSpeedMetersPerSec = 10f;
        bio.ApplyProceduralTorsoLean();

        // Check chestBone rotated forwards
        Assert.AreNotEqual(Quaternion.identity, chestObj.transform.localRotation);

        Object.DestroyImmediate(chestObj);
        Object.DestroyImmediate(spineObj);
        Object.DestroyImmediate(go);
    }

    [Test]
    public void TVBroadcastAndPhotoFinish_RecordArcsAndFlightTelemetry()
    {
        var go = new GameObject("TVBroadcast_Test");
        var tv = go.AddComponent<TVBroadcastAndPhotoFinish>();

        var wrObj = new GameObject("WRLine");
        tv.worldRecordLine = wrObj.AddComponent<LineRenderer>();

        var orObj = new GameObject("ORLine");
        tv.olympicRecordLine = orObj.AddComponent<LineRenderer>();

        var pbObj = new GameObject("PBLine");
        tv.personalBestLine = pbObj.AddComponent<LineRenderer>();

        var flightObj = new GameObject("FlightArc");
        tv.flightArcLineRenderer = flightObj.AddComponent<LineRenderer>();

        // Javelin sector (28.96 deg) arcs
        tv.DrawThrowingSectorRecordArcs(Vector3.zero, Vector3.forward, 1.25f, 98.48f, 90.57f, 85.00f);
        Assert.AreEqual(25, tv.worldRecordLine.positionCount);
        Vector3 midPt = tv.worldRecordLine.GetPosition(12);
        Assert.Greater(midPt.z, 98f);

        // Jump pit straight lines
        tv.DrawJumpPitRecordLines(Vector3.zero, Vector3.forward, 3.0f, 8.95f, 8.90f, 8.35f);
        Assert.AreEqual(2, tv.worldRecordLine.positionCount);

        // Flight telemetry tracking
        var projectileObj = new GameObject("Javelin");
        projectileObj.transform.position = new Vector3(0f, 2.0f, 0f);
        tv.StartTrackingProjectile(projectileObj.transform, 30.0f); // 30 m/s = 108 km/h
        Assert.AreEqual(108f, tv.lastReleaseSpeedKmh, 0.01f);

        projectileObj.transform.position = new Vector3(0f, 12.0f, 25.0f);
        tv.UpdateFlightTelemetry();
        Assert.Greater(tv.maxFlightApexMeters, 5.0f);
        Assert.GreaterOrEqual(tv.GetFlightPointsCount(), 1);

        Object.DestroyImmediate(projectileObj);
        Object.DestroyImmediate(flightObj);
        Object.DestroyImmediate(pbObj);
        Object.DestroyImmediate(orObj);
        Object.DestroyImmediate(wrObj);
        Object.DestroyImmediate(go);
    }

    [Test]
    public void TVBroadcastAndPhotoFinish_CheckTorsoCrossedFinishLine()
    {
        var go = new GameObject("PhotoFinish_Test");
        var tv = go.AddComponent<TVBroadcastAndPhotoFinish>();

        var finishLine = new GameObject("FinishLine");
        finishLine.transform.position = new Vector3(0f, 0f, 100f);
        finishLine.transform.rotation = Quaternion.identity; // forward = (0, 0, 1)
        tv.finishLinePlane = finishLine.transform;

        var athleteChest = new GameObject("AthleteChest");
        athleteChest.transform.position = new Vector3(0f, 1.4f, 100.1f); // 10 cm past finish line

        Vector3 prevChestPos = new Vector3(0f, 1.4f, 99.7f); // 30 cm before finish line
        float raceTimerNow = 9.852f;

        bool crossed = tv.CheckTorsoCrossedFinishLine(athleteChest.transform, prevChestPos, raceTimerNow, out float exactPhotoTime);
        Assert.IsTrue(crossed);
        Assert.Greater(exactPhotoTime, 0f);
        // Time should be between raceTimerNow - deltaTime and raceTimerNow
        Assert.LessOrEqual(exactPhotoTime, raceTimerNow + 0.001f);

        // Not crossed case
        athleteChest.transform.position = new Vector3(0f, 1.4f, 99.9f);
        crossed = tv.CheckTorsoCrossedFinishLine(athleteChest.transform, prevChestPos, raceTimerNow, out float _);
        Assert.IsFalse(crossed);

        Object.DestroyImmediate(athleteChest);
        Object.DestroyImmediate(finishLine);
        Object.DestroyImmediate(go);
    }

    [Test]
    public void AthleticEquipmentSkinManager_AppliesMultiSlotSkinAndRarity()
    {
        var go = new GameObject("SkinManager_Test");
        var skinMgr = go.AddComponent<AthleticEquipmentSkinManager>();

        var hammerObj = new GameObject("HammerTarget");
        var mr = hammerObj.AddComponent<MeshRenderer>();
        var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard") ?? Shader.Find("Hidden/InternalErrorShader");
        var mat1 = new Material(shader);
        var mat2 = new Material(shader);
        var mat3 = new Material(shader);
        mr.sharedMaterials = new Material[] { mat1, mat2, mat3 };

        Assert.AreEqual(3, skinMgr.availableSkins.Count);
        Assert.IsNotNull(skinMgr.availableSkins.Find(s => s.skinId == "CARBON_STEALTH"));
        Assert.AreEqual(AthleticEquipmentSkinManager.SkinRarity.Pro_CarbonStealth, skinMgr.availableSkins.Find(s => s.skinId == "CARBON_STEALTH").rarity);

        // Apply Pro Carbon Stealth
        skinMgr.ApplySkinToEquipment(mr, "CARBON_STEALTH");

        // Apply Olympic 24K Gold
        skinMgr.ApplySkinToEquipment(mr, "OLYMPIC_GOLD_WR");

        // Apply Diamond League Neon
        skinMgr.ApplySkinToEquipment(mr, "DIAMOND_NEON");

        // Non-existent skin gracefully does nothing
        skinMgr.ApplySkinToEquipment(mr, "UNKNOWN_SKIN_ID");

        Object.DestroyImmediate(mat1);
        Object.DestroyImmediate(mat2);
        Object.DestroyImmediate(mat3);
        Object.DestroyImmediate(hammerObj);
        Object.DestroyImmediate(go);
    }

    [Test]
    public void StadiumSurfaceFootstepAndImpactFX_DetectsSurfacesAndParticleTriggers()
    {
        var go = new GameObject("SurfaceFX_Test");
        var fx = go.AddComponent<StadiumSurfaceFootstepAndImpactFX>();
        fx.audioSource = go.AddComponent<AudioSource>();

        var chalkObj = new GameObject("ChalkPS");
        fx.chalkPuffParticles = chalkObj.AddComponent<ParticleSystem>();

        var sandObj = new GameObject("SandPS");
        fx.sandBurstParticles = sandObj.AddComponent<ParticleSystem>();

        var turfObj = new GameObject("TurfPS");
        fx.turfDivotParticles = turfObj.AddComponent<ParticleSystem>();

        // Trigger particle events
        fx.TriggerChalkHandClapFX(new Vector3(0f, 1.4f, 0f));
        fx.TriggerHeavyTurfImpactFX(new Vector3(0f, 0f, 25f));

        // Test surface detection
        var floor = new GameObject("Floor_TakeoffBoard");
        var col = floor.AddComponent<BoxCollider>();
        col.size = new Vector3(2f, 0.1f, 2f);
        col.center = Vector3.zero;
        floor.transform.position = Vector3.zero;

        var foot = new GameObject("Foot");
        foot.transform.position = new Vector3(0f, 0.05f, 0f);

        // Wood Takeoff Board
        fx.OnSpikeFootstep(foot.transform);
        Assert.AreEqual(StadiumSurfaceFootstepAndImpactFX.StadiumSurfaceType.WoodTakeoffBoard, fx.lastDetectedSurface);

        // Sand Pit
        floor.name = "Floor_SandPit";
        fx.OnSpikeFootstep(foot.transform);
        Assert.AreEqual(StadiumSurfaceFootstepAndImpactFX.StadiumSurfaceType.SandPit, fx.lastDetectedSurface);

        // Throwing Circle
        floor.name = "Floor_ThrowingCircle";
        fx.OnSpikeFootstep(foot.transform);
        Assert.AreEqual(StadiumSurfaceFootstepAndImpactFX.StadiumSurfaceType.ConcreteThrowingCircle, fx.lastDetectedSurface);

        Object.DestroyImmediate(foot);
        Object.DestroyImmediate(floor);
        Object.DestroyImmediate(turfObj);
        Object.DestroyImmediate(sandObj);
        Object.DestroyImmediate(chalkObj);
        Object.DestroyImmediate(go);
    }

    [Test]
    public void StadiumGPUCrowdAndAtmosphere_GeneratesBatchesAndSwitchesStates()
    {
        var go = new GameObject("Crowd_Test");
        var crowd = go.AddComponent<StadiumGPUCrowdAndAtmosphere>();
        crowd.totalSpectators = 2500;
        crowd.GenerateStadiumBowlCrowd();

        // 2500 spectators in batches of 1023 -> 3 batches
        Assert.AreEqual(3, crowd.BatchCount);
        Assert.AreEqual(2500, crowd.SpectatorCount);

        // State changes
        crowd.currentState = StadiumGPUCrowdAndAtmosphere.CrowdState.SilenceBeforeGun;
        Assert.AreEqual(StadiumGPUCrowdAndAtmosphere.CrowdState.SilenceBeforeGun, crowd.currentState);

        crowd.currentState = StadiumGPUCrowdAndAtmosphere.CrowdState.RhythmicClapForJumper;
        crowd.rhythmicClapFrequencyHz = 2.4f;
        Assert.AreEqual(StadiumGPUCrowdAndAtmosphere.CrowdState.RhythmicClapForJumper, crowd.currentState);

        crowd.currentState = StadiumGPUCrowdAndAtmosphere.CrowdState.MexicanWave;
        Assert.AreEqual(StadiumGPUCrowdAndAtmosphere.CrowdState.MexicanWave, crowd.currentState);

        crowd.currentState = StadiumGPUCrowdAndAtmosphere.CrowdState.WorldRecordFrenzy;
        Assert.AreEqual(StadiumGPUCrowdAndAtmosphere.CrowdState.WorldRecordFrenzy, crowd.currentState);

        crowd.UpdateCrowdAudioAndFlashbulbs();
        crowd.UpdateAndRenderCrowdBatches();

        Object.DestroyImmediate(go);
    }

    [Test]
    public void RealTimeSandPitDeformer_ImprintsCraterAndRakesSmooth()
    {
        var go = new GameObject("SandPit_Test");
        var mf = go.AddComponent<MeshFilter>();
        var deformer = go.AddComponent<RealTimeSandPitDeformer>();

        // Create a 21x21 grid mesh
        var mesh = new Mesh();
        int resolution = 21;
        var verts = new Vector3[resolution * resolution];
        for (int z = 0; z < resolution; z++)
        {
            for (int x = 0; x < resolution; x++)
            {
                float vx = (x / (float)(resolution - 1) - 0.5f) * 4f; // -2 to +2
                float vz = (z / (float)(resolution - 1) - 0.5f) * 6f; // -3 to +3
                verts[z * resolution + x] = new Vector3(vx, 0f, vz);
            }
        }
        mesh.vertices = verts;
        mf.mesh = mesh;

        deformer.craterRadius = 0.5f;
        deformer.maxCraterDepth = 0.12f;
        deformer.rimHeapHeight = 0.05f;
        deformer.InitializeIfNeeded();

        // Landing impact at origin
        deformer.ImprintLandingCrater(Vector3.zero, Vector3.forward);

        var deformed = deformer.GetCurrentVertices();
        bool foundDepression = false;
        bool foundHeap = false;

        foreach (var v in deformed)
        {
            if (v.y < -0.01f) foundDepression = true;
            if (v.y > 0.005f) foundHeap = true;
        }

        Assert.IsTrue(foundDepression, "Should find depressed vertices in sand crater.");
        Assert.IsTrue(foundHeap, "Should find elevated rim heap around sand crater.");

        // Rake sand smooth
        deformer.RakeSandSmooth();
        var raked = deformer.GetCurrentVertices();
        foreach (var v in raked)
        {
            Assert.AreEqual(0f, v.y, 0.0001f);
        }

        Object.DestroyImmediate(mesh);
        Object.DestroyImmediate(go);
    }

    [Test]
    public void AthleteFacialAndGazeController_UpdatesWeightsAndGaze()
    {
        var go = new GameObject("Facial_Test");
        var controller = go.AddComponent<AthleteFacialAndGazeController>();
        var fx = go.AddComponent<TrackAndFieldAthleteFX>();
        controller.athleteFX = fx;

        var bodyObj = new GameObject("BodyRenderer");
        var smr = bodyObj.AddComponent<SkinnedMeshRenderer>();
        var mesh = new Mesh();
        mesh.vertices = new Vector3[] { Vector3.zero, Vector3.up, Vector3.right };
        smr.sharedMesh = mesh;
        controller.bodyAndHeadRenderer = smr;

        var basePrefab = Resources.Load<GameObject>("Models/Modular_Athlete/Athlete_Base");
        if (basePrefab != null)
        {
            var inst = Object.Instantiate(basePrefab);
            var instSmr = inst.GetComponentInChildren<SkinnedMeshRenderer>();
            if (instSmr != null && instSmr.sharedMesh != null)
            {
                controller.bodyAndHeadRenderer = instSmr;
                controller.InitializeBlendShapeIndices();
                Assert.AreNotEqual(-1, controller.RoarIndex);
                Assert.AreNotEqual(-1, controller.FocusIndex);
                Assert.AreNotEqual(-1, controller.PantIndex);
            }
            Object.DestroyImmediate(inst);
            controller.bodyAndHeadRenderer = smr;
        }

        // High effort -> Roar weight should increase
        fx.effortLevel = 0.95f;
        fx.fatigueLevel = 0.1f;
        controller.Update();

        Assert.Greater(controller.roarEffortWeight, 0f);

        // High fatigue -> Panting weight should increase
        fx.effortLevel = 0.2f;
        fx.fatigueLevel = 0.85f;
        controller.roarEffortWeight = 0f;
        controller.Update();

        Assert.Greater(controller.pantingWeight, 0f);

        Object.DestroyImmediate(mesh);
        Object.DestroyImmediate(bodyObj);
        Object.DestroyImmediate(go);
    }

    [Test]
    public void DecathlonAIOpponent_AppliesArchetypeAndTactics()
    {
        var go = new GameObject("AIOpponent_Test");
        go.AddComponent<RuntimeEquipmentSystem>();
        var customizer = go.AddComponent<AthleteBodyCustomizer>();
        var ai = go.AddComponent<DecathlonAIOpponent>();
        ai.bodyCustomizer = customizer;

        // 1. Explosive Sprinter Jumper
        ai.archetype = DecathlonAIOpponent.AthleteArchetype.ExplosiveSprinterJumper;
        ai.ApplyArchetypePhysique();
        Assert.AreEqual(65f, customizer.muscularity);
        Assert.AreEqual(0.99f, customizer.heightMultiplier);

        // 2. Heavy Power Thrower
        ai.archetype = DecathlonAIOpponent.AthleteArchetype.HeavyPowerThrower;
        ai.ApplyArchetypePhysique();
        Assert.AreEqual(98f, customizer.muscularity);
        Assert.AreEqual(1.06f, customizer.heightMultiplier);

        // 3. Reaction Time Simulation
        float reaction = ai.SimulateBlockReactionTime(false);
        Assert.GreaterOrEqual(reaction, 0.08f);
        Assert.LessOrEqual(reaction, 0.25f);

        // 4. Tactical Decisions: 3rd attempt with no valid mark -> must play safe
        ai.bestValidMarkInCurrentEvent = 0f;
        ai.DecideFieldAttemptTactics(3, out float powerSafe, out float boardOffsetSafe, out bool foulSafe);
        Assert.IsFalse(foulSafe);
        Assert.Less(boardOffsetSafe, 0f); // Safe offset behind the board

        // 5. Tactical Decisions: 3rd attempt with a solid mark -> go all out risk
        ai.bestValidMarkInCurrentEvent = 8.15f;
        ai.DecideFieldAttemptTactics(3, out float powerRisk, out float boardOffsetRisk, out bool _);
        Assert.GreaterOrEqual(powerRisk, ai.skillRating * 0.95f);

        Object.DestroyImmediate(go);
    }

    [Test]
    public void StadiumWeatherAndTournamentRules_ManagesWeatherClockAndScorecard()
    {
        var go = new GameObject("Rules_Test");
        var rules = go.AddComponent<StadiumWeatherAndTournamentRules>();

        // 1. Dynamic Wind and Windsock
        rules.baseWindSpeedMps = 2.0f;
        rules.windGustAmplitudeMps = 1.0f;
        var windsock = new GameObject("WindsockTransform");
        rules.windsockTransform = windsock.transform;
        rules.UpdateDynamicWindAndWindsock();
        Assert.Greater(rules.currentWindVector.magnitude, 0.1f);

        // 2. 60s Shot Clock
        rules.StartAttemptShotClock(60f);
        Assert.IsTrue(rules.isClockRunning);
        Assert.AreEqual(60f, rules.remainingAttemptTimeSec);

        rules.UpdateFieldEventShotClock(15f);
        Assert.AreEqual(45f, rules.remainingAttemptTimeSec, 0.01f);

        rules.UpdateFieldEventShotClock(50f);
        Assert.IsFalse(rules.isClockRunning);
        Assert.LessOrEqual(rules.remainingAttemptTimeSec, 0f);

        // 3. Vertical Jump Scorecard Rules (O, X, XXO, XXX)
        var card = new StadiumWeatherAndTournamentRules.VerticalJumpScorecard
        {
            athleteName = "J. SOTOMAYOR"
        };

        // Cleared 2.25m on attempt 1 (O)
        rules.RecordVerticalJumpAttempt(card, 2.25f, true, 1);
        Assert.AreEqual(2.25f, card.bestClearedHeightMeters);
        Assert.AreEqual(1, card.attemptsAtBestHeight);
        Assert.AreEqual(0, card.consecutiveMisses);
        Assert.IsFalse(card.isEliminated);

        // Cleared 2.30m on attempt 3 (XXO)
        rules.RecordVerticalJumpAttempt(card, 2.30f, true, 3);
        Assert.AreEqual(2.30f, card.bestClearedHeightMeters);
        Assert.AreEqual(3, card.attemptsAtBestHeight);
        Assert.AreEqual(0, card.consecutiveMisses);
        Assert.IsFalse(card.isEliminated);

        // 3 consecutive misses at 2.35m (XXX) -> eliminated
        rules.RecordVerticalJumpAttempt(card, 2.35f, false, 1);
        Assert.AreEqual(1, card.consecutiveMisses);
        Assert.IsFalse(card.isEliminated);

        rules.RecordVerticalJumpAttempt(card, 2.35f, false, 2);
        Assert.AreEqual(2, card.consecutiveMisses);
        Assert.IsFalse(card.isEliminated);

        rules.RecordVerticalJumpAttempt(card, 2.35f, false, 3);
        Assert.AreEqual(3, card.consecutiveMisses);
        Assert.IsTrue(card.isEliminated);
        Assert.AreEqual(2.30f, card.bestClearedHeightMeters); // Retains best cleared height

        Object.DestroyImmediate(windsock);
        Object.DestroyImmediate(go);
    }

    [Test]
    public void AthleteCareerAndPeriodization_WeeklyTrainingAndFormSimulation_WorksCorrectly()
    {
        var athleteGo = new GameObject("Athlete_Periodization_Test");
        athleteGo.AddComponent<CharacterController>();
        var locomotion = athleteGo.AddComponent<AthleteBiomechanicsController>();
        var bodyCustomizer = athleteGo.AddComponent<AthleteBodyCustomizer>();
        var career = athleteGo.AddComponent<AthleteCareerAndPeriodization>();

        career.locomotionController = locomotion;
        career.bodyCustomizer = bodyCustomizer;

        // Initial values
        career.explosivePower = 65f;
        career.chronicFitness = 40f;
        career.acuteFatigue = 15f;
        bodyCustomizer.muscularity = 20f;
        bodyCustomizer.broadShoulders = 15f;

        // 1. Heavy Strength Training (Olympic Barbell & Prowler Sled)
        career.ExecuteWeeklyTraining(AthleteCareerAndPeriodization.WeeklyTrainingFocus.HeavyStrengthAndPower);

        Assert.AreEqual(2, career.currentSeasonWeek);
        Assert.Greater(career.explosivePower, 65f);
        Assert.Greater(bodyCustomizer.muscularity, 20f);
        Assert.Greater(bodyCustomizer.broadShoulders, 15f);
        Assert.Greater(career.acuteFatigue, 15f);

        // 2. Pre-Race Tapering / Recovery
        float fatigueBeforeTaper = career.acuteFatigue;
        career.ExecuteWeeklyTraining(AthleteCareerAndPeriodization.WeeklyTrainingFocus.PreRaceTapering_Recovery);

        Assert.AreEqual(3, career.currentSeasonWeek);
        Assert.Less(career.acuteFatigue, fatigueBeforeTaper);
        Assert.Greater(career.currentSportingForm, 0f);

        // 3. Applying attributes to stride physics
        career.ApplyAttributesToAthleteController();
        Assert.Greater(locomotion.maxStrideLengthMeters, 2.0f);
        Assert.Greater(locomotion.maxStrideFrequencyHz, 4.2f);

        Object.DestroyImmediate(athleteGo);
    }

    [Test]
    public void BiomechanicalInjurySystem_HamstringStrainAndShoulderOverload_PenalizesAndHeals()
    {
        var athleteGo = new GameObject("Athlete_Injury_Test");
        athleteGo.AddComponent<CharacterController>();
        var locomotion = athleteGo.AddComponent<AthleteBiomechanicsController>();
        var career = athleteGo.AddComponent<AthleteCareerAndPeriodization>();
        var injurySystem = athleteGo.AddComponent<BiomechanicalInjurySystem>();

        var hamstringWrap = new GameObject("Injury_Hamstring_Wrap_R");
        hamstringWrap.transform.SetParent(athleteGo.transform);
        hamstringWrap.SetActive(false);

        var shoulderKTape = new GameObject("Injury_Shoulder_KTape_R");
        shoulderKTape.transform.SetParent(athleteGo.transform);
        shoulderKTape.SetActive(false);

        injurySystem.locomotionController = locomotion;
        injurySystem.careerPeriodization = career;
        injurySystem.hamstringWrapRight = hamstringWrap;
        injurySystem.shoulderKTapeRight = shoulderKTape;

        locomotion.maxStrideLengthMeters = 2.40f;
        career.throwingTechnique = 80f;

        // 1. Evaluate risk under sub-threshold vs sprint speeds
        float lowSpeedRisk = injurySystem.EvaluateHamstringStrainRisk(9.5f, 0.9f, 80f);
        Assert.AreEqual(0f, lowSpeedRisk, 0.001f);

        float highSpeedRisk = injurySystem.EvaluateHamstringStrainRisk(11.2f, 0.8f, 75f);
        Assert.Greater(highSpeedRisk, 0.45f);

        // 2. Sustain Hamstring Strain
        injurySystem.SustainHamstringStrain();
        Assert.IsTrue(injurySystem.hasHamstringStrain);
        Assert.IsTrue(hamstringWrap.activeSelf);
        Assert.AreEqual(2.40f * (1.0f - 0.08f), locomotion.maxStrideLengthMeters, 0.01f);

        // 3. Sustain Throwing Shoulder Overload
        injurySystem.SustainThrowingShoulderOverload();
        Assert.IsTrue(injurySystem.hasShoulderOverload);
        Assert.IsTrue(shoulderKTape.activeSelf);
        Assert.AreEqual(72.5f, career.throwingTechnique, 0.01f);

        // 4. Full Physiotherapy Healing
        injurySystem.FullPhysiotherapyHeal();
        Assert.IsFalse(injurySystem.hasHamstringStrain);
        Assert.IsFalse(injurySystem.hasShoulderOverload);
        Assert.IsFalse(hamstringWrap.activeSelf);
        Assert.IsFalse(shoulderKTape.activeSelf);
        Assert.AreEqual(2.40f, locomotion.maxStrideLengthMeters, 0.01f);

        Object.DestroyImmediate(athleteGo);
    }

    [Test]
    public void VictoryCeremonyDirector_PlacesMedalistsAndRaisesFlags_WorksCorrectly()
    {
        var ceremonyGo = new GameObject("Victory_Ceremony_Test");
        var director = ceremonyGo.AddComponent<VictoryCeremonyDirector>();

        var goldSpot = new GameObject("GoldSpot").transform;
        goldSpot.position = new Vector3(0f, 0.50f, 0f);
        var silverSpot = new GameObject("SilverSpot").transform;
        silverSpot.position = new Vector3(-1.2f, 0.35f, 0f);
        var bronzeSpot = new GameObject("BronzeSpot").transform;
        bronzeSpot.position = new Vector3(1.2f, 0.20f, 0f);

        director.goldPodiumSpot = goldSpot;
        director.silverPodiumSpot = silverSpot;
        director.bronzePodiumSpot = bronzeSpot;

        var goldFlag = new GameObject("GoldFlag").transform;
        goldFlag.localPosition = Vector3.zero;
        director.goldFlagTransform = goldFlag;
        director.flagMaxRaiseHeight = 5.0f;
        director.anthemDuration = 30f;

        var trophyGo = new GameObject("Stadium_Victory_Trophy");
        trophyGo.SetActive(false);
        director.victoryTrophy = trophyGo;

        // Setup 3 medalist athlete game objects with Olympic Medals
        var a1 = new GameObject("Athlete_Gold");
        var m1 = new GameObject("Accessory_OlympicMedal");
        m1.transform.SetParent(a1.transform);
        m1.AddComponent<MeshRenderer>();
        m1.SetActive(false);

        var a2 = new GameObject("Athlete_Silver");
        var m2 = new GameObject("Accessory_OlympicMedal");
        m2.transform.SetParent(a2.transform);
        m2.AddComponent<MeshRenderer>();
        m2.SetActive(false);

        var a3 = new GameObject("Athlete_Bronze");
        var m3 = new GameObject("Accessory_OlympicMedal");
        m3.transform.SetParent(a3.transform);
        m3.AddComponent<MeshRenderer>();
        m3.SetActive(false);

        // 1. Place individual medalist
        director.PlaceMedalistOnPodium(a1, 1);
        Assert.AreEqual(goldSpot.position, a1.transform.position);
        Assert.IsTrue(m1.activeSelf);

        director.PlaceMedalistOnPodium(a2, 2);
        Assert.AreEqual(silverSpot.position, a2.transform.position);
        Assert.IsTrue(m2.activeSelf);

        director.PlaceMedalistOnPodium(a3, 3);
        Assert.AreEqual(bronzeSpot.position, a3.transform.position);
        Assert.IsTrue(m3.activeSelf);

        // 2. Start ceremony
        director.StartCeremony(a1, a2, a3);
        Assert.IsTrue(director.isCeremonyActive);
        Assert.IsTrue(trophyGo.activeSelf);

        // 3. End ceremony
        director.EndCeremony();
        Assert.IsFalse(director.isCeremonyActive);

        Object.DestroyImmediate(a1);
        Object.DestroyImmediate(a2);
        Object.DestroyImmediate(a3);
        Object.DestroyImmediate(trophyGo);
        Object.DestroyImmediate(goldSpot.gameObject);
        Object.DestroyImmediate(silverSpot.gameObject);
        Object.DestroyImmediate(bronzeSpot.gameObject);
        Object.DestroyImmediate(goldFlag.gameObject);
        Object.DestroyImmediate(ceremonyGo);
    }

    [Test]
    public void OlympicParkFlowingWater_UVAnimationAndFloatingDrift_WorksCorrectly()
    {
        var waterGo = new GameObject("Park_FlowingRiver_Test");
        waterGo.AddComponent<MeshRenderer>();
        var water = waterGo.AddComponent<OlympicParkFlowingWater>();

        var floaterGo = new GameObject("FloatingLeaf");
        floaterGo.transform.position = new Vector3(0f, 0f, 0f);
        water.floatingObjects.Add(floaterGo.transform);
        water.worldStreamDirection = Vector3.forward;
        water.streamSpeedMetersPerSec = 2.0f;

        water.AnimateWaterSurfaceScroll();
        water.SimulateFloatingBuoyancyAndDrift();

        // Floater should drift along Z (forward)
        Assert.GreaterOrEqual(floaterGo.transform.position.z, 0f);

        Object.DestroyImmediate(floaterGo);
        Object.DestroyImmediate(waterGo);
    }

    [Test]
    public void OlympicParkWildlifeEcosystem_FlockCrittersAndSwimmers_SimulateAndFlee()
    {
        var ecoGo = new GameObject("WildlifeEcosystem_Test");
        var eco = ecoGo.AddComponent<OlympicParkWildlifeEcosystem>();

        var birdPrefab = new GameObject("BirdPrefab");
        birdPrefab.AddComponent<MeshFilter>();
        birdPrefab.AddComponent<SkinnedMeshRenderer>();

        var critterPrefab = new GameObject("CritterPrefab");

        var treeObj = new GameObject("ParkTreeTrunk");
        treeObj.transform.position = new Vector3(15f, 0f, 15f);

        eco.birdPrefab = birdPrefab;
        eco.birdCount = 5;
        eco.groundAnimalPrefab = critterPrefab;
        eco.groundAnimalCount = 4;
        eco.parkTreeTrunks = new Transform[] { treeObj.transform };

        var athleteGo = new GameObject("Athlete_Runner");
        athleteGo.transform.position = new Vector3(100f, 0f, 100f); // Initially far away
        eco.athleteTransform = athleteGo.transform;

        eco.InitializeEcosystem();

        Assert.AreEqual(5, eco.ActiveBirdCount);
        Assert.AreEqual(4, eco.ActiveCritterCount);

        // Move athlete right next to the first critter to scare it
        var firstCritter = eco.Critters[0];
        athleteGo.transform.position = firstCritter.tr.position + new Vector3(1.0f, 0f, 1.0f);

        eco.UpdateGroundCritters();
        Assert.IsTrue(firstCritter.isFleeing);
        Assert.AreEqual(treeObj.transform.position, firstCritter.targetPos);

        // Update bird boids without errors
        eco.UpdateBirdBoids();
        Assert.IsFalse(float.IsNaN(eco.Birds[0].velocity.x));

        Object.DestroyImmediate(athleteGo);
        Object.DestroyImmediate(treeObj);
        Object.DestroyImmediate(critterPrefab);
        Object.DestroyImmediate(birdPrefab);
        Object.DestroyImmediate(ecoGo);
    }

    [Test]
    public void ParkTreesWindSync_SwaySynchronizationWithStadiumWeather_BendsTrees()
    {
        var weatherGo = new GameObject("Weather_Test");
        var weather = weatherGo.AddComponent<StadiumWeatherAndTournamentRules>();
        weather.currentWindVector = new Vector3(4.5f, 0f, 2.0f); // Strong stadium wind

        var treesGo = new GameObject("Trees_Test");
        var windSync = treesGo.AddComponent<ParkTreesWindSync>();
        windSync.stadiumWeather = weather;

        var tree1 = new GameObject("Tree_1").transform;
        tree1.position = new Vector3(5f, 0f, 5f);
        var tree2 = new GameObject("Tree_2").transform;
        tree2.position = new Vector3(10f, 0f, 10f);

        windSync.parkTrees = new Transform[] { tree1, tree2 };
        windSync.maxTreeSwayDegrees = 8.0f;

        windSync.InitializeRotations();
        Assert.AreEqual(2, windSync.InitialRotations.Length);

        windSync.ApplyWindSway();

        // Trees should have rotated away from identity / initial rotation due to strong wind
        float angle1 = Quaternion.Angle(windSync.InitialRotations[0], tree1.localRotation);
        Assert.Greater(angle1, 0.05f);

        Object.DestroyImmediate(tree1.gameObject);
        Object.DestroyImmediate(tree2.gameObject);
        Object.DestroyImmediate(treesGo);
        Object.DestroyImmediate(weatherGo);
    }

    [Test]
    public void LabMoltenLavaController_FlowAnimationAndHeatRadiation_IncreasesAthleteSweat()
    {
        var lavaGo = new GameObject("Lab_Lava_Test");
        lavaGo.AddComponent<MeshRenderer>();
        var lavaCtrl = lavaGo.AddComponent<LabMoltenLavaController>();

        var athleteGo = new GameObject("Athlete_Sweat_Test");
        athleteGo.AddComponent<CharacterEquipmentManager>();
        athleteGo.AddComponent<RuntimeEquipmentSystem>();
        var athleteFX = athleteGo.AddComponent<TrackAndFieldAthleteFX>();
        athleteFX.sweatLevel = 0.1f;

        // Position athlete 4m from lava (well within 12m heatRadiationRadiusMeters)
        athleteGo.transform.position = lavaGo.transform.position + new Vector3(4f, 0f, 0f);
        lavaCtrl.nearbyAthleteFX = athleteFX;
        lavaCtrl.heatRadiationRadiusMeters = 12f;

        lavaCtrl.UpdateMoltenFlowAndThermalGlow();
        lavaCtrl.ApplyRadiantHeatToNearbyAthlete();

        Assert.Greater(athleteFX.sweatLevel, 0.1f);

        Object.DestroyImmediate(athleteGo);
        Object.DestroyImmediate(lavaGo);
    }

    [Test]
    public void LabStormLightningGenerator_FractalBoltPathAndThunderDelay_CalculatesCorrectly()
    {
        var lightningGo = new GameObject("Lightning_Test");
        var gen = lightningGo.AddComponent<LabStormLightningGenerator>();
        var lineRenderer = lightningGo.AddComponent<LineRenderer>();

        Vector3 start = new Vector3(0f, 80f, 0f);
        Vector3 end = new Vector3(0f, 10f, 0f);

        gen.GenerateJaggedBoltPath(lineRenderer, start, end, segments: 16, jaggedness: 4.0f);

        Assert.AreEqual(17, lineRenderer.positionCount);
        // Start and end positions should be exact
        Assert.AreEqual(start, lineRenderer.GetPosition(0));
        Assert.AreEqual(end, lineRenderer.GetPosition(16));

        // Physics delay of thunder calculation: 343 m/s
        float delay1 = LabStormLightningGenerator.CalculateSpeedOfSoundDelay(343f);
        Assert.AreEqual(1.0f, delay1, 0.01f);

        float delay2 = LabStormLightningGenerator.CalculateSpeedOfSoundDelay(686f);
        Assert.AreEqual(2.0f, delay2, 0.01f);

        float delay0 = LabStormLightningGenerator.CalculateSpeedOfSoundDelay(0f);
        Assert.AreEqual(0f, delay0, 0.001f);

        Object.DestroyImmediate(lightningGo);
    }

    [Test]
    public void ParkFountainsAndDayNightManager_DayNightCycleAndFountainJets_TogglesLightingAndJets()
    {
        var mgrGo = new GameObject("DayNight_Test");
        var mgr = mgrGo.AddComponent<ParkFountainsAndDayNightManager>();

        var sunLight = new GameObject("Sun").AddComponent<Light>();
        sunLight.type = LightType.Directional;
        mgr.sunDirectionalLight = sunLight;

        var lampLight = new GameObject("Lamp").AddComponent<Light>();
        lampLight.enabled = false;
        mgr.parkStreetLampLights = new Light[] { lampLight };

        var fountainLight = new GameObject("FountainLight").AddComponent<Light>();
        fountainLight.enabled = false;
        mgr.fountainUnderwaterLights = new Light[] { fountainLight };

        var stadiumLight = new GameObject("StadiumFloodlight").AddComponent<Light>();
        stadiumLight.enabled = false;
        mgr.stadiumFloodlightTowers = new Light[] { stadiumLight };

        var fountainJet = new GameObject("FountainJet").AddComponent<ParticleSystem>();
        mgr.centerGeyserJets = new ParticleSystem[] { fountainJet };

        // 1. Daytime: 12:00 (Noon) -> Sun high, night lights OFF
        mgr.timeOfDayHours = 12.0f;
        mgr.UpdateSunAndDayNightLighting();

        Assert.IsFalse(mgr.NightLightsActive);
        Assert.IsFalse(lampLight.enabled);
        Assert.IsFalse(fountainLight.enabled);
        Assert.IsFalse(stadiumLight.enabled);
        Assert.Greater(sunLight.intensity, 0.7f);

        // 2. Night: 22:00 (10 PM) -> Sun below horizon, night lights ON
        mgr.timeOfDayHours = 22.0f;
        mgr.UpdateSunAndDayNightLighting();

        Assert.IsTrue(mgr.NightLightsActive);
        Assert.IsTrue(lampLight.enabled);
        Assert.IsTrue(fountainLight.enabled);
        Assert.IsTrue(stadiumLight.enabled);

        // 3. Fountain water jet pressure pulsation
        mgr.UpdateFountainWaterJets();
        Assert.Greater(fountainJet.main.startSpeed.constant, 0f);

        Object.DestroyImmediate(fountainJet.gameObject);
        Object.DestroyImmediate(stadiumLight.gameObject);
        Object.DestroyImmediate(fountainLight.gameObject);
        Object.DestroyImmediate(lampLight.gameObject);
        Object.DestroyImmediate(sunLight.gameObject);
        Object.DestroyImmediate(mgrGo);
    }

    [Test]
    public void ShopAndLabUIManager_PurchasesAndEquipsItems_AppliesBonuses()
    {
        var mgrGo = new GameObject("ShopLab_Test");
        var shopMgr = mgrGo.AddComponent<ShopAndLabUIManager>();

        var athleteGo = new GameObject("Athlete_Test");
        athleteGo.AddComponent<CharacterController>();
        var locomotion = athleteGo.AddComponent<AthleteBiomechanicsController>();
        var poleCtrl = athleteGo.AddComponent<PoleVaultPhysicsController>();
        var injury = athleteGo.AddComponent<BiomechanicalInjurySystem>();

        var shopPanel = new GameObject("ShopPanel");
        var labPanel = new GameObject("LabPanel");
        shopMgr.shop2DUIPanel = shopPanel;
        shopMgr.laboratory2DUIPanel = labPanel;

        shopMgr.athleteLocomotion = locomotion;
        shopMgr.poleVaultController = poleCtrl;
        shopMgr.injurySystem = injury;

        shopMgr.InitializeDefaultCatalogIfEmpty();
        shopMgr.playerMoney = 1000;

        // 1. Panel toggle
        shopMgr.OpenShopUI(true);
        Assert.IsTrue(shopPanel.activeSelf);
        Assert.IsFalse(labPanel.activeSelf);

        shopMgr.OpenLaboratoryUI(true);
        Assert.IsTrue(labPanel.activeSelf);
        Assert.IsFalse(shopPanel.activeSelf);

        // 2. Insufficient funds check ($6000 item with $1000 balance)
        shopMgr.BuyOrEquipShopItem("SPIKES_AIR_CARBON");
        var spikesAir = shopMgr.shopItems.Find(x => x.itemId == "SPIKES_AIR_CARBON");
        Assert.IsFalse(spikesAir.isPurchased);

        // 3. Award prize money and purchase item
        shopMgr.AwardPrizeMoneyAndResearch(15000, 500);
        Assert.AreEqual(16000, shopMgr.playerMoney);

        shopMgr.BuyOrEquipShopItem("SPIKES_AIR_CARBON");
        Assert.IsTrue(spikesAir.isPurchased);
        Assert.IsTrue(spikesAir.isEquipped);
        Assert.AreEqual(10000, shopMgr.playerMoney); // 16000 - 6000

        // Old club spikes should be unequipped
        var spikesClub = shopMgr.shopItems.Find(x => x.itemId == "SPIKES_CLUB");
        Assert.IsFalse(spikesClub.isEquipped);

        // Locomotion maxStrideLengthMeters should have gained +0.16m
        Assert.AreEqual(2.25f + 0.16f, locomotion.maxStrideLengthMeters, 0.01f);

        // 4. Purchase vaulting pole
        shopMgr.BuyOrEquipShopItem("POLE_CATAPULT");
        var pole = shopMgr.shopItems.Find(x => x.itemId == "POLE_CATAPULT");
        Assert.IsTrue(pole.isPurchased);
        Assert.IsTrue(pole.isEquipped);
        Assert.AreEqual(1.15f + 0.11f, poleCtrl.energyConversionEfficiency, 0.01f);

        Object.DestroyImmediate(shopPanel);
        Object.DestroyImmediate(labPanel);
        Object.DestroyImmediate(athleteGo);
        Object.DestroyImmediate(mgrGo);
    }

    [Test]
    public void ShopAndLabUIManager_UpgradesLabSkillsAndCryoChamber_AppliesScientificBenefits()
    {
        var mgrGo = new GameObject("ShopLab_Skills_Test");
        var shopMgr = mgrGo.AddComponent<ShopAndLabUIManager>();

        var athleteGo = new GameObject("Athlete_Skills_Test");
        athleteGo.AddComponent<CharacterController>();
        var locomotion = athleteGo.AddComponent<AthleteBiomechanicsController>();
        var career = athleteGo.AddComponent<AthleteCareerAndPeriodization>();
        var injury = athleteGo.AddComponent<BiomechanicalInjurySystem>();

        shopMgr.athleteLocomotion = locomotion;
        shopMgr.careerAndFatigue = career;
        shopMgr.injurySystem = injury;

        shopMgr.InitializeDefaultCatalogIfEmpty();
        shopMgr.playerMoney = 2000;
        shopMgr.playerResearchPoints = 500;

        // 1. Upgrade StrideRhythmSweetSpot (Enum index for StrideRhythmSweetSpot is 1)
        int initialRP = shopMgr.playerResearchPoints;
        shopMgr.UpgradeLabSkill((int)ShopAndLabUIManager.LabSkillType.StrideRhythmSweetSpot);

        Assert.AreEqual(1, shopMgr.GetSkillLevel(ShopAndLabUIManager.LabSkillType.StrideRhythmSweetSpot));
        Assert.Less(shopMgr.playerResearchPoints, initialRP);

        // 2. Cryochamber (-140 °C) Reset fatigue and heal injuries
        career.acuteFatigue = 70f;
        injury.SustainHamstringStrain();
        Assert.IsTrue(injury.hasHamstringStrain);

        shopMgr.UseLabCryoChamberAndPhysio();

        Assert.AreEqual(0f, career.acuteFatigue, 0.001f);
        Assert.IsFalse(injury.hasHamstringStrain);
        Assert.AreEqual(1500, shopMgr.playerMoney); // 2000 - 500

        Object.DestroyImmediate(athleteGo);
        Object.DestroyImmediate(mgrGo);
    }

    [Test]
    public void CampusBuildingTriggerZone_TriggersShopAndLabPanels_WhenAthleteEnters()
    {
        var mgrGo = new GameObject("ShopLab_Zone_Test");
        var shopMgr = mgrGo.AddComponent<ShopAndLabUIManager>();

        var shopPanel = new GameObject("ShopPanel");
        var labPanel = new GameObject("LabPanel");
        shopMgr.shop2DUIPanel = shopPanel;
        shopMgr.laboratory2DUIPanel = labPanel;

        var triggerGo = new GameObject("ShopDoorTrigger");
        var trigger = triggerGo.AddComponent<CampusBuildingTriggerZone>();
        trigger.shopAndLabManager = shopMgr;
        trigger.buildingType = CampusBuildingTriggerZone.BuildingType.AthleticShop;

        // Manual trigger enters Shop
        trigger.TriggerManually(true);
        Assert.IsTrue(shopPanel.activeSelf);

        trigger.TriggerManually(false);
        Assert.IsFalse(shopPanel.activeSelf);

        // Switch to Laboratory
        trigger.buildingType = CampusBuildingTriggerZone.BuildingType.SportsLaboratory;
        trigger.TriggerManually(true);
        Assert.IsTrue(labPanel.activeSelf);

        trigger.TriggerManually(false);
        Assert.IsFalse(labPanel.activeSelf);

        Object.DestroyImmediate(triggerGo);
        Object.DestroyImmediate(shopPanel);
        Object.DestroyImmediate(labPanel);
        Object.DestroyImmediate(mgrGo);
    }

    [Test]
    public void CompleteAthleticsUIDesigner_BuildsCompleteUIHierarchy_GeneratesPanelsAndCanvas()
    {
        var root = new GameObject("UI_Designer_Test");
        var shopMgr = root.AddComponent<ShopAndLabUIManager>();
        var designer = root.AddComponent<CompleteAthleticsUIDesigner>();
        designer.shopAndLab = shopMgr;

        designer.BuildComplete2DUIHierarchy();

        Assert.IsNotNull(designer.MainCanvas);
        Assert.IsNotNull(designer.ShopPanel);
        Assert.IsNotNull(designer.LabPanel);
        Assert.IsNotNull(designer.LockerPanel);
        Assert.IsNotNull(designer.RaceHudPanel);

        Assert.Greater(designer.ShopCardsContainer.childCount, 0);
        Assert.Greater(designer.LabSkillsContainer.childCount, 0);

        // Screen switching
        designer.ShowActiveScreen("SHOP");
        Assert.IsTrue(designer.ShopPanel.activeSelf);
        Assert.IsFalse(designer.RaceHudPanel.activeSelf);

        designer.ShowActiveScreen("LAB");
        Assert.IsTrue(designer.LabPanel.activeSelf);
        Assert.IsFalse(designer.ShopPanel.activeSelf);

        designer.ShowActiveScreen("LOCKER");
        Assert.IsTrue(designer.LockerPanel.activeSelf);
        Assert.IsFalse(designer.LabPanel.activeSelf);

        designer.ShowActiveScreen("HUD");
        Assert.IsTrue(designer.RaceHudPanel.activeSelf);
        Assert.IsFalse(designer.LockerPanel.activeSelf);

        Object.DestroyImmediate(root);
    }

    [Test]
    public void CompleteAthleticsUIDesigner_UpdateTopHeaderAndLiveRaceHUD_UpdatesTelemetryAndBars()
    {
        var root = new GameObject("Live_HUD_Test");
        var shopMgr = root.AddComponent<ShopAndLabUIManager>();
        var designer = root.AddComponent<CompleteAthleticsUIDesigner>();
        designer.shopAndLab = shopMgr;

        var athlete = new GameObject("Athlete_Telemetry");
        athlete.AddComponent<CharacterController>();
        var locomotion = athlete.AddComponent<AthleteBiomechanicsController>();
        var career = athlete.AddComponent<AthleteCareerAndPeriodization>();
        var weather = root.AddComponent<StadiumWeatherAndTournamentRules>();

        designer.locomotion = locomotion;
        designer.weatherAndClock = weather;
        shopMgr.careerAndFatigue = career;

        designer.BuildComplete2DUIHierarchy();
        designer.ShowActiveScreen("HUD");

        // Set telemetry values
        locomotion.currentSpeedMetersPerSec = 11.2f;
        locomotion.currentStrideFrequencyHz = 4.65f;
        locomotion.rhythmAccuracy = 0.95f;
        locomotion.atpCpReserve = 0.75f;
        locomotion.lactateLevel = 0.25f;
        locomotion.distanceRunMeters = 85.4f;
        weather.currentWindVector = new Vector3(0f, 0f, 1.8f);

        designer.UpdateTopHeaderAndLiveRaceHUD();

        Assert.IsTrue(designer.HudSpeedText.text.Contains("40.3 km/h") || designer.HudSpeedText.text.Contains("11.20 m/s"));
        Assert.AreEqual(0.95f, designer.HudRhythmFillBar.fillAmount, 0.01f);
        Assert.AreEqual(0.75f, designer.HudAtpBar.fillAmount, 0.01f);
        Assert.AreEqual(0.25f, designer.HudLactateBar.fillAmount, 0.01f);
        Assert.IsTrue(designer.HudWindAndClockText.text.Contains("+1.8 m/s"));

        Object.DestroyImmediate(athlete);
        Object.DestroyImmediate(root);
    }

    [Test]
    public void BlenderWorldPBRRealismIntegrator_AppliesBakedPBRTexturesWetnessAndReflectionProbes()
    {
        var worldGo = new GameObject("BlenderWorldRealism_Test");
        var integrator = worldGo.AddComponent<BlenderWorldPBRRealismIntegrator>();

        var tartanGo = GameObject.CreatePrimitive(PrimitiveType.Plane);
        var turfGo = GameObject.CreatePrimitive(PrimitiveType.Plane);
        var cobbleGo = GameObject.CreatePrimitive(PrimitiveType.Plane);

        integrator.tartanTrackRenderers.Add(tartanGo.GetComponent<Renderer>());
        integrator.infieldTurfRenderers.Add(turfGo.GetComponent<Renderer>());
        integrator.cobblestonePathRenderers.Add(cobbleGo.GetComponent<Renderer>());

        // Create mock procedural textures if running in headless test mode without asset database
        var mockTartanAlbedo = new Texture2D(16, 16);
        var mockTartanNormal = new Texture2D(16, 16);
        integrator.tartanAlbedoMap = mockTartanAlbedo;
        integrator.tartanNormalMap = mockTartanNormal;

        integrator.LoadBakedBlenderPBRTextures();
        Assert.GreaterOrEqual(integrator.LoadedBlenderTextureCount, 2);

        integrator.EnsureWorldReflectionProbes();
        Assert.IsNotNull(integrator.stadiumCenterReflectionProbe);
        Assert.IsNotNull(integrator.parkRiverReflectionProbe);

        integrator.rainWetnessFactor = 0.8f;
        integrator.ApplyPBRMapsToAllRegisteredRenderers();
        integrator.UpdateWetnessAndAtmosphereRealism();

        Assert.AreEqual(0.8f * 0.52f, integrator.CurrentEffectiveSmoothnessBoost, 0.001f);
        Assert.AreEqual(mockTartanAlbedo, tartanGo.GetComponent<Renderer>().material.mainTexture);

        var lodGroup = BlenderWorldPBRRealismIntegrator.ConfigureAutomaticLODGroup(tartanGo);
        Assert.IsNotNull(lodGroup);

        Object.DestroyImmediate(mockTartanAlbedo);
        Object.DestroyImmediate(mockTartanNormal);
        Object.DestroyImmediate(tartanGo);
        Object.DestroyImmediate(turfGo);
        Object.DestroyImmediate(cobbleGo);
        Object.DestroyImmediate(worldGo);
    }
}




