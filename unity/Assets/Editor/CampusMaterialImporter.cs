using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// Rebuilds the campus's procedural Blender materials as URP Lit materials.
    ///
    /// blender_unity/u_bake.py bakes each node graph on a 2 x 2 m proxy into
    /// albedo / normal / mask (R metallic, G occlusion, A smoothness) /
    /// emission. This creates one URP material per baked set and hangs it on
    /// the prop prefabs by slot order — the FBX is imported with materials
    /// off, so slot order from props_manifest.json is the only binding, and it
    /// is the same order Blender wrote the mesh's material slots in.
    ///
    /// Tiling stays at 1: u_props gives UV-less meshes box-projected UVs at one
    /// tile per two metres, and the bake covers exactly two metres, so a tile
    /// is the same size in Unity as it was in the render.
    ///
    /// Run: -executeMethod RunCyra.Editor.CampusMaterialImporter.ImportBatch
    /// </summary>
    public static class CampusMaterialImporter
    {
        private const string ArtDir = "Assets/Art/Campus";
        private const string TexDir = ArtDir + "/MaterialTextures";
        private const string MatDir = ArtDir + "/Materials";
        private const string PrefabDir = ArtDir + "/Prefabs";
        private const string FloraPrefabDir = ArtDir + "/FloraPrefabs";

        [Serializable]
        private class MatSpec
        {
            public string name;
            public string albedo;
            public string normal;
            public string mask;
            public string emission;
            public float[] tint;
            public float metallic;
            public float smoothness = 0.5f;
            public string alphaMode = "opaque";
            public float tileMeters = 2f;
            public float emissionStrength = 1f;
        }

        [Serializable] private class MatList { public MatSpec[] materials; }

        [Serializable]
        private class PrefabSpec
        {
            public string prefab;
            public string file;
            public int lods;
            public string[] materials;
        }

        [Serializable] private class PrefabList { public PrefabSpec[] prefabs; }

        public static void ImportBatch()
        {
            try { Import(); EditorApplication.Exit(0); }
            catch (Exception e) { Debug.LogError($"[CampusMaterials] {e}"); EditorApplication.Exit(1); }
        }

        /// <summary>
        /// Every baked material, built and ready to hang on a renderer.
        ///
        /// Populated by Build(); the prop importer paints prefabs from this
        /// while they are still in memory. Painting them afterwards means
        /// re-opening and re-saving each prefab, which on 6 971 of them cost
        /// most of a fourteen-hour import.
        /// </summary>
        public static Dictionary<string, Material> Built { get; private set; }
            = new Dictionary<string, Material>();

        /// <summary>Create the URP materials without touching any prefab.</summary>
        public static Dictionary<string, Material> Build()
        {
            var dir = CampusTerrainImporter.SourceDir;
            var specPath = Path.Combine(dir, "materials.json");
            if (!File.Exists(specPath))
                throw new FileNotFoundException($"Run blender_unity/u_bake.py first — no {specPath}");

            Directory.CreateDirectory(TexDir);
            Directory.CreateDirectory(MatDir);
            var list = JsonUtility.FromJson<MatList>(File.ReadAllText(specPath));

            try
            {
                AssetDatabase.StartAssetEditing();
                foreach (var spec in list.materials) CopyTextures(dir, spec);
            }
            finally
            {
                AssetDatabase.StopAssetEditing();
                AssetDatabase.Refresh();
            }

            var built = new Dictionary<string, Material>();
            foreach (var spec in list.materials)
            {
                var m = BuildMaterial(spec);
                if (m != null) built[spec.name] = m;
            }
            AssetDatabase.SaveAssets();
            Built = built;
            Debug.Log($"[CampusMaterials] {built.Count} materials built");
            return built;
        }

        internal static void RebuildMaterial(string name)
        {
            var dir=CampusTerrainImporter.SourceDir;
            var list=JsonUtility.FromJson<MatList>(File.ReadAllText(Path.Combine(dir,"materials.json")));
            var spec=Array.Find(list.materials,s=>s.name==name);
            if(spec==null)throw new InvalidOperationException("Material spec missing: "+name);
            CopyTextures(dir,spec);
            AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
            BuildMaterial(spec);
            AssetDatabase.SaveAssets();
        }

        /// <summary>Look a baked material up, or the neutral stand-in.</summary>
        public static Material Resolve(string name)
        {
            if (name != null && Built.TryGetValue(name, out var m) && m != null)
                return m;
            return Fallback();
        }

        [MenuItem("Tools/RunCyra/Campus/Import Materials From Blender", priority = 102)]
        public static void Import()
        {
            var dir = CampusTerrainImporter.SourceDir;
            var specPath = Path.Combine(dir, "materials.json");
            if (!File.Exists(specPath))
                throw new FileNotFoundException($"Run blender_unity/u_bake.py first — no {specPath}");

            Directory.CreateDirectory(TexDir);
            Directory.CreateDirectory(MatDir);

            var list = JsonUtility.FromJson<MatList>(File.ReadAllText(specPath));
            var built = new Dictionary<string, Material>();

            try
            {
                AssetDatabase.StartAssetEditing();
                foreach (var spec in list.materials) CopyTextures(dir, spec);
            }
            finally
            {
                AssetDatabase.StopAssetEditing();
                AssetDatabase.Refresh();
            }

            foreach (var spec in list.materials)
            {
                var m = BuildMaterial(spec);
                if (m != null) built[spec.name] = m;
            }
            AssetDatabase.SaveAssets();

            var assigned = AssignToPrefabs(dir, "props_manifest.json", PrefabDir, built)
                         + AssignToPrefabs(dir, "flora_manifest.json", FloraPrefabDir, built);
            AssignSea(dir, built);
            Debug.Log($"[CampusMaterials] {built.Count} materials built, " +
                      $"assigned to {assigned} prefab renderers");
        }

        private static void CopyTextures(string dir, MatSpec spec)
        {
            Copy(dir, spec.albedo);
            Copy(dir, spec.normal);
            Copy(dir, spec.mask);
            Copy(dir, spec.emission);
        }

        private static void Copy(string dir, string file)
        {
            if (string.IsNullOrEmpty(file)) return;
            var src = Path.Combine(dir, "materials", file);
            if (!File.Exists(src)) return;
            var dst = $"{TexDir}/{file}";
            if (File.Exists(dst) &&
                File.GetLastWriteTimeUtc(src) <= File.GetLastWriteTimeUtc(dst)) return;
            File.Copy(src, dst, true);
        }

        private static Texture2D LoadTexture(string file, TextureImporterType type, bool srgb)
        {
            if (string.IsNullOrEmpty(file)) return null;
            var path = $"{TexDir}/{file}";
            if (!File.Exists(path)) return null;
            var ti = (TextureImporter)AssetImporter.GetAtPath(path);
            if (ti != null && (ti.textureType != type || ti.sRGBTexture != srgb))
            {
                ti.textureType = type;
                ti.sRGBTexture = srgb;
                ti.wrapMode = TextureWrapMode.Repeat;
                ti.maxTextureSize = 1024;
                ti.SaveAndReimport();
            }
            return AssetDatabase.LoadAssetAtPath<Texture2D>(path);
        }

        private static Material BuildMaterial(MatSpec spec)
        {
            var shader = Shader.Find("Universal Render Pipeline/Lit");
            if (shader == null) throw new InvalidOperationException("URP Lit shader not found");

            var safe = Sanitize(spec.name);
            var path = $"{MatDir}/{safe}.mat";
            var mat = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat == null)
            {
                mat = new Material(shader);
                AssetDatabase.CreateAsset(mat, path);
            }
            mat.shader = shader;

            var tint = spec.tint != null && spec.tint.Length >= 4
                ? new Color(spec.tint[0], spec.tint[1], spec.tint[2], spec.tint[3])
                : Color.white;
            mat.SetColor("_BaseColor", tint);

            var albedo = LoadTexture(spec.albedo, TextureImporterType.Default, true);
            if (albedo != null) mat.SetTexture("_BaseMap", albedo);
            mat.SetTextureScale("_BaseMap", Vector2.one);

            var normal = LoadTexture(spec.normal, TextureImporterType.NormalMap, false);
            if (normal != null)
            {
                mat.SetTexture("_BumpMap", normal);
                mat.SetFloat("_BumpScale", 1f);
                mat.EnableKeyword("_NORMALMAP");
            }
            else mat.DisableKeyword("_NORMALMAP");

            var mask = LoadTexture(spec.mask, TextureImporterType.Default, false);
            if (mask != null)
            {
                mat.SetTexture("_MetallicGlossMap", mask);
                mat.SetFloat("_SmoothnessTextureChannel", 0f);   // metallic map alpha
                mat.EnableKeyword("_METALLICSPECGLOSSMAP");
            }
            else mat.DisableKeyword("_METALLICSPECGLOSSMAP");
            mat.SetFloat("_Metallic", spec.metallic);
            // The mask already stores absolute smoothness in alpha. URP
            // multiplies it by this slider; applying the fallback scalar too
            // would make a 0.65 surface render as 0.325 after export.
            mat.SetFloat("_Smoothness", mask != null ? 1f : spec.smoothness);

            var emis = LoadTexture(spec.emission, TextureImporterType.Default, true);
            if (emis != null)
            {
                mat.SetTexture("_EmissionMap", emis);
                var s = Mathf.Max(0.05f, spec.emissionStrength);
                mat.SetColor("_EmissionColor", Color.white * s);
                mat.EnableKeyword("_EMISSION");
                mat.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
            }
            else
            {
                mat.DisableKeyword("_EMISSION");
                mat.globalIlluminationFlags = MaterialGlobalIlluminationFlags.EmissiveIsBlack;
            }

            SetSurface(mat, spec.alphaMode);
            FinishArchitecturalSurfaces(mat);
            EditorUtility.SetDirty(mat);
            return mat;
        }

        internal static bool FinishArchitecturalSurfaces(Material mat)
        {
            var name=mat.name.Split('.')[0];
            bool leaf=(name.StartsWith("GW_FV2_",StringComparison.Ordinal) ||
                       name.StartsWith("GW_SAP_",StringComparison.Ordinal)) &&
                      (name.EndsWith("_Leaf",StringComparison.Ordinal) || name.EndsWith("_Needle",StringComparison.Ordinal));
            bool scannedFoliage = name.StartsWith("island_tree_", StringComparison.Ordinal) &&
                                  name.Contains("_leaves") || name == "jacaranda_tree_leaves" ||
                                  name.StartsWith("tree_small_02_leaves", StringComparison.Ordinal) ||
                                  new[] { "shrub_02", "shrub_02_001", "shrub_03", "shrub_04", "shrub_04_001",
                                          "MAT_Jungle_Frond", "MAT_Jungle_Frond_B", "GW_W4_Frond" }.Contains(name);
            if (scannedFoliage)
            {
                // These leaf/card surfaces also need their reverse side. Preserve
                // each asset's existing cutout mask and roughness calibration.
                mat.SetFloat("_Cull", 0);
                mat.doubleSidedGI = true;
                return true;
            }
            if (leaf)
            {
                // Leaf silhouettes are geometry; their undersides must remain visible.
                mat.SetFloat("_Cull",0);
                mat.doubleSidedGI=true;
                mat.SetFloat("_Smoothness",Mathf.Min(mat.GetFloat("_Smoothness"),0.4f));
                return true;
            }
            if (name=="MAT_Facade_Blade")
            {
                // Keep the exported metallic/roughness variation, soften reflections.
                bool mask=mat.GetTexture("_MetallicGlossMap")!=null;
                mat.SetFloat("_Smoothness",mask ? 1f : 0.45f);
                return true;
            }
            return false;
        }

        private static void SetSurface(Material mat, string mode)
        {
            switch (mode)
            {
                case "cutout":
                    mat.SetFloat("_Surface", 0f);
                    mat.SetFloat("_AlphaClip", 1f);
                    mat.SetFloat("_Cutoff", 0.5f);
                    mat.EnableKeyword("_ALPHATEST_ON");
                    mat.DisableKeyword("_SURFACE_TYPE_TRANSPARENT");
                    mat.renderQueue = (int)UnityEngine.Rendering.RenderQueue.AlphaTest;
                    break;
                case "transparent":
                    mat.SetFloat("_Surface", 1f);
                    mat.SetFloat("_Blend", 0f);
                    mat.SetFloat("_AlphaClip", 0f);
                    mat.SetFloat("_ZWrite", 0f);
                    mat.DisableKeyword("_ALPHATEST_ON");
                    mat.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
                    mat.renderQueue = (int)UnityEngine.Rendering.RenderQueue.Transparent;
                    break;
                default:
                    mat.SetFloat("_Surface", 0f);
                    mat.SetFloat("_AlphaClip", 0f);
                    mat.SetFloat("_ZWrite", 1f);
                    mat.DisableKeyword("_ALPHATEST_ON");
                    mat.DisableKeyword("_SURFACE_TYPE_TRANSPARENT");
                    mat.renderQueue = -1;
                    break;
            }
            // Keep URP's blend factors, depth writes, render tags and alpha
            // coverage consistent when a rebuilt material changes surface type.
            BaseShaderGUI.SetupMaterialBlendMode(mat);
        }

        /// <summary>Hang the materials on the prop prefabs, by slot order.</summary>
        private static int AssignToPrefabs(string dir, string manifestFile,
                                           string prefabDir,
                                           Dictionary<string, Material> built)
        {
            var manifestPath = Path.Combine(dir, manifestFile);
            if (!File.Exists(manifestPath)) return 0;
            var manifest = JsonUtility.FromJson<PrefabList>(File.ReadAllText(manifestPath));

            var touched = 0;
            var unresolved = new HashSet<string>();
            foreach (var spec in manifest.prefabs)
            {
                var path = $"{prefabDir}/{spec.prefab}.prefab";
                var go = AssetDatabase.LoadAssetAtPath<GameObject>(path);
                if (go == null || spec.materials == null || spec.materials.Length == 0) continue;

                var root = PrefabUtility.LoadPrefabContents(path);
                var changed = false;
                foreach (var r in root.GetComponentsInChildren<Renderer>(true))
                {
                    var mats = new Material[r.sharedMaterials.Length];
                    for (var i = 0; i < mats.Length; i++)
                    {
                        var want = i < spec.materials.Length ? spec.materials[i] : null;
                        if (want != null && built.TryGetValue(want, out var m)) mats[i] = m;
                        else
                        {
                            // Never leave a slot null. Unity draws a null
                            // material as magenta, which reads as a broken
                            // asset rather than as a missing bake, and it
                            // fails SceneMaterialHealthTests. A neutral URP
                            // material is honest and shippable.
                            if (want != null) unresolved.Add(want);
                            mats[i] = Fallback();
                        }
                    }
                    // Only write when something differs. This pass exists
                    // for re-baked materials over unchanged geometry; on a
                    // full import the library importer has already painted
                    // every renderer in memory, and saying "changed" anyway
                    // cost a serialisation round trip per prefab across all
                    // 6 971 of them.
                    var same = r.sharedMaterials.Length == mats.Length;
                    for (var i = 0; same && i < mats.Length; i++)
                        same = r.sharedMaterials[i] == mats[i];
                    if (same) continue;
                    r.sharedMaterials = mats;
                    changed = true;
                }
                if (changed)
                {
                    PrefabUtility.SaveAsPrefabAsset(root, path);
                    touched++;
                }
                PrefabUtility.UnloadPrefabContents(root);
            }
            Debug.Log($"[CampusMaterials] {manifestFile}: {touched} prefab(s) needed "
                      + "a material rewrite");
            if (unresolved.Count > 0)
                Debug.LogWarning($"[CampusMaterials] {unresolved.Count} material names had no " +
                                 $"baked set — run u_bake.py without --limit");
            return touched;
        }

        /// <summary>
        /// The sea sheet is created by the terrain importer as a bare plane,
        /// so it never passes through the prefab path and would otherwise
        /// keep Unity's default white material.
        /// </summary>
        private static void AssignSea(string dir, Dictionary<string, Material> built)
        {
            var terrainJson = Path.Combine(dir, "terrain.json");
            if (!File.Exists(terrainJson)) return;
            var spec = JsonUtility.FromJson<TerrainSeaSpec>(File.ReadAllText(terrainJson));
            var name = spec?.sea?.material;
            if (string.IsNullOrEmpty(name)) return;

            var go = GameObject.Find("CampusSea");
            if (go == null) return;
            var r = go.GetComponent<Renderer>();
            if (r == null) return;
            if (built.TryGetValue(name, out var mat) && mat != null)
            {
                r.sharedMaterial = mat;
                Debug.Log($"[CampusMaterials] sea uses {name}");
            }
            else Debug.LogWarning($"[CampusMaterials] no baked material '{name}' for the sea");
        }

        [Serializable] private class SeaSpec { public string material; }
        [Serializable] private class TerrainSeaSpec { public SeaSpec sea; }

        private static Material _fallback;

        /// <summary>Neutral stand-in for a material the bake never produced.</summary>
        internal static Material Fallback()
        {
            if (_fallback != null) return _fallback;
            var path = $"{MatDir}/CampusMissing.mat";
            _fallback = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (_fallback == null)
            {
                _fallback = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                AssetDatabase.CreateAsset(_fallback, path);
            }
            _fallback.SetColor("_BaseColor", new Color(0.55f, 0.54f, 0.52f));
            _fallback.SetFloat("_Smoothness", 0.15f);
            EditorUtility.SetDirty(_fallback);
            return _fallback;
        }

        private static string Sanitize(string name)
        {
            var chars = name.ToCharArray();
            for (var i = 0; i < chars.Length; i++)
                if (!char.IsLetterOrDigit(chars[i]) && chars[i] != '_' && chars[i] != '-')
                    chars[i] = '_';
            return new string(chars);
        }
    }
}
