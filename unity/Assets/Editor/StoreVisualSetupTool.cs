using System.IO;
using UnityEditor;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// Builds runtime-loadable materials for the visual upgrade:
    ///   • Brand sponsor boards (emissive logo on a dark LED panel) from the
    ///     rendered fictional-brand logos in Assets/Art/Brands.
    ///   • CC0 PBR surfaces (grass, concrete, metal, fabric) from ambientCG sets in
    ///     Assets/Art/PBR — albedo + normal, tiled.
    /// Materials land in Resources/Materials so runtime code can Resources.Load them.
    ///
    /// Run: -executeMethod RunCyra.Editor.StoreVisualSetupTool.SetupBatch
    /// </summary>
    public static class StoreVisualSetupTool
    {
        private const string BrandsDir = "Assets/Art/Brands";
        private const string PbrDir    = "Assets/Art/PBR";
        private const string MatDir    = "Assets/Resources/Materials";

        private static readonly string[] Brands = { "NOVA", "APEX", "STRIDE", "VOLT", "PULSE", "KINETIK" };
        // PBR set, tiling, smoothness
        private static readonly (string id, float tile, float smooth)[] Pbr =
        {
            ("Grass004", 8f, 0.18f),
            ("Concrete034", 6f, 0.25f),
            ("Metal032", 3f, 0.55f),
            ("Fabric077", 2f, 0.30f),
        };

        public static void SetupBatch()
        {
            try { Setup(); EditorApplication.Exit(0); }
            catch (System.Exception e) { Debug.LogError($"[StoreVisualSetupTool] {e}"); EditorApplication.Exit(1); }
        }

        [MenuItem("Tools/RunCyra/Setup Store Visuals")]
        public static void Setup()
        {
            Directory.CreateDirectory(MatDir);
            var lit = Shader.Find("Universal Render Pipeline/Lit");

            // ── Brand LED-board materials ──────────────────────────────────────────
            foreach (var b in Brands)
            {
                var logo = LoadTex($"{BrandsDir}/{b}.png", isNormal: false, alphaTransparency: true);
                if (logo == null) continue;
                var mat = EnsureMat($"{MatDir}/Brand_{b}.mat", lit);
                mat.SetColor("_BaseColor", Color.white);            // white sponsor board, coloured wordmark
                mat.SetTexture("_BaseMap", logo);
                mat.SetFloat("_Metallic", 0f);
                mat.SetFloat("_Smoothness", 0.55f);
                mat.SetColor("_EmissionColor", Color.white * 0.85f); // gentle backlit-board glow
                mat.SetTexture("_EmissionMap", logo);
                mat.EnableKeyword("_EMISSION");
                mat.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
                EditorUtility.SetDirty(mat);
                Debug.Log($"[StoreVisualSetupTool] brand material Brand_{b}");
            }

            // ── CC0 PBR surface materials ──────────────────────────────────────────
            foreach (var (id, tile, smooth) in Pbr)
            {
                var col = LoadTex($"{PbrDir}/{id}/Color.jpg", false);
                var nrm = LoadTex($"{PbrDir}/{id}/Normal.jpg", true);
                if (col == null) continue;
                var mat = EnsureMat($"{MatDir}/PBR_{id}.mat", lit);
                mat.SetTexture("_BaseMap", col);
                mat.SetTextureScale("_BaseMap", new Vector2(tile, tile));
                if (nrm != null) { mat.SetTexture("_BumpMap", nrm); mat.EnableKeyword("_NORMALMAP"); mat.SetTextureScale("_BumpMap", new Vector2(tile, tile)); }
                mat.SetColor("_BaseColor", Color.white);
                mat.SetFloat("_Metallic", id.StartsWith("Metal") ? 0.85f : 0f);
                mat.SetFloat("_Smoothness", smooth);
                EditorUtility.SetDirty(mat);
                Debug.Log($"[StoreVisualSetupTool] PBR material PBR_{id} tile {tile}");
            }

            AssetDatabase.SaveAssets();
            Debug.Log("[StoreVisualSetupTool] DONE");
        }

        private static Texture2D LoadTex(string path, bool isNormal, bool alphaTransparency = false)
        {
            if (!File.Exists(path)) { Debug.LogWarning("[StoreVisualSetupTool] missing " + path); return null; }
            var ti = (TextureImporter)AssetImporter.GetAtPath(path);
            if (ti != null)
            {
                ti.textureType = isNormal ? TextureImporterType.NormalMap : TextureImporterType.Default;
                ti.sRGBTexture = !isNormal;
                ti.alphaIsTransparency = alphaTransparency;
                ti.maxTextureSize = 1024;
                ti.SaveAndReimport();
            }
            return AssetDatabase.LoadAssetAtPath<Texture2D>(path);
        }

        private static Material EnsureMat(string path, Shader sh)
        {
            var mat = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat == null) { mat = new Material(sh); AssetDatabase.CreateAsset(mat, path); }
            else mat.shader = sh;
            return mat;
        }
    }
}
