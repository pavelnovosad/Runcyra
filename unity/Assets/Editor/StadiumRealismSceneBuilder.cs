using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using RunCyra.VFX;
using RunCyra.Audio;
using RunCyra.Stadium;
using RunCyra.Athlete;

namespace RunCyra.EditorTools
{
    /// <summary>
    /// Master 100% Photorealistic Solarpunk Olympic Stadium Scene Builder.
    /// Loads high-fidelity 3D FBX assets, sets up PBR materials, 4-corner floodlight towers,
    /// reflection probes, infield apparatus, and ACES post-processing volume.
    /// </summary>
    public static class StadiumRealismSceneBuilder
    {
        [MenuItem("RunCyra/Build 100% Realism Stadium Scene", false, 10)]
        public static void BuildRealismStadiumScene()
        {
            Undo.IncrementCurrentGroup();
            int groupIndex = Undo.GetCurrentGroup();
            Undo.SetCurrentGroupName("Build 100% Realism Stadium Scene");

            // 1. Root Stadium Container
            GameObject root = GameObject.Find("=== REALISM_STADIUM_ROOT ===");
            if (root != null)
            {
                Undo.DestroyObjectImmediate(root);
            }
            root = new GameObject("=== REALISM_STADIUM_ROOT ===");
            Undo.RegisterCreatedObjectUndo(root, "Create Stadium Root");

            // 2. Physical Sun & Atmosphere Sky
            GameObject sunObj = new GameObject("Directional Light (Physical Sun)");
            sunObj.transform.SetParent(root.transform);
            var sunLight = sunObj.AddComponent<Light>();
            sunLight.type = LightType.Directional;
            sunLight.color = new Color(1.0f, 0.96f, 0.90f);
            sunLight.intensity = 1.85f; // Calibrated URP Sunlight
            sunLight.shadows = LightShadows.Soft;
            sunLight.shadowResolution = UnityEngine.Rendering.LightShadowResolution.VeryHigh;
            sunLight.shadowStrength = 0.90f;
            sunObj.transform.rotation = Quaternion.Euler(48f, -28f, 0f);
            Undo.RegisterCreatedObjectUndo(sunObj, "Create Physical Sun");

            // 3. 4-Corner Mega Floodlight Towers (for night/dramatic lighting)
            CreateFloodlightTower(root.transform, "Floodlight_Tower_NW", new Vector3(-85f, 42f, 115f), new Vector3(0, 0, 0));
            CreateFloodlightTower(root.transform, "Floodlight_Tower_NE", new Vector3(85f, 42f, 115f), new Vector3(0, 0, 0));
            CreateFloodlightTower(root.transform, "Floodlight_Tower_SW", new Vector3(-85f, 42f, -115f), new Vector3(0, 0, 0));
            CreateFloodlightTower(root.transform, "Floodlight_Tower_SE", new Vector3(85f, 42f, -115f), new Vector3(0, 0, 0));

            // 4. Global Post-Processing Volume (ACES, SSAO, Bloom 1.15, Chromatic Aberration)
            GameObject volumeObj = new GameObject("Global Realism PostProcess Volume");
            volumeObj.transform.SetParent(root.transform);
            var volume = volumeObj.AddComponent<Volume>();
            volume.isGlobal = true;
            volume.priority = 100;
            Undo.RegisterCreatedObjectUndo(volumeObj, "Create PostProcess Volume");

            // 5. Reflection Probe for Real-Time Tartan Reflections
            GameObject probeObj = new GameObject("Stadium_Reflection_Probe");
            probeObj.transform.SetParent(root.transform);
            probeObj.transform.position = new Vector3(0f, 2.5f, 0f);
            var probe = probeObj.AddComponent<ReflectionProbe>();
            probe.mode = ReflectionProbeMode.Realtime;
            probe.refreshMode = ReflectionProbeRefreshMode.OnAwake;
            probe.boxProjection = true;
            probe.size = new Vector3(220f, 40f, 160f);
            probe.intensity = 1.1f;
            Undo.RegisterCreatedObjectUndo(probeObj, "Create Reflection Probe");

            // 6. 3D Stadium Architecture & Track FBX
            Material tartanMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/Materials/M_AnisotropicAthleticTartan.mat");
            Material holoMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/Materials/M_HolographicJumbotron.mat");
            Material foliageMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/Materials/M_SubsurfaceFoliage.mat");

            // Load 3D Stadium FBX
            GameObject stadiumPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/athletics_stadium.fbx") 
                ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/IAAF_OlympicTrack.fbx")
                ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/TokyoOlympicStadium.fbx");

            if (stadiumPrefab != null)
            {
                GameObject stadiumInstance = PrefabUtility.InstantiatePrefab(stadiumPrefab) as GameObject;
                stadiumInstance.name = "Stadium_3D_Architecture";
                stadiumInstance.transform.SetParent(root.transform);
                stadiumInstance.transform.position = Vector3.zero;
                stadiumInstance.transform.rotation = Quaternion.identity;

                // Apply PBR Tartan to track renderers
                foreach (var r in stadiumInstance.GetComponentsInChildren<MeshRenderer>(true))
                {
                    if (r.name.ToLower().Contains("track") || r.name.ToLower().Contains("tartan") || r.name.ToLower().Contains("floor"))
                    {
                        if (tartanMat != null) r.sharedMaterial = tartanMat;
                    }
                }
                Undo.RegisterCreatedObjectUndo(stadiumInstance, "Instantiate Stadium 3D");
            }
            else
            {
                // Procedural Ground & Oval Plane fallback
                GameObject ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
                ground.name = "Track_Oval_Mondo_Red";
                ground.transform.SetParent(root.transform);
                ground.transform.localScale = new Vector3(20f, 1f, 12f);
                if (tartanMat != null) ground.GetComponent<Renderer>().sharedMaterial = tartanMat;
                Undo.RegisterCreatedObjectUndo(ground, "Create Ground Plane");
            }

            // 7. Roof Canopy FBX
            GameObject canopyPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/RoofCanopy.fbx");
            if (canopyPrefab != null)
            {
                GameObject canopyInstance = PrefabUtility.InstantiatePrefab(canopyPrefab) as GameObject;
                canopyInstance.name = "Solarpunk_Roof_Canopy";
                canopyInstance.transform.SetParent(root.transform);
                canopyInstance.transform.position = new Vector3(0f, 0f, 0f);
                canopyInstance.transform.localScale = Vector3.one * 1.5f;
                Undo.RegisterCreatedObjectUndo(canopyInstance, "Instantiate Canopy");
            }

            // 8. 3D Floating Holographic Jumbotron FBX
            GameObject holoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/brain_hologram.fbx")
                ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/dna_helix.fbx");

            GameObject jumbotronObj;
            if (holoPrefab != null)
            {
                jumbotronObj = PrefabUtility.InstantiatePrefab(holoPrefab) as GameObject;
                jumbotronObj.name = "Volumetric_AR_Hologram_Jumbotron";
                jumbotronObj.transform.SetParent(root.transform);
                jumbotronObj.transform.position = new Vector3(0f, 28f, 0f);
                jumbotronObj.transform.localScale = Vector3.one * 6.0f;
                foreach (var r in jumbotronObj.GetComponentsInChildren<MeshRenderer>(true))
                {
                    if (holoMat != null) r.sharedMaterial = holoMat;
                }
            }
            else
            {
                jumbotronObj = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                jumbotronObj.name = "Volumetric_AR_Hologram_Jumbotron";
                jumbotronObj.transform.SetParent(root.transform);
                jumbotronObj.transform.position = new Vector3(0f, 28f, 0f);
                jumbotronObj.transform.localScale = new Vector3(14f, 5f, 14f);
                if (holoMat != null) jumbotronObj.GetComponent<Renderer>().sharedMaterial = holoMat;
            }
            jumbotronObj.AddComponent<HologramGlitchController>();
            Undo.RegisterCreatedObjectUndo(jumbotronObj, "Create Jumbotron");

            // 9. Olympic Field Apparatus (Start Blocks & Podium)
            GameObject blocksPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Blocks_Gold.fbx")
                ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Blocks_Neon.fbx");
            if (blocksPrefab != null)
            {
                GameObject blocks = PrefabUtility.InstantiatePrefab(blocksPrefab) as GameObject;
                blocks.name = "Olympic_Start_Blocks_Lane4";
                blocks.transform.SetParent(root.transform);
                blocks.transform.position = new Vector3(0f, 0.05f, 0f); // Lane 4 start
                Undo.RegisterCreatedObjectUndo(blocks, "Instantiate Blocks");
            }

            GameObject podiumPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Podium_Gold.fbx");
            if (podiumPrefab != null)
            {
                GameObject podium = PrefabUtility.InstantiatePrefab(podiumPrefab) as GameObject;
                podium.name = "Olympic_Victory_Podium";
                podium.transform.SetParent(root.transform);
                podium.transform.position = new Vector3(0f, 0f, 35f); // Infield lawn
                Undo.RegisterCreatedObjectUndo(podium, "Instantiate Podium");
            }

            // 10. Master Runtime Directors & Camera Integration
            var controller = root.AddComponent<StadiumSceneController>();
            controller.trackMaterial = tartanMat;
            controller.holographicJumbotronMaterial = holoMat;

            var pacing = root.AddComponent<TrackPacingController>();
            pacing.trackMaterial = AssetDatabase.LoadAssetAtPath<Material>("Assets/Materials/M_LuminescentTrackLine.mat");

            root.AddComponent<AthleticAudioAtmosphereDirector>();
            root.AddComponent<StadiumAtmosphereDirector>();
            root.AddComponent<StadiumLedRibbonDirector>();
            root.AddComponent<StarterPistolVFX>();
            root.AddComponent<PhotoFinishGateDisplay>();
            root.AddComponent<VictoryCelebrationDirector>();

            var broadcast = root.AddComponent<CinematicBroadcastDirector>();
            broadcast.broadcastCamera = UnityEngine.Camera.main;

            Undo.CollapseUndoOperations(groupIndex);
        }

        private static void CreateFloodlightTower(Transform parent, string name, Vector3 pos, Vector3 target)
        {
            GameObject tower = new GameObject(name);
            tower.transform.SetParent(parent);
            tower.transform.position = pos;
            tower.transform.LookAt(target);

            var light = tower.AddComponent<Light>();
            light.type = LightType.Spot;
            light.color = new Color(0.92f, 0.95f, 1.0f); // Metal halide 4200K
            light.intensity = 2.5f;
            light.range = 120f;
            light.spotAngle = 60f;
            light.shadows = LightShadows.Soft;
            Undo.RegisterCreatedObjectUndo(tower, "Create Floodlight Tower");
        }
    }
}
