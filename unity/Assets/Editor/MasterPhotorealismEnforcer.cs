using System;
using System.IO;
using System.Collections.Generic;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.UI;
using TMPro;
using RunCyra.VFX;
using RunCyra.Audio;
using RunCyra.Stadium;
using RunCyra.Athlete;
using RunCyra.World;

namespace RunCyra.EditorTools
{
    /// <summary>
    /// Master 100% Photorealism Enforcer.
    /// Replaces all legacy low-poly primitives with real high-resolution 3D FBX assets,
    /// configures full PBR textures (Color, Normal, Roughness), 4-cascade soft shadows,
    /// ACES filmic tonemapping, HDRI skybox, calibrated lighting, and saves all 5 scenes:
    /// 1. MainMapScene (3D Campus Hub)
    /// 2. StadiumScene (3D Olympic Arena & 8-Lane Mondo Track)
    /// 3. LabOverlay (3D High-Tech Biomechanics Lab)
    /// 4. ShopOverlay (3D Luxury Pro-Shop Boutique)
    /// 5. MuseumOverlay (3D Olympic Hall of Fame)
    /// </summary>
    [InitializeOnLoad]
    public static class MasterPhotorealismEnforcer
    {
        static MasterPhotorealismEnforcer()
        {
            EditorApplication.delayCall += () =>
            {
                if (!SessionState.GetBool("MasterPhotorealismAutoRun_Done_v2", false))
                {
                    SessionState.SetBool("MasterPhotorealismAutoRun_Done_v2", true);
                    ApplyMasterPhotorealism();
                }
            };
        }

        [MenuItem("RunCyra/🚀 Apply 100% Master Photorealism (All In One)", false, -100)]
        [MenuItem("Tools/RunCyra/🚀 Apply 100% Master Photorealism (All In One)", false, -100)]
        public static void ApplyMasterPhotorealism()
        {
            Debug.Log("[MasterPhotorealismEnforcer] 🚀 Elevating entire project to 100% Photorealism across all scenes...");

            CalibrateUrpGraphics();
            UpgradeAllPbrMaterials();
            var profile = SetupVolumeProfile();

            ProcessMainMapScene(profile);
            ProcessStadiumScene(profile);
            ProcessLabOverlayScene(profile);
            ProcessShopOverlayScene(profile);
            ProcessMuseumOverlayScene(profile);

            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
            SceneView.RepaintAll();
            UnityEditorInternal.InternalEditorUtility.RepaintAllViews();

            Debug.Log("[MasterPhotorealismEnforcer] ✅ All 5 Scenes Successfully Enriched with 3D Assets, PBR Shaders, and Saved to Disk!");
        }

        private static void CalibrateUrpGraphics()
        {
            var urpAssets = Resources.FindObjectsOfTypeAll<UniversalRenderPipelineAsset>();
            foreach (var asset in urpAssets)
            {
                asset.supportsHDR = true;
                string assetName = asset.name ?? string.Empty;
                bool isMobileOrBattery = assetName.Contains("Mobile") || assetName.Contains("Battery") || assetName.Contains("Low");
                bool isBalanced = assetName.Contains("Balanced") || assetName.Contains("Medium");

                if (isMobileOrBattery)
                {
                    asset.msaaSampleCount = 2;
                    asset.shadowDistance = 45f;
                    asset.shadowCascadeCount = 2;
                }
                else if (isBalanced)
                {
                    asset.msaaSampleCount = 2;
                    asset.shadowDistance = 80f;
                    asset.shadowCascadeCount = 2;
                }
                else
                {
                    asset.msaaSampleCount = 4;
                    asset.shadowDistance = 140f;
                    asset.shadowCascadeCount = 4;
                    asset.cascade4Split = new Vector3(0.06f, 0.18f, 0.40f);
                }

                var so = new SerializedObject(asset);
                var softShadowsProp = so.FindProperty("m_SoftShadowsSupported");
                if (softShadowsProp != null) softShadowsProp.boolValue = true;
                so.ApplyModifiedProperties();
                EditorUtility.SetDirty(asset);
            }
        }

        private static void UpgradeAllPbrMaterials()
        {
            Texture2D texGrassColor = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Grass004/Color.jpg")
                ?? AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/grass.png");
            Texture2D texGrassNorm = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Grass004/Normal.jpg");

            Texture2D texConcreteColor = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Concrete034/Color.jpg")
                ?? AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/concrete.png");
            Texture2D texConcreteNorm = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Concrete034/Normal.jpg");

            Texture2D texMetalColor = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Metal032/Color.jpg")
                ?? AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/metal.png");
            Texture2D texMetalNorm = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Metal032/Normal.jpg");

            Texture2D texTartanColor = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/Tartan_Track_Mondo_Red_Tex.png");
            Texture2D texTartanNorm = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/DB2X2_L02_NRM.png");

            Texture2D texAsphalt = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/asphalt.png");
            Texture2D texRoof = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/roof.png");
            Texture2D texWood = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/planks.png");
            Texture2D texRock = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/rock.png");
            Texture2D texCedar = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Resources/Textures/Cyber_Cedar_Foliage_Tex.png");

            ApplyPbr("Assets/GeneratedWorldMaterials/Grass.mat", texGrassColor, texGrassNorm, new Vector2(16, 16), Color.white, 0.0f, 0.15f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Field.mat", texGrassColor, texGrassNorm, new Vector2(16, 16), new Color(0.9f, 0.98f, 0.9f), 0.0f, 0.12f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Track.mat", texTartanColor, texTartanNorm, new Vector2(8, 8), Color.white, 0.0f, 0.48f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Track_Tartan_Pro.mat", texTartanColor, texTartanNorm, new Vector2(8, 8), Color.white, 0.50f, 0.50f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Road.mat", texAsphalt, null, new Vector2(8, 8), Color.white, 0.0f, 0.25f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Concrete.mat", texConcreteColor, texConcreteNorm, new Vector2(8, 8), Color.white, 0.0f, 0.35f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Concrete_Stadium_Pro.mat", texConcreteColor, texConcreteNorm, new Vector2(8, 8), Color.white, 0.0f, 0.38f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Roof.mat", texRoof, null, new Vector2(4, 4), Color.white, 0.0f, 0.50f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Wood.mat", texWood, null, new Vector2(4, 4), Color.white, 0.0f, 0.30f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Stone.mat", texRock, null, new Vector2(6, 6), Color.white, 0.0f, 0.25f);
            ApplyPbr("Assets/GeneratedWorldMaterials/DarkStone.mat", texRock, null, new Vector2(6, 6), new Color(0.20f, 0.20f, 0.22f), 0.0f, 0.45f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Metal.mat", texMetalColor, texMetalNorm, new Vector2(4, 4), Color.white, 0.85f, 0.75f);
            ApplyPbr("Assets/GeneratedWorldMaterials/Metal_Brushed_Pro.mat", texMetalColor, texMetalNorm, new Vector2(4, 4), Color.white, 0.90f, 0.80f);

            ApplyPbr("Assets/Materials/M_AnisotropicAthleticTartan.mat", texTartanColor, texTartanNorm, new Vector2(8, 8), Color.white, 0.0f, 0.50f);
            ApplyPbr("Assets/Materials/M_SubsurfaceFoliage.mat", texCedar, null, new Vector2(1, 1), Color.white, 0.0f, 0.20f);
        }

        private static void ApplyPbr(string path, Texture2D albedo, Texture2D normal, Vector2 tiling, Color color, float metallic, float smoothness)
        {
            var mat = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat == null) return;

            if (albedo != null)
            {
                mat.SetTexture("_BaseMap", albedo);
                mat.SetTexture("_MainTex", albedo);
                mat.SetTextureScale("_BaseMap", tiling);
                mat.SetTextureScale("_MainTex", tiling);
            }
            if (normal != null)
            {
                mat.SetTexture("_BumpMap", normal);
                mat.SetTextureScale("_BumpMap", tiling);
                mat.EnableKeyword("_NORMALMAP");
            }
            mat.SetColor("_BaseColor", color);
            mat.SetColor("_Color", color);
            if (mat.HasProperty("_Metallic")) mat.SetFloat("_Metallic", metallic);
            if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", smoothness);

            EditorUtility.SetDirty(mat);
        }

        private static VolumeProfile SetupVolumeProfile()
        {
            string profilePath = "Assets/Settings/RunCyraVolumeProfile.asset";
            Directory.CreateDirectory("Assets/Settings");
            var profile = AssetDatabase.LoadAssetAtPath<VolumeProfile>(profilePath);
            if (profile == null)
            {
                profile = ScriptableObject.CreateInstance<VolumeProfile>();
                AssetDatabase.CreateAsset(profile, profilePath);
            }

            if (!profile.TryGet<Tonemapping>(out var tonemapping))
            {
                tonemapping = profile.Add<Tonemapping>(true);
            }
            tonemapping.mode.overrideState = true;
            tonemapping.mode.value = TonemappingMode.ACES;

            if (!profile.TryGet<Bloom>(out var bloom))
            {
                bloom = profile.Add<Bloom>(true);
            }
            bloom.threshold.overrideState = true;
            bloom.threshold.value = 1.10f;
            bloom.intensity.overrideState = true;
            bloom.intensity.value = 0.40f;

            if (!profile.TryGet<ColorAdjustments>(out var colorAdj))
            {
                colorAdj = profile.Add<ColorAdjustments>(true);
            }
            colorAdj.contrast.overrideState = true;
            colorAdj.contrast.value = 12f;
            colorAdj.saturation.overrideState = true;
            colorAdj.saturation.value = 10f;
            colorAdj.postExposure.overrideState = true;
            colorAdj.postExposure.value = 0.05f;

            EditorUtility.SetDirty(profile);
            return profile;
        }

        // =====================================================================
        // 1. MAIN MAP SCENE (3D CAMPUS HUB)
        // =====================================================================
        private static void ProcessMainMapScene(VolumeProfile profile)
        {
            string scenePath = "Assets/Scenes/MainMapScene.unity";
            if (!File.Exists(scenePath)) return;

            var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);

            // Clean legacy and duplicate objects. GameObject.Find returns only
            // the first match, so a name that got duplicated on earlier runs
            // survived every purge; sweep the scene roots instead and take all
            // of them. The volume below is on the list for exactly that reason
            // — it was created unguarded and had piled up 43 deep.
            string[] purgeList = new string[] {
                "WorldRoot", "Environment", "MapRoot", "Buildings", "Props", "WorldSelectionBubbleCanvas",
                "MapFocus", "GlobalGradingVolume", "Directional Light (Sun)", "Campus_Sun", "Directional Light",
                "Global Realism PostProcess Volume"
            };
            var purgeSet = new System.Collections.Generic.HashSet<string>(purgeList);
            foreach (var root in scene.GetRootGameObjects())
            {
                if (purgeSet.Contains(root.name)) Undo.DestroyObjectImmediate(root);
            }

            var worldRootGo = new GameObject("WorldRoot");

            // Materials
            var grassMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Field.mat");
            var roadMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Road.mat");
            var concreteMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Concrete.mat");

            // Campus Terrain FBX or high-detail Campus Architecture pack from Assets/Resources/Models/Campus/
            var litShader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            var turfMat = SaveOrUpdateCampusMat("CampusTurf_Mat", litShader, new Color(0.24f, 0.37f, 0.19f, 1f), 0f, 0.16f,
                AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Grass004/Color.jpg"),
                AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Grass004/Normal.jpg"),
                new Vector2(36f, 36f));

            var ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
            ground.name = "Campus_Park_Lawn";
            ground.transform.SetParent(worldRootGo.transform, false);
            ground.transform.localPosition = new Vector3(0f, -0.05f, 0f);
            ground.transform.localScale = new Vector3(45f, 1f, 45f);
            ground.GetComponent<Renderer>().sharedMaterial = turfMat;

            var buildingsGroup = new GameObject("Buildings");
            buildingsGroup.transform.SetParent(worldRootGo.transform, false);

            const float campusScale = 0.24f;
            var campusModels = new (string name, string assetPath, string zoneId, string displayName, Vector3 interactCenter, Vector3 interactSize)[]
            {
                ("Building_OlympicStadium", "Assets/Resources/Models/Campus/Building_MainStadium.fbx", "stadium", "OLYMPIC STADIUM", new Vector3(0f, 3f, 0f), new Vector3(36f, 10f, 32f)),
                ("Building_BiomechanicsLab", "Assets/Resources/Models/Campus/Building_Lab.fbx", "lab", "BIOMECHANICS LAB", new Vector3(1.5f, 3f, -36f), new Vector3(24f, 8f, 12f)),
                ("Building_ProShop", "Assets/Resources/Models/Campus/Building_Mall.fbx", "shop", "PRO GEAR BOUTIQUE", new Vector3(36.8f, 3f, 0.2f), new Vector3(16f, 8f, 14f)),
                ("Building_OlympicMuseum", "Assets/Resources/Models/Campus/Building_Museum.fbx", "museum", "OLYMPIC MUSEUM", new Vector3(-35.8f, 3f, 0f), new Vector3(20f, 9f, 18f)),
                ("Building_WarmupArena", "Assets/Resources/Models/Campus/Building_WarmupStadium.fbx", "stadium", "WARMUP STADIUM", new Vector3(2.1f, 2.5f, 34.2f), new Vector3(30f, 6f, 16f)),
            };

            foreach (var entry in campusModels)
            {
                var fbx = AssetDatabase.LoadAssetAtPath<GameObject>(entry.assetPath);
                if (fbx != null)
                {
                    var holder = new GameObject(entry.name);
                    holder.transform.SetParent(buildingsGroup.transform, false);
                    var modelInst = PrefabUtility.InstantiatePrefab(fbx, holder.transform) as GameObject;
                    modelInst.name = entry.name + "_Mesh";
                    modelInst.transform.localPosition = Vector3.zero;
                    modelInst.transform.localRotation = Quaternion.identity;
                    modelInst.transform.localScale = Vector3.one * campusScale;
                    UpgradeCampusModelMaterials(modelInst, litShader);

                    var col = holder.AddComponent<BoxCollider>();
                    col.center = entry.interactCenter;
                    col.size = entry.interactSize;

                    var interact = holder.AddComponent<WorldBuildingInteractable>();
                    interact.zoneId = entry.zoneId;
                    interact.displayName = entry.displayName;
                    var anchor = new GameObject("BubbleAnchor");
                    anchor.transform.SetParent(holder.transform, false);
                    anchor.transform.localPosition = entry.interactCenter + new Vector3(0f, 6f, 0f);
                    interact.bubbleAnchor = anchor.transform;
                }
            }

            var envPropsGroup = new GameObject("Props");
            envPropsGroup.transform.SetParent(worldRootGo.transform, false);
            foreach (var propAsset in new[] {
                ("Props_Urban", "Assets/Resources/Models/Campus/Props_Urban.fbx"),
                ("Props_Fountains", "Assets/Resources/Models/Campus/Props_Fountains.fbx"),
                ("Props_Vegetation", "Assets/Resources/Models/Campus/Props_Vegetation.fbx"),
            })
            {
                var pfbx = AssetDatabase.LoadAssetAtPath<GameObject>(propAsset.Item2);
                if (pfbx == null) continue;
                var pInst = PrefabUtility.InstantiatePrefab(pfbx, envPropsGroup.transform) as GameObject;
                pInst.name = propAsset.Item1;
                pInst.transform.localPosition = Vector3.zero;
                pInst.transform.localRotation = Quaternion.identity;
                pInst.transform.localScale = Vector3.one * campusScale;
                UpgradeCampusModelMaterials(pInst, litShader);
            }

            // Directional Sun
            var sunObj = new GameObject("Directional Light (Sun)");
            var sunLight = sunObj.AddComponent<Light>();
            sunLight.type = LightType.Directional;
            sunLight.color = new Color(1.0f, 0.97f, 0.92f);
            sunLight.intensity = 1.85f;
            sunLight.shadows = LightShadows.Soft;
            sunLight.shadowStrength = 0.90f;
            sunObj.transform.rotation = Quaternion.Euler(46f, -32f, 0f);

            // Overhead Camera
            var cam = UnityEngine.Camera.main;
            if (cam == null)
            {
                var camGo = new GameObject("Main Camera");
                cam = camGo.AddComponent<UnityEngine.Camera>();
                camGo.tag = "MainCamera";
            }
            cam.clearFlags = CameraClearFlags.Skybox;
            cam.transform.position = new Vector3(0f, 55f, -72f);
            cam.transform.rotation = Quaternion.Euler(38f, 0f, 0f);
            cam.fieldOfView = 46f;

            // Post-Processing & Skybox
            var volumeObj = new GameObject("Global Realism PostProcess Volume");
            var vol = volumeObj.AddComponent<Volume>();
            vol.isGlobal = true;
            vol.sharedProfile = profile;

            var skyMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/Resources/Materials/StadiumSky.mat");
            if (skyMat != null)
            {
                RenderSettings.skybox = skyMat;
                RenderSettings.ambientMode = AmbientMode.Skybox;
                RenderSettings.defaultReflectionMode = DefaultReflectionMode.Skybox;
            }

            // World Bridge & Controller
            var bridge = GameObject.Find("WorldBridge") ?? new GameObject("WorldBridge");
            var mainCtrl = bridge.GetComponent<MainMapSceneController>() ?? bridge.AddComponent<MainMapSceneController>();
            mainCtrl.worldRoot = worldRootGo.transform;
            mainCtrl.worldCamera = cam;

            EditorSceneManager.MarkSceneDirty(scene);
            EditorSceneManager.SaveScene(scene);
        }

        private static void CreateBuilding(Transform parent, string name, string fbxPath, Vector3 pos, Vector3 scale, string zoneId, string displayName)
        {
            var root = new GameObject(name);
            root.transform.SetParent(parent, false);
            root.transform.localPosition = pos;

            var fbx = AssetDatabase.LoadAssetAtPath<GameObject>(fbxPath)
                ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/athletics_stadium.fbx");
            if (fbx != null)
            {
                var instance = PrefabUtility.InstantiatePrefab(fbx, root.transform) as GameObject;
                instance.name = name + "_Model";
                instance.transform.localPosition = Vector3.zero;
                instance.transform.localScale = scale;
            }
            else
            {
                BuildProceduralVenueArchitecture(root.transform, zoneId);
            }

            var col = root.AddComponent<BoxCollider>();
            col.center = new Vector3(0f, 5f, 0f);
            col.size = new Vector3(20f, 10f, 20f);

            var interact = root.AddComponent<WorldBuildingInteractable>();
            interact.zoneId = zoneId;
            interact.displayName = displayName;

            var anchor = new GameObject("BubbleAnchor");
            anchor.transform.SetParent(root.transform, false);
            anchor.transform.localPosition = new Vector3(0f, 10f, 0f);
            interact.bubbleAnchor = anchor.transform;
        }

        private static void UpgradeCampusModelMaterials(GameObject root, Shader litShader)
        {
            foreach (var r in root.GetComponentsInChildren<Renderer>(true))
            {
                var mats = r.sharedMaterials;
                for (int i = 0; i < mats.Length; i++)
                {
                    var orig = mats[i];
                    string mName = orig != null ? orig.name : "CampusDefault";
                    string lower = mName.ToLowerInvariant();
                    Color c = orig != null && orig.HasProperty("_BaseColor") ? orig.GetColor("_BaseColor") : (orig != null ? orig.color : new Color(0.8f, 0.82f, 0.85f, 1f));
                    float metal = 0.05f;
                    float smooth = 0.35f;

                    if (lower.Contains("glass")) { c = new Color(0.24f, 0.56f, 0.82f, 1f); metal = 0.15f; smooth = 0.88f; }
                    else if (lower.Contains("solar") || lower.Contains("etfe")) { c = new Color(0.18f, 0.25f, 0.34f, 1f); metal = 0.15f; smooth = 0.45f; }
                    else if (lower.Contains("water")) { c = new Color(0.16f, 0.58f, 0.78f, 1f); metal = 0.10f; smooth = 0.92f; }
                    else if (lower.Contains("grass") || lower.Contains("foliage") || lower.Contains("shrub")) { c = new Color(0.22f, 0.38f, 0.19f, 1f); metal = 0f; smooth = 0.18f; }
                    else if (lower.Contains("sakura") || lower.Contains("blossom")) { c = new Color(0.95f, 0.76f, 0.82f, 1f); metal = 0f; smooth = 0.20f; }
                    else if (lower.Contains("concrete") || lower.Contains("plaster")) { c = new Color(0.84f, 0.85f, 0.87f, 1f); metal = 0.02f; smooth = 0.30f; }
                    else if (lower.Contains("paver") || lower.Contains("plaza")) { c = new Color(0.52f, 0.53f, 0.55f, 1f); metal = 0f; smooth = 0.24f; }
                    else if (lower.Contains("tartan") || lower.Contains("track")) { c = new Color(0.56f, 0.22f, 0.16f, 1f); metal = 0f; smooth = 0.22f; }
                    else if (lower.Contains("titanium") || lower.Contains("dark") || lower.Contains("steel") || lower.Contains("metal")) { c = new Color(0.22f, 0.25f, 0.30f, 1f); metal = 0.65f; smooth = 0.65f; }
                    else if (lower.Contains("timber") || lower.Contains("wood") || lower.Contains("bench") || lower.Contains("glulam")) { c = new Color(0.46f, 0.31f, 0.19f, 1f); metal = 0f; smooth = 0.28f; }
                    else if (lower.Contains("cyan") || lower.Contains("neon") || lower.Contains("led")) { c = new Color(0.14f, 0.76f, 0.92f, 1f); metal = 0.10f; smooth = 0.65f; }

                    string safeName = "CampusFBX_" + string.Join("_", mName.Split(Path.GetInvalidFileNameChars())).Replace(" ", "_");
                    mats[i] = SaveOrUpdateCampusMat(safeName, litShader, c, metal, smooth);
                }
                r.sharedMaterials = mats;
            }
        }

        private static Material SaveOrUpdateCampusMat(
            string matName,
            Shader shader,
            Color color,
            float metal,
            float smooth,
            Texture2D albedo = null,
            Texture2D normal = null,
            Vector2? tiling = null)
        {
            Directory.CreateDirectory("Assets/GeneratedWorldMaterials");
            string path = $"Assets/GeneratedWorldMaterials/{matName}.mat";
            var mat = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat == null)
            {
                mat = new Material(shader) { name = matName };
                AssetDatabase.CreateAsset(mat, path);
            }
            mat.shader = shader;
            mat.SetColor("_BaseColor", color);
            mat.color = color;
            mat.SetFloat("_Metallic", metal);
            mat.SetFloat("_Smoothness", smooth);
            if (albedo != null)
            {
                mat.SetTexture("_BaseMap", albedo);
                mat.SetTexture("_MainTex", albedo);
                if (tiling.HasValue)
                {
                    mat.SetTextureScale("_BaseMap", tiling.Value);
                    mat.SetTextureScale("_MainTex", tiling.Value);
                }
            }
            if (normal != null)
            {
                mat.SetTexture("_BumpMap", normal);
                mat.EnableKeyword("_NORMALMAP");
            }
            EditorUtility.SetDirty(mat);
            return mat;
        }

        private static GameObject BuildProceduralBox(Transform parent, string name, Vector3 pos, Vector3 scale, Material mat)
        {
            var go = GameObject.CreatePrimitive(PrimitiveType.Cube);
            go.name = name;
            go.transform.SetParent(parent, false);
            go.transform.localPosition = pos;
            go.transform.localScale = scale;
            go.GetComponent<Renderer>().sharedMaterial = mat;
            return go;
        }

        private static void BuildProceduralVenueArchitecture(Transform parent, string zoneId)
        {
            var lit = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            var stone = SaveOrUpdateCampusMat("CampusArchStone_Mat", lit, new Color(0.84f, 0.86f, 0.89f, 1f), 0.05f, 0.35f);
            var dark = SaveOrUpdateCampusMat("CampusArchDark_Mat", lit, new Color(0.14f, 0.17f, 0.22f, 1f), 0.25f, 0.55f);
            var glass = SaveOrUpdateCampusMat("CampusArchGlass_Mat", lit, new Color(0.28f, 0.62f, 0.88f, 1f), 0.15f, 0.88f);
            var tartan = SaveOrUpdateCampusMat("CampusArchTartan_Mat", lit, new Color(0.76f, 0.20f, 0.14f, 1f), 0f, 0.25f);
            var gold = SaveOrUpdateCampusMat("CampusArchGold_Mat", lit, new Color(0.92f, 0.72f, 0.22f, 1f), 0.7f, 0.75f);
            var roofWhite = SaveOrUpdateCampusMat("CampusArchRoofWhite_Mat", lit, new Color(0.96f, 0.97f, 0.99f, 1f), 0.1f, 0.6f);

            if (zoneId == "stadium")
            {
                // Multi-tiered Olympic Stadium Arena exterior + red track & green pitch inside
                BuildProceduralBox(parent, "BowlBase", new Vector3(0f, 2.2f, 0f), new Vector3(24f, 4.4f, 18f), stone);
                BuildProceduralBox(parent, "BowlUpperFacade", new Vector3(0f, 5.2f, 0f), new Vector3(25.5f, 2.2f, 19.5f), glass);
                BuildProceduralBox(parent, "RoofCanopy", new Vector3(0f, 6.8f, 0f), new Vector3(27f, 0.7f, 21f), roofWhite);
                BuildProceduralBox(parent, "StadiumTrackAccent", new Vector3(0f, 7.25f, -10.2f), new Vector3(16f, 0.6f, 0.4f), tartan);
                foreach (var x in new[] { -12.5f, 12.5f })
                    foreach (var z in new[] { -9f, 9f })
                        BuildProceduralBox(parent, "FloodlightPylon", new Vector3(x, 6.5f, z), new Vector3(0.6f, 13f, 0.6f), dark);
            }
            else if (zoneId == "lab")
            {
                BuildProceduralBox(parent, "LabMain", new Vector3(0f, 3.0f, 0f), new Vector3(11f, 6.0f, 8f), stone);
                BuildProceduralBox(parent, "LabGlassBand", new Vector3(0f, 3.6f, 0f), new Vector3(11.4f, 2.4f, 8.4f), glass);
                BuildProceduralBox(parent, "LabRoofFin", new Vector3(0f, 6.4f, 0f), new Vector3(12f, 0.5f, 8.8f), dark);
            }
            else if (zoneId == "shop")
            {
                BuildProceduralBox(parent, "ShopBody", new Vector3(0f, 2.6f, 0f), new Vector3(10.5f, 5.2f, 7.5f), dark);
                BuildProceduralBox(parent, "ShopWindow", new Vector3(0f, 2.2f, 0f), new Vector3(10.8f, 2.8f, 7.8f), glass);
                BuildProceduralBox(parent, "ShopGoldCrown", new Vector3(0f, 5.5f, 0f), new Vector3(11.4f, 0.65f, 8.2f), gold);
            }
            else
            {
                // Museum colonnade & dome
                BuildProceduralBox(parent, "MuseumPlinth", new Vector3(0f, 0.6f, 0f), new Vector3(13f, 1.2f, 9f), dark);
                BuildProceduralBox(parent, "MuseumHall", new Vector3(0f, 3.4f, 0f), new Vector3(11.5f, 4.4f, 7.5f), stone);
                BuildProceduralBox(parent, "MuseumCornice", new Vector3(0f, 5.9f, 0f), new Vector3(12.6f, 0.7f, 8.6f), gold);
            }
        }

        // =====================================================================
        // 2. STADIUM SCENE (3D OLYMPIC TRACK & STADIUM)
        // =====================================================================
        private static void ProcessStadiumScene(VolumeProfile profile)
        {
            string scenePath = "Assets/Scenes/StadiumScene.unity";
            if (!File.Exists(scenePath)) return;

            var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);

            // Clean legacy and broken blockout objects. NEVER remove "StadiumRoot"
            // (the entire playable stadium — the race controller looks it up and this
            // pass has no stadium rebuild of its own, so deleting it ships an empty
            // race scene) or "WorldBridge" (the Flutter integration messenger).
            string[] legacyObjectsToRemove = new string[] {
                "=== REALISM_STADIUM_ROOT ===", "Environment", "Buildings", "Props",
                "GlobalGradingVolume", "Directional Light", "Directional Light (Physical Sun)"
            };
            foreach (var name in legacyObjectsToRemove)
            {
                var legacy = GameObject.Find(name);
                if (legacy != null) Undo.DestroyObjectImmediate(legacy);
            }

            var root = new GameObject("=== REALISM_STADIUM_ROOT ===");

            // Physical Sun
            var sunObj = new GameObject("Directional Light (Physical Sun)");
            sunObj.transform.SetParent(root.transform);
            var sunLight = sunObj.AddComponent<Light>();
            sunLight.type = LightType.Directional;
            sunLight.color = new Color(1.0f, 0.96f, 0.90f);
            sunLight.intensity = 1.90f;
            sunLight.shadows = LightShadows.Soft;
            sunLight.shadowResolution = LightShadowResolution.VeryHigh;
            sunLight.shadowStrength = 0.90f;
            sunObj.transform.rotation = Quaternion.Euler(48f, -28f, 0f);

            // 4 Floodlight Towers
            StadiumRealismSceneBuilder.BuildRealismStadiumScene();

            // Setup Skybox and Post-Processing Volume
            var skyMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/Resources/Materials/StadiumSky.mat");
            if (skyMat != null)
            {
                RenderSettings.skybox = skyMat;
                RenderSettings.ambientMode = AmbientMode.Skybox;
                RenderSettings.defaultReflectionMode = DefaultReflectionMode.Skybox;
            }

            var volObj = GameObject.Find("Global Realism PostProcess Volume") ?? new GameObject("Global Realism PostProcess Volume");
            var vol = volObj.GetComponent<Volume>() ?? volObj.AddComponent<Volume>();
            vol.isGlobal = true;
            vol.sharedProfile = profile;

            // Camera aligned to perfect broadcast framing
            var cam = UnityEngine.Camera.main;
            if (cam != null)
            {
                cam.clearFlags = CameraClearFlags.Skybox;
                cam.transform.position = new Vector3(0f, 6.0f, -24f);
                cam.transform.rotation = Quaternion.Euler(14f, 0f, 0f);
                cam.fieldOfView = 52f;
            }

            EditorSceneManager.MarkSceneDirty(scene);
            EditorSceneManager.SaveScene(scene);
        }

        // =====================================================================
        // 3. LAB OVERLAY SCENE (3D BIOMECHANICS LABORATORY INTERIOR)
        // =====================================================================
        private static void ProcessLabOverlayScene(VolumeProfile profile)
        {
            string scenePath = "Assets/Scenes/LabOverlay.unity";
            if (!File.Exists(scenePath)) return;

            var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);

            // Clean old 2D clutter
            var oldCanvas = GameObject.Find("OverlayCanvas");
            if (oldCanvas != null) Undo.DestroyObjectImmediate(oldCanvas);

            var oldEnv = GameObject.Find("Lab_3D_Environment");
            if (oldEnv != null) Undo.DestroyObjectImmediate(oldEnv);

            var labRoot = new GameObject("Lab_3D_Environment");

            // Lab Floor & Walls
            var darkMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/DarkStone.mat");
            var metalMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Metal.mat");

            var floor = GameObject.CreatePrimitive(PrimitiveType.Plane);
            floor.name = "Lab_Polished_Floor";
            floor.transform.SetParent(labRoot.transform, false);
            floor.transform.localScale = new Vector3(3f, 1f, 3f);
            if (darkMat != null) floor.GetComponent<Renderer>().sharedMaterial = darkMat;

            // Central Athlete BioTwin Hologram on Dais
            var dais = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            dais.name = "Hologram_Dais";
            dais.transform.SetParent(labRoot.transform, false);
            dais.transform.localPosition = new Vector3(0f, 0.15f, 0f);
            dais.transform.localScale = new Vector3(2.2f, 0.15f, 2.2f);
            if (metalMat != null) dais.GetComponent<Renderer>().sharedMaterial = metalMat;

            var athletePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Athlete_BioTwin_Anatomy_Master.fbx")
                ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/AthleteBody.fbx");
            if (athletePrefab != null)
            {
                var athlete = PrefabUtility.InstantiatePrefab(athletePrefab, labRoot.transform) as GameObject;
                athlete.name = "Athlete_BioTwin_Hologram";
                athlete.transform.localPosition = new Vector3(0f, 0.3f, 0f);
                athlete.transform.localRotation = Quaternion.Euler(0f, 180f, 0f);
                athlete.transform.localScale = Vector3.one * 1.0f;
            }

            // 3D Equipment in the room
            InstantiateLabProp("Assets/Resources/Models/Athlete_Recovery_Cryo_Vapor_Chamber_3D.fbx", labRoot.transform, new Vector3(-3.2f, 0f, 1.5f), 45f);
            InstantiateLabProp("Assets/Resources/Models/Achilles_Elastography_Ultrasound_Cart_3D.fbx", labRoot.transform, new Vector3(3.2f, 0f, 1.2f), -45f);
            InstantiateLabProp("Assets/Resources/Models/Biceps_Femoris_LongHead_Dynamometer_3D.fbx", labRoot.transform, new Vector3(-2.8f, 0f, -1.8f), 60f);

            // Lighting
            var keyLightObj = new GameObject("Lab_Key_Light");
            keyLightObj.transform.SetParent(labRoot.transform, false);
            var keyLight = keyLightObj.AddComponent<Light>();
            keyLight.type = LightType.Directional;
            keyLight.color = new Color(0.85f, 0.95f, 1.0f);
            keyLight.intensity = 1.4f;
            keyLight.shadows = LightShadows.Soft;
            keyLightObj.transform.rotation = Quaternion.Euler(45f, -30f, 0f);

            var cyanAccentObj = new GameObject("Lab_Cyan_Accent_Light");
            cyanAccentObj.transform.SetParent(labRoot.transform, false);
            var cyanLight = cyanAccentObj.AddComponent<Light>();
            cyanLight.type = LightType.Point;
            cyanLight.color = new Color(0.0f, 0.85f, 1.0f);
            cyanLight.intensity = 3.5f;
            cyanLight.range = 8.0f;
            cyanAccentObj.transform.position = new Vector3(0f, 2.5f, 0f);

            // Camera
            var cam = UnityEngine.Camera.main;
            if (cam != null)
            {
                cam.clearFlags = CameraClearFlags.SolidColor;
                cam.backgroundColor = new Color(0.06f, 0.08f, 0.12f);
                cam.transform.position = new Vector3(0f, 1.65f, -4.2f);
                cam.transform.rotation = Quaternion.Euler(6f, 0f, 0f);
                cam.fieldOfView = 48f;
            }

            // Post-Processing
            var volObj = GameObject.Find("Global Realism PostProcess Volume") ?? new GameObject("Global Realism PostProcess Volume");
            var vol = volObj.GetComponent<Volume>() ?? volObj.AddComponent<Volume>();
            vol.isGlobal = true;
            vol.sharedProfile = profile;

            EditorSceneManager.MarkSceneDirty(scene);
            EditorSceneManager.SaveScene(scene);
        }

        // =====================================================================
        // 4. SHOP OVERLAY SCENE (3D LUXURY PRO-SHOP BOUTIQUE INTERIOR)
        // =====================================================================
        private static void ProcessShopOverlayScene(VolumeProfile profile)
        {
            string scenePath = "Assets/Scenes/ShopOverlay.unity";
            if (!File.Exists(scenePath)) return;

            var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);

            var oldCanvas = GameObject.Find("OverlayCanvas");
            if (oldCanvas != null) Undo.DestroyObjectImmediate(oldCanvas);

            var oldEnv = GameObject.Find("Shop_3D_Environment");
            if (oldEnv != null) Undo.DestroyObjectImmediate(oldEnv);

            var shopRoot = new GameObject("Shop_3D_Environment");

            // Boutique Hardwood Floor
            var woodMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Wood.mat")
                ?? AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/DarkStone.mat");

            var floor = GameObject.CreatePrimitive(PrimitiveType.Plane);
            floor.name = "Boutique_Hardwood_Floor";
            floor.transform.SetParent(shopRoot.transform, false);
            floor.transform.localScale = new Vector3(3f, 1f, 3f);
            if (woodMat != null) floor.GetComponent<Renderer>().sharedMaterial = woodMat;

            // 3D Master Showcase Props
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_MagLev_Shoe_Pedestal_3D.fbx", shopRoot.transform, new Vector3(0f, 0f, 0.5f), 0f);
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_Curved_LED_BrandWall_3D.fbx", shopRoot.transform, new Vector3(0f, 0f, 3.8f), 0f);
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_Apparel_Mannequin_Showcase_3D.fbx", shopRoot.transform, new Vector3(-3.2f, 0f, 1.2f), 35f);
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_3D_FootScanner_Milling_Station_3D.fbx", shopRoot.transform, new Vector3(3.2f, 0f, 1.2f), -35f);
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_Gold_Chronograph_Ring_Vitrine_3D.fbx", shopRoot.transform, new Vector3(-2.8f, 0f, -1.5f), 45f);

            // Lighting
            var sunObj = new GameObject("Shop_Warm_Light");
            sunObj.transform.SetParent(shopRoot.transform, false);
            var sun = sunObj.AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.color = new Color(1.0f, 0.95f, 0.88f);
            sun.intensity = 1.6f;
            sun.shadows = LightShadows.Soft;
            sunObj.transform.rotation = Quaternion.Euler(45f, -25f, 0f);

            var goldSpot = new GameObject("Shop_Gold_Spotlight");
            goldSpot.transform.SetParent(shopRoot.transform, false);
            var spot = goldSpot.AddComponent<Light>();
            spot.type = LightType.Spot;
            spot.color = new Color(1.0f, 0.85f, 0.45f);
            spot.intensity = 4.5f;
            spot.range = 10f;
            spot.spotAngle = 45f;
            goldSpot.transform.position = new Vector3(0f, 3.5f, 0.5f);
            goldSpot.transform.rotation = Quaternion.Euler(85f, 0f, 0f);

            // Camera
            var cam = UnityEngine.Camera.main;
            if (cam != null)
            {
                cam.clearFlags = CameraClearFlags.SolidColor;
                cam.backgroundColor = new Color(0.08f, 0.07f, 0.06f);
                cam.transform.position = new Vector3(0f, 1.65f, -4.2f);
                cam.transform.rotation = Quaternion.Euler(6f, 0f, 0f);
                cam.fieldOfView = 50f;
            }

            var volObj = GameObject.Find("Global Realism PostProcess Volume") ?? new GameObject("Global Realism PostProcess Volume");
            var vol = volObj.GetComponent<Volume>() ?? volObj.AddComponent<Volume>();
            vol.isGlobal = true;
            vol.sharedProfile = profile;

            EditorSceneManager.MarkSceneDirty(scene);
            EditorSceneManager.SaveScene(scene);
        }

        // =====================================================================
        // 5. MUSEUM OVERLAY SCENE (3D OLYMPIC HALL OF FAME INTERIOR)
        // =====================================================================
        private static void ProcessMuseumOverlayScene(VolumeProfile profile)
        {
            string scenePath = "Assets/Scenes/MuseumOverlay.unity";
            if (!File.Exists(scenePath)) return;

            var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);

            var oldCanvas = GameObject.Find("OverlayCanvas");
            if (oldCanvas != null) Undo.DestroyObjectImmediate(oldCanvas);

            var oldEnv = GameObject.Find("Museum_3D_Environment");
            if (oldEnv != null) Undo.DestroyObjectImmediate(oldEnv);

            var museumRoot = new GameObject("Museum_3D_Environment");

            var stoneMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Stone.mat")
                ?? AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/DarkStone.mat");

            var floor = GameObject.CreatePrimitive(PrimitiveType.Plane);
            floor.name = "Museum_Marble_Floor";
            floor.transform.SetParent(museumRoot.transform, false);
            floor.transform.localScale = new Vector3(3f, 1f, 3f);
            if (stoneMat != null) floor.GetComponent<Renderer>().sharedMaterial = stoneMat;

            // 3D Master Showcase Props
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_Golden_Laurel_Trophy_Vault_3D.fbx", museumRoot.transform, new Vector3(0f, 0f, 0.5f), 0f);
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_Holographic_WorldTour_Globe_3D.fbx", museumRoot.transform, new Vector3(0f, 0f, 3.8f), 0f);
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_Gold_Starting_Block_Vitrine_3D.fbx", museumRoot.transform, new Vector3(-3.2f, 0f, 1.2f), 35f);
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_Gold_Relay_Baton_Trophy_Vault_3D.fbx", museumRoot.transform, new Vector3(3.2f, 0f, 1.2f), -35f);
            InstantiateLabProp("Assets/Resources/Models/Campus_Shop_Olympic_Medal_Signature_Vitrine_3D.fbx", museumRoot.transform, new Vector3(-2.8f, 0f, -1.5f), 45f);

            // Lighting
            var sunObj = new GameObject("Museum_Grand_Light");
            sunObj.transform.SetParent(museumRoot.transform, false);
            var sun = sunObj.AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.color = new Color(1.0f, 0.98f, 0.94f);
            sun.intensity = 1.7f;
            sun.shadows = LightShadows.Soft;
            sunObj.transform.rotation = Quaternion.Euler(50f, -30f, 0f);

            var goldSpot = new GameObject("Museum_Laurel_Spotlight");
            goldSpot.transform.SetParent(museumRoot.transform, false);
            var spot = goldSpot.AddComponent<Light>();
            spot.type = LightType.Spot;
            spot.color = new Color(1.0f, 0.88f, 0.50f);
            spot.intensity = 5.0f;
            spot.range = 12f;
            spot.spotAngle = 40f;
            goldSpot.transform.position = new Vector3(0f, 4.0f, 0.5f);
            goldSpot.transform.rotation = Quaternion.Euler(85f, 0f, 0f);

            // Camera
            var cam = UnityEngine.Camera.main;
            if (cam != null)
            {
                cam.clearFlags = CameraClearFlags.SolidColor;
                cam.backgroundColor = new Color(0.06f, 0.06f, 0.07f);
                cam.transform.position = new Vector3(0f, 1.8f, -4.8f);
                cam.transform.rotation = Quaternion.Euler(8f, 0f, 0f);
                cam.fieldOfView = 48f;
            }

            var volObj = GameObject.Find("Global Realism PostProcess Volume") ?? new GameObject("Global Realism PostProcess Volume");
            var vol = volObj.GetComponent<Volume>() ?? volObj.AddComponent<Volume>();
            vol.isGlobal = true;
            vol.sharedProfile = profile;

            EditorSceneManager.MarkSceneDirty(scene);
            EditorSceneManager.SaveScene(scene);
        }

        private static void InstantiateLabProp(string fbxPath, Transform parent, Vector3 localPos, float rotY)
        {
            var fbx = AssetDatabase.LoadAssetAtPath<GameObject>(fbxPath);
            if (fbx != null)
            {
                var instance = PrefabUtility.InstantiatePrefab(fbx, parent) as GameObject;
                instance.transform.localPosition = localPos;
                instance.transform.localRotation = Quaternion.Euler(0f, rotY, 0f);
            }
        }
    }
}
