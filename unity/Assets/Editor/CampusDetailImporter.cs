using System;
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// Ground cover across the whole campus, as Unity terrain detail layers.
    ///
    /// The render scene plants grass only around its hero cameras — 26 338
    /// tufts, because Cycles cannot afford a million. Unity's detail system
    /// instances from a density map with its own distance fade, so
    /// blender_unity/u_detail.py derives coverage for the entire 1.7 km from
    /// the splatmap and this hangs it on the terrain, using the busiest
    /// ground-cover meshes from the Blender scene as the prototypes.
    ///
    /// Run: -executeMethod RunCyra.Editor.CampusDetailImporter.ImportBatch
    /// </summary>
    public static class CampusDetailImporter
    {
        private const string ArtDir = "Assets/Art/Campus";
        private const string CoverDir = ArtDir + "/GroundCover";
        private const string TerrainAsset = ArtDir + "/CampusTerrain.asset";

        [Serializable]
        private class DetailLayerSpec
        {
            public string name;
            public string file;
            public string followsLayer;
            public int maxDensity;
            public float coverageFraction;
        }

        [Serializable]
        private class DetailSpec
        {
            public int resolution;
            public int patchSize;
            public DetailLayerSpec[] layers;
        }

        [Serializable]
        private class CoverProto
        {
            public string mesh;
            public string prefab;
            public string file;
            public int instances;
            public int tris;
            public float heightMeters;
            public string[] materials;
        }

        [Serializable] private class CoverList { public CoverProto[] protos; }

        // Which exported ground-cover mesh best serves each density layer.
        // Matched on the mesh name; the first hit wins, otherwise the layer
        // falls back to the busiest proto in the scene.
        private static readonly Dictionary<string, string[]> Hints = new()
        {
            { "meadow_grass", new[] { "grass", "tuft", "clump" } },
            { "jungle_fern", new[] { "fern", "understor", "frond" } },
            { "dune_tussock", new[] { "tussock", "dune", "grass" } },
            { "shore_weed", new[] { "weed", "seaweed", "wrack" } },
            { "rock_lichen", new[] { "lichen", "moss" } },
            { "marsh_reed", new[] { "reed", "marsh", "rush" } },
        };

        public static void ImportBatch()
        {
            try { Import(); EditorApplication.Exit(0); }
            catch (Exception e) { Debug.LogError($"[CampusDetail] {e}"); EditorApplication.Exit(1); }
        }

        [MenuItem("Tools/RunCyra/Campus/Import Ground Cover From Blender", priority = 104)]
        public static void Import()
        {
            var dir = CampusTerrainImporter.SourceDir;
            var detailPath = Path.Combine(dir, "detail.json");
            if (!File.Exists(detailPath))
            {
                Debug.LogWarning($"[CampusDetail] no detail.json in {dir} — run u_detail.py");
                return;
            }
            var td = AssetDatabase.LoadAssetAtPath<TerrainData>(TerrainAsset);
            if (td == null)
                throw new FileNotFoundException(
                    $"No terrain at {TerrainAsset} — run the terrain import first");

            var spec = JsonUtility.FromJson<DetailSpec>(File.ReadAllText(detailPath));
            var protos = LoadCoverPrototypes(dir);
            if (protos.Count == 0)
            {
                Debug.LogWarning("[CampusDetail] no ground-cover meshes were exported — " +
                                 "density maps have nothing to instance");
                return;
            }

            var res = spec.resolution;
            // u_detail.py writes instance counts (0..14), not 0..255 coverage.
            td.SetDetailScatterMode(DetailScatterMode.InstanceCountMode);
            td.SetDetailResolution(res, Mathf.Max(8, spec.patchSize));

            var prototypes = new List<DetailPrototype>();
            var maps = new List<int[,]>();
            foreach (var layer in spec.layers)
            {
                var bytes = File.ReadAllBytes(Path.Combine(dir, layer.file));
                if (bytes.Length != res * res)
                {
                    Debug.LogWarning($"[CampusDetail] {layer.file} is {bytes.Length} bytes, " +
                                     $"expected {res * res} — skipped");
                    continue;
                }
                var proto = PickPrototype(layer.name, protos);
                if (proto == null) continue;

                prototypes.Add(new DetailPrototype
                {
                    prototype = proto,
                    usePrototypeMesh = true,
                    useInstancing = true,
                    renderMode = DetailRenderMode.VertexLit,
                    minWidth = 0.8f, maxWidth = 1.4f,
                    minHeight = 0.8f, maxHeight = 1.5f,
                    noiseSpread = 6f,
                    // Cover should read as part of the ground, not as a
                    // brighter carpet sitting on it.
                    healthyColor = new Color(0.72f, 0.78f, 0.55f),
                    dryColor = new Color(0.68f, 0.62f, 0.40f),
                    alignToGround = 0.4f,
                });

                var m = new int[res, res];
                var k = 0;
                for (var z = 0; z < res; z++)
                    for (var x = 0; x < res; x++)
                        m[z, x] = bytes[k++];
                maps.Add(m);
            }

            td.detailPrototypes = prototypes.ToArray();
            for (var i = 0; i < maps.Count; i++)
                td.SetDetailLayer(0, 0, i, maps[i]);

            EditorUtility.SetDirty(td);
            AssetDatabase.SaveAssets();
            Debug.Log($"[CampusDetail] {prototypes.Count} detail layers at {res}^2 " +
                      $"from {protos.Count} ground-cover meshes");
        }

        private static GameObject PickPrototype(string layerName,
                                                List<(string name, GameObject go)> protos)
        {
            if (Hints.TryGetValue(layerName, out var hints))
            {
                foreach (var h in hints)
                    foreach (var p in protos)
                        if (p.name.ToLowerInvariant().Contains(h))
                            return p.go;
            }
            return protos[0].go;
        }

        private static List<(string name, GameObject go)> LoadCoverPrototypes(string dir)
        {
            var result = new List<(string, GameObject)>();
            var listPath = Path.Combine(dir, "ground_cover.json");
            if (!File.Exists(listPath)) return result;
            var list = JsonUtility.FromJson<CoverList>(File.ReadAllText(listPath));
            if (list?.protos == null) return result;

            Directory.CreateDirectory(CoverDir);
            foreach (var p in list.protos)
            {
                if (string.IsNullOrEmpty(p.file)) continue;
                var src = Path.Combine(dir, "flora", p.file);
                if (!File.Exists(src)) continue;
                var dst = $"{CoverDir}/{p.file}";
                if (!File.Exists(dst) ||
                    File.GetLastWriteTimeUtc(src) > File.GetLastWriteTimeUtc(dst))
                {
                    File.Copy(src, dst, true);
                    AssetDatabase.ImportAsset(dst, ImportAssetOptions.ForceUpdate);
                }
                var go = AssetDatabase.LoadAssetAtPath<GameObject>(dst);
                if (go != null) result.Add((p.mesh, CampusGroundCoverFinish.Prepare(go)));
            }
            return result;
        }
    }
}
