using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// Builds the campus prop library and lays the world out from it.
    ///
    /// blender_unity/u_props.py ships unique meshes only — one entry per mesh
    /// datablock, not per object — plus a placement list. This turns each
    /// unique mesh into a prefab (with an LODGroup where the exporter wrote an
    /// LOD chain) and instantiates the placements into per-chunk parents, so
    /// the 1.7 km world stays cullable and can later be split into additive
    /// scenes on the same chunk grid.
    ///
    /// Run: -executeMethod RunCyra.Editor.CampusPropImporter.ImportBatch
    /// </summary>
    public static class CampusPropImporter
    {
        private const string ArtDir = "Assets/Art/Campus";

        /// <summary>One library: where its FBX live and what it is called.</summary>
        private class Library
        {
            public string Manifest;      // json file in the export directory
            public string Placements;
            public string SubDir;        // sub-directory inside the export
            public string LibDir;        // where the FBX land in the project
            public string PrefabDir;
            public string RootName;      // scene parent for the instances
        }

        private static readonly Library Props = new Library
        {
            Manifest = "props_manifest.json", Placements = "placements.json",
            SubDir = "props", LibDir = ArtDir + "/Props",
            PrefabDir = ArtDir + "/Prefabs", RootName = "CampusProps",
        };

        private static readonly Library Flora = new Library
        {
            Manifest = "flora_manifest.json", Placements = "flora_instances.json",
            SubDir = "flora", LibDir = ArtDir + "/Flora",
            PrefabDir = ArtDir + "/FloraPrefabs", RootName = "CampusFlora",
        };

        // Screen-height thresholds Unity switches LODs at. Tuned for a world
        // where most props are read at 20-200 m, not held up to the camera.
        private static readonly float[] LodHeights = { 0.35f, 0.12f, 0.02f };

        // Anything smaller than this is scenery a player walks over, not into.
        private const float ColliderMinMeters = 2.5f;
        private const int ColliderMaxTris = 8000;

        [Serializable]
        private class PrefabSpec
        {
            public string prefab;
            public string file;
            public int lods;
            public int[] tris;
            public int sourceTris;
            public int instances;
            public string[] materials;
            public float[] sizeMeters;      // props: Blender x, y, z
            public float heightMeters;      // flora: Blender z alone
        }

        [Serializable] private class PrefabList { public PrefabSpec[] prefabs; }

        [Serializable]
        private class Placement
        {
            public string prefab;
            public string chunk;
            public float[] pos;
            public float[] rot;
            public float[] scale;
        }

        [Serializable]
        private class PlacementList
        {
            public float chunkSize;
            public float worldMin;
            public Placement[] items;
        }

        public static void ImportBatch()
        {
            try { Import(); ImportFlora(); EditorApplication.Exit(0); }
            catch (Exception e) { Debug.LogError($"[CampusProps] {e}"); EditorApplication.Exit(1); }
        }

        [MenuItem("Tools/RunCyra/Campus/Import Props From Blender", priority = 101)]
        public static void Import() { ImportLibrary(Props); }

        [MenuItem("Tools/RunCyra/Campus/Import Vegetation From Blender", priority = 103)]
        public static void ImportFlora() { ImportLibrary(Flora); }

        private static void ImportLibrary(Library lib)
        {
            var dir = CampusTerrainImporter.SourceDir;
            var manifestPath = Path.Combine(dir, lib.Manifest);
            var placementPath = Path.Combine(dir, lib.Placements);
            if (!File.Exists(manifestPath) || !File.Exists(placementPath))
            {
                Debug.LogWarning($"[CampusProps] no {lib.Manifest} in {dir} — stage not run yet");
                return;
            }

            Directory.CreateDirectory(lib.LibDir);
            Directory.CreateDirectory(lib.PrefabDir);

            var manifest = JsonUtility.FromJson<PrefabList>(File.ReadAllText(manifestPath));
            var placements = JsonUtility.FromJson<PlacementList>(File.ReadAllText(placementPath));

            var files = manifest.prefabs.Select(p => p.file).Distinct().ToList();
            try
            {
                AssetDatabase.StartAssetEditing();
                foreach (var f in files) CopyAndImportFbx(dir, lib, f);
            }
            finally
            {
                AssetDatabase.StopAssetEditing();
                AssetDatabase.Refresh();
            }

            var prefabs = new Dictionary<string, GameObject>();
            var sky = 0;
            foreach (var spec in manifest.prefabs)
            {
                if (IsAtmosphereCard(spec.materials)) { sky++; continue; }
                var go = BuildPrefab(lib, spec);
                if (go != null) prefabs[spec.prefab] = go;
            }
            if (sky > 0)
                Debug.Log($"[CampusProps] {lib.RootName}: skipped {sky} sky card(s)");
            AssetDatabase.SaveAssets();

            // Say how many prefabs the shape check actually measured. Zero
            // warnings is not evidence on its own -- a check that never ran
            // is just as quiet as one that passed, and this pipeline has
            // already shipped one silent zero per stage.
            Debug.Log($"[CampusProps] {lib.RootName}: shape checked on " +
                      $"{_shapeChecked} prefabs, {_shapeWrong} wrong, " +
                      $"{_shapeSkipped} had no height to check against");
            _shapeChecked = _shapeWrong = _shapeSkipped = 0;

            LayOutWorld(lib, prefabs, placements);
            Debug.Log($"[CampusProps] {lib.RootName}: {prefabs.Count} prefabs from " +
                      $"{files.Count} FBX, {placements.items.Length} placements");
        }

        private static void CopyAndImportFbx(string srcDir, Library lib, string file)
        {
            var src = Path.Combine(srcDir, lib.SubDir, file);
            var dst = $"{lib.LibDir}/{file}";
            if (!File.Exists(src)) { Debug.LogWarning($"[CampusProps] missing {src}"); return; }
            if (!File.Exists(dst) ||
                File.GetLastWriteTimeUtc(src) > File.GetLastWriteTimeUtc(dst))
            {
                File.Copy(src, dst, true);
            }
            AssetDatabase.ImportAsset(dst, ImportAssetOptions.ForceUpdate);
            var mi = AssetImporter.GetAtPath(dst) as ModelImporter;
            if (mi == null) return;
            mi.globalScale = 1f;
            mi.useFileScale = true;
            // Not bakeAxisConversion. Measured on this project's own FBX:
            // with it on, the pine's mesh still came back 10.48 x 10.79 x
            // 18.04 with the height on Z and the node still carried
            // rotation (89.98, 0, 0). Unity keeps the axis conversion on the
            // node here whatever the flag says, so the conversion has to be
            // respected rather than baked away -- see BuildPrefab. Set
            // explicitly because a probe left it true on two assets, and an
            // importer setting that varies per file is a trap for whoever
            // reads the next measurement.
            mi.bakeAxisConversion = false;
            mi.importNormals = ModelImporterNormals.Import;
            mi.importTangents = ModelImporterTangents.CalculateMikk;
            mi.generateSecondaryUV = true;      // lightmap UVs; the props are static
            mi.importAnimation = false;
            mi.importCameras = false;
            mi.importLights = false;
            mi.isReadable = false;
            mi.materialImportMode = ModelImporterMaterialImportMode.None;
            mi.meshCompression = ModelImporterMeshCompression.Medium;
            mi.SaveAndReimport();
        }


        /// <summary>
        /// Which nodes of an imported model make up this prefab's LOD chain.
        ///
        /// Pure string work on purpose: this rule decides whether a prefab is
        /// built at all, it has failed silently twice, and neither failure
        /// raises anything — the only symptom is a count. Keeping it free of
        /// AssetDatabase lets CampusImporterNodePickingTests check it in
        /// seconds instead of after a three-hour import.
        ///
        /// Order matters. A multi-object FBX imports with a root named after
        /// the file, which is also the prefab name, so matching the bare name
        /// first would add that root alongside its own LOD children and clone
        /// the hierarchy into itself. A single-object FBX has no children at
        /// all — its one object IS the root — which is how 39 of 73 flora
        /// prefabs were never built.
        /// </summary>
        internal static string[] PickNodes(string prefab, IReadOnlyList<string> names,
                                           IReadOnlyList<bool> hasMesh)
        {
            var lodPrefix = prefab + "_LOD";
            var lods = new List<(int Level, string Name)>();
            for (var i = 0; i < names.Count; i++)
            {
                if (!names[i].StartsWith(lodPrefix, StringComparison.Ordinal)) continue;
                var tail = names[i].Substring(lodPrefix.Length);
                // Only digits may follow, or "Cube.0" claims "Cube.007_LOD0".
                if (tail.Length == 0 || !tail.All(char.IsDigit)) continue;
                lods.Add((int.Parse(tail), names[i]));
            }
            if (lods.Count > 0)
                // By level, not by name: an ordinal sort puts _LOD10 before
                // _LOD2 and hands Unity a chain whose cheapest level is the
                // heaviest one.
                return lods.OrderBy(l => l.Level).Select(l => l.Name).ToArray();

            var bare = new List<string>();
            for (var i = 0; i < names.Count; i++)
                if (names[i] == prefab && hasMesh[i]) bare.Add(names[i]);
            if (bare.Count > 0) return bare.ToArray();

            // A node renamed on import is still unambiguous while it is the
            // only geometry in the file; two candidates would be a guess.
            var single = -1;
            var count = 0;
            for (var i = 0; i < names.Count; i++)
                if (hasMesh[i]) { single = i; count++; }
            return count == 1 ? new[] { names[single] } : System.Array.Empty<string>();
        }

        /// <summary>One prefab per unique mesh, with an LODGroup when it has a chain.</summary>
        // Cirrus, rain veils, heat haze, backdrop canvas. The render scene
        // paints its atmosphere with geometry because Cycles composites it
        // through transparency; URP draws its own sky and renders the same
        // card opaque. A 5.2 km cirrus plane 640 m up became a ceiling over
        // the whole campus with cloud-shaped holes in it, and two 2 x 2 m
        // rain veils scaled to 300 x 190 m and stood upright became black
        // walls across the mountain view. The exporter no longer ships these,
        // but exports made before it learned that still carry them, and
        // rebuilding one costs a day.
        private static readonly string[] SkyMaterialHints =
            { "cirrus", "cloud", "cumulus", "stratus", "canvassky", "skydome",
              "starfield", "veil", "haze", "godray" };

        /// <summary>
        /// Internal so the report can reconcile against the same rule instead
        /// of its own copy: a prefab this skips is one the export promised and
        /// nobody should be looking for in the scene.
        /// </summary>
        internal static bool IsAtmosphereCard(IReadOnlyList<string> materials)
        {
            if (materials == null || materials.Count == 0) return false;
            // Blender's animated bolt alpha/emission is not exported to Unity.
            // A baked bolt would remain visible permanently in clear weather.
            return materials.All(m => !string.IsNullOrEmpty(m) &&
                (SkyMaterialHints.Any(h => m.ToLowerInvariant().Contains(h)) ||
                 m.StartsWith("GW_Bolt_Core_", StringComparison.Ordinal) ||
                 m.StartsWith("GW_Bolt_Halo_", StringComparison.Ordinal)));
        }

        /// <summary>
        /// Does the built prefab have the shape Blender says it has?
        ///
        /// The manifest already records each proto's size in metres, measured
        /// in the scene it came from. Comparing that to the prefab's own
        /// bounds costs nothing and catches the whole family of transform
        /// mistakes — a dropped rotation, a doubled unit scale, a mirrored
        /// axis — none of which raise anything on their own. Every count in
        /// the report was green while the entire campus lay on its side.
        /// </summary>
        private static int _shapeChecked, _shapeSkipped, _shapeWrong;

        private static void CheckStandsUp(PrefabSpec spec, List<Renderer> renderers)
        {
            if (renderers.Count == 0) { _shapeSkipped++; return; }
            // Props carry all three dimensions, flora only the height; both
            // are Blender's, so its z is this height.
            // sizeMeters is already in Unity's order -- u_props writes
            // [x, z, y], so the height is [1]. Reading [2] compared a prop's
            // height against one of its horizontal extents, which passed
            // every object that was lying down and would have failed every
            // one that stood up.
            var wantY = spec.sizeMeters != null && spec.sizeMeters.Length >= 3
                ? spec.sizeMeters[1]
                : spec.heightMeters;
            if (wantY < 0.05f) { _shapeSkipped++; return; }   // a decal or a puddle
            _shapeChecked++;
            var got = renderers[0].bounds.size;
            if (Mathf.Abs(got.y - wantY) <= 0.2f * wantY) return;
            _shapeWrong++;
            var laidDown = Mathf.Abs(got.z - wantY) <= 0.2f * wantY ||
                           Mathf.Abs(got.x - wantY) <= 0.2f * wantY;
            Debug.LogWarning($"[CampusProps] {spec.prefab} is " +
                             $"({got.x:F1},{got.y:F1},{got.z:F1}) m but Blender says " +
                             $"it stands {wantY:F1} m" +
                             (laidDown ? " — it is lying on its back" : ""));
        }

        private static GameObject BuildPrefab(Library lib, PrefabSpec spec)
        {
            var fbxPath = $"{lib.LibDir}/{spec.file}";
            var asset = AssetDatabase.LoadAssetAtPath<GameObject>(fbxPath);
            if (asset == null) { Debug.LogWarning($"[CampusProps] no asset {fbxPath}"); return null; }

            // The exporter writes LODs as siblings named <prefab>_LOD0/1/2.
            // Search the whole imported hierarchy, not just direct children:
            // an FBX holding exactly ONE object imports with that object as
            // the prefab ROOT, so iterating children found nothing and every
            // single-LOD proto silently failed to build — 39 of 73, a perfect
            // split by LOD count.
            var all = asset.GetComponentsInChildren<Transform>(true);
            var names = all.Select(t => t.name).ToArray();
            var hasMesh = all.Select(t => t.GetComponent<MeshFilter>() != null).ToArray();
            var chosen = PickNodes(spec.prefab, names, hasMesh);
            if (chosen.Length == 0)
            {
                Debug.LogWarning($"[CampusProps] {spec.prefab}: no node in " +
                                 $"{spec.file} matched — prefab not built");
                return null;
            }
            var parts = chosen.Select(n => all.First(t => t.name == n)).ToList();

            var root = new GameObject(spec.prefab);
            var renderers = new List<Renderer>();
            foreach (var part in parts)
            {
                var copy = UnityEngine.Object.Instantiate(part.gameObject, root.transform);
                copy.name = part.name;
                // Position only. Blender writes its Z-up as a +90 X rotation
                // on the imported node and leaves the vertices Z-up, so
                // resetting the rotation to identity laid the whole campus on
                // its back -- the 18 m pine stood 10.8 m tall, the 13.8 m
                // dunes were 1 398 m "tall", and the jungle read as debris on
                // the ground. Every count in the report stayed green.
                // The position is still normalised: each proto's geometry is
                // recentred at export and the placement carries the world
                // position, so the LODs have to sit on top of each other.
                // Also retain conversion carried by an ancestor of this node.
                CampusRealismFinish.CopyMeshBasis(part, copy.transform);
                var r = copy.GetComponent<Renderer>();
                if (r != null) renderers.Add(r);
            }

            if (renderers.Count > 1)
            {
                var group = root.AddComponent<LODGroup>();
                var lods = new LOD[renderers.Count];
                for (var i = 0; i < renderers.Count; i++)
                {
                    var h = i < LodHeights.Length
                        ? LodHeights[i]
                        : LodHeights[LodHeights.Length - 1] * 0.5f;
                    lods[i] = new LOD(h, new[] { renderers[i] });
                }
                group.SetLODs(lods);
                group.RecalculateBounds();
                group.fadeMode = LODFadeMode.CrossFade;
                group.animateCrossFading = true;
            }

            CheckStandsUp(spec, renderers);

            // Paint now, in memory. The material pass can still do this
            // afterwards, but only by re-opening and re-saving every prefab.
            if (CampusMaterialImporter.Built.Count > 0 && spec.materials != null)
            {
                foreach (var r in root.GetComponentsInChildren<Renderer>(true))
                {
                    var mats = new Material[r.sharedMaterials.Length];
                    for (var i = 0; i < mats.Length; i++)
                        mats[i] = CampusMaterialImporter.Resolve(
                            i < spec.materials.Length ? spec.materials[i] : null);
                    r.sharedMaterials = mats;
                }
            }

            AddCollider(lib, spec, root, renderers);

            var path = $"{lib.PrefabDir}/{spec.prefab}.prefab";
            var saved = PrefabUtility.SaveAsPrefabAsset(root, path);
            UnityEngine.Object.DestroyImmediate(root);
            return saved;
        }

        /// <summary>
        /// Give architecture something to stand on and walk into.
        ///
        /// Only geometry big enough to block a player gets a collider, and it
        /// gets the cheapest LOD's mesh rather than LOD0: collision wants the
        /// coarse shape, and a 60 000-triangle MeshCollider per building would
        /// cost more than the rendering. Vegetation is skipped entirely --
        /// nobody should collide with a leaf, and 6 720 tree colliders would
        /// dwarf everything else in the physics scene.
        /// </summary>
        private static void AddCollider(Library lib, PrefabSpec spec,
                                        GameObject root, List<Renderer> renderers)
        {
            if (lib.RootName != Props.RootName) return;
            if (renderers.Count == 0) return;
            if (spec.sizeMeters == null || spec.sizeMeters.Length < 3) return;

            var size = Mathf.Max(spec.sizeMeters[0],
                       Mathf.Max(spec.sizeMeters[1], spec.sizeMeters[2]));
            if (size < ColliderMinMeters) return;

            var shape = renderers[renderers.Count - 1];
            var mf = shape.GetComponent<MeshFilter>();
            if (mf == null || mf.sharedMesh == null) return;
            if (mf.sharedMesh.triangles.Length / 3 > ColliderMaxTris)
            {
                // Too dense to collide against: a box round the renderer
                // bounds still stops the player, at no per-triangle cost.
                var box = root.AddComponent<BoxCollider>();
                box.center = shape.bounds.center - root.transform.position;
                box.size = shape.bounds.size;
                return;
            }
            var col = shape.gameObject.AddComponent<MeshCollider>();
            col.sharedMesh = mf.sharedMesh;
            col.convex = false;
        }

        private static void LayOutWorld(Library lib, Dictionary<string, GameObject> prefabs,
                                        PlacementList placements)
        {
            var world = GameObject.Find("CampusWorld") ?? new GameObject("CampusWorld");
            var propsRootGo = GameObject.Find(lib.RootName);
            if (propsRootGo != null) UnityEngine.Object.DestroyImmediate(propsRootGo);
            propsRootGo = new GameObject(lib.RootName);
            propsRootGo.transform.SetParent(world.transform, false);

            var chunks = new Dictionary<string, Transform>();
            var missing = new HashSet<string>();
            var placed = 0;

            foreach (var it in placements.items)
            {
                if (!prefabs.TryGetValue(it.prefab, out var prefab) || prefab == null)
                {
                    missing.Add(it.prefab);
                    continue;
                }
                if (!chunks.TryGetValue(it.chunk, out var parent))
                {
                    var go = new GameObject($"Chunk_{it.chunk}");
                    go.transform.SetParent(propsRootGo.transform, false);
                    parent = go.transform;
                    chunks[it.chunk] = parent;
                }
                var inst = (GameObject)PrefabUtility.InstantiatePrefab(prefab, parent);
                inst.transform.position = new Vector3(it.pos[0], it.pos[1], it.pos[2]);
                inst.transform.rotation = Quaternion.Euler(it.rot[0], it.rot[1], it.rot[2]);
                inst.transform.localScale = new Vector3(it.scale[0], it.scale[1], it.scale[2]);
                GameObjectUtility.SetStaticEditorFlags(inst, StaticEditorFlags.BatchingStatic |
                    StaticEditorFlags.OccluderStatic | StaticEditorFlags.OccludeeStatic |
                    StaticEditorFlags.ContributeGI | StaticEditorFlags.ReflectionProbeStatic);
                placed++;
            }

            if (missing.Count > 0)
                Debug.LogWarning($"[CampusProps] {missing.Count} prefabs referenced by " +
                                 $"placements were never built, e.g. {string.Join(", ", missing.Take(5))}");
            Debug.Log($"[CampusProps] placed {placed} instances into {chunks.Count} chunks");
        }
    }
}
