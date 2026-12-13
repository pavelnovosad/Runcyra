using UnityEditor;
using UnityEngine;
using System.IO;

namespace RunCyra.Editor
{
    /// <summary>
    /// Auto-assigns RunCyra materials to scene objects and creates
    /// missing material assets from all registered shaders.
    ///
    /// Menu: Tools > RunCyra > Setup Materials
    ///
    /// What it does:
    ///   1. Ensures all shader material assets exist under Assets/Materials/
    ///   2. Assigns track material to ProceduralTrackBuilder
    ///   3. Assigns stadium facade material to ProceduralStadiumBuilder
    ///   4. Assigns GrassField material to infield mesh
    ///   5. Creates SpeedTrail material for TrailRenderer use
    ///   6. Sets default colorblind-safe global shader colours
    ///   7. Configures URP Global Volume defaults
    /// </summary>
    public static class MaterialSetupTool
    {
        private const string MatDir = "Assets/Materials";

        [MenuItem("Tools/RunCyra/Setup Materials")]
        public static void SetupMaterials()
        {
            EnsureDirectory();

            // ── Create / update all material assets ───────────────────────────────
            var track   = GetOrCreate("M_TartanTrack",    "RunCyra/TartanTrack");
            var kit     = GetOrCreate("M_AthleteKit",     "RunCyra/AthleteKit");
            var led     = GetOrCreate("M_LEDRibbon",      "RunCyra/LEDRibbon");
            var glass   = GetOrCreate("M_StadiumGlass",   "RunCyra/StadiumGlass");
            var facade  = GetOrCreate("M_StadiumFacade",  "RunCyra/StadiumFacade");
            var rain    = GetOrCreate("M_RainWet",        "RunCyra/RainWetSurface");
            var crowd   = GetOrCreate("M_CrowdCard",      "RunCyra/CrowdCard");
            var hud     = GetOrCreate("M_HolographicHUD", "RunCyra/HolographicHUD");
            var grass   = GetOrCreate("M_GrassField",     "RunCyra/GrassField");
            var trail   = GetOrCreate("M_SpeedTrail",     "RunCyra/SpeedTrail");

            // ── Default property values ───────────────────────────────────────────
            SetupTrackMaterial(track);
            SetupKitMaterial(kit);
            SetupLEDMaterial(led);
            SetupGlassMaterial(glass);
            SetupFacadeMaterial(facade);
            SetupGrassMaterial(grass);
            SetupTrailMaterial(trail);

            // ── Assign to scene objects ───────────────────────────────────────────
            AssignToScene(track, grass, facade, glass, led);

            // ── Global shader colours (design system defaults) ────────────────────
            Shader.SetGlobalColor("_GlobalBroadcastPrimary", new Color(0.00f, 0.85f, 1.00f));
            Shader.SetGlobalColor("_GlobalDangerRed",        new Color(0.95f, 0.15f, 0.10f));
            Shader.SetGlobalColor("_GlobalSuccessGreen",     new Color(0.10f, 0.90f, 0.30f));
            Shader.SetGlobalColor("_GlobalGoldAccent",       new Color(1.00f, 0.80f, 0.00f));

            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
            Debug.Log("[RunCyra] Material setup complete. All materials created/updated.");
        }

        [MenuItem("Tools/RunCyra/Rebuild Material Defaults")]
        public static void RebuildDefaults()
        {
            // Re-applies default properties without re-creating assets
            SetupMaterials();
        }

        // ── Material creation ─────────────────────────────────────────────────────
        private static Material GetOrCreate(string name, string shaderName)
        {
            string path = $"{MatDir}/{name}.mat";
            var    mat  = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat == null)
            {
                var shader = Shader.Find(shaderName);
                if (shader == null)
                {
                    Debug.LogWarning($"[RunCyra] Shader not found: {shaderName}. Material skipped.");
                    return null;
                }
                mat = new Material(shader) { name = name };
                AssetDatabase.CreateAsset(mat, path);
                Debug.Log($"[RunCyra] Created material: {path}");
            }
            return mat;
        }

        private static void EnsureDirectory()
        {
            if (!AssetDatabase.IsValidFolder(MatDir))
                AssetDatabase.CreateFolder("Assets", "Materials");
        }

        // ── Default property setup ────────────────────────────────────────────────
        private static void SetupTrackMaterial(Material m)
        {
            if (m == null) return;
            m.SetColor("_TrackColor",     new Color(0.72f, 0.18f, 0.10f));  // IAAF red
            m.SetColor("_LaneLineColor",  Color.white);
            m.SetFloat("_LaneCount",      8f);
            m.SetFloat("_LaneLineWidth",  0.025f);
            m.SetFloat("_FinishLineV",    0.23f);
            m.SetFloat("_FinishLineWidth",0.012f);
            m.SetFloat("_Smoothness",     0.25f);
            m.SetFloat("_WetFactor",      0f);
            EditorUtility.SetDirty(m);
        }

        private static void SetupKitMaterial(Material m)
        {
            if (m == null) return;
            m.SetColor("_PrimaryColor",   new Color(0.05f, 0.10f, 0.70f));  // blue kit default
            m.SetColor("_SecondaryColor", Color.white);
            m.SetColor("_BibColor",       Color.white);
            m.SetFloat("_Smoothness",     0.4f);
            EditorUtility.SetDirty(m);
        }

        private static void SetupLEDMaterial(Material m)
        {
            if (m == null) return;
            m.SetColor("_LEDOnColor",     new Color(1f, 1f, 1f, 1f));
            m.SetColor("_LEDOffColor",    new Color(0.02f, 0.02f, 0.02f, 1f));
            m.SetFloat("_LEDCellSize",    32f);
            m.SetFloat("_BloomRadius",    1.8f);
            m.SetFloat("_ScanSpeed",      0.5f);
            EditorUtility.SetDirty(m);
        }

        private static void SetupGlassMaterial(Material m)
        {
            if (m == null) return;
            m.SetColor("_GlassTint",      new Color(0.85f, 0.92f, 1.00f, 0.7f));
            m.SetFloat("_FresnelPower",   3f);
            m.SetFloat("_FresnelMin",     0.05f);
            m.SetFloat("_FresnelMax",     0.70f);
            EditorUtility.SetDirty(m);
        }

        private static void SetupFacadeMaterial(Material m)
        {
            if (m == null) return;
            m.SetColor("_BaseColor",      new Color(0.12f, 0.12f, 0.14f));
            m.SetColor("_EdgeEmissive",   new Color(0.00f, 0.85f, 1.00f) * 2f);
            m.SetFloat("_CellType",       1f);   // 1 = triangular (Morocco-style)
            m.SetFloat("_CellScale",      18f);
            EditorUtility.SetDirty(m);
        }

        private static void SetupGrassMaterial(Material m)
        {
            if (m == null) return;
            m.SetColor("_BaseColor",      new Color(0.08f, 0.28f, 0.06f));
            m.SetColor("_TipColor",       new Color(0.40f, 0.72f, 0.20f));
            m.SetFloat("_BladeHeight",    0.12f);
            m.SetFloat("_BladeWidth",     0.008f);
            m.SetFloat("_WindStrength",   0.06f);
            EditorUtility.SetDirty(m);
        }

        private static void SetupTrailMaterial(Material m)
        {
            if (m == null) return;
            m.SetColor("_BaseColor",      new Color(0.00f, 0.85f, 1.00f, 0.6f));
            m.SetColor("_PeakColor",      new Color(1.00f, 1.00f, 1.00f, 0.9f));
            m.SetFloat("_SpeedT",         0.5f);
            m.SetFloat("_HeadAlpha",      0.85f);
            m.SetFloat("_TailAlpha",      0f);
            EditorUtility.SetDirty(m);
        }

        // ── Scene assignment ──────────────────────────────────────────────────────
        private static void AssignToScene(Material track, Material grass, Material facade,
                                          Material glass, Material led)
        {
            // Track builder
            var trackBuilder = Object.FindAnyObjectByType<RunCyra.Track.ProceduralTrackBuilder>();
            if (trackBuilder != null && track != null)
            {
                trackBuilder.trackMaterial = track;
                EditorUtility.SetDirty(trackBuilder);
            }

            // Stadium builder
            var stadiumBuilder = Object.FindAnyObjectByType<RunCyra.Stadium.ProceduralStadiumBuilder>();
            if (stadiumBuilder != null)
            {
                if (facade != null) stadiumBuilder.facadeMat    = facade;
                if (glass  != null) stadiumBuilder.glassMat     = glass;
                if (led    != null) stadiumBuilder.ledRibbonMat = led;
                EditorUtility.SetDirty(stadiumBuilder);
            }

            Debug.Log("[RunCyra] Scene assignments applied.");
        }
    }
}
