using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using System.IO;

namespace RunCyra.Editor
{
    /// <summary>
    /// Editor script to enhance visual realism in RunCyra game scenes.
    /// Accessible via: Tools > RunCyra > Enhance Visual Realism.
    /// </summary>
    public static class RealismEnhancerTool
    {
        [MenuItem("Tools/RunCyra/Enhance Visual Realism", priority = 20)]
        public static void EnhanceVisualRealism()
        {
            Debug.Log("[RealismEnhancerTool] Starting visual realism enhancement...");

            // 1. Calibrate URP Assets (HDR, MSAA, Soft Shadows, high resolutions)
            ConfigureUrpQuality();

            // 2. Calibrate Cinematic Post-Processing (ACES, Bloom, Vignette, Film Grain, LUTS)
            ConfigurePostProcessing();

            // 3. Calibrate Renderer Features (SSAO)
            ConfigureRendererFeatures();

            // 4. Calibrate Scene Lighting (Sun & Ambient settings)
            ConfigureSceneLighting();

            // 5. Upgrade Materials to Photorealistic PBR
            UpgradeMaterialAssets();

            Debug.Log("[RealismEnhancerTool] Visual realism enhancement complete!");
        }

        /// <summary>
        /// Command line entry point for batch mode enhancement of all scenes.
        /// </summary>
        public static void EnhanceAllScenesBatch()
        {
            Debug.Log("[RealismEnhancerTool] Starting batch visual realism enhancement on all scenes...");

            // 1. Calibrate URP Assets (non-scene specific)
            ConfigureUrpQuality();

            // 2. Calibrate Post-Processing Volume Profile (non-scene specific)
            ConfigurePostProcessing();

            // 3. Calibrate Renderer Features (non-scene specific)
            ConfigureRendererFeatures();

            // 4. Calibrate Material Assets (non-scene specific)
            UpgradeMaterialAssets();

            // 5. Open and calibrate each scene individually
            string[] scenes = new string[] {
                "Assets/Scenes/StadiumScene.unity",
                "Assets/Scenes/MainMapScene.unity"
            };

            foreach (var scenePath in scenes)
            {
                Debug.Log($"[RealismEnhancerTool] Opening scene for lighting calibration: {scenePath}");
                var scene = UnityEditor.SceneManagement.EditorSceneManager.OpenScene(scenePath, UnityEditor.SceneManagement.OpenSceneMode.Single);

                // Configure lighting on the opened scene
                ConfigureSceneLighting();

                // Save the modified scene
                UnityEditor.SceneManagement.EditorSceneManager.SaveScene(scene);
                Debug.Log($"[RealismEnhancerTool] Calibrated and saved scene: {scenePath}");
            }

            Debug.Log("[RealismEnhancerTool] Batch visual realism enhancement on all scenes complete!");
        }

        public static void ConfigureUrpQuality()
        {
            var guids = AssetDatabase.FindAssets("t:UniversalRenderPipelineAsset");
            if (guids.Length == 0)
            {
                Debug.LogWarning("[RealismEnhancerTool] No UniversalRenderPipelineAsset found in project.");
                return;
            }

            foreach (var guid in guids)
            {
                var path = AssetDatabase.GUIDToAssetPath(guid);
                var asset = AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(path);
                if (asset == null) continue;

                // Force HDR support, depth texture and opaque texture on all pipelines for correct tonemapping/bloom/SSAO
                asset.supportsHDR = true;
                asset.supportsCameraDepthTexture = true;
                asset.supportsCameraOpaqueTexture = true;

                var so = new SerializedObject(asset);

                // Adjust MSAA based on quality tier
                if (path.Contains("High") || !path.Contains("Mobile"))
                {
                    asset.msaaSampleCount = 4; // 4x MSAA for high visual fidelity
                }
                else if (path.Contains("Balanced"))
                {
                    asset.msaaSampleCount = 2; // 2x MSAA balanced
                }
                else
                {
                    asset.msaaSampleCount = 1; // Disabled for battery saving
                }

                // Enable shadow support & soft shadows
                SetBoolIfExists(so, "m_MainLightShadowsSupported", true);
                SetBoolIfExists(so, "m_AdditionalLightShadowsSupported", true);
                SetBoolIfExists(so, "m_SoftShadowsSupported", true);
                SetBoolIfExists(so, "m_SupportsCameraDepthTexture", true);
                SetBoolIfExists(so, "m_SupportsCameraOpaqueTexture", true);

                var gradingModeProp = so.FindProperty("m_ColorGradingMode");
                if (gradingModeProp != null)
                {
                    gradingModeProp.intValue = 1; // HighDynamicRange
                }

                // Calibrate main light shadow map resolutions
                var mainResProp = so.FindProperty("m_MainLightShadowmapResolution");
                if (mainResProp != null)
                {
                    if (path.Contains("High")) mainResProp.intValue = 4096;
                    else if (path.Contains("Balanced")) mainResProp.intValue = 2048;
                    else mainResProp.intValue = 1024;
                }

                // Calibrate additional lights shadow map resolutions
                var addResProp = so.FindProperty("m_AdditionalLightsShadowmapResolution");
                if (addResProp != null)
                {
                    if (path.Contains("High")) addResProp.intValue = 2048;
                    else addResProp.intValue = 1024;
                }

                // Calibrate shadow distance and shadow cascades
                var shadowDistProp = so.FindProperty("m_ShadowDistance");
                if (shadowDistProp != null)
                {
                    if (path.Contains("High")) shadowDistProp.floatValue = 150f; // Enable seeing distant stadium silhouettes casting shadows
                    else if (path.Contains("Balanced")) shadowDistProp.floatValue = 80f;
                    else shadowDistProp.floatValue = 40f;
                }

                var cascadeProp = so.FindProperty("m_ShadowCascadeCount");
                if (cascadeProp != null)
                {
                    if (path.Contains("High"))
                    {
                        cascadeProp.intValue = 4;
                        var splitProp = so.FindProperty("m_Cascade4Split");
                        if (splitProp != null)
                        {
                            splitProp.vector3Value = new Vector3(0.06f, 0.20f, 0.50f); // 6%, 20%, 50% split splits shadows nicely near/far
                        }
                    }
                    else if (path.Contains("Balanced"))
                    {
                        cascadeProp.intValue = 2;
                        var splitProp = so.FindProperty("m_Cascade2Split");
                        if (splitProp != null)
                        {
                            splitProp.floatValue = 0.25f; // 25% split
                        }
                    }
                    else
                    {
                        cascadeProp.intValue = 1;
                    }
                }

                so.ApplyModifiedProperties();
                EditorUtility.SetDirty(asset);
                Debug.Log($"[RealismEnhancerTool] Calibrated URP asset: {path}");
            }
            AssetDatabase.SaveAssets();
        }

        public static void ConfigurePostProcessing()
        {
            string dir = "Assets/Settings";
            string path = $"{dir}/RunCyraVolumeProfile.asset";

            if (!Directory.Exists(dir))
            {
                Directory.CreateDirectory(dir);
            }

            var profile = AssetDatabase.LoadAssetAtPath<VolumeProfile>(path);
            if (profile == null)
            {
                profile = ScriptableObject.CreateInstance<VolumeProfile>();
                AssetDatabase.CreateAsset(profile, path);
            }
            else
            {
                // Clean up any existing sub-assets to avoid duplicates and nulls
                var subAssets = AssetDatabase.LoadAllAssetsAtPath(path);
                foreach (var subAsset in subAssets)
                {
                    if (subAsset != null && subAsset != profile)
                    {
                        AssetDatabase.RemoveObjectFromAsset(subAsset);
                        UnityEngine.Object.DestroyImmediate(subAsset, true);
                    }
                }
                profile.components.Clear();
            }

            // 1. Tonemapping (ACES is crucial for cinematic highlight roll-off)
            var tonemapping = profile.Add<Tonemapping>(true);
            tonemapping.name = "Tonemapping";
            AssetDatabase.AddObjectToAsset(tonemapping, profile);
            tonemapping.active = true;
            tonemapping.mode.Override(TonemappingMode.ACES);

            // 2. Bloom (Soft glow from stadium lights and emissive LED ribbons)
            var bloom = profile.Add<Bloom>(true);
            bloom.name = "Bloom";
            AssetDatabase.AddObjectToAsset(bloom, profile);
            bloom.active = true;
            bloom.intensity.Override(0.45f);
            bloom.threshold.Override(0.9f);
            bloom.scatter.Override(0.7f);
            bloom.tint.Override(Color.white);

            // 3. Vignette (Focus player attention towards the center)
            var vignette = profile.Add<Vignette>(true);
            vignette.name = "Vignette";
            AssetDatabase.AddObjectToAsset(vignette, profile);
            vignette.active = true;
            vignette.intensity.Override(0.24f);
            vignette.smoothness.Override(0.25f);
            vignette.color.Override(new Color(0.04f, 0.04f, 0.06f));

            // 4. Film Grain (Emulate professional TV broadcast noise)
            var grain = profile.Add<FilmGrain>(true);
            grain.name = "FilmGrain";
            AssetDatabase.AddObjectToAsset(grain, profile);
            grain.active = true;
            grain.type.Override(FilmGrainLookup.Medium2);
            grain.intensity.Override(0.07f);

            // 5. Color Adjustments (Cinematic color contrast)
            var colorAdjust = profile.Add<ColorAdjustments>(true);
            colorAdjust.name = "ColorAdjustments";
            AssetDatabase.AddObjectToAsset(colorAdjust, profile);
            colorAdjust.active = true;
            colorAdjust.contrast.Override(14f);       // 14% contrast boost
            colorAdjust.saturation.Override(8f);      // 8% saturation boost for vibrant colors
            colorAdjust.postExposure.Override(0.05f);  // Subtle exposure bump

            // 6. Shadows Midtones Highlights (ACES cinematic balance)
            var smh = profile.Add<ShadowsMidtonesHighlights>(true);
            smh.name = "ShadowsMidtonesHighlights";
            AssetDatabase.AddObjectToAsset(smh, profile);
            smh.active = true;
            smh.shadows.Override(new Vector4(1f, 1f, 1.015f, 0f)); // Subtle blue lift in darks
            smh.highlights.Override(new Vector4(1.01f, 1.0f, 0.99f, 0f)); // Warm highlights

            // 7. Lift Gamma Gain (avoiding crushed blacks on mobile screens)
            var lgg = profile.Add<LiftGammaGain>(true);
            lgg.name = "LiftGammaGain";
            AssetDatabase.AddObjectToAsset(lgg, profile);
            lgg.active = true;
            lgg.lift.Override(new Vector4(1f, 1f, 1f, 0.006f)); // Raise floor slightly
            lgg.gain.Override(new Vector4(1f, 1f, 1f, 1.015f));

            EditorUtility.SetDirty(profile);
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
            Debug.Log($"[RealismEnhancerTool] Post-processing volume profile calibrated at: {path}");
        }

        public static void ConfigureRendererFeatures()
        {
            string[] rendererPaths = new string[] {
                "Assets/UniversalRenderer.asset",
                "Assets/URP/ForwardRenderer.asset"
            };

            System.Type ssaoType = null;
            foreach (var assembly in System.AppDomain.CurrentDomain.GetAssemblies())
            {
                ssaoType = assembly.GetType("UnityEngine.Rendering.Universal.ScreenSpaceAmbientOcclusion");
                if (ssaoType != null) break;
            }

            if (ssaoType == null)
            {
                Debug.LogWarning("[RealismEnhancerTool] UnityEngine.Rendering.Universal.ScreenSpaceAmbientOcclusion type not found.");
                return;
            }

            foreach (var path in rendererPaths)
            {
                var rendererData = AssetDatabase.LoadAssetAtPath<ScriptableRendererData>(path);
                if (rendererData == null) continue;

                ScriptableRendererFeature ssaoFeature = null;
                foreach (var feature in rendererData.rendererFeatures)
                {
                    if (feature != null && feature.GetType() == ssaoType)
                    {
                        ssaoFeature = feature;
                        break;
                    }
                }

                if (ssaoFeature == null)
                {
                    ssaoFeature = (ScriptableRendererFeature)ScriptableObject.CreateInstance(ssaoType);
                    ssaoFeature.name = "ScreenSpaceAmbientOcclusion";
                    AssetDatabase.AddObjectToAsset(ssaoFeature, rendererData);

                    var rendererDataSo = new SerializedObject(rendererData);
                    var featuresProp = rendererDataSo.FindProperty("m_RendererFeatures");
                    if (featuresProp != null)
                    {
                        featuresProp.arraySize++;
                        featuresProp.GetArrayElementAtIndex(featuresProp.arraySize - 1).objectReferenceValue = ssaoFeature;
                        rendererDataSo.ApplyModifiedProperties();
                    }
                    EditorUtility.SetDirty(rendererData);
                    Debug.Log($"[RealismEnhancerTool] Added SSAO renderer feature to {path}");
                }

                var ssaoSo = new SerializedObject(ssaoFeature);
                var settingsProp = ssaoSo.FindProperty("m_Settings");
                if (settingsProp != null)
                {
                    var intensityProp = settingsProp.FindPropertyRelative("intensity");
                    if (intensityProp != null) intensityProp.floatValue = 1.35f;

                    var radiusProp = settingsProp.FindPropertyRelative("radius");
                    if (radiusProp != null) radiusProp.floatValue = 0.38f;

                    var directLightProp = settingsProp.FindPropertyRelative("directLightStrength");
                    if (directLightProp != null) directLightProp.floatValue = 0.28f;

                    var sampleCountProp = settingsProp.FindPropertyRelative("sampleCount");
                    if (sampleCountProp != null) sampleCountProp.intValue = 1; // Medium
                }
                ssaoSo.ApplyModifiedProperties();
                EditorUtility.SetDirty(ssaoFeature);
                Debug.Log($"[RealismEnhancerTool] Calibrated SSAO settings on {path}");
            }
            AssetDatabase.SaveAssets();
        }

        public static void ConfigureSceneLighting()
        {
            var lights = Object.FindObjectsByType<Light>(FindObjectsInactive.Include);
            Light sun = null;

            foreach (var l in lights)
            {
                if (l.type == LightType.Directional && 
                    (l.gameObject.name.Contains("Light") || l.gameObject.name.Contains("Sun") || l.gameObject.name.Contains("Directional")))
                {
                    sun = l;
                    break;
                }
            }

            if (sun != null)
            {
                sun.intensity = 1.35f;
                sun.color = new Color(1.0f, 0.96f, 0.90f); // Warm natural sunlight
                sun.shadows = LightShadows.Soft;
                sun.shadowStrength = 0.92f;
                sun.shadowBias = 0.02f; // Tighter shadow contact
                sun.shadowNormalBias = 0.20f;
                EditorUtility.SetDirty(sun);
                Debug.Log($"[RealismEnhancerTool] Calibrated Directional Light: {sun.gameObject.name}");
            }
            else
            {
                Debug.LogWarning("[RealismEnhancerTool] No directional sun light found in active scene.");
            }

            // Set ambient lighting settings
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.18f, 0.28f, 0.44f);     // Deep blue sky dome
            RenderSettings.ambientEquatorColor = new Color(0.48f, 0.52f, 0.58f); // Warm neutral horizon
            RenderSettings.ambientGroundColor = new Color(0.12f, 0.14f, 0.12f);  // Muted grass bounce ground color
            RenderSettings.reflectionIntensity = 1.0f;

            // Fog settings for atmospheric depth
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.ExponentialSquared;
            RenderSettings.fogColor = new Color(0.48f, 0.52f, 0.58f); // Match equator horizon color
            RenderSettings.fogDensity = 0.003f; // Subtle depth fog

            // Ensure Reflection Probe is present for photorealistic PBR reflections
            var existingProbe = Object.FindAnyObjectByType<ReflectionProbe>();
            if (existingProbe == null)
            {
                var probeGo = new GameObject("Global Reflection Probe");
                var probe = probeGo.AddComponent<ReflectionProbe>();
                probe.mode = ReflectionProbeMode.Realtime;
                probe.refreshMode = ReflectionProbeRefreshMode.OnAwake;
                probe.timeSlicingMode = ReflectionProbeTimeSlicingMode.AllFacesAtOnce;
                probe.resolution = 256;
                probe.size = new Vector3(1000f, 1000f, 1000f);
                probe.clearFlags = ReflectionProbeClearFlags.Skybox;
                Debug.Log("[RealismEnhancerTool] Created Global Reflection Probe.");
            }
            else
            {
                existingProbe.mode = ReflectionProbeMode.Realtime;
                existingProbe.refreshMode = ReflectionProbeRefreshMode.OnAwake;
                existingProbe.resolution = 256;
                existingProbe.size = new Vector3(1000f, 1000f, 1000f);
                EditorUtility.SetDirty(existingProbe);
                Debug.Log("[RealismEnhancerTool] Calibrated existing Reflection Probe.");
            }

            Debug.Log("[RealismEnhancerTool] Scene ambient trilight lighting, fog, and reflection probe calibrated.");
        }

        public static void UpgradeMaterialAssets()
        {
            // Track Material PBR Setup
            UpgradeMaterialShader("Assets/Materials/M_TartanTrack.mat", "RunCyra/TartanTrack_PBR", m => {
                m.SetFloat("_WeatherAge", 0.3f);
                m.SetFloat("_Roughness", 0.80f);
                m.SetFloat("_GranuleScale", 240f);
                m.SetFloat("_GranuleDepth", 0.55f);
                m.SetColor("_TrackColor", new Color(0.620f, 0.120f, 0.060f, 1f));
                m.SetColor("_LaneLineColor", new Color(0.960f, 0.940f, 0.880f, 1f));
                m.SetFloat("_LaneWidth", 1.22f);
                m.SetFloat("_LaneCount", 8f);
                m.SetFloat("_SpikeScuffAmount", 0.15f);
                m.SetFloat("_DustAmount", 0.08f);
                m.SetFloat("_WetFactor", 0f);
            });

            // Concrete Material PBR Setup
            UpgradeMaterialShader("Assets/Materials/M_StadiumConcrete.mat", "RunCyra/StadiumConcrete_PBR", m => {
                m.SetFloat("_WeatherAge", 0.45f);
                m.SetFloat("_Roughness", 0.88f);
                m.SetColor("_ConcreteColor", new Color(0.720f, 0.700f, 0.680f, 1f));
                m.SetColor("_AggrColor1", new Color(0.880f, 0.860f, 0.780f, 1f));
                m.SetColor("_AggrColor2", new Color(0.300f, 0.300f, 0.320f, 1f));
                m.SetFloat("_AggrScale", 80f);
                m.SetFloat("_AggrDensity", 0.18f);
                m.SetFloat("_NormalScale", 1.4f);
                m.SetFloat("_MicroNormalStr", 0.65f);
                m.SetFloat("_RustAmount", 0.30f);
                m.SetFloat("_RustFrequency", 8f);
                m.SetColor("_RustColor", new Color(0.55f, 0.25f, 0.08f, 1f));
                m.SetFloat("_WaterStainAmt", 0.25f);
                m.SetColor("_WaterStainColor", new Color(0.58f, 0.57f, 0.55f, 1f));
                m.SetFloat("_MossAmount", 0.12f);
                m.SetColor("_MossColor", new Color(0.22f, 0.38f, 0.18f, 1f));
                m.SetFloat("_SootAmount", 0.08f);
                m.SetColor("_SootColor", new Color(0.20f, 0.20f, 0.22f, 1f));
                m.SetFloat("_TieHoleSpacing", 0.60f);
                m.SetFloat("_TieHoleRadius", 0.06f);
                m.SetFloat("_JointSpacing", 3.0f);
                m.SetFloat("_JointWidth", 0.02f);
                m.SetFloat("_WetFactor", 0f);
            });

            // Metal Material PBR Setup
            UpgradeMaterialShader("Assets/Materials/M_StadiumFacade.mat", "RunCyra/StadiumSteel_PBR", m => {
                m.SetColor("_SteelColor", new Color(0.55f, 0.56f, 0.57f, 1f));
                m.SetFloat("_Metallic", 0.88f);
                m.SetFloat("_Roughness", 0.32f);
                m.SetFloat("_AnisotropyStr", 0.55f);
                m.SetFloat("_SteelType", 0f); // HotRolled
                m.SetFloat("_WeatherAge", 0.3f);
                m.SetFloat("_WeldAmount", 0.6f);
                m.SetFloat("_RustEdgeAmount", 0.4f);
                m.SetFloat("_WetFactor", 0f);
            });

            // Upgrade generated materials as well
            UpgradeMaterialShader("Assets/GeneratedWorldMaterials/Track_Tartan_Pro.mat", "RunCyra/TartanTrack_PBR", m => {
                m.SetFloat("_WeatherAge", 0.3f);
                m.SetFloat("_Roughness", 0.80f);
                m.SetFloat("_GranuleScale", 240f);
                m.SetFloat("_GranuleDepth", 0.55f);
                m.SetColor("_TrackColor", new Color(0.620f, 0.120f, 0.060f, 1f));
                m.SetColor("_LaneLineColor", new Color(0.960f, 0.940f, 0.880f, 1f));
                m.SetFloat("_LaneWidth", 1.22f);
                m.SetFloat("_LaneCount", 8f);
                m.SetFloat("_SpikeScuffAmount", 0.15f);
                m.SetFloat("_DustAmount", 0.08f);
                m.SetFloat("_WetFactor", 0f);
            });

            UpgradeMaterialShader("Assets/GeneratedWorldMaterials/Concrete_Stadium_Pro.mat", "RunCyra/StadiumConcrete_PBR", m => {
                m.SetFloat("_WeatherAge", 0.45f);
                m.SetFloat("_Roughness", 0.88f);
                m.SetColor("_ConcreteColor", new Color(0.720f, 0.700f, 0.680f, 1f));
                m.SetFloat("_AggrScale", 80f);
                m.SetFloat("_AggrDensity", 0.18f);
                m.SetFloat("_NormalScale", 1.4f);
                m.SetFloat("_MicroNormalStr", 0.65f);
                m.SetFloat("_RustAmount", 0.30f);
                m.SetFloat("_WaterStainAmt", 0.25f);
                m.SetFloat("_MossAmount", 0.12f);
                m.SetFloat("_SootAmount", 0.08f);
                m.SetFloat("_TieHoleSpacing", 0.60f);
                m.SetFloat("_TieHoleRadius", 0.06f);
                m.SetFloat("_JointSpacing", 3.0f);
                m.SetFloat("_JointWidth", 0.02f);
                m.SetFloat("_WetFactor", 0f);
            });

            UpgradeMaterialShader("Assets/GeneratedWorldMaterials/Metal_Brushed_Pro.mat", "RunCyra/StadiumSteel_PBR", m => {
                m.SetColor("_SteelColor", new Color(0.58f, 0.62f, 0.66f, 1f));
                m.SetFloat("_Metallic", 0.88f);
                m.SetFloat("_Roughness", 0.32f);
                m.SetFloat("_SteelType", 1f); // Galvanised/Brushed
                m.SetFloat("_WeatherAge", 0.2f);
                m.SetFloat("_WetFactor", 0f);
            });

            // Clean up legacy materials that might still be using Built-in Standard shader under URP
            var materials = AssetDatabase.FindAssets("t:Material", new[] { "Assets" });
            int cleaned = 0;
            foreach (var guid in materials)
            {
                var path = AssetDatabase.GUIDToAssetPath(guid);
                if (path.Contains("TextMesh Pro")) continue;

                var m = AssetDatabase.LoadAssetAtPath<Material>(path);
                if (m == null || m.shader == null) continue;

                if (m.shader.name == "Standard")
                {
                    m.shader = Shader.Find("Universal Render Pipeline/Lit");
                    EditorUtility.SetDirty(m);
                    cleaned++;
                }
            }

            if (cleaned > 0)
            {
                Debug.Log($"[RealismEnhancerTool] Cleaned {cleaned} materials from Built-in Standard shader to URP Lit.");
            }

            AssetDatabase.SaveAssets();
        }

        private static void UpgradeMaterialShader(string path, string shaderName, System.Action<Material> propertiesSetter)
        {
            var mat = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat == null)
            {
                // Material doesn't exist yet, we can log it but no action is needed
                return;
            }

            var sh = Shader.Find(shaderName);
            if (sh == null)
            {
                Debug.LogWarning($"[RealismEnhancerTool] Target shader '{shaderName}' not found. Cannot upgrade material {path}.");
                return;
            }

            mat.shader = sh;
            propertiesSetter(mat);
            EditorUtility.SetDirty(mat);
            Debug.Log($"[RealismEnhancerTool] Upgraded material {path} using shader {shaderName}");
        }

        private static void SetBoolIfExists(SerializedObject so, string propertyName, bool value)
        {
            var property = so.FindProperty(propertyName);
            if (property != null)
            {
                property.boolValue = value;
            }
        }
    }
}
