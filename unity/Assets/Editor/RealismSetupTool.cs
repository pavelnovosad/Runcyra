using System;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace RunCyra.Editor
{
    /// <summary>
    /// One-shot editor setup for the realism pipeline. Persists everything the
    /// runtime grading code only approximated:
    ///
    ///   1. Creates/calibrates <c>Assets/Settings/RunCyraVolumeProfile.asset</c> —
    ///      ACES tonemapping, cinematic bloom, vignette, subtle film grain and
    ///      colour adjustments — as a real asset with proper sub-assets.
    ///   2. Calibrates the URP quality assets: HDR on (required for bloom/ACES
    ///      to breathe) and MSAA on the high tiers (geometric aliasing is a
    ///      huge "fake CG" tell on primitive-built worlds).
    ///   3. Drops a global "GlobalGradingVolume" wired to the asset profile into
    ///      StadiumScene and MainMapScene and saves the scenes, so the game and
    ///      every editor preview get the photographic response by default.
    ///
    /// Menu: Tools > RunCyra > Setup Realism Pipeline
    /// Batch: -executeMethod RunCyra.Editor.RealismSetupTool.SetupBatch
    /// </summary>
    public static class RealismSetupTool
    {
        private const string ProfilePath = "Assets/Settings/RunCyraVolumeProfile.asset";

        [MenuItem("Tools/RunCyra/Setup Realism Pipeline")]
        public static void Setup()
        {
            var profile = EnsureVolumeProfile();
            CalibrateUrpAssets();
            WireSceneVolumes(profile);
            AssetDatabase.SaveAssets();
            Debug.Log("[RealismSetupTool] DONE — profile, URP assets and scene volumes calibrated");
        }

        public static void SetupBatch()
        {
            try
            {
                Setup();
                EditorApplication.Exit(0);
            }
            catch (Exception e)
            {
                Debug.LogError($"[RealismSetupTool] FAILED: {e}");
                EditorApplication.Exit(1);
            }
        }

        // ── 1. Volume profile asset ────────────────────────────────────────────
        private static VolumeProfile EnsureVolumeProfile()
        {
            Directory.CreateDirectory("Assets/Settings");
            var profile = AssetDatabase.LoadAssetAtPath<VolumeProfile>(ProfilePath);
            if (profile == null)
            {
                profile = ScriptableObject.CreateInstance<VolumeProfile>();
                AssetDatabase.CreateAsset(profile, ProfilePath);
            }

            var tonemapping = EnsureComponent<Tonemapping>(profile);
            tonemapping.mode.Override(TonemappingMode.ACES);

            // Threshold just above 1 so only genuinely bright pixels bloom
            // (floodlight glints, sky highlights) — not the whole frame.
            var bloom = EnsureComponent<Bloom>(profile);
            bloom.intensity.Override(0.35f);
            bloom.threshold.Override(1.05f);
            bloom.scatter.Override(0.62f);

            var vignette = EnsureComponent<Vignette>(profile);
            vignette.intensity.Override(0.16f);
            vignette.smoothness.Override(0.42f);

            // Barely-there grain breaks up flat primitive surfaces like a camera
            // sensor would; anything stronger reads as noise on mobile screens.
            var grain = EnsureComponent<FilmGrain>(profile);
            grain.type.Override(FilmGrainLookup.Thin1);
            grain.intensity.Override(0.12f);
            grain.response.Override(0.75f);

            var adjust = EnsureComponent<ColorAdjustments>(profile);
            adjust.contrast.Override(12f);
            adjust.saturation.Override(8f);

            EditorUtility.SetDirty(profile);
            return profile;
        }

        private static T EnsureComponent<T>(VolumeProfile profile) where T : VolumeComponent
        {
            if (!profile.TryGet<T>(out var component))
            {
                component = profile.Add<T>(true);
            }
            component.active = true;
            component.name = typeof(T).Name;
            // Components must live as sub-assets or they are lost on reload.
            if (!AssetDatabase.Contains(component))
            {
                AssetDatabase.AddObjectToAsset(component, profile);
            }
            EditorUtility.SetDirty(component);
            return component;
        }

        // ── 2. URP quality assets ──────────────────────────────────────────────
        private static void CalibrateUrpAssets()
        {
            foreach (var guid in AssetDatabase.FindAssets("t:UniversalRenderPipelineAsset"))
            {
                var path = AssetDatabase.GUIDToAssetPath(guid);
                var asset = AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(path);
                if (asset == null)
                {
                    continue;
                }

                // HDR everywhere — ACES + bloom are designed for HDR input and
                // band badly without it.
                asset.supportsHDR = true;

                var n = Path.GetFileNameWithoutExtension(path);
                bool highTier = n.Contains("Ultra") || n.Contains("VeryHigh") || n.Contains("High");
                if (highTier)
                {
                    asset.msaaSampleCount = 4;
                }
                else if (n.Contains("Medium") || n.Contains("Balanced"))
                {
                    asset.msaaSampleCount = 2;
                }
                // Low / Battery tiers keep their authored MSAA for performance.

                // Reflection probe blending + box projection: required for the
                // stadium reflection probe (StadiumLightingDirector) to give
                // parallax-correct, seam-free reflections on steel/wet/skin.
                // Only on the high tiers — both add per-pixel cost the battery/low
                // tiers should not pay. Set via SerializedObject because the C#
                // setters on these properties are not guaranteed public across URP
                // minor versions, but the backing fields are stable.
                var so = new SerializedObject(asset);
                var blendProp = so.FindProperty("m_ReflectionProbeBlending");
                var boxProp = so.FindProperty("m_ReflectionProbeBoxProjection");
                if (blendProp != null) blendProp.boolValue = highTier;
                if (boxProp != null) boxProp.boolValue = highTier;

                // GPU Resident Drawer (URP 17): auto-instances static GameObjects via
                // BatchRendererGroup, moving the runtime-built stadium off the CPU.
                // High tiers only (needs Forward+, which we enable on the renderer).
                // 0 = Disabled, 1 = InstancedDrawing.
                var gpuDrawerProp = so.FindProperty("m_GPUResidentDrawerMode");
                if (gpuDrawerProp != null) gpuDrawerProp.intValue = highTier ? 1 : 0;
                so.ApplyModifiedProperties();

                EditorUtility.SetDirty(asset);
                Debug.Log($"[RealismSetupTool] URP {n}: HDR on, MSAA {asset.msaaSampleCount}x, " +
                          $"reflProbeBlend={asset.reflectionProbeBlending}, boxProj={asset.reflectionProbeBoxProjection}, " +
                          $"gpuDrawer={(highTier ? 1 : 0)}");
            }

            CalibrateRendererPath();
        }

        // Forward+ rendering path on the Universal Renderer data assets. Forward+
        // (URP 17) removes the 4-additional-lights-per-object cap of plain Forward,
        // so the stadium's floodlight rig + sky light all light every pixel — and it
        // is the path the GPU Resident Drawer's probe-atlas blending expects.
        private static void CalibrateRendererPath()
        {
            // 0 = Forward, 1 = Deferred, 2 = Forward+
            foreach (var guid in AssetDatabase.FindAssets("t:UniversalRendererData"))
            {
                var path = AssetDatabase.GUIDToAssetPath(guid);
                var data = AssetDatabase.LoadAssetAtPath<UnityEngine.ScriptableObject>(path);
                if (data == null) continue;
                var so = new SerializedObject(data);
                var modeProp = so.FindProperty("m_RenderingMode");
                if (modeProp != null)
                {
                    modeProp.intValue = 2; // Forward+
                    so.ApplyModifiedProperties();
                    EditorUtility.SetDirty(data);
                    Debug.Log($"[RealismSetupTool] Renderer {Path.GetFileNameWithoutExtension(path)}: Forward+ (m_RenderingMode=2)");
                }
            }
        }

        // ── 3. Scene volumes ───────────────────────────────────────────────────
        private static void WireSceneVolumes(VolumeProfile profile)
        {
            foreach (var scenePath in new[] { "Assets/Scenes/StadiumScene.unity", "Assets/Scenes/MainMapScene.unity" })
            {
                if (!File.Exists(scenePath))
                {
                    continue;
                }
                var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);

                var go = GameObject.Find("GlobalGradingVolume");
                if (go == null)
                {
                    go = new GameObject("GlobalGradingVolume");
                }
                var volume = go.GetComponent<Volume>();
                if (volume == null)
                {
                    volume = go.AddComponent<Volume>();
                }
                volume.isGlobal = true;
                volume.priority = 10f;
                volume.sharedProfile = profile;

                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
                Debug.Log($"[RealismSetupTool] {scenePath}: GlobalGradingVolume wired to {ProfilePath}");
            }
        }
    }
}
