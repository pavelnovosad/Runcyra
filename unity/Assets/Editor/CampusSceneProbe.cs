using System;
using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// Answers questions the stills raise but cannot settle.
    ///
    /// The first capture of the finished campus showed two things no counter
    /// in the report noticed: a gigantic flat plane standing in the sky with a
    /// cloud-shaped hole cut out of it, and a ring of vegetation that reads as
    /// debris scattered on the ground rather than as trees. Both are questions
    /// about individual objects — which one, how big, what material — and the
    /// report only knows totals.
    ///
    /// Run: -executeMethod RunCyra.Editor.CampusSceneProbe.RunBatch
    /// </summary>
    public static class CampusSceneProbe
    {
        private const string ScenePath = "Assets/Scenes/MainMapScene.unity";

        // The jungle_ring still was taken from here; 971 flora instances are
        // placed within 120 m of it and none of them appear in the picture.
        private static readonly Vector3 JungleEye = new Vector3(-300f, 1.7f, -220f);

        public static void RunBatch()
        {
            try { Run(); EditorApplication.Exit(0); }
            catch (Exception e) { Debug.LogError($"[CampusProbe] {e}"); EditorApplication.Exit(1); }
        }

        [MenuItem("Tools/RunCyra/Campus/Probe Scene", priority = 111)]
        public static void Run()
        {
            EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
            var all = UnityEngine.Object.FindObjectsByType<MeshRenderer>();
            Debug.Log($"[CampusProbe] {all.Length} mesh renderers in the scene");

            Biggest(all);
            DarkMaterials(all);
            AroundTheEye(all);
            LodSample();
            FloraSeating();
            Orientation();
        }

        /// <summary>
        /// Which way is up for an imported mesh?
        ///
        /// The exported pine measures 10.48 x 10.79 x 18.04 m in Blender, up
        /// along the long axis. In the scene its world bounds are 10.8 m tall.
        /// Either the axis conversion did not happen or the compensating
        /// rotation is missing, and the difference between those two is a
        /// rotation on the transform — so print the rotations next to the
        /// bounds instead of inferring one from the other.
        /// </summary>
        private static void Orientation()
        {
            var wanted = new[] { "GW_FV2_RangePine0", "GW_FV2_Jungle", "GW_Seif_Dunes",
                                 "GW_FarHills_S", "GW_Net_Benches", "GW_X23_konstrukce" };
            foreach (var name in wanted)
            {
                var r = UnityEngine.Object.FindObjectsByType<MeshRenderer>()
                    .FirstOrDefault(x => x.name.StartsWith(name + "_LOD"));
                if (r == null) { Debug.Log($"[CampusProbe] AXIS {name}: not in the scene"); continue; }
                var mf = r.GetComponent<MeshFilter>();
                var mb = mf != null && mf.sharedMesh != null ? mf.sharedMesh.bounds.size : Vector3.zero;
                var b = r.bounds.size;
                var t = r.transform;
                var rootRot = t.root.localEulerAngles;
                Debug.Log($"[CampusProbe] AXIS {name} mesh=({mb.x:F1},{mb.y:F1},{mb.z:F1}) " +
                          $"world=({b.x:F1},{b.y:F1},{b.z:F1}) " +
                          $"selfRot={t.localEulerAngles} parentRot={(t.parent ? t.parent.localEulerAngles : Vector3.zero)} " +
                          $"rootRot={rootRot} scale={t.lossyScale}");
            }
        }

        /// <summary>
        /// Does a tree stand on the ground it was placed on?
        ///
        /// The exported FBX has its origin at the base -- measured, the pine
        /// spans z 0.00 to 18.02 -- and the exported placements agree with the
        /// exported heightmap to a median of 0.00 m. Yet the probe found tree
        /// renderers whose bounds start 1.8 m below zero. One of those three
        /// facts is about something other than what it appears to describe,
        /// and this prints all of them side by side for the same objects.
        /// </summary>
        private static void FloraSeating()
        {
            var terrain = UnityEngine.Object.FindFirstObjectByType<Terrain>();
            var flora = GameObject.Find("CampusWorld/CampusFlora");
            if (terrain == null || flora == null)
            {
                Debug.LogWarning("[CampusProbe] no terrain or no CampusFlora root");
                return;
            }
            var n = 0;
            foreach (var g in flora.GetComponentsInChildren<LODGroup>())
            {
                if (n++ >= 12) break;
                var r = g.GetComponentInChildren<MeshRenderer>();
                if (r == null) continue;
                var pos = g.transform.position;
                var ground = terrain.SampleHeight(pos) + terrain.transform.position.y;
                var mf = r.GetComponent<MeshFilter>();
                var local = mf != null && mf.sharedMesh != null
                    ? mf.sharedMesh.bounds : new Bounds();
                Debug.Log($"[CampusProbe] SEAT {g.name} root=({pos.x:F1},{pos.y:F2},{pos.z:F1}) " +
                          $"terrain={ground:F2} boundsMinY={r.bounds.min.y:F2} " +
                          $"height={r.bounds.size.y:F1} " +
                          $"meshMinY={local.min.y:F2} meshMaxY={local.max.y:F2} " +
                          $"lossyScale={g.transform.lossyScale.y:F2}");
            }
        }

        /// <summary>The largest objects, which is where a sky-sized plane hides.</summary>
        private static void Biggest(MeshRenderer[] all)
        {
            foreach (var r in all.OrderByDescending(r => r.bounds.size.magnitude).Take(25))
            {
                var m = r.sharedMaterial;
                var s = r.bounds.size;
                Debug.Log($"[CampusProbe] BIG {Path(r.transform)} " +
                          $"size=({s.x:F1},{s.y:F1},{s.z:F1}) centre={r.bounds.center} " +
                          $"mat={(m ? m.name : "NONE")} shader={(m ? m.shader.name : "-")} " +
                          $"queue={(m ? m.renderQueue : -1)}");
            }
        }

        /// <summary>
        /// Props render nearly black in the stills. Either their albedo is
        /// black or their material never got one — this says which, and how
        /// many objects are affected rather than how many materials are.
        /// </summary>
        private static void DarkMaterials(MeshRenderer[] all)
        {
            var dark = new Dictionary<string, int>();
            var noTex = new Dictionary<string, int>();
            foreach (var r in all)
            {
                foreach (var m in r.sharedMaterials)
                {
                    if (m == null) continue;
                    var c = m.HasProperty("_BaseColor") ? m.GetColor("_BaseColor") : Color.white;
                    var lum = 0.2126f * c.linear.r + 0.7152f * c.linear.g + 0.0722f * c.linear.b;
                    var tex = m.HasProperty("_BaseMap") ? m.GetTexture("_BaseMap") : null;
                    if (tex == null)
                    {
                        noTex.TryGetValue(m.name, out var n0); noTex[m.name] = n0 + 1;
                        if (lum < 0.02f)
                        {
                            dark.TryGetValue(m.name, out var n); dark[m.name] = n + 1;
                        }
                    }
                }
            }
            Debug.Log($"[CampusProbe] {noTex.Count} materials with no base map " +
                      $"on {noTex.Values.Sum()} renderers; " +
                      $"{dark.Count} of them are near-black on {dark.Values.Sum()} renderers");
            foreach (var kv in dark.OrderByDescending(k => k.Value).Take(10))
                Debug.Log($"[CampusProbe]   BLACK {kv.Key} x{kv.Value}");
            foreach (var kv in noTex.OrderByDescending(k => k.Value).Take(10))
                Debug.Log($"[CampusProbe]   NOMAP {kv.Key} x{kv.Value}");
        }

        /// <summary>What actually stands near the camera that saw nothing.</summary>
        private static void AroundTheEye(MeshRenderer[] all)
        {
            var near = all.Where(r => Vector3.Distance(
                    new Vector3(r.bounds.center.x, 0f, r.bounds.center.z),
                    new Vector3(JungleEye.x, 0f, JungleEye.z)) < 120f)
                .OrderBy(r => Vector3.Distance(r.bounds.center, JungleEye)).ToList();
            Debug.Log($"[CampusProbe] {near.Count} renderers within 120 m of the jungle eye");
            foreach (var r in near.Take(15))
            {
                var s = r.bounds.size;
                Debug.Log($"[CampusProbe]   NEAR {Path(r.transform)} " +
                          $"d={Vector3.Distance(r.bounds.center, JungleEye):F1} " +
                          $"size=({s.x:F1},{s.y:F1},{s.z:F1}) " +
                          $"y={r.bounds.center.y:F1} enabled={r.enabled} " +
                          $"active={r.gameObject.activeInHierarchy}");
            }
            var tallest = near.OrderByDescending(r => r.bounds.size.y).FirstOrDefault();
            if (tallest != null)
                Debug.Log($"[CampusProbe]   tallest nearby is {Path(tallest.transform)} " +
                          $"at {tallest.bounds.size.y:F1} m");
        }

        /// <summary>LOD switch points, in case near geometry is being culled.</summary>
        private static void LodSample()
        {
            var groups = UnityEngine.Object.FindObjectsByType<LODGroup>();
            foreach (var g in groups.Take(5))
            {
                var lods = g.GetLODs();
                var t = string.Join(", ", lods.Select((l, i) =>
                    $"LOD{i}<{l.screenRelativeTransitionHeight:F3}:{l.renderers.Length}r"));
                Debug.Log($"[CampusProbe] LODGROUP {g.name} size={g.size:F1} {t}");
            }
        }

        /// <summary>
        /// Try the axis fix on a single model before spending a day on all
        /// of them: reimport one FBX with the conversion baked into the mesh,
        /// then measure the node the prefab builder would copy.
        ///
        /// Run: -executeMethod RunCyra.Editor.CampusSceneProbe.VerifyAxisBatch
        /// </summary>
        public static void VerifyAxisBatch()
        {
            try { VerifyAxis(); EditorApplication.Exit(0); }
            catch (Exception e) { Debug.LogError($"[CampusProbe] {e}"); EditorApplication.Exit(1); }
        }

        private static void VerifyAxis()
        {
            foreach (var path in new[]
                     {
                         "Assets/Art/Campus/Flora/GW_FV2_RangePine0.fbx",
                         "Assets/Art/Campus/Props/library_00.fbx",
                     })
            {
                var mi = AssetImporter.GetAtPath(path) as ModelImporter;
                if (mi == null) { Debug.LogWarning($"[CampusProbe] no importer at {path}"); continue; }
                Debug.Log($"[CampusProbe] {path}: bakeAxisConversion was {mi.bakeAxisConversion}");
                mi.bakeAxisConversion = true;
                mi.SaveAndReimport();

                var asset = AssetDatabase.LoadAssetAtPath<GameObject>(path);
                if (asset == null) { Debug.LogWarning($"[CampusProbe] no asset at {path}"); continue; }
                var n = 0;
                foreach (var t in asset.GetComponentsInChildren<Transform>(true))
                {
                    var mf = t.GetComponent<MeshFilter>();
                    if (mf == null || mf.sharedMesh == null) continue;
                    if (n++ >= 3) break;
                    var b = mf.sharedMesh.bounds;
                    Debug.Log($"[CampusProbe] BAKED {t.name} mesh=({b.size.x:F2},{b.size.y:F2}," +
                              $"{b.size.z:F2}) min=({b.min.x:F2},{b.min.y:F2},{b.min.z:F2}) " +
                              $"nodeRot={t.localEulerAngles} nodeScale={t.localScale}");
                }
            }
        }

        private static string Path(Transform t)
        {
            var s = t.name;
            while (t.parent != null) { t = t.parent; s = t.name + "/" + s; }
            return s;
        }
    }
}
