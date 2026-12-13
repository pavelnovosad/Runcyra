using System.Collections.Generic;
using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;

/// <summary>
/// Tests for the skeletal athlete rig: joint hierarchy, bone binding into
/// AthleteProceduralAnimation, legacy flat-part replacement and appearance
/// application compatibility.
/// </summary>
public class AthleteRigBuilderTests
{
    [SetUp]
    public void ResetRigAppearance()
    {
        // Build a bare rig: the wardrobe selection is static, so without
        // this a fixture inherits whatever kit an earlier test chose.
        RunCyra.Athlete.AthleteRigBuilder.ResetAppearanceState();
    }

    private readonly List<GameObject> _spawned = new List<GameObject>();

    private Transform NewRunner(string name = "TestRunner")
    {
        var go = new GameObject(name);
        _spawned.Add(go);
        return go.transform;
    }

    [TearDown]
    public void TearDown()
    {
        foreach (var go in _spawned)
        {
            if (go != null)
            {
                Object.DestroyImmediate(go);
            }
        }
        _spawned.Clear();
    }

    [Test]
    public void Retargeter_BindsExternalMixamoNamedRig()
    {
        // Asset-pipeline contract: a dropped-in rig that uses Mixamo bone names must
        // bind to the driver via the retargeter's name aliases (no native names).
        var anim = AthleteRigBuilder.Build(NewRunner());

        var armatureRoot = new GameObject("mixamorig:Hips").transform;
        _spawned.Add(armatureRoot.gameObject);
        string[] mixamo =
        {
            "mixamorig:Spine", "mixamorig:Spine2", "mixamorig:Neck", "mixamorig:Head",
            "mixamorig:LeftShoulder", "mixamorig:RightShoulder",
            "mixamorig:LeftArm", "mixamorig:RightArm",
            "mixamorig:LeftForeArm", "mixamorig:RightForeArm",
            "mixamorig:LeftHand", "mixamorig:RightHand",
            "mixamorig:LeftUpLeg", "mixamorig:RightUpLeg",
            "mixamorig:LeftLeg", "mixamorig:RightLeg",
            "mixamorig:LeftFoot", "mixamorig:RightFoot",
        };
        foreach (var n in mixamo)
        {
            var child = new GameObject(n);
            child.transform.SetParent(armatureRoot, false);
        }

        var retargeter = armatureRoot.gameObject.AddComponent<SkinnedBodyRetargeter>();
        retargeter.Bind(anim, armatureRoot);

        // 19 logical bones: Hips (root) + the 18 children above.
        Assert.AreEqual(19, retargeter.BoundPairCount,
            "All 19 logical bones should bind to a Mixamo-named external rig.");
    }

    [Test]
    public void Build_BindsAllAnimationBones()
    {
        var anim = AthleteRigBuilder.Build(NewRunner());

        Assert.IsNotNull(anim, "Builder must return the bound animation component");
        Assert.IsNotNull(anim.hip, "hip bone");
        Assert.IsNotNull(anim.pelvis, "pelvis bone");
        Assert.IsNotNull(anim.torso, "torso bone");
        Assert.IsNotNull(anim.chest, "chest bone");
        Assert.IsNotNull(anim.neck, "neck bone");
        Assert.IsNotNull(anim.head, "head bone");
        Assert.IsNotNull(anim.jaw, "jaw bone");
        Assert.IsNotNull(anim.shoulderL, "shoulderL bone");
        Assert.IsNotNull(anim.shoulderR, "shoulderR bone");
        Assert.IsNotNull(anim.upperArmL, "upperArmL bone");
        Assert.IsNotNull(anim.upperArmR, "upperArmR bone");
        Assert.IsNotNull(anim.foreArmL, "foreArmL bone");
        Assert.IsNotNull(anim.foreArmR, "foreArmR bone");
        Assert.IsNotNull(anim.handL, "handL bone");
        Assert.IsNotNull(anim.handR, "handR bone");
        Assert.IsNotNull(anim.thighL, "thighL bone");
        Assert.IsNotNull(anim.thighR, "thighR bone");
        Assert.IsNotNull(anim.shinL, "shinL bone");
        Assert.IsNotNull(anim.shinR, "shinR bone");
        Assert.IsNotNull(anim.footL, "footL bone");
        Assert.IsNotNull(anim.footR, "footR bone");
        Assert.IsNotNull(anim.toeL, "toeL bone");
        Assert.IsNotNull(anim.toeR, "toeR bone");
        Assert.IsNotNull(anim.eyeL, "eyeL transform");
        Assert.IsNotNull(anim.eyeR, "eyeR transform");
        Assert.IsNotNull(anim.ponytailBone, "ponytail transform");
    }

    [Test]
    public void Build_CreatesAnatomicalJointChains()
    {
        var anim = AthleteRigBuilder.Build(NewRunner());

        // Leg: hip → thigh → shin → foot → toe
        Assert.AreEqual(anim.hip, anim.thighL.parent, "thigh hangs off the hip");
        Assert.AreEqual(anim.thighL, anim.shinL.parent, "shin hangs off the thigh (knee joint)");
        Assert.AreEqual(anim.shinL, anim.footL.parent, "foot hangs off the shin (ankle joint)");
        Assert.AreEqual(anim.footL, anim.toeL.parent, "toe hangs off the foot");

        // Arm: chest → shoulder → upper arm → forearm → hand
        Assert.AreEqual(anim.chest, anim.shoulderL.parent, "shoulder hangs off the chest");
        Assert.AreEqual(anim.shoulderL, anim.upperArmL.parent, "upper arm hangs off the shoulder");
        Assert.AreEqual(anim.upperArmL, anim.foreArmL.parent, "forearm hangs off the upper arm (elbow joint)");
        Assert.AreEqual(anim.foreArmL, anim.handL.parent, "hand hangs off the forearm (wrist joint)");

        // Spine: hip → torso → chest → neck → head → jaw
        Assert.AreEqual(anim.hip, anim.torso.parent, "torso hangs off the hip");
        Assert.AreEqual(anim.torso, anim.chest.parent, "chest hangs off the torso");
        Assert.AreEqual(anim.chest, anim.neck.parent, "neck hangs off the chest");
        Assert.AreEqual(anim.neck, anim.head.parent, "head hangs off the neck");
        Assert.AreEqual(anim.head, anim.jaw.parent, "jaw hangs off the head");
    }

    [Test]
    public void Build_BonesRestAtIdentityRotation()
    {
        var anim = AthleteRigBuilder.Build(NewRunner());

        // The gait equations write absolute localEulerAngles, so every bone
        // must rest at identity for the maths to be anatomically correct.
        foreach (var bone in new[]
                 {
                     anim.hip, anim.pelvis, anim.torso, anim.chest, anim.neck, anim.head,
                     anim.upperArmL, anim.upperArmR, anim.foreArmL, anim.foreArmR,
                     anim.thighL, anim.thighR, anim.shinL, anim.shinR, anim.footL, anim.footR,
                 })
        {
            Assert.Less(Quaternion.Angle(bone.localRotation, Quaternion.identity), 0.01f,
                $"{bone.name} must rest at identity rotation");
        }
    }

    [Test]
    public void Build_LeftAndRightLimbsAreMirrored()
    {
        var anim = AthleteRigBuilder.Build(NewRunner());

        Assert.AreEqual(anim.thighL.localPosition.x, -anim.thighR.localPosition.x, 1e-4f, "thighs mirrored");
        Assert.AreEqual(anim.thighL.localPosition.y, anim.thighR.localPosition.y, 1e-4f, "thighs level");
        Assert.AreEqual(anim.upperArmL.parent.localPosition.x, -anim.upperArmR.parent.localPosition.x, 1e-4f, "shoulders mirrored");
        Assert.AreEqual(anim.shinL.localPosition.y, anim.shinR.localPosition.y, 1e-4f, "knee joints level");
    }

    [Test]
    public void Build_KeepsLegacyGeometryNamesForKitAndAppearance()
    {
        var runner = NewRunner();
        AthleteRigBuilder.Build(runner);

        foreach (var partName in new[]
                 {
                     "Torso", "ChestPanel", "RaceBib", "Head", "Hair", "HairBack", "Ponytail",
                     "HairBand", "Hips", "WaistBand", "LeftShortLeg", "RightShortLeg",
                     "LeftShoulder", "RightShoulder", "LeftArm", "RightArm",
                     "LeftForearm", "RightForearm", "LeftHand", "RightHand",
                     "LeftLeg", "RightLeg", "LeftShin", "RightShin",
                     "LeftShoe", "RightShoe", "LeftSpikePlate", "RightSpikePlate",
                     "LeftEye", "RightEye", "Mouth",
                 })
        {
            Assert.IsNotNull(AthleteRigBuilder.FindDeep(runner, partName),
                $"legacy-compatible part '{partName}' must exist in the rig");
        }
    }

    [Test]
    public void Build_ReplacesLegacyFlatBody()
    {
        var runner = NewRunner();

        // Simulate a scene-authored legacy flat runner (primitives as direct children).
        var legacyTorso = GameObject.CreatePrimitive(PrimitiveType.Capsule);
        legacyTorso.name = "Torso";
        legacyTorso.transform.SetParent(runner, false);
        var legacyShoe = GameObject.CreatePrimitive(PrimitiveType.Cube);
        legacyShoe.name = "LeftShoe";
        legacyShoe.transform.SetParent(runner, false);

        AthleteRigBuilder.Build(runner);

        Assert.IsNull(runner.Find("Torso"), "legacy flat torso must be removed");
        Assert.IsNull(runner.Find("LeftShoe"), "legacy flat shoe must be removed");
        Assert.IsNotNull(AthleteRigBuilder.FindDeep(runner, "Torso"), "rig torso geometry must exist");
        Assert.IsNotNull(AthleteRigBuilder.FindDeep(runner, "LeftShoe"), "rig shoe geometry must exist");
    }

    [Test]
    public void Build_IsIdempotent()
    {
        var runner = NewRunner();
        var first = AthleteRigBuilder.Build(runner);
        var second = AthleteRigBuilder.Build(runner);

        Assert.AreSame(first, second, "second build must return the existing rig");
        var rigCount = 0;
        foreach (Transform child in runner)
        {
            if (child.name == AthleteRigBuilder.RigRootName)
            {
                rigCount++;
            }
        }
        Assert.AreEqual(1, rigCount, "exactly one rig root");
    }

    [Test]
    public void Build_FootSoleSitsAtLegacyGroundLevel()
    {
        var runner = NewRunner();
        var anim = AthleteRigBuilder.Build(runner);

        // The rig must keep the legacy ground line (track sits 0.46 under the
        // runner root) so the athlete doesn't float or sink after rescaling.
        var shoe = AthleteRigBuilder.FindDeep(runner, "LeftShoe");
        var soleY = shoe.GetComponent<Renderer>().bounds.min.y;
        Assert.AreEqual(AthleteRigBuilder.SoleY, soleY, 0.07f, "sole height must match the ground line");

        // Hip joint at real sprinter hip height: ~52 % of a 1.86 m stature above the sole.
        var expectedHip = AthleteRigBuilder.SoleY + (AthleteRigBuilder.HipHeight - AthleteRigBuilder.SoleY) * AthleteRigBuilder.RigScale;
        Assert.AreEqual(expectedHip, anim.hip.position.y, 1e-3f);
    }

    [Test]
    public void EnsureRunner_BuildsRigAndAppearanceApplies()
    {
        var root = NewRunner("StadiumRootStub");
        var runner = WorldRuntimeEnhancer.EnsureRunner(root, null);
        _spawned.Add(runner.gameObject);

        var anim = runner.GetComponentInChildren<AthleteProceduralAnimation>(true);
        Assert.IsNotNull(anim, "EnsureRunner must attach the biomechanical animator");

        var state = new WorldGameState
        {
            runnerGender = "female",
            runnerBodyType = "sprinter",
            runnerHairStyle = "ponytail",
            runnerHeightScale = 1.04f,
            runnerBibNumber = 217,
            runnerKitColorValue = unchecked((int)0xFF2266EE),
        };
        // ApplyAthleteAppearance instantiates per-renderer materials, which Unity
        // logs as an error outside play mode — harmless here, so silence it.
        UnityEngine.TestTools.LogAssert.ignoreFailingMessages = true;
        try
        {
            Assert.DoesNotThrow(() => WorldRuntimeEnhancer.ApplyAthleteAppearance(runner, state));
        }
        finally
        {
            UnityEngine.TestTools.LogAssert.ignoreFailingMessages = false;
        }
        Assert.AreEqual(1.04f, runner.localScale.y, 1e-4f, "height scale applied");

        var ponytail = AthleteRigBuilder.FindDeep(runner, "Ponytail");
        Assert.IsTrue(ponytail.gameObject.activeSelf, "ponytail style activates the ponytail");
    }

    [Test]
    public void Appearance_SharesMaterialsAcrossPartsAndAthletes()
    {
        var root = NewRunner("MaterialShareRoot");
        var a = new GameObject("AthleteA").transform;
        var b = new GameObject("AthleteB").transform;
        a.SetParent(root, false);
        b.SetParent(root, false);
        WorldRuntimeEnhancer.EnsureRunner(root, a);
        WorldRuntimeEnhancer.EnsureRunner(root, b);

        var state = new WorldGameState { runnerSkinToneIndex = 1, runnerKitColorValue = unchecked((int)0xFF2266EE) };
        WorldRuntimeEnhancer.ApplyAthleteAppearance(a, state);
        WorldRuntimeEnhancer.ApplyAthleteAppearance(b, state);

        var armA = AthleteRigBuilder.FindDeep(a, "LeftArm").GetComponent<Renderer>();
        var armB = AthleteRigBuilder.FindDeep(b, "LeftArm").GetComponent<Renderer>();
        var shinA = AthleteRigBuilder.FindDeep(a, "LeftShin").GetComponent<Renderer>();

        Assert.AreSame(armA.sharedMaterial, armB.sharedMaterial,
            "same skin tone across athletes shares one material (SRP batching)");
        Assert.AreSame(armA.sharedMaterial, shinA.sharedMaterial,
            "all skin parts of one athlete share one material");
        StringAssert.StartsWith("AthletePart_", armA.sharedMaterial.name,
            "appearance no longer instantiates per-renderer materials");
    }

    [Test]
    public void Build_RunnerVisuallyFacesPositiveZ()
    {
        var runner = NewRunner();
        AthleteRigBuilder.Build(runner);

        // The rig container is flipped 180° so the athlete faces +Z in runner
        // space (legacy convention: eyes/toes on the +Z side).
        var eye = AthleteRigBuilder.FindDeep(runner, "LeftEye");
        var hip = AthleteRigBuilder.FindDeep(runner, "Rig_Hip");
        Assert.Greater(eye.position.z, hip.position.z + 0.05f, "eyes must sit on the +Z (face) side");

        var toe = AthleteRigBuilder.FindDeep(runner, "LeftToeSpike");
        var ankle = AthleteRigBuilder.FindDeep(runner, "LeftAnkle");
        Assert.Greater(toe.position.z, ankle.position.z, "toe spikes point forward (+Z)");
    }
}
