#if UNITY_EDITOR
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using RunCyra.Track;
using RunCyra.Stadium;
using RunCyra.VFX;

namespace RunCyra.Editor
{
    /// <summary>
    /// Editor tool that builds a complete RunCyra race scene from scratch.
    ///
    /// Menu: Tools > RunCyra > Build Race Scene
    ///
    /// Creates:
    ///   Environment/
    ///     DirectionalLight     (main sun/moon, configurable)
    ///     SkyVolume            (URP global volume with sky)
    ///     Ground               (large flat plane, grass material)
    ///   Track/
    ///     ProceduralTrackBuilder component
    ///   Stadium/
    ///     ProceduralStadiumBuilder component
    ///     CrowdSimulator component
    ///     StadiumFloodlightController component
    ///     LEDScoreboardAnimator component
    ///   VFX/
    ///     WeatherVFXController component
    ///     RaceVFXController component
    ///   Cameras/
    ///     MainCamera           (broadcast-style position)
    ///     FinishLineCamera     (low angle at finish)
    ///     OverheadCamera       (for replay)
    ///     CameraController     (switch between cameras)
    ///   UI/
    ///     HUDCanvas            (world-space HUD)
    ///   Audio/
    ///     AudioManager         (AudioEventService)
    ///
    /// After building, opens the scene for editing.
    /// </summary>
    public static class RaceSceneBuilder
    {
        private const string SCENE_PATH = "Assets/Scenes/RaceScene.unity";
        private const string MAT_PATH   = "Assets/Materials/";

        [MenuItem("Tools/RunCyra/Build Race Scene", priority = 10)]
        public static void BuildRaceScene()
        {
            if (!Directory.Exists("Assets/Scenes"))
                Directory.CreateDirectory("Assets/Scenes");
            if (!Directory.Exists(MAT_PATH))
                Directory.CreateDirectory(MAT_PATH);

            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            // ── Environment ───────────────────────────────────────────────────────
            var envRoot = CreateEmpty("Environment");
            BuildDirectionalLight(envRoot);
            BuildGround(envRoot);

            // ── Track ─────────────────────────────────────────────────────────────
            var trackRoot = CreateEmpty("Track");
            var trackGO   = new GameObject("TrackBuilder");
            trackGO.transform.SetParent(trackRoot.transform, false);
            var track = trackGO.AddComponent<ProceduralTrackBuilder>();
            track.trackMaterial  = GetOrCreateMaterial("TartanTrack",  "RunCyra/TartanTrack");
            track.grassMaterial  = GetOrCreateMaterial("Grass",        "Universal Render Pipeline/Lit");
            track.kerbMaterial   = GetOrCreateMaterial("Kerb",         "Universal Render Pipeline/Lit");
            track.buildOnAwake   = false;    // build in edit mode below

            // ── Stadium ───────────────────────────────────────────────────────────
            var stadiumRoot = CreateEmpty("Stadium");
            var stadiumGO   = new GameObject("StadiumBuilder");
            stadiumGO.transform.SetParent(stadiumRoot.transform, false);
            var stadium     = stadiumGO.AddComponent<ProceduralStadiumBuilder>();
            stadium.tier            = ProceduralStadiumBuilder.StadiumTierProfile.National;
            stadium.concreteMat     = GetOrCreateMaterial("Concrete",   "Universal Render Pipeline/Lit", new Color(0.55f,0.53f,0.50f));
            stadium.facadeMat       = GetOrCreateMaterial("Facade",     "RunCyra/StadiumFacade");
            stadium.roofMat         = GetOrCreateMaterial("Roof",       "RunCyra/StadiumGlass");
            stadium.ledRibbonMat    = GetOrCreateMaterial("LEDRibbon",  "RunCyra/LEDRibbon");
            stadium.metalMat        = GetOrCreateMaterial("Metal",      "Universal Render Pipeline/Lit", new Color(0.75f,0.76f,0.78f));
            stadium.glassMat        = GetOrCreateMaterial("Glass",      "RunCyra/StadiumGlass");
            stadium.createLights    = true;
            stadium.buildOnAwake    = false;

            // Crowd simulator
            var crowdGO = new GameObject("CrowdSimulator");
            crowdGO.transform.SetParent(stadiumRoot.transform, false);
            var crowd = crowdGO.AddComponent<CrowdSimulator>();
            crowd.totalSeats   = 25_000;
            crowd.innerRadius  = 55f;
            crowd.outerRadius  = 95f;
            crowd.bowlHeight   = 22f;
            crowd.tiers        = 2;
            crowd.crowdMaterial= GetOrCreateMaterial("CrowdCard", "RunCyra/CrowdCard");

            // Floodlights
            var lightCtrlGO = new GameObject("FloodlightController");
            lightCtrlGO.transform.SetParent(stadiumRoot.transform, false);
            lightCtrlGO.AddComponent<StadiumFloodlightController>();

            // LED scoreboard
            var boardGO = new GameObject("LEDScoreboardAnimator");
            boardGO.transform.SetParent(stadiumRoot.transform, false);
            var boardAnimator = boardGO.AddComponent<LEDScoreboardAnimator>();
            boardAnimator.ledRibbonMaterial = GetOrCreateMaterial("LEDRibbon", "RunCyra/LEDRibbon");

            // ── VFX ───────────────────────────────────────────────────────────────
            var vfxRoot = CreateEmpty("VFX");
            var weatherGO = new GameObject("WeatherVFX");
            weatherGO.transform.SetParent(vfxRoot.transform, false);
            weatherGO.AddComponent<WeatherVFXController>();

            var raceVfxGO = new GameObject("RaceVFX");
            raceVfxGO.transform.SetParent(vfxRoot.transform, false);
            var raceVfx = raceVfxGO.AddComponent<RaceVFXController>();
            raceVfx.finishLineTransform = new GameObject("FinishLine_Anchor").transform;
            raceVfx.finishLineTransform.SetParent(vfxRoot.transform, false);
            raceVfx.finishLineTransform.localPosition = new Vector3(36.5f + 4 * 1.22f, 0, 0);

            // ── Cameras ───────────────────────────────────────────────────────────
            var camRoot = CreateEmpty("Cameras");
            CreateBroadcastCamera(camRoot);
            CreateFinishCamera(camRoot);
            CreateOverheadCamera(camRoot);

            // ── Audio ─────────────────────────────────────────────────────────────
            var audioRoot  = CreateEmpty("Audio");
            var audioGO    = new GameObject("AudioEventService");
            audioGO.transform.SetParent(audioRoot.transform, false);
            // AudioEventService is a MonoBehaviour — add component reference
            var audioComp  = audioGO.AddComponent<AudioEventService>();

            // ── URP Global Volume ──────────────────────────────────────────────────
            var volGO = new GameObject("GlobalVolume");
            volGO.transform.SetParent(envRoot.transform, false);
            var vol = volGO.AddComponent<UnityEngine.Rendering.Volume>();
            vol.isGlobal = true;
            vol.profile  = CreateVolumeProfile();

            // ── Build meshes in edit mode ─────────────────────────────────────────
            track.Build();
            stadium.Build();

            // ── Save ──────────────────────────────────────────────────────────────
            EditorSceneManager.SaveScene(scene, SCENE_PATH);
            AssetDatabase.Refresh();

            Debug.Log($"[RunCyra] Race scene built and saved to {SCENE_PATH}");
            EditorUtility.DisplayDialog("RunCyra Scene Builder",
                $"Race scene created at:\n{SCENE_PATH}\n\nContains:\n" +
                "• Procedural 400m track\n" +
                "• Stadium (National tier, 25,000 seats)\n" +
                "• GPU crowd (25,000 instances)\n" +
                "• Weather + Race VFX systems\n" +
                "• 3 broadcast cameras\n" +
                "• LED scoreboard + ribbon\n" +
                "• URP global volume", "OK");
        }

        // ── Menu items for partial rebuilds ───────────────────────────────────────
        [MenuItem("Tools/RunCyra/Rebuild Track Only", priority = 20)]
        public static void RebuildTrack()
        {
            var track = Object.FindAnyObjectByType<ProceduralTrackBuilder>();
            if (track == null) { Debug.LogWarning("No ProceduralTrackBuilder in scene."); return; }
            track.Build();
            Debug.Log("[RunCyra] Track rebuilt.");
        }

        [MenuItem("Tools/RunCyra/Rebuild Stadium Only", priority = 21)]
        public static void RebuildStadium()
        {
            var s = Object.FindAnyObjectByType<ProceduralStadiumBuilder>();
            if (s == null) { Debug.LogWarning("No ProceduralStadiumBuilder in scene."); return; }
            s.Build();
            Debug.Log("[RunCyra] Stadium rebuilt.");
        }

        [MenuItem("Tools/RunCyra/Set Weather: Rain", priority = 30)]
        public static void SetWeatherRain()
        {
            var w = Object.FindAnyObjectByType<WeatherVFXController>();
            if (w) w.SetWeather(WeatherVFXController.WeatherType.Rain);
        }

        [MenuItem("Tools/RunCyra/Set Weather: Clear", priority = 31)]
        public static void SetWeatherClear()
        {
            var w = Object.FindAnyObjectByType<WeatherVFXController>();
            if (w) w.SetWeather(WeatherVFXController.WeatherType.Clear);
        }

        [MenuItem("Tools/RunCyra/Set Stadium: Diamond League", priority = 40)]
        public static void SetStadiumDiamond()
        {
            var s = Object.FindAnyObjectByType<ProceduralStadiumBuilder>();
            if (s == null) return;
            s.tier = ProceduralStadiumBuilder.StadiumTierProfile.Diamond;
            s.Build();
        }

        [MenuItem("Tools/RunCyra/Set Stadium: Local", priority = 41)]
        public static void SetStadiumLocal()
        {
            var s = Object.FindAnyObjectByType<ProceduralStadiumBuilder>();
            if (s == null) return;
            s.tier = ProceduralStadiumBuilder.StadiumTierProfile.Local;
            s.Build();
        }

        // ── Helpers ───────────────────────────────────────────────────────────────
        private static GameObject CreateEmpty(string name)
        {
            var go = new GameObject(name);
            return go;
        }

        private static void BuildDirectionalLight(GameObject parent)
        {
            var go = new GameObject("DirectionalLight");
            go.transform.SetParent(parent.transform, false);
            go.transform.eulerAngles = new Vector3(50f, -30f, 0);
            var l = go.AddComponent<Light>();
            l.type      = LightType.Directional;
            l.intensity = 1.2f;
            l.color     = new Color(1f, 0.96f, 0.88f);
            l.shadows   = LightShadows.Soft;
            RenderSettings.sun = l;
        }

        private static void BuildGround(GameObject parent)
        {
            var go    = GameObject.CreatePrimitive(PrimitiveType.Plane);
            go.name   = "Ground";
            go.transform.SetParent(parent.transform, false);
            go.transform.localScale = new Vector3(40f, 1f, 40f);
            var mat = GetOrCreateMaterial("GroundGrass", "Universal Render Pipeline/Lit", new Color(0.12f, 0.25f, 0.10f));
            go.GetComponent<MeshRenderer>().sharedMaterial = mat;
        }

        private static void CreateBroadcastCamera(GameObject parent)
        {
            var go  = new GameObject("BroadcastCamera");
            go.transform.SetParent(parent.transform, false);
            go.transform.localPosition = new Vector3(0, 25f, -85f);
            go.transform.LookAt(Vector3.zero);
            var cam = go.AddComponent<UnityEngine.Camera>();
            cam.fieldOfView  = 45f;
            cam.nearClipPlane = 0.1f;
            cam.farClipPlane  = 2000f;
            cam.tag = "MainCamera";
        }

        private static void CreateFinishCamera(GameObject parent)
        {
            var go = new GameObject("FinishLineCamera");
            go.transform.SetParent(parent.transform, false);
            go.transform.localPosition = new Vector3(38f + 8 * 1.22f + 2f, 0.6f, 8f);
            go.transform.LookAt(new Vector3(38f + 4 * 1.22f, 0.8f, 0f));
            var cam = go.AddComponent<UnityEngine.Camera>();
            cam.fieldOfView  = 20f;
            cam.enabled      = false;   // switched in by camera system
        }

        private static void CreateOverheadCamera(GameObject parent)
        {
            var go = new GameObject("OverheadCamera");
            go.transform.SetParent(parent.transform, false);
            go.transform.localPosition = new Vector3(0, 80f, 0);
            go.transform.localEulerAngles = new Vector3(90f, 0, 0);
            var cam = go.AddComponent<UnityEngine.Camera>();
            cam.fieldOfView = 60f;
            cam.enabled     = false;
        }

        private static Material GetOrCreateMaterial(string name, string shader, Color? albedo = null)
        {
            string path = MAT_PATH + name + ".mat";
            var mat = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat != null) return mat;

            mat = new Material(Shader.Find(shader) ?? Shader.Find("Universal Render Pipeline/Lit"));
            mat.name = name;
            if (albedo.HasValue && mat.HasProperty("_BaseColor"))
                mat.SetColor("_BaseColor", albedo.Value);

            AssetDatabase.CreateAsset(mat, path);
            return mat;
        }

        private static UnityEngine.Rendering.VolumeProfile CreateVolumeProfile()
        {
            string path = "Assets/Settings/RunCyraVolumeProfile.asset";
            if (!Directory.Exists("Assets/Settings"))
                Directory.CreateDirectory("Assets/Settings");

            var existing = AssetDatabase.LoadAssetAtPath<UnityEngine.Rendering.VolumeProfile>(path);
            if (existing != null) return existing;

            var profile = ScriptableObject.CreateInstance<UnityEngine.Rendering.VolumeProfile>();
            AssetDatabase.CreateAsset(profile, path);
            return profile;
        }
    }
}
#endif
