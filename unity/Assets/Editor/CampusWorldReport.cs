using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// Measures and photographs the imported campus so the result can be
    /// checked without opening the editor.
    ///
    /// The numbers matter as much as the pictures: a world that imports
    /// without errors can still be wrong — a terrain at the wrong height, a
    /// thousand renderers with null materials, an LOD chain that never
    /// switches. This prints all of that, then renders stills through URP.
    ///
    /// Run (no -nographics; the stills need a GPU):
    ///   Unity -batchmode -projectPath unity \
    ///     -executeMethod RunCyra.Editor.CampusWorldReport.RunBatch
    /// </summary>
    public static class CampusWorldReport
    {
        private const string ScenePath = "Assets/Scenes/MainMapScene.unity";
        private const string ShotDir = "Assets/Screenshots/Campus";

        private struct Shot
        {
            public string Name;
            public Vector3 Pos;
            public Vector3 LookAt;
            public float Fov;
        }

        // Chosen to answer specific questions: does the world read as a place
        // from above, does the ground hold up at eye level, and does the coast
        // still have a coastline.
        private static readonly Shot[] Shots =
        {
            new Shot { Name = "aerial", Pos = new Vector3(-420f, 430f, -620f),
                       LookAt = new Vector3(0f, 20f, 0f), Fov = 55f },
            new Shot { Name = "stadium_ground", Pos = new Vector3(-60f, 12f, -300f),
                       LookAt = new Vector3(0f, 25f, 0f), Fov = 60f },
            new Shot { Name = "coast", Pos = new Vector3(430f, 40f, -160f),
                       LookAt = new Vector3(700f, 0f, 40f), Fov = 55f },
            new Shot { Name = "mountains", Pos = new Vector3(-120f, 60f, 120f),
                       LookAt = new Vector3(-40f, 120f, 700f), Fov = 50f },
            // Inside the jungle ring (r ~ 310 m), at eye level. The first
            // four shots looked at open ground and answered nothing about
            // the 12 627 trees; the first attempt at this one stood 14 m up
            // in a 10 m forest and photographed the tops of the canopy,
            // which read as sprawling undergrowth. 117 instances stand
            // within 120 m of here, the nearest 6.5 m away and 10.5 m tall.
            new Shot { Name = "jungle_ring", Pos = new Vector3(-300f, 1.7f, -220f),
                       LookAt = new Vector3(-250f, 8f, -160f), Fov = 60f },
            // Eye level on the meadow, to judge the ground itself: every
            // terrain photo on disk averages sand, so the layers are tinted
            // toward their biome and this is where that is checked.
            new Shot { Name = "meadow", Pos = new Vector3(-120f, 3f, -560f),
                       LookAt = new Vector3(60f, 8f, -420f), Fov = 60f },
        };

        public static void RunBatch()
        {
            try { Run(); EditorApplication.Exit(0); }
            catch (Exception e) { Debug.LogError($"[CampusReport] {e}"); EditorApplication.Exit(1); }
        }

        [MenuItem("Tools/RunCyra/Campus/Report + Capture Campus", priority = 110)]
        public static void Run()
        {
            EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
            Report();
            ReconcileWithExport();
            Capture();
        }

        private static void Report()
        {
            var terrain = UnityEngine.Object.FindFirstObjectByType<Terrain>();
            if (terrain == null)
            {
                Debug.LogWarning("[CampusReport] no Terrain in the scene");
            }
            else
            {
                var td = terrain.terrainData;
                Debug.Log($"[CampusReport] terrain {td.heightmapResolution}^2 heights, " +
                          $"{td.alphamapResolution}^2 splat, {td.terrainLayers.Length} layers, " +
                          $"{td.detailPrototypes.Length} detail protos, " +
                          $"size {td.size}, origin {terrain.transform.position}");
                for (var i = 0; i < td.terrainLayers.Length; i++)
                {
                    var l = td.terrainLayers[i];
                    Debug.Log($"[CampusReport]   layer {i} {l.name} " +
                              $"diffuse={(l.diffuseTexture ? l.diffuseTexture.name : "NONE")} " +
                              $"normal={(l.normalMapTexture ? l.normalMapTexture.name : "none")} " +
                              $"tile={l.tileSize.x}");
                }
            }

            long tris = 0, trisLod0 = 0;
            var nullMats = 0;
            var renderers = 0;
            var lodGroups = 0;
            var byRoot = new Dictionary<string, long>();

            foreach (var mf in UnityEngine.Object.FindObjectsByType<MeshFilter>())
            {
                var mesh = mf.sharedMesh;
                if (mesh == null) continue;
                renderers++;
                var t = mesh.triangles.Length / 3;
                tris += t;
                if (!mf.name.Contains("_LOD") || mf.name.EndsWith("_LOD0")) trisLod0 += t;

                var r = mf.GetComponent<Renderer>();
                if (r != null)
                    nullMats += r.sharedMaterials.Count(m => m == null);

                var root = mf.transform.root.name;
                byRoot.TryGetValue(root, out var acc);
                byRoot[root] = acc + t;
            }
            lodGroups = UnityEngine.Object.FindObjectsByType<LODGroup>().Length;

            Debug.Log($"[CampusReport] {renderers} mesh renderers, {lodGroups} LOD groups, " +
                      $"{tris:N0} triangles total ({trisLod0:N0} at LOD0), " +
                      $"{nullMats} empty material slots");
            foreach (var kv in byRoot.OrderByDescending(k => k.Value).Take(8))
                Debug.Log($"[CampusReport]   {kv.Key}: {kv.Value:N0} tris");

            var sun = RenderSettings.sun;
            Debug.Log($"[CampusReport] sun={(sun ? sun.name : "none")} " +
                      $"intensity={(sun ? sun.intensity : 0f):F2} " +
                      $"fog={RenderSettings.fog} density={RenderSettings.fogDensity:F5} " +
                      $"skybox={(RenderSettings.skybox ? RenderSettings.skybox.name : "none")}");
        }

        [Serializable] private class SourceStamp { public string blend; public long mtime; public long bytes; }
        [Serializable] private class PrefabRow
        {
            public string prefab; public int instances; public string[] materials;
        }
        [Serializable] private class PrefabRows { public SourceStamp source; public PrefabRow[] prefabs; }
        [Serializable] private class PlacementRow { public string prefab; }
        [Serializable] private class PlacementRows { public PlacementRow[] items; }

        /// <summary>
        /// Compare what the export promised against what the scene actually
        /// holds. Worth its own pass: a naming mismatch once cost 6 015 of
        /// 6 925 prop prefabs, and the only symptom was a world that looked
        /// emptier than it should — no error, no exception, nothing in the
        /// log but a count nobody was checking.
        /// </summary>
        private static void ReconcileWithExport()
        {
            var dir = CampusTerrainImporter.SourceDir;
            foreach (var (manifest, placements, prefabDir, label) in new[]
            {
                ("props_manifest.json", "placements.json", "Assets/Art/Campus/Prefabs", "props"),
                ("flora_manifest.json", "flora_instances.json", "Assets/Art/Campus/FloraPrefabs", "flora"),
            })
            {
                var mPath = Path.Combine(dir, manifest);
                var pPath = Path.Combine(dir, placements);
                if (!File.Exists(mPath) || !File.Exists(pPath)) continue;

                var rows = JsonUtility.FromJson<PrefabRows>(File.ReadAllText(mPath));
                var places = JsonUtility.FromJson<PlacementRows>(File.ReadAllText(pPath));
                CheckSourceFresh(label, rows.source);
                // Atmosphere cards are promised by the export and refused by
                // the importer on purpose, so counting them here would report
                // a permanent MISMATCH -- and a permanent one is a mismatch
                // nobody reads any more.
                var skipped = new HashSet<string>(
                    rows.prefabs.Where(r => CampusPropImporter.IsAtmosphereCard(r.materials))
                                .Select(r => r.prefab));
                var promised = rows.prefabs.Length - skipped.Count;
                var built = 0;
                foreach (var r in rows.prefabs)
                    if (!skipped.Contains(r.prefab) &&
                        File.Exists($"{prefabDir}/{r.prefab}.prefab")) built++;

                var wanted = places.items.Count(i => !skipped.Contains(i.prefab));
                var placed = 0;
                var rootGo = GameObject.Find(label == "props" ? "CampusProps" : "CampusFlora");
                if (rootGo != null)
                    placed = rootGo.GetComponentsInChildren<Transform>(true)
                                   .Count(t => t.parent != null && t.parent.name.StartsWith("Chunk_"));

                var ok = built == promised && placed == wanted;
                var msg = $"[CampusReport] {label}: {built}/{promised} prefabs built, " +
                          $"{placed}/{wanted} instances placed" +
                          (skipped.Count > 0 ? $" ({skipped.Count} atmosphere card(s) " +
                                               "excluded on purpose)" : "");
                if (ok) Debug.Log(msg);
                else Debug.LogError(msg + "  <-- MISMATCH, the export and the " +
                                    "import disagree about names");
            }
        }

        /// <summary>
        /// Warn when the export was made from a different build of the campus
        /// than the one on disk. The scene is rebuilt by another pipeline and
        /// keeps every object and datablock name across rebuilds, so nothing
        /// inside the export reveals that its source moved — twice a stale
        /// export was only caught by someone saying so.
        /// </summary>
        private static void CheckSourceFresh(string label, SourceStamp stamp)
        {
            if (stamp == null || string.IsNullOrEmpty(stamp.blend))
            {
                Debug.LogWarning($"[CampusReport] {label}: export carries no source stamp " +
                                 "— cannot tell whether it is current");
                return;
            }
            if (!File.Exists(stamp.blend))
            {
                Debug.LogWarning($"[CampusReport] {label}: source blend {stamp.blend} is gone");
                return;
            }
            var info = new FileInfo(stamp.blend);
            var now = (long)(info.LastWriteTimeUtc - new DateTime(1970, 1, 1,
                             0, 0, 0, DateTimeKind.Utc)).TotalSeconds;
            if (now == stamp.mtime && info.Length == stamp.bytes)
            {
                Debug.Log($"[CampusReport] {label}: export matches the current blend");
                return;
            }
            Debug.LogError($"[CampusReport] {label}: STALE — exported from a blend of " +
                           $"{stamp.bytes:N0} bytes at mtime {stamp.mtime}, but " +
                           $"{stamp.blend} is now {info.Length:N0} bytes at mtime {now}. " +
                           "Re-run the Blender export before trusting this scene.");
        }

        private static void Capture()
        {
            Directory.CreateDirectory(ShotDir);
            var camGo = new GameObject("CampusReportCam");
            // RunCyra.Camera stíní UnityEngine.Camera — typ se musí kvalifikovat
            var cam = camGo.AddComponent<UnityEngine.Camera>();
            cam.clearFlags = CameraClearFlags.Skybox;
            cam.nearClipPlane = 0.3f;
            cam.farClipPlane = 4000f;

            foreach (var shot in Shots)
            {
                cam.transform.position = shot.Pos;
                cam.transform.rotation = Quaternion.LookRotation(
                    (shot.LookAt - shot.Pos).normalized);
                cam.fieldOfView = shot.Fov;

                var rt = new RenderTexture(1280, 720, 24, RenderTextureFormat.ARGB32)
                { antiAliasing = 2 };
                cam.targetTexture = rt;
                cam.Render();

                var prev = RenderTexture.active;
                RenderTexture.active = rt;
                var tex = new Texture2D(rt.width, rt.height, TextureFormat.RGB24, false);
                tex.ReadPixels(new Rect(0, 0, rt.width, rt.height), 0, 0);
                tex.Apply();
                RenderTexture.active = prev;

                var path = $"{ShotDir}/campus_{shot.Name}.png";
                File.WriteAllBytes(path, tex.EncodeToPNG());
                Debug.Log($"[CampusReport] wrote {path}");

                cam.targetTexture = null;
                UnityEngine.Object.DestroyImmediate(tex);
                rt.Release();
                UnityEngine.Object.DestroyImmediate(rt);
            }
            UnityEngine.Object.DestroyImmediate(camGo);
            AssetDatabase.Refresh();
        }
    }
}
