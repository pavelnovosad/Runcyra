using UnityEngine;
using RunCyra;
using RunCyra.Career.Runtime;

/// <summary>
/// RunCyra Game Bootstrap — runs before any scene loads.
///
/// Creates all persistent manager GameObjects so that every scene
/// (StadiumScene, MainMapScene, ShopOverlay, etc.) has access to:
///   "FlutterBridge"  — FlutterBridgeController  (Unity ↔ Flutter messages)
///   "AppManager"     — AppLifecycleManager       (state load/save)
///                    — CareerController           (Flutter→Unity message routing)
///                    — MobilePerformanceGovernor  (30 FPS management)
///   "WorldBridge"    — WorldBridgeReceiver        (InitializeWorld message handler)
///
/// The GameObject "FlutterBridge" MUST match the name Flutter uses when calling
///   controller.postMessage("FlutterBridge", "OnFlutterMessage", json)
/// The GameObject "WorldBridge" MUST match
///   controller.postMessage("WorldBridge", "InitializeWorld", json)
/// </summary>
public static class GameBootstrap
{
    // ── This runs once before the first scene is loaded ──────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    private static void Bootstrap()
    {
        GameLog.Log("[GameBootstrap] Initialising managers...");

        EnsureFlutterBridge();
        EnsureAppManager();
        EnsureWorldBridge();
        EnsurePhotorealisticRenderer();
        EnsureDynamicWeather();
        EnsureAccessibility();
        EnsureVFXController();
        EnsureRealismDirectors();

        GameLog.Log("[GameBootstrap] All managers ready.");
    }

    // ── FlutterBridge ─────────────────────────────────────────────────────────
    private static void EnsureFlutterBridge()
    {
        if (Object.FindAnyObjectByType<RunCyra.Bridge.FlutterBridgeController>() != null)
            return;

        var go = new GameObject("FlutterBridge");
        go.AddComponent<RunCyra.Bridge.FlutterBridgeController>();
        Object.DontDestroyOnLoad(go);
        GameLog.Log("[GameBootstrap] Created FlutterBridge.");
    }

    // ── AppManager ────────────────────────────────────────────────────────────
    private static void EnsureAppManager()
    {
        if (Object.FindAnyObjectByType<RunCyra.Core.AppLifecycleManager>() != null)
            return;

        var go = new GameObject("AppManager");
        go.AddComponent<RunCyra.Core.AppLifecycleManager>();
        go.AddComponent<CareerController>();
        go.AddComponent<MobilePerformanceGovernor>();
        Object.DontDestroyOnLoad(go);
        GameLog.Log("[GameBootstrap] Created AppManager.");
    }

    // ── PhotorealisticRenderer ─────────────────────────────────────────────────
    private static void EnsurePhotorealisticRenderer()
    {
        if (Object.FindAnyObjectByType<PhotorealisticRenderer>() != null)
            return;
        var go = new GameObject("PhotorealisticRenderer");
        go.AddComponent<PhotorealisticRenderer>();
        Object.DontDestroyOnLoad(go);
        GameLog.Log("[GameBootstrap] Created PhotorealisticRenderer.");
    }

    // ── DynamicWeatherMaterialController ──────────────────────────────────────
    private static void EnsureDynamicWeather()
    {
        if (Object.FindAnyObjectByType<DynamicWeatherMaterialController>() != null)
            return;
        var go = new GameObject("DynamicWeatherMaterialController");
        go.AddComponent<DynamicWeatherMaterialController>();
        Object.DontDestroyOnLoad(go);
        GameLog.Log("[GameBootstrap] Created DynamicWeatherMaterialController.");
    }

    // ── RaceVFXController ─────────────────────────────────────────────────────
    private static void EnsureVFXController()
    {
        if (Object.FindAnyObjectByType<RunCyra.VFX.RaceVFXController>() != null)
            return;

        var go = new GameObject("RaceVFXController");
        go.AddComponent<RunCyra.VFX.RaceVFXController>();
        Object.DontDestroyOnLoad(go);
        GameLog.Log("[GameBootstrap] Created RaceVFXController.");
    }

    // ── AccessibilityService ──────────────────────────────────────────────────
    private static void EnsureAccessibility()
    {
        if (Object.FindAnyObjectByType<RunCyra.Core.AccessibilityService>() != null)
            return;

        var go = new GameObject("AccessibilityService");
        go.AddComponent<RunCyra.Core.AccessibilityService>();
        Object.DontDestroyOnLoad(go);
        GameLog.Log("[GameBootstrap] Created AccessibilityService.");
    }

    // ── WorldBridge ───────────────────────────────────────────────────────────
    private static void EnsureWorldBridge()
    {
        if (Object.FindAnyObjectByType<WorldBridgeReceiver>() != null)
            return;

        var go = new GameObject("WorldBridge");
        go.AddComponent<WorldBridgeReceiver>();
        Object.DontDestroyOnLoad(go);
        GameLog.Log("[GameBootstrap] Created WorldBridge.");
    }

    // ── Wave 28 Realism Directors ─────────────────────────────────────────────
    private static void EnsureRealismDirectors()
    {
        EnsureDirector<RunnerWardrobeAndExertionController>("RunnerManager");
        EnsureDirector<WorldEnvironmentDirector>("WorldEnvironmentManager");
        EnsureNamedDirector<StadiumBroadcastAndCameraDirector>("CameraDirector");
        EnsureNamedDirector<StadiumBroadcastAndCameraDirector>("BroadcastDirector");
        EnsureDirector<FieldEventOfficiatingDirector>("FieldEventDirector");
        EnsureDirector<AthleteFootIKAndAudioController>("AthleteBiomechanicsDirector");
        EnsureDirector<RaceTimingAndPhotoFinishDirector>("PhotoFinishDirector");
        EnsureDirector<CareerRaceSessionBridge>("CareerSessionDirector");
        EnsureDirector<LactateAndBiometricsHudDirector>("BiometricsDirector");
        EnsureDirector<StartBlockFalseStartAndAudioDirector>("StartSystemDirector");
        EnsureDirector<CrowdAcousticAndAtmosphereDirector>("CrowdAudioDirector");
        EnsureDirector<StadiumDroneAndLaserShowDirector>("SkyShowDirector");
        EnsureDirector<RelayAndFieldTelemetryDirector>("FieldTelemetryDirector");
        EnsureDirector<StadiumScoreboardAndRibbonDirector>("ScoreboardDirector");
    }

    private static void EnsureDirector<T>(string goName) where T : Component
    {
        if (Object.FindAnyObjectByType<T>() != null)
            return;
        EnsureNamedDirector<T>(goName);
    }

    private static void EnsureNamedDirector<T>(string goName) where T : Component
    {
        if (GameObject.Find(goName) != null)
            return;

        var go = new GameObject(goName);
        go.AddComponent<T>();
        Object.DontDestroyOnLoad(go);
    }
}

/// <summary>
/// Receives the "InitializeWorld" message that Flutter sends on startup.
/// Also receives any raw career messages forwarded from the Flutter side
/// when Flutter calls postMessage("WorldBridge", "OnFlutterMessage", json).
/// </summary>
public class WorldBridgeReceiver : MonoBehaviour
{
    /// <summary>Called by Flutter: controller.postMessage("WorldBridge","ConfigureBridgeHmacKey",key)</summary>
    public void ConfigureBridgeHmacKey(string key)
    {
        FlutterUnityBridge.SetBridgeHmacKey(key);
    }

    /// <summary>Called by Flutter: controller.postMessage("WorldBridge","InitializeWorld",json)</summary>
    public void InitializeWorld(string json)
    {
        GameLog.Log("[WorldBridge] InitializeWorld received");
        bool verified = false;
        var fBridge = Object.FindAnyObjectByType<FlutterUnityBridge>();
        if (fBridge != null && fBridge.gameObject != gameObject)
        {
            fBridge.InitializeWorld(json);
            verified = fBridge.LastBootstrapVerified;
        }
        else
        {
            verified = FlutterUnityBridge.VerifyBootstrapPayload(json, out _);
        }

        if (!verified)
        {
            GameLog.Warn("[WorldBridge] Dropping unverified InitializeWorld forward to CareerController.");
            return;
        }

        // Forward as a raw career message so CareerController can handle it
        RunCyra.Bridge.FlutterBridgeController.TriggerRawMessage(
            WrapAsType(json, "initialize_world"));
    }

    /// <summary>Fallback — handles raw career messages posted to "WorldBridge".</summary>
    public void OnFlutterMessage(string json)
    {
        RunCyra.Bridge.FlutterBridgeController.TriggerRawMessage(json);
    }

    private static string WrapAsType(string originalJson, string type)
    {
        // If json already has a "type" field, return as-is
        if (!string.IsNullOrEmpty(originalJson) && originalJson.Contains("\"type\""))
            return originalJson;
        // Otherwise inject the type
        var trimmed = originalJson.Trim();
        if (trimmed.StartsWith("{") && trimmed.EndsWith("}"))
            return $"{{\"type\":\"{type}\",{trimmed.Substring(1, trimmed.Length - 2)}}}";
        return $"{{\"type\":\"{type}\"}}";
    }
}
