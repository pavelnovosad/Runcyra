using System;
using System.IO;
using UnityEditor;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// Turns the Blender campus ground into a real Unity Terrain.
    ///
    /// The Blender scene carries the ground as a 566x566 mesh sheet plus a
    /// separate mountain range — both static heightfields, both useless to a
    /// real-time renderer in mesh form. blender_unity/u_terrain.py raycasts
    /// them into a heightmap and reads the GW_ZoneA/GW_ZoneB biome weights
    /// into a splatmap; this reads that pair back and builds the Terrain, so
    /// the ground gets geometry LOD, quad-tree culling and detail/tree
    /// instancing instead of two million static triangles.
    ///
    /// Run: -executeMethod RunCyra.Editor.CampusTerrainImporter.ImportBatch
    /// </summary>
    public static class CampusTerrainImporter
    {
        private const string AssetDir = "Assets/Art/Campus";
        private const string LayerDir = AssetDir + "/TerrainLayers";
        private const string TerrainAsset = AssetDir + "/CampusTerrain.asset";

        [Serializable]
        private class LayerSpec
        {
            public string name;
            public string albedo;
            public string normal;
            public float tile = 4f;
            public float[] tint;
            public float smoothness = 0.1f;
        }

        [Serializable]
        private class SeaSpec
        {
            public float level;
            public float[] sizeMeters;
            public float[] centre;
            public string material;
        }

        [Serializable]
        private class TerrainSpec
        {
            public string heightmap;
            public int heightmapRes;
            public string splatmap;
            public int splatmapRes;
            public string[] layers;
            public float[] unityPosition;
            public float[] size;
            public float heightMin;
            public float heightMax;
            public float seaLevel;
            public SeaSpec sea;
            public LayerSpec[] layerTextures;
        }

        /// <summary>Where u_terrain.py drops its output.</summary>
        public static string SourceDir =>
            Path.GetFullPath(Path.Combine(Application.dataPath, "../../blender_unity/out"));

        public static void ImportBatch()
        {
            try { Import(); EditorApplication.Exit(0); }
            catch (Exception e) { Debug.LogError($"[CampusTerrain] {e}"); EditorApplication.Exit(1); }
        }

        [MenuItem("Tools/RunCyra/Campus/Import Terrain From Blender", priority = 100)]
        public static void Import()
        {
            var dir = SourceDir;
            var jsonPath = Path.Combine(dir, "terrain.json");
            if (!File.Exists(jsonPath))
                throw new FileNotFoundException(
                    $"No terrain.json at {jsonPath}. Run blender_unity/u_terrain.py first.");

            var spec = JsonUtility.FromJson<TerrainSpec>(File.ReadAllText(jsonPath));
            Directory.CreateDirectory(LayerDir);

            var td = AssetDatabase.LoadAssetAtPath<TerrainData>(TerrainAsset);
            if (td == null)
            {
                td = new TerrainData();
                AssetDatabase.CreateAsset(td, TerrainAsset);
            }

            ApplyHeights(td, spec, dir);
            td.terrainLayers = BuildLayers(spec);
            ApplySplat(td, spec, dir);

            EditorUtility.SetDirty(td);
            AssetDatabase.SaveAssets();

            PlaceInScene(td, spec);
            PlaceSea(spec);
            Debug.Log($"[CampusTerrain] {spec.heightmapRes}^2 heights, " +
                      $"{spec.splatmapRes}^2 splat, {spec.layers.Length} layers, " +
                      $"{spec.size[0]}x{spec.size[2]} m, " +
                      $"height {spec.heightMin:F1}..{spec.heightMax:F1} m");
        }

        private static void ApplyHeights(TerrainData td, TerrainSpec spec, string dir)
        {
            var res = spec.heightmapRes;
            var bytes = File.ReadAllBytes(Path.Combine(dir, spec.heightmap));
            var expect = res * res * 2;
            if (bytes.Length != expect)
                throw new InvalidDataException(
                    $"heightmap is {bytes.Length} bytes, expected {expect} for {res}^2 uint16");

            td.heightmapResolution = res;
            // Terrain size Y is the full modelled height span, so the raw's
            // 0..1 range maps straight onto it with no rescaling.
            td.size = new Vector3(spec.size[0], Mathf.Max(1f, spec.size[1]), spec.size[2]);

            var h = new float[res, res];
            var k = 0;
            for (var z = 0; z < res; z++)
            {
                for (var x = 0; x < res; x++)
                {
                    h[z, x] = (bytes[k] | (bytes[k + 1] << 8)) / 65535f;
                    k += 2;
                }
            }
            td.SetHeights(0, 0, h);
        }

        private static void ApplySplat(TerrainData td, TerrainSpec spec, string dir)
        {
            var res = spec.splatmapRes;
            var n = spec.layers.Length;
            var bytes = File.ReadAllBytes(Path.Combine(dir, spec.splatmap));
            var expect = res * res * n;
            if (bytes.Length != expect)
                throw new InvalidDataException(
                    $"splatmap is {bytes.Length} bytes, expected {expect} for {res}^2 x {n}");

            td.alphamapResolution = res;
            var a = new float[res, res, n];
            var k = 0;
            for (var z = 0; z < res; z++)
            {
                for (var x = 0; x < res; x++)
                {
                    var sum = 0f;
                    for (var l = 0; l < n; l++) sum += bytes[k + l];
                    if (sum <= 0f) { a[z, x, 1] = 1f; k += n; continue; }
                    for (var l = 0; l < n; l++) a[z, x, l] = bytes[k + l] / sum;
                    k += n;
                }
            }
            td.SetAlphamaps(0, 0, a);
        }

        private static TerrainLayer[] BuildLayers(TerrainSpec spec)
        {
            var layers = new TerrainLayer[spec.layerTextures.Length];
            for (var i = 0; i < layers.Length; i++)
            {
                var ls = spec.layerTextures[i];
                var path = $"{LayerDir}/{ls.name}.terrainlayer";
                var layer = AssetDatabase.LoadAssetAtPath<TerrainLayer>(path);
                if (layer == null)
                {
                    layer = new TerrainLayer();
                    AssetDatabase.CreateAsset(layer, path);
                }
                layer.diffuseTexture = ResolveTexture(ls, "albedo", ls.albedo, true)
                                       ?? FlatTexture(ls);
                var nrm = ResolveTexture(ls, "normal", ls.normal, false);
                if (nrm != null) layer.normalMapTexture = nrm;
                layer.normalScale = 1f;
                layer.tileSize = new Vector2(ls.tile, ls.tile);
                layer.tileOffset = Vector2.zero;
                layer.smoothness = ls.smoothness;
                layer.metallic = 0f;
                FinishLawnLayer(layer);
                EditorUtility.SetDirty(layer);
                layers[i] = layer;
            }
            return layers;
        }

        internal static bool FinishLawnLayer(TerrainLayer layer)
        {
            if (layer == null || layer.name != "grass") return false;
            // The generic Blender image-name match chose aerial_grass_rock:
            // moss and gravel, unsuitable for the campus's maintained lawns.
            var color = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Grass004/Color.jpg");
            var normal = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Grass004/Normal.jpg");
            if (color == null || normal == null) return false;
            layer.diffuseTexture = color;
            layer.normalMapTexture = normal;
            layer.tileSize = new Vector2(2f, 2f);
            layer.normalScale = 0.45f;
            layer.smoothness = 0.08f;
            layer.metallic = 0f;
            return true;
        }

        /// <summary>Copy a Blender-side photo into the project and import it.</summary>
        private static Texture2D ResolveTexture(LayerSpec ls, string kind, string src, bool srgb)
        {
            if (string.IsNullOrEmpty(src) || !File.Exists(src)) return null;
            var dst = $"{LayerDir}/{ls.name}_{kind}{Path.GetExtension(src)}";
            if (!File.Exists(dst) ||
                File.GetLastWriteTimeUtc(src) > File.GetLastWriteTimeUtc(dst))
            {
                File.Copy(src, dst, true);
                AssetDatabase.ImportAsset(dst, ImportAssetOptions.ForceUpdate);
            }
            var ti = (TextureImporter)AssetImporter.GetAtPath(dst);
            if (ti != null)
            {
                ti.sRGBTexture = srgb;
                ti.textureType = srgb ? TextureImporterType.Default
                                      : TextureImporterType.NormalMap;
                ti.wrapMode = TextureWrapMode.Repeat;
                ti.maxTextureSize = 2048;
                ti.SaveAndReimport();
            }
            return AssetDatabase.LoadAssetAtPath<Texture2D>(dst);
        }

        /// <summary>Biome-tinted 8x8 stand-in when no photo matched the layer.</summary>
        private static Texture2D FlatTexture(LayerSpec ls)
        {
            var path = $"{LayerDir}/{ls.name}_flat.png";
            var c = ls.tint != null && ls.tint.Length >= 3
                ? new Color(ls.tint[0], ls.tint[1], ls.tint[2])
                : Color.grey;
            if (!File.Exists(path))
            {
                var tex = new Texture2D(8, 8, TextureFormat.RGBA32, false);
                var px = new Color[64];
                for (var i = 0; i < px.Length; i++) px[i] = c;
                tex.SetPixels(px);
                tex.Apply();
                File.WriteAllBytes(path, tex.EncodeToPNG());
                UnityEngine.Object.DestroyImmediate(tex);
                AssetDatabase.ImportAsset(path, ImportAssetOptions.ForceUpdate);
            }
            Debug.LogWarning($"[CampusTerrain] layer '{ls.name}' has no photo — " +
                             "using a flat tint. Bake it in u_bake.py.");
            return AssetDatabase.LoadAssetAtPath<Texture2D>(path);
        }

        /// <summary>
        /// The Aegean is a separate flat sheet in Blender, not part of the
        /// heightfield, so it comes across as its own plane. Its material is
        /// whatever u_bake produced for GW_Sea — assigned by the material
        /// importer, which runs after this.
        /// </summary>
        private static void PlaceSea(TerrainSpec spec)
        {
            if (spec.sea == null || spec.sea.sizeMeters == null) return;
            var root = GameObject.Find("CampusWorld") ?? new GameObject("CampusWorld");
            var existing = GameObject.Find("CampusSea");
            if (existing != null) UnityEngine.Object.DestroyImmediate(existing);

            var go = GameObject.CreatePrimitive(PrimitiveType.Plane);
            go.name = "CampusSea";
            go.transform.SetParent(root.transform, false);
            go.transform.position = new Vector3(
                spec.sea.centre[0], spec.sea.level, spec.sea.centre[1]);
            // Unity's built-in plane is 10 x 10 m at scale 1.
            go.transform.localScale = new Vector3(
                spec.sea.sizeMeters[0] / 10f, 1f, spec.sea.sizeMeters[1] / 10f);
            go.isStatic = true;
            // The sheet is decorative: a collider this large would swallow
            // every raycast the game does out over the water.
            UnityEngine.Object.DestroyImmediate(go.GetComponent<Collider>());
        }

        private static void PlaceInScene(TerrainData td, TerrainSpec spec)
        {
            var root = GameObject.Find("CampusWorld") ?? new GameObject("CampusWorld");
            var existing = GameObject.Find("CampusTerrain");
            if (existing != null) UnityEngine.Object.DestroyImmediate(existing);

            var go = Terrain.CreateTerrainGameObject(td);
            go.name = "CampusTerrain";
            go.transform.SetParent(root.transform, false);
            go.transform.position = new Vector3(
                spec.unityPosition[0], spec.unityPosition[1], spec.unityPosition[2]);
            go.isStatic = true;

            var t = go.GetComponent<Terrain>();
            // Terrain.CreateTerrainGameObject hands back the built-in terrain
            // material, which URP cannot render: the layers come out white up
            // close while the low-res basemap still shows colour past
            // basemapDistance. That split — white near, textured far — is the
            // signature of exactly this, and it needs the URP terrain shader.
            var matPath = AssetDir + "/CampusTerrain.mat";
            var mat = AssetDatabase.LoadAssetAtPath<Material>(matPath);
            var shader = Shader.Find("Universal Render Pipeline/Terrain/Lit");
            if (shader == null)
                Debug.LogError("[CampusTerrain] URP terrain shader not found — " +
                               "the ground will render untextured");
            else
            {
                if (mat == null)
                {
                    mat = new Material(shader);
                    AssetDatabase.CreateAsset(mat, matPath);
                }
                mat.shader = shader;
                EditorUtility.SetDirty(mat);
                t.materialTemplate = mat;
            }

            t.heightmapPixelError = 3f;          // crisper silhouette than the default 5
            t.basemapDistance = 400f;            // keep real PBR layers out to 400 m
            t.allowAutoConnect = true;
            t.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.On;
        }
    }
}
