using System.IO;
using UnityEditor;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// Wires the downloaded Microsoft Rocketbox avatar (MIT licence) into the
    /// project: configures the FBX import, builds URP skin materials from the
    /// .tga textures (albedo + normal), and remaps the FBX's material slots to
    /// them (body texture for the body submesh, head texture for the face).
    ///
    /// Run: -executeMethod RunCyra.Editor.RocketboxImportTool.SetupBatch
    /// </summary>
    public static class RocketboxImportTool
    {
        private const string MatDir = "Assets/Art/RocketboxTex/Materials";

        public static void SetupBatch()
        {
            try { Setup(); EditorApplication.Exit(0); }
            catch (System.Exception e) { Debug.LogError($"[RocketboxImportTool] {e}"); EditorApplication.Exit(1); }
        }

        // Each athlete avatar: FBX path, its texture dir, and a material-name prefix.
        private static readonly (string fbx, string tex, string prefix)[] Avatars =
        {
            ("Assets/Resources/Models/CustomAthleteBody.fbx", "Assets/Art/RocketboxTex",   "RocketboxM"),
            ("Assets/Resources/Models/AthleteFemale.fbx",     "Assets/Art/RocketboxTex_F", "RocketboxF"),
        };

        [MenuItem("Tools/RunCyra/Setup Rocketbox Athletes")]
        public static void Setup()
        {
            Directory.CreateDirectory(MatDir);
            foreach (var (fbx, tex, prefix) in Avatars)
            {
                if (File.Exists(fbx)) SetupAvatar(fbx, tex, prefix);
            }
            Debug.Log("[RocketboxImportTool] ALL DONE");
        }

        private static void SetupAvatar(string fbxPath, string texDir, string prefix)
        {
            // Auto-detect the texture prefix (m021_, f021_, …) within texDir.
            string bodyColor = FindTex(texDir, "body_color");
            string bodyNormal = FindTex(texDir, "body_normal");
            string headColor = FindTex(texDir, "head_color");
            string headNormal = FindTex(texDir, "head_normal");
            Debug.Log($"[RocketboxImportTool] {prefix}: body={bodyColor} head={headColor}");

            ConfigureTexture(texDir, bodyColor, false);
            ConfigureTexture(texDir, headColor, false);
            ConfigureTexture(texDir, bodyNormal, true);
            ConfigureTexture(texDir, headNormal, true);

            var bodyMat = MakeSkinMaterial($"{prefix}Body", texDir, bodyColor, bodyNormal);
            var headMat = MakeSkinMaterial($"{prefix}Head", texDir, headColor, headNormal);

            var importer = (ModelImporter)AssetImporter.GetAtPath(fbxPath);
            if (importer == null) { Debug.LogError("[RocketboxImportTool] FBX not found: " + fbxPath); return; }
            importer.bakeAxisConversion = true;
            importer.importNormals = ModelImporterNormals.Import;
            importer.materialImportMode = ModelImporterMaterialImportMode.ImportStandard;
            importer.materialLocation = ModelImporterMaterialLocation.InPrefab;

            using (var so = new SerializedObject(importer)) { /* ensure load */ }

            // Remap each external material name → our material (head texture for any
            // slot mentioning head/face/eye, body texture otherwise).
            var names = AssetDatabase.LoadAllAssetsAtPath(fbxPath);
            int remapped = 0;
            foreach (var obj in names)
            {
                if (obj is Material m)
                {
                    var id = new AssetImporter.SourceAssetIdentifier(typeof(Material), m.name);
                    string lo = m.name.ToLowerInvariant();
                    var target = (lo.Contains("head") || lo.Contains("face") || lo.Contains("eye")
                                  || lo.Contains("hair") || lo.Contains("teeth")) ? headMat : bodyMat;
                    importer.AddRemap(id, target);
                    remapped++;
                    Debug.Log($"[RocketboxImportTool] remap slot '{m.name}' -> {target.name}");
                }
            }
            importer.SaveAndReimport();
            Debug.Log($"[RocketboxImportTool] {prefix} — {remapped} material slots remapped.");
        }

        /// Finds the base filename (no extension) of the .tga ending with the suffix.
        private static string FindTex(string texDir, string suffix)
        {
            if (!Directory.Exists(texDir)) return null;
            foreach (var f in Directory.GetFiles(texDir, "*.tga"))
            {
                var name = Path.GetFileNameWithoutExtension(f);
                if (name.EndsWith(suffix)) return name;
            }
            Debug.LogWarning($"[RocketboxImportTool] no texture *{suffix}.tga in {texDir}");
            return null;
        }

        private static void ConfigureTexture(string texDir, string baseName, bool isNormal)
        {
            if (string.IsNullOrEmpty(baseName)) return;
            string path = $"{texDir}/{baseName}.tga";
            var ti = (TextureImporter)AssetImporter.GetAtPath(path);
            if (ti == null) { Debug.LogWarning("[RocketboxImportTool] missing texture " + path); return; }
            ti.textureType = isNormal ? TextureImporterType.NormalMap : TextureImporterType.Default;
            ti.sRGBTexture = !isNormal;
            ti.maxTextureSize = 2048;
            ti.SaveAndReimport();
        }

        private static Material MakeSkinMaterial(string name, string texDir, string albedo, string normal)
        {
            string path = $"{MatDir}/{name}.mat";
            var sh = Shader.Find("Universal Render Pipeline/Lit");
            var mat = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat == null) { mat = new Material(sh); AssetDatabase.CreateAsset(mat, path); }
            else mat.shader = sh;

            var alb = string.IsNullOrEmpty(albedo) ? null : AssetDatabase.LoadAssetAtPath<Texture2D>($"{texDir}/{albedo}.tga");
            var nrm = string.IsNullOrEmpty(normal) ? null : AssetDatabase.LoadAssetAtPath<Texture2D>($"{texDir}/{normal}.tga");
            if (alb != null) { mat.SetTexture("_BaseMap", alb); mat.SetTexture("_MainTex", alb); }
            if (nrm != null)
            {
                mat.SetTexture("_BumpMap", nrm);
                mat.EnableKeyword("_NORMALMAP");
                mat.SetFloat("_BumpScale", 1.1f);   // keep skin/muscle detail crisp
            }
            // Slight warm base so floodlit skin doesn't read washed-out, and a touch
            // of sheen for sweaty athlete skin (pure-matte looks chalky under ACES).
            mat.SetColor("_BaseColor", new Color(1.02f, 0.99f, 0.96f, 1f));
            mat.SetFloat("_Smoothness", 0.36f);
            mat.SetFloat("_Metallic", 0f);
            EditorUtility.SetDirty(mat);
            AssetDatabase.SaveAssets();
            return mat;
        }
    }
}
