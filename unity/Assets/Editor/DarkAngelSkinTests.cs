using System.Collections.Generic;
using System.Reflection;
using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;

/// <summary>
/// EditMode coverage for the Dark Angel mythic skin: the procedural build (armour,
/// wing chains, feather budget, halo), the animator's mood machine and secondary
/// motion, and a clean teardown that gives the athlete its own materials back.
///
/// The animator's LateUpdate is invoked through reflection, exactly like the
/// biomechanical pose tests do — EditMode never pumps the loop by itself.
/// </summary>
public class DarkAngelSkinTests
{
    private Transform _runner;
    private AthleteProceduralAnimation _anim;
    private DarkAngelSkinRig _rig;
    private DarkAngelWingAnimator _animator;

    private static readonly MethodInfo _lateUpdate = typeof(DarkAngelWingAnimator)
        .GetMethod("LateUpdate", BindingFlags.Instance | BindingFlags.NonPublic);

    [SetUp]
    public void SetUp()
    {
        _runner = new GameObject("DarkAngelTestRunner").transform;
        _anim = AthleteRigBuilder.Build(_runner);
    }

    [TearDown]
    public void TearDown()
    {
        if (_runner != null)
        {
            Object.DestroyImmediate(_runner.gameObject);
        }
        _rig = null;
        _animator = null;
    }

    private void BuildSkin(int quality = 2)
    {
        _rig = DarkAngelSkinBuilder.Build(_anim, quality);
        Assert.IsNotNull(_rig, "the skin must build on a freshly created athlete rig");
        _animator = _anim.gameObject.AddComponent<DarkAngelWingAnimator>();
        _animator.Bind(_anim, _rig);
    }

    private void Tick(int frames = 1)
    {
        for (int i = 0; i < frames; i++)
        {
            _lateUpdate.Invoke(_animator, null);
        }
    }

    // ── build ────────────────────────────────────────────────────────────────

    [Test]
    public void Build_GivesBothWingsAnArmChainAndADraconicHand()
    {
        BuildSkin();

        foreach (var wing in new[] { _rig.left, _rig.right })
        {
            Assert.IsNotNull(wing.root, "wing root must exist");
            foreach (var bone in wing.Bones)
            {
                Assert.IsNotNull(bone, "every wing segment must be built");
            }
            Assert.IsNotNull(wing.tip, "the tip anchor drives the shadow trail");
            Assert.AreEqual(4, wing.fingerProximal.Length, "a dragon hand fans four fingers");
            Assert.AreEqual(wing.fingerProximal.Length, wing.fingerDistal.Length,
                "every finger needs both of its segments");
            Assert.AreSame(wing.fingerProximal[0], wing.digit,
                "the leading finger doubles as the animator's digit");
            Assert.AreEqual(_rig.skeleton.chest, wing.root.parent,
                "wings hang off the chest bone of whichever skeleton drives the visible body");
        }

        Assert.AreEqual(8, _rig.FingerCount);
    }

    [Test]
    public void Mantle_IsSimulatedClothRatherThanAnotherRigidShell()
    {
        BuildSkin();

        var mantle = _rig.mantle;
        Assert.IsNotNull(mantle, "the skin needs its one soft element");
        Assert.IsTrue(mantle.IsValid);
        Assert.Greater(mantle.cloth.sharedMesh.vertexCount, 40, "cloth must be a real grid");
        Assert.AreEqual(mantle.cloth.sharedMesh.vertexCount, mantle.cloth.sharedMesh.boneWeights.Length,
            "every cloth vertex must be weighted");
        Assert.AreEqual(mantle.cloth.bones.Length, mantle.cloth.sharedMesh.bindposes.Length,
            "bindposes must match the bone list");

        // Cloth has to hang under gravity rather than stay in its authored pose.
        Vector3 before = mantle.cloth.bones[mantle.cloth.bones.Length - 1].position;
        Tick(60);
        Vector3 after = mantle.cloth.bones[mantle.cloth.bones.Length - 1].position;
        Assert.AreNotEqual(before, after, "the mantle must settle under simulation");
        Assert.IsFalse(float.IsNaN(after.x) || float.IsNaN(after.y) || float.IsNaN(after.z),
            "cloth simulation went NaN");
    }

    [Test]
    public void Membrane_IsSkinnedToTheFingerBonesRatherThanRigidPanels()
    {
        BuildSkin();

        foreach (var wing in new[] { _rig.left, _rig.right })
        {
            var membrane = wing.membrane;
            Assert.IsNotNull(membrane, "the wing needs a membrane");
            Assert.Greater(membrane.sharedMesh.vertexCount, 100, "membrane must be a real grid");
            Assert.AreEqual(membrane.sharedMesh.vertexCount, membrane.sharedMesh.boneWeights.Length,
                "every membrane vertex must be weighted");
            Assert.AreEqual(membrane.bones.Length, membrane.sharedMesh.bindposes.Length,
                "bindposes must match the bone list or the skin explodes");

            // The skin has to be driven by the fingers, not just parented to the wrist.
            CollectionAssert.Contains(membrane.bones, wing.fingerDistal[0]);
            CollectionAssert.Contains(membrane.bones, wing.fingerDistal[wing.fingerDistal.Length - 1]);

            float total = 0f;
            var w = membrane.sharedMesh.boneWeights[membrane.sharedMesh.vertexCount / 2];
            total = w.weight0 + w.weight1 + w.weight2 + w.weight3;
            Assert.AreEqual(1f, total, 0.001f, "bone weights must be normalised");
        }
    }

    [Test]
    public void Build_ScalesTheMembraneDensityWithTheQualityPreset()
    {
        BuildSkin(quality: 2);
        int high = _rig.MembraneVertexCount;

        DarkAngelSkinBuilder.Unbuild(_rig);
        Object.DestroyImmediate(_animator);
        BuildSkin(quality: 0);
        int low = _rig.MembraneVertexCount;

        Assert.Less(low, high, "the low preset must coarsen the membrane grid");
        Assert.Greater(low, 50, "even the low preset keeps a deformable membrane");
    }

    [Test]
    public void Build_PutsTheHaloAboveTheHeadWithoutParentingItToTheSkull()
    {
        BuildSkin();

        Assert.IsNotNull(_rig.halo);
        Assert.AreNotEqual(_anim.head, _rig.halo.parent,
            "the halo must be free of the head so it can spring, lag and overshoot");
        Assert.Greater(_rig.halo.position.y, _rig.skeleton.head.position.y,
            "the halo floats above the crown");
        Assert.AreEqual(10, _rig.haloShards.Count, "three circlet bands plus seven spires");
        Assert.AreEqual(_rig.haloShards.Count, _rig.haloShardRest.Count,
            "every crown piece needs its built orientation recorded for the wobble");
    }

    [Test]
    public void Build_LeavesNoKitDetailShowingThroughTheArmour()
    {
        BuildSkin();

        // Depending on which body the athlete loaded, the bib and kit stripes are
        // either primitives we switch off or geometry the rig already hid — either
        // way nothing white may still be drawing under the armour.
        string[] mustNotShow = { "RaceBib", "LeftKitStripe", "RightKitStripe", "Hair", "HairBand" };
        foreach (var r in _runner.GetComponentsInChildren<Renderer>(true))
        {
            if (!r.enabled || r.name.StartsWith(DarkAngelSkinController.PartPrefix))
            {
                continue;
            }
            CollectionAssert.DoesNotContain(mustNotShow, r.name,
                $"{r.name} is still rendering under the Dark Angel armour");
        }

        foreach (var r in _rig.hiddenRenderers)
        {
            Assert.IsFalse(r.enabled, "hidden parts stay disabled while the skin is worn");
        }
        Assert.Greater(_rig.shroudedRenderers.Count, 0, "the visible body is re-materialled to obsidian");
    }

    // ── animation ────────────────────────────────────────────────────────────

    [Test]
    public void Wings_ClampInTheBlocksAndSpreadWideOnVictory()
    {
        BuildSkin();

        _anim.inBlocks = true;
        _anim.speed = 0f;
        Tick(60);
        float set = _animator.Spread;
        Assert.AreEqual(DarkAngelWingAnimator.Mood.Set, _animator.CurrentMood);
        Assert.Less(set, 0.25f, "in the set position the wings coil against the back");

        _anim.inBlocks = false;
        _anim.postRaceReaction = PostRaceReaction.ChampionPose;
        Tick(90);

        Assert.AreEqual(DarkAngelWingAnimator.Mood.Victory, _animator.CurrentMood);
        Assert.Greater(_animator.Spread, 0.85f, "victory opens the wings to full span");
        Assert.Greater(_animator.Spread, set + 0.5f, "the spread must be a dramatic change, not a nudge");
    }

    [Test]
    public void LeavingTheBlocks_FiresTheLaunchAccentExactlyOnce()
    {
        BuildSkin();

        var accents = new List<string>();
        _animator.onAccent += (accent, _) => accents.Add(accent);

        _anim.inBlocks = true;
        _anim.speed = 0f;
        Tick(10);
        Assert.IsFalse(accents.Contains("launch"), "no launch while still in the blocks");

        _anim.inBlocks = false;
        _anim.speed = 6f;
        Tick(1);

        Assert.AreEqual(1, accents.FindAll(a => a == "launch").Count,
            "the gun fires the snap-open accent once");
        Assert.AreEqual(DarkAngelWingAnimator.Mood.Launch, _animator.CurrentMood);
    }

    [Test]
    public void RunningFaster_SweepsTheWingsWiderThanIdleLoitering()
    {
        BuildSkin();

        _anim.speed = 0f;
        Tick(80);
        float idle = _animator.Spread;

        _anim.speed = 10.5f;
        _anim.effort = 0.9f;
        Tick(120);

        Assert.AreEqual(DarkAngelWingAnimator.Mood.Run, _animator.CurrentMood);
        Assert.Greater(_animator.Spread, idle, "sprinting extends the wings into a swept delta");
        Assert.Greater(_animator.GlowLevel, 1f, "effort drives the emissive veins brighter");
    }

    [Test]
    public void Fingers_LagBehindTheWingbeatInsteadOfMovingWithIt()
    {
        BuildSkin();

        _anim.speed = 11f;
        _anim.effort = 0.9f;
        Tick(40);

        var wing = _rig.left;
        bool anyLag = false;
        for (int i = 0; i < wing.fingerLag.Length; i++)
        {
            if (Mathf.Abs(wing.fingerLag[i]) > 0.25f)
            {
                anyLag = true;
            }
            Assert.IsFalse(float.IsNaN(wing.fingerLag[i]), "finger spring went NaN");
        }
        Assert.IsTrue(anyLag, "a beating wing must whip its fingers, not carry them rigidly");
    }

    [Test]
    public void FoldingTheWing_ClosesTheHandOntoTheForearm()
    {
        BuildSkin();

        _anim.postRaceReaction = PostRaceReaction.ChampionPose;
        Tick(90);
        var wing = _rig.left;
        int outer = wing.fingerProximal.Length - 1;
        float spreadYaw = Quaternion.Angle(wing.fingerProximalRest[outer],
                                           wing.fingerProximal[outer].localRotation);

        _anim.postRaceReaction = PostRaceReaction.None;
        _anim.inBlocks = true;
        _anim.speed = 0f;
        Tick(120);
        float foldedYaw = Quaternion.Angle(wing.fingerProximalRest[outer],
                                           wing.fingerProximal[outer].localRotation);

        Assert.Greater(foldedYaw, spreadYaw + 15f,
            "folding must swing the outer finger back onto the arm");
    }

    [Test]
    public void Animation_StaysFiniteAcrossAFullRaceCycle()
    {
        BuildSkin();

        _anim.inBlocks = true;
        Tick(20);
        _anim.inBlocks = false;
        for (float speed = 0f; speed <= 11f; speed += 0.5f)
        {
            _anim.speed = speed;
            _anim.effort = Mathf.Clamp01(speed / 11f);
            _anim.fatigue = Mathf.Clamp01(speed / 14f);
            Tick(6);
        }
        _anim.postRaceReaction = PostRaceReaction.Celebration;
        Tick(60);

        foreach (var wing in new[] { _rig.left, _rig.right })
        {
            foreach (var bone in wing.Bones)
            {
                AssertFinite(bone.localRotation, bone.name);
            }
            for (int i = 0; i < wing.fingerProximal.Length; i++)
            {
                AssertFinite(wing.fingerProximal[i].localRotation, wing.fingerProximal[i].name);
                AssertFinite(wing.fingerDistal[i].localRotation, wing.fingerDistal[i].name);
                Assert.IsFalse(float.IsNaN(wing.fingerLag[i]), "finger spring went NaN");
            }
        }
        AssertFinite(_rig.halo.position, "halo");
    }

    [Test]
    public void Halo_ChasesTheHeadWhenTheAthleteMoves()
    {
        BuildSkin();
        Tick(5);

        // Shove the ring off its perch — the spring, not a parent transform, is what
        // has to bring it home.
        _rig.halo.position += new Vector3(0.9f, 0.7f, 1.4f);
        Tick(180);

        float distance = Vector3.Distance(
            _rig.halo.position,
            _rig.skeleton.head.position + Vector3.up * (_rig.skeleton.height * 0.175f));
        Assert.Less(distance, 0.25f, "the halo spring must catch up with a moved athlete");
    }

    // ── teardown & catalogue ─────────────────────────────────────────────────

    [Test]
    public void Unbuild_RemovesEveryPartAndGivesTheBodyItsMaterialsBack()
    {
        BuildSkin();
        var shrouded = _rig.shroudedRenderers[0];
        Material[] original = shrouded.Value;
        var hidden = new List<Renderer>(_rig.hiddenRenderers);

        DarkAngelSkinBuilder.Unbuild(_rig);

        foreach (var r in hidden)
        {
            Assert.IsTrue(r.enabled, "hidden kit parts come back when the skin is removed");
        }
        Assert.AreEqual(original[0], shrouded.Key.sharedMaterials[0],
            "the body must get its own material back, not keep the obsidian swap");

        foreach (var t in _runner.GetComponentsInChildren<Transform>(true))
        {
            Assert.IsFalse(t.name.StartsWith(DarkAngelSkinController.PartPrefix),
                $"{t.name} survived the teardown");
        }
    }

    [Test]
    public void Controller_ReadsTheEquippedSkinOutOfTheSavedLoadout()
    {
        var state = new WorldGameState();
        Assert.IsFalse(DarkAngelSkinController.IsEquipped(state));

        state.inventory.Add(new WorldInventoryEntry
        {
            itemId = "item_equipped_" + DarkAngelSkinProfile.ItemId,
            quantity = 1,
        });

        Assert.IsTrue(DarkAngelSkinController.IsEquipped(state));
    }

    [Test]
    public void Catalogue_ShipsTheMythicSkinAsAnAvatarWithoutAModelAsset()
    {
        var item = RunCyra.Career.EquipmentStatService.FindById(DarkAngelSkinProfile.ItemId);

        Assert.IsNotNull(item, "the store must list the Dark Angel skin");
        Assert.AreEqual("Avatar", item.category);
        Assert.AreEqual("mythic", item.rarity);
        Assert.IsTrue(string.IsNullOrEmpty(item.assetKey),
            "the skin is authored procedurally — a model asset would bypass the builder");
    }

    private static void AssertFinite(Quaternion q, string what)
    {
        Assert.IsFalse(float.IsNaN(q.x) || float.IsNaN(q.y) || float.IsNaN(q.z) || float.IsNaN(q.w),
            $"{what} rotation went NaN");
    }

    private static void AssertFinite(Vector3 v, string what)
    {
        Assert.IsFalse(float.IsNaN(v.x) || float.IsNaN(v.y) || float.IsNaN(v.z),
            $"{what} position went NaN");
    }
}
