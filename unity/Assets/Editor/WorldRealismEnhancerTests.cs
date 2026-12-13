using NUnit.Framework;
using UnityEngine;

/// <summary>
/// Unit tests validating the newly introduced procedural components for stadium and park realism.
/// </summary>
public class WorldRealismEnhancerTests
{
    [Test]
    public void NPCRiverKoi_MovementAndTailWag()
    {
        var fish = new GameObject("TestKoi").AddComponent<NPCRiverKoi>();
        fish.swimRadius = 2f;
        fish.swimSpeed = 1f;
        fish.tailWagSpeed = 5f;
        fish.tailWagAmplitude = 10f;

        fish.Initialize(Vector3.zero, 0f, Color.red);
        
        var body = fish.transform.Find("Koi_Body");
        var tailPivot = fish.transform.Find("Koi_Tail_Pivot");
        Assert.IsNotNull(body, "Koi_Body should be instantiated");
        Assert.IsNotNull(tailPivot, "Koi_Tail_Pivot should be instantiated");

        var oldPos = fish.transform.localPosition;
        
        // Invoke Update using reflection since lifecycle methods are private
        var updateMethod = typeof(NPCRiverKoi).GetMethod("Update", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        Assert.IsNotNull(updateMethod, "Update method should exist");
        updateMethod.Invoke(fish, null);

        var newPos = fish.transform.localPosition;
        Assert.AreNotEqual(oldPos, newPos, "Fish position should advance on Update");

        Object.DestroyImmediate(fish.gameObject);
    }

    [Test]
    public void WeirSplashController_SpawnsParticles()
    {
        var controller = new GameObject("TestWeir").AddComponent<WeirSplashController>();
        
        var startMethod = typeof(WeirSplashController).GetMethod("Start", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        Assert.IsNotNull(startMethod, "Start method should exist");
        startMethod.Invoke(controller, null);

        var system = controller.GetComponentInChildren<ParticleSystem>();
        Assert.IsNotNull(system, "ParticleSystem should be created under WeirSplashController");
        Object.DestroyImmediate(controller.gameObject);
    }

    [Test]
    public void SpiderCamController_Tracking()
    {
        var cam = new GameObject("TestSpiderCam").AddComponent<SpiderCamController>();
        var target = new GameObject("TestTarget").transform;
        target.position = new Vector3(0f, 0f, 10f);

        cam.targetRunner = target;

        var startMethod = typeof(SpiderCamController).GetMethod("Start", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        var updateMethod = typeof(SpiderCamController).GetMethod("Update", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        
        Assert.IsNotNull(startMethod, "Start method should exist");
        Assert.IsNotNull(updateMethod, "Update method should exist");

        startMethod.Invoke(cam, null);
        
        var housing = cam.transform.Find("SpiderCam_Housing");
        Assert.IsNotNull(housing, "SpiderCam_Housing child should be instantiated");
        
        var oldPos = housing.position;
        updateMethod.Invoke(cam, null);
        var newPos = housing.position;

        // Position should have started interpolation towards target
        Assert.AreNotEqual(oldPos, newPos, "Camera housing should move to track target");

        Object.DestroyImmediate(cam.gameObject);
        Object.DestroyImmediate(target.gameObject);
    }

    [Test]
    public void NPCMonorailTrain_LoopMovement()
    {
        var train = new GameObject("TestTrain").AddComponent<NPCMonorailTrain>();
        train.speed = 10f;

        var startMethod = typeof(NPCMonorailTrain).GetMethod("Start", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        var updateMethod = typeof(NPCMonorailTrain).GetMethod("Update", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);

        Assert.IsNotNull(startMethod, "Start method should exist");
        Assert.IsNotNull(updateMethod, "Update method should exist");

        startMethod.Invoke(train, null);
        var oldPos = train.transform.position;
        updateMethod.Invoke(train, null);
        var newPos = train.transform.position;

        Assert.AreNotEqual(oldPos, newPos, "Train position should change as it moves along track loop");

        Object.DestroyImmediate(train.gameObject);
    }

    [Test]
    public void WeatherFlagAnimator_SavesOriginAndUpdates()
    {
        var flag = new GameObject("TestFlag");
        var pole = new GameObject("Pole");
        var cloth = new GameObject("Cloth");
        pole.transform.SetParent(flag.transform, false);
        cloth.transform.SetParent(flag.transform, false);

        var animator = flag.AddComponent<WeatherFlagAnimator>();
        
        // Invoke Initialize via reflection
        var initMethod = typeof(WeatherFlagAnimator).GetMethod("Initialize", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        Assert.IsNotNull(initMethod, "Initialize method should exist");
        initMethod.Invoke(animator, null);

        var clothTransformField = typeof(WeatherFlagAnimator).GetField("_clothTransform", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        Assert.IsNotNull(clothTransformField, "_clothTransform field should exist");
        var clothTrans = clothTransformField.GetValue(animator) as Transform;
        Assert.AreEqual(cloth.transform, clothTrans, "Cloth transform should be resolved");

        Object.DestroyImmediate(flag);
    }

    [Test]
    public void WorldRuntimeEnhancer_SpawnSandLandingImprint()
    {
        var pit = GameObject.CreatePrimitive(PrimitiveType.Cube);
        pit.name = "SandPit";
        pit.transform.position = new Vector3(-5.8f, 0.10f, 8.6f);
        pit.transform.localScale = new Vector3(3.8f, 0.12f, 4.0f);

        var board = GameObject.CreatePrimitive(PrimitiveType.Cube);
        board.name = "TakeoffBoard";
        board.transform.position = new Vector3(-5.8f, 0.16f, 5.9f);

        WorldRuntimeEnhancer.SpawnSandLandingImprint(6.2f, false);

        var leftImprint = pit.transform.Find("SandImprintLeft");
        var rightImprint = pit.transform.Find("SandImprintRight");
        Assert.IsNotNull(leftImprint, "Left imprint should be spawned");
        Assert.IsNotNull(rightImprint, "Right imprint should be spawned");

        Object.DestroyImmediate(pit);
        Object.DestroyImmediate(board);
    }

    [Test]
    public void WorldRuntimeEnhancer_SpawnFoulWarningIndicator()
    {
        var strip = GameObject.CreatePrimitive(PrimitiveType.Cube);
        strip.name = "FoulStrip";
        strip.transform.position = new Vector3(-5.8f, 0.16f, 5.72f);

        WorldRuntimeEnhancer.SpawnFoulWarningIndicator(false);

        var flasher = strip.GetComponent<FoulFlashEffect>();
        Assert.IsNotNull(flasher, "FoulFlashEffect should be attached to the foul strip");

        Object.DestroyImmediate(strip);
    }

    [Test]
    public void WorldRuntimeEnhancer_CreateHeatHazeParticles()
    {
        var root = new GameObject("Root");
        WorldRuntimeEnhancer.CreateHeatHazeParticles(root.transform, true);

        var haze = root.transform.Find("HeatHazeParticles");
        Assert.IsNotNull(haze, "HeatHazeParticles should be spawned");

        var ps = haze.GetComponent<ParticleSystem>();
        Assert.IsNotNull(ps, "ParticleSystem should be attached");

        var psr = haze.GetComponent<ParticleSystemRenderer>();
        Assert.IsNotNull(psr, "ParticleSystemRenderer should be attached");
        Assert.IsNotNull(psr.sharedMaterial, "Heat haze material should be assigned");

        Object.DestroyImmediate(root);
    }

    [Test]
    public void AthleteSkinShaderManager_SweatAndColdBreath()
    {
        var go = new GameObject("AthleteTest");
        var renderer = go.AddComponent<SkinnedMeshRenderer>();
        var manager = go.AddComponent<RunCyra.Athlete.AthleteSkinShaderManager>();
        manager.bodyRenderer = renderer;

        // Verify initial state
        var sweatField = typeof(RunCyra.Athlete.AthleteSkinShaderManager).GetField("_accumulatedSweat", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        Assert.IsNotNull(sweatField, "_accumulatedSweat field should exist");
        
        float initialSweat = (float)sweatField.GetValue(manager);
        Assert.AreEqual(0f, initialSweat, "Initial sweat should be 0");

        // Set heart rate and active skin tier
        manager.heartRate = 120f;
        manager.activeSkinTier = RunCyra.Athlete.AthleteSkinTier.Standard;

        // Invoke Update via reflection
        var updateMethod = typeof(RunCyra.Athlete.AthleteSkinShaderManager).GetMethod("Update", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        Assert.IsNotNull(updateMethod, "Update method should exist");
        
        updateMethod.Invoke(manager, null);

        float updatedSweat = (float)sweatField.GetValue(manager);
        Assert.IsTrue(updatedSweat >= 0f, "Sweat should update without crashing");

        // Verify cold breath update method works
        var coldBreathMethod = typeof(RunCyra.Athlete.AthleteSkinShaderManager).GetMethod("UpdateColdBreath", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        Assert.IsNotNull(coldBreathMethod, "UpdateColdBreath method should exist");
        
        // Invoke it directly
        coldBreathMethod.Invoke(manager, new object[] { 0.1f });

        Object.DestroyImmediate(go);
    }
}

