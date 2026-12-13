using NUnit.Framework;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

/// <summary>
/// Permanent regression guards for the URP material audit: the entire authored
/// stadium once rendered magenta because every .mat asset referenced the
/// built-in Standard shader (unsupported under URP), and the runtime material
/// caches handed out destroyed materials after scene switches. These tests
/// keep both failure modes from ever coming back.
/// </summary>
public class SceneMaterialHealthTests
{
    [TearDown]
    public void TearDown()
    {
        // Leave a clean empty scene so later tests don't inherit a game scene.
        //
        // These tests open a game scene and run the runtime enhancement over it,
        // which adds thousands of objects — but NewScene discards those rather than
        // writing them back, which is what makes it safe to point this suite at
        // scenes another session is working on. Verified by grepping the scene
        // assets afterwards: no RuntimeWorldDetails or RuntimeStadiumDetails ever
        // appears in them.
        EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
    }

    private static UnityEngine.SceneManagement.Scene OpenForInspection(string path)
        => EditorSceneManager.OpenScene(path, OpenSceneMode.Single);

    [Test]
    public void NoAuthoredMaterialUsesTheStandardShader()
    {
        foreach (var guid in AssetDatabase.FindAssets("t:Material", new[] { "Assets" }))
        {
            var path = AssetDatabase.GUIDToAssetPath(guid);
            if (path.Contains("TextMesh Pro"))
            {
                continue;
            }
            var material = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (material == null || material.shader == null)
            {
                continue;
            }
            Assert.AreNotEqual("Standard", material.shader.name,
                $"{path} references the built-in Standard shader — unsupported under URP (renders magenta). " +
                "Run Tools > RunCyra > Migrate Standard Materials To URP.");
        }
    }

    [Test]
    public void RealismPipelineAndPostProcessingSettingsAreCalibrated()
    {
        // 1. Check VolumeProfile
        var profilePath = "Assets/Settings/RunCyraVolumeProfile.asset";
        var profile = AssetDatabase.LoadAssetAtPath<VolumeProfile>(profilePath);
        Assert.IsNotNull(profile, "VolumeProfile not found at " + profilePath);

        Assert.IsTrue(profile.Has<Tonemapping>(), "Tonemapping component missing");
        Assert.IsTrue(profile.TryGet<Tonemapping>(out var tonemapping), "Cannot get Tonemapping component");
        Assert.IsTrue(tonemapping.active, "Tonemapping not active");
        Assert.AreEqual(TonemappingMode.ACES, tonemapping.mode.value, "ACES tonemapping mode should be set");

        Assert.IsTrue(profile.Has<Bloom>(), "Bloom component missing");
        Assert.IsTrue(profile.TryGet<Bloom>(out var bloom), "Cannot get Bloom component");
        Assert.IsTrue(bloom.active, "Bloom not active");
        Assert.Greater(bloom.intensity.value, 0.1f, "Bloom intensity is too low");

        Assert.IsTrue(profile.Has<Vignette>(), "Vignette component missing");
        Assert.IsTrue(profile.Has<FilmGrain>(), "FilmGrain component missing");
        Assert.IsTrue(profile.Has<ColorAdjustments>(), "ColorAdjustments component missing");

        // 2. Check URP Asset Quality
        var highUrps = AssetDatabase.FindAssets("URP_Mobile_High t:UniversalRenderPipelineAsset");
        if (highUrps.Length > 0)
        {
            var path = AssetDatabase.GUIDToAssetPath(highUrps[0]);
            var asset = AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(path);
            Assert.IsNotNull(asset);
            Assert.IsTrue(asset.supportsHDR, "HDR must be enabled for cinematic post-processing on High quality");
            Assert.GreaterOrEqual(asset.msaaSampleCount, 4, "High quality URP should use at least 4x MSAA");
        }
    }

    [Test]
    public void StadiumDimensions_MatchRealWorldAthletics()
    {
        OpenForInspection("Assets/Scenes/StadiumScene.unity");
        var root = GameObject.Find("StadiumRoot");
        Assert.IsNotNull(root);
        WorldRuntimeEnhancer.EnhanceStadium(root.transform, "100m");

        // World Athletics lane pitch is 1.22 m.
        Assert.AreEqual(1.22f, WorldRuntimeEnhancer.LanePitch, 1e-4f);

        // Measure the geometry that was actually built, not the maths that
        // produced it: take the vertices of the kerb and every lane line where
        // they cross the home straight, and check the boundaries they mark out.
        var boundaryXs = new System.Collections.Generic.List<float>();
        foreach (var meshFilter in Object.FindObjectsByType<MeshFilter>(FindObjectsInactive.Exclude))
        {
            bool isLaneLine = meshFilter.name.StartsWith("LaneLine_", System.StringComparison.Ordinal);
            bool isKerb = meshFilter.name == "KerbTop";
            if ((!isLaneLine && !isKerb) || meshFilter.sharedMesh == null) continue;

            // Vertices on the home straight, clear of both bend transitions.
            float sum = 0f;
            int count = 0;
            foreach (var v in meshFilter.sharedMesh.vertices)
            {
                var world = meshFilter.transform.TransformPoint(v);
                if (world.z < 60f || world.z > 88f) continue;
                // The same z band also crosses the back straight 80 m away on the
                // far side of the oval; averaging both puts every line on the
                // track's centre and every gap at zero.
                if (world.x < -20f) continue;
                sum += world.x;
                count++;
            }
            Assert.Greater(count, 0, $"{meshFilter.name} must cross the home straight");
            boundaryXs.Add(sum / count);
        }

        boundaryXs.Sort();
        Assert.AreEqual(9, boundaryXs.Count, "8 lanes are bounded by the kerb plus 8 lane lines");
        for (var i = 1; i < boundaryXs.Count; i++)
        {
            Assert.AreEqual(1.22f, boundaryXs[i] - boundaryXs[i - 1], 5e-3f,
                "adjacent lane boundaries sit one real lane apart");
        }

        // Lane 1 measures a real lap, and the outer lanes the official table.
        Assert.AreEqual(400.00f, RunCyra.Track.TrackGeometry.LapLength(1), 0.01f);
        Assert.AreEqual(453.66f, RunCyra.Track.TrackGeometry.LapLength(8), 0.01f);

        // The painted finish line stands at the real 100 m mark.
        var finish = RunCyra.Athlete.AthleteRigBuilder.FindDeep(root.transform, "FinishLine");
        Assert.IsNotNull(finish, "finish line exists");
        var finishRenderer = finish.GetComponent<Renderer>();
        Assert.IsNotNull(finishRenderer, "finish line is painted geometry");
        Assert.AreEqual(WorldRuntimeEnhancer.FinishLineZ, finishRenderer.bounds.center.z, 0.05f);
        Assert.AreEqual(92.6f, WorldRuntimeEnhancer.FinishLineZ, 0.05f);
        Assert.AreEqual(9.76f, finishRenderer.bounds.size.x, 0.05f,
            "the finish line spans all eight 1.22 m lanes");

        // The athlete stands at a real sprinter's stature, on the track.
        //
        // This used to seed the bounds at "root + 1 m" and encapsulate every
        // renderer including the disabled legacy limbs, so it measured the span
        // from that arbitrary point rather than the athlete. The number moved the
        // moment the athlete was seated on the surface properly — which is a
        // change the test should not have noticed.
        var runner = WorldRuntimeEnhancer.EnsureRunner(root.transform, null);
        float lowest = float.MaxValue, highest = float.MinValue;
        foreach (var bodyRenderer in runner.GetComponentsInChildren<Renderer>(true))
        {
            if (!bodyRenderer.enabled || !bodyRenderer.gameObject.activeInHierarchy) continue;
            lowest = Mathf.Min(lowest, bodyRenderer.bounds.min.y);
            highest = Mathf.Max(highest, bodyRenderer.bounds.max.y);
        }
        Assert.Less(lowest, highest, "the athlete must have some visible geometry");
        Assert.That(highest - lowest, Is.InRange(1.70f, 1.95f), "athlete stature in metres");

        // And their soles rest on the tartan rather than hovering above it or
        // sinking through it.
        Assert.That(lowest - WorldRuntimeEnhancer.TrackSurfaceY, Is.InRange(-0.05f, 0.05f),
            $"the athlete's shoes are {(lowest - WorldRuntimeEnhancer.TrackSurfaceY) * 100f:F0} cm " +
            "off the track surface");
    }

    [Test]
    public void Infield_HoldsNothingButTurfAndFieldEquipment()
    {
        // A competition infield is empty grass plus the field-event apparatus. It
        // is also where every builder written for the old 26 m toy arena dumps its
        // props, because coordinates that used to be trackside are now the middle
        // of the pitch.
        OpenForInspection("Assets/Scenes/StadiumScene.unity");
        var root = GameObject.Find("StadiumRoot");
        Assert.IsNotNull(root);
        WorldRuntimeEnhancer.EnhanceStadium(root.transform, "100m");

        var details = root.transform.Find("RuntimeStadiumDetails");
        Assert.IsNotNull(details, "runtime stadium details must exist");

        // Check individual renderers, not group bounds. A ring of hoardings round
        // the perimeter has its bounds centre in the middle of the pitch while not
        // one of its boards is on the grass; judging by the group would condemn it
        // and let a genuinely misplaced prop inside a large group through.
        var offenders = new System.Collections.Generic.HashSet<string>();
        int inspected = 0;
        foreach (var renderer in details.GetComponentsInChildren<Renderer>(false))
        {
            inspected++;
            var centre = renderer.bounds.center;
            if (!RunCyra.Track.TrackGeometry.IsOnInfield(centre)) continue;

            // Name the group it belongs to, which is what a reader can act on.
            var owner = renderer.transform;
            while (owner.parent != null && owner.parent != details) owner = owner.parent;

            string n = owner.name;
            bool isTurfOrEquipment =
                n.Contains("Infield") || n.Contains("TrackSurface") ||
                n.Contains("Jump") || n.Contains("Podium") ||
                n.Contains("Throw") || n.Contains("Vault") ||
                n.Contains("Runner") || n.Contains("Athlete") ||
                n.Contains("Dynamic") || n.Contains("SeatingBowl") ||
                n.Contains("Grass") || n.Contains("FieldEvents");
            if (!isTurfOrEquipment) offenders.Add($"{n}/{renderer.name}");
        }

        // The scan must actually have looked at the stadium — "no offenders" and
        // "nothing inspected" print the same.
        Assert.Greater(inspected, 200, "too few renderers inspected for this check to mean anything");
        CollectionAssert.IsEmpty(offenders,
            "these groups are standing on the infield: " + string.Join(", ", offenders));
    }

    [Test]
    public void FieldEventFacilities_StayInsideTheKerb()
    {
        // Runways and sectors are long, and it is easy to place one so that its
        // far end runs out through a bend and across the running lanes. Nothing
        // the field events build may touch the track.
        OpenForInspection("Assets/Scenes/StadiumScene.unity");
        var root = GameObject.Find("StadiumRoot");
        Assert.IsNotNull(root);
        WorldRuntimeEnhancer.EnhanceStadium(root.transform, "100m");

        var fieldEvents = RunCyra.Athlete.AthleteRigBuilder.FindDeep(root.transform, "FieldEvents");
        Assert.IsNotNull(fieldEvents, "field event facilities must be built");

        // Check vertices, not bounding boxes. Half the markings are merged into a
        // single mesh whose box spans the whole infield, so a box test on it is
        // both guaranteed to fail and incapable of finding a genuinely stray mark.
        var offenders = new System.Collections.Generic.HashSet<string>();
        int inspected = 0;
        float worst = 0f;
        foreach (var mf in fieldEvents.GetComponentsInChildren<MeshFilter>(true))
        {
            if (mf.sharedMesh == null) continue;
            foreach (var v in mf.sharedMesh.vertices)
            {
                inspected++;
                var world = mf.transform.TransformPoint(v);
                float d = RunCyra.Track.TrackGeometry.DistanceFromSpine(world);
                if (d <= RunCyra.Track.TrackGeometry.KerbRadius) continue;
                worst = Mathf.Max(worst, d);
                offenders.Add(mf.name);
            }
        }

        Assert.Greater(inspected, 100, "no field-event geometry was inspected");
        CollectionAssert.IsEmpty(offenders,
            $"these field-event parts reach outside the kerb (worst {worst:F1} m vs " +
            $"{RunCyra.Track.TrackGeometry.KerbRadius:F1} m): " + string.Join(", ", offenders));
    }

    [TestCase("Assets/Scenes/StadiumScene.unity", "StadiumRoot")]
    [TestCase("Assets/Scenes/MainMapScene.unity", "WorldRoot")]
    public void GameScene_RendersWithoutBrokenMaterials(string scenePath, string rootName)
    {
        OpenForInspection(scenePath);
        var root = GameObject.Find(rootName);
        Assert.IsNotNull(root, $"{rootName} must exist in {scenePath}");

        // Run the same runtime enhancement path the game runs, so the check
        // covers runtime-built geometry too (this is where the destroyed-material
        // cache bug lived).
        if (rootName == "StadiumRoot")
        {
            WorldRuntimeEnhancer.EnhanceStadium(root.transform, "100m");
            WorldRuntimeEnhancer.EnsureRunner(root.transform, null);
        }
        else
        {
            WorldRuntimeEnhancer.EnhanceCampus(root.transform);
        }

        var broken = 0;
        var total = 0;
        foreach (var sceneRenderer in Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude))
        {
            total++;
            var material = sceneRenderer.sharedMaterial;
            if (material == null || material.shader == null || !material.shader.isSupported)
            {
                broken++;
                // Every offender, with its path. Capping the list at five means the
                // next person has to run the editor again to see the rest, and an
                // editor run is the expensive thing.
                var path = sceneRenderer.name;
                for (var t = sceneRenderer.transform.parent; t != null; t = t.parent) path = t.name + "/" + path;
                string why = material == null ? "null material"
                           : material.shader == null ? "null shader"
                           : $"unsupported shader '{material.shader.name}'";
                Debug.LogWarning($"[SceneMaterialHealth] broken renderer: {path} " +
                    $"(material={(material == null ? "null" : material.name)}, {why})");
            }
        }

        Assert.Greater(total, 100, "the enhanced scene should contain substantial geometry");
        Assert.AreEqual(0, broken,
            $"{broken}/{total} renderers in {scenePath} have a null material or unsupported shader (they draw magenta)");
    }
}
