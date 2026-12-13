using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.SceneManagement;

public sealed class MobilePerformanceGovernor : MonoBehaviour
{
    // Realism doctrine: active racing targets a strict 60 fps baseline (with the
    // physics step locked to the same 60 Hz); idle/battery states throttle below it.
    private const int ActiveMobileFrameRate = 60;
    private const int IdleMobileFrameRate = 20;
    private const int LowBatteryMobileFrameRate = 24;
    private const int BackgroundMobileFrameRate = 12;

    // URP render-scale targets. Dropping resolution is the single biggest GPU saving on mobile,
    // far cheaper than cutting frame rate. Full res when actively racing, gently reduced when the
    // UI is idle, and a firmer cut on a draining low battery.
    private const float ActiveRenderScale = 1.0f;
    private const float IdleRenderScale = 0.85f;
    private const float LowBatteryRenderScale = 0.7f;

    private static MobilePerformanceGovernor _instance;

    private bool _hasFocus = true;
    private bool _highActivityMode;
    private float _lastInteractionTime;
    private float _nextBudgetRefreshTime;
#if UNITY_IOS || UNITY_ANDROID
    private int _lastAppliedFrameRate = -1;
    private float _lastAppliedRenderScale = -1f;
#endif

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    private static void Install()
    {
        if (_instance != null)
        {
            return;
        }

        var governor = new GameObject("MobilePerformanceGovernor");
        DontDestroyOnLoad(governor);
        _instance = governor.AddComponent<MobilePerformanceGovernor>();
    }

    private void Awake()
    {
        if (_instance != null && _instance != this)
        {
            Destroy(gameObject);
            return;
        }

        _instance = this;
        DontDestroyOnLoad(gameObject);
        SceneManager.sceneLoaded += OnSceneLoaded;
        _lastInteractionTime = Time.unscaledTime;
        ApplyBudgetForCurrentState();
    }

    public static void NotifyUserInteraction()
    {
        if (_instance == null)
        {
            return;
        }

        _instance._lastInteractionTime = Time.unscaledTime;
        _instance.ApplyBudgetForCurrentState();
    }

    public static void SetHighActivityMode(bool enabled)
    {
        if (_instance == null)
        {
            // Editor tooling and EditMode tests run without the scene singleton —
            // the frame-pacing contract (60 fps active / 20 idle, 60 Hz physics)
            // still holds statically; render-scale and battery handling need the
            // instance and stay mobile-only.
            ApplyFramePacing(enabled ? ActiveMobileFrameRate : IdleMobileFrameRate);
            return;
        }

        _instance._highActivityMode = enabled;
        _instance.ApplyBudgetForCurrentState();
    }

    private static void ApplyFramePacing(int targetFrameRate)
    {
        Application.targetFrameRate = targetFrameRate;
        Time.fixedDeltaTime = 1f / ActiveMobileFrameRate;
    }

    private void Update()
    {
        if (Time.unscaledTime < _nextBudgetRefreshTime)
        {
            return;
        }

        _nextBudgetRefreshTime = Time.unscaledTime + 0.5f;
        ApplyBudgetForCurrentState();
    }

    private void OnDestroy()
    {
        if (_instance == this)
        {
            SceneManager.sceneLoaded -= OnSceneLoaded;
            _instance = null;
        }
    }

    private void OnApplicationPause(bool isPaused)
    {
        _hasFocus = !isPaused;
        ApplyBudgetForCurrentState();
    }

    private void OnApplicationFocus(bool hasFocus)
    {
        _hasFocus = hasFocus;
        if (hasFocus)
        {
            _lastInteractionTime = Time.unscaledTime;
        }
        ApplyBudgetForCurrentState();
    }

    private void OnSceneLoaded(Scene scene, LoadSceneMode mode)
    {
        _highActivityMode = false;
        _lastInteractionTime = Time.unscaledTime;
        ApplyBudgetForCurrentState();
    }

    private void ApplyBudgetForCurrentState()
    {
#if UNITY_IOS || UNITY_ANDROID
        var targetFrameRate = BackgroundMobileFrameRate;
        var renderScale = IdleRenderScale;
        if (_hasFocus)
        {
            var isRecentlyInteractive = Time.unscaledTime - _lastInteractionTime < 4f;
            var active = _highActivityMode || isRecentlyInteractive;
            targetFrameRate = active ? ActiveMobileFrameRate : IdleMobileFrameRate;
            renderScale = active ? ActiveRenderScale : IdleRenderScale;

            if (IsLowBattery())
            {
                targetFrameRate = Mathf.Min(targetFrameRate, LowBatteryMobileFrameRate);
                renderScale = Mathf.Min(renderScale, LowBatteryRenderScale);
            }
        }

        ApplyMobileBudget(targetFrameRate);
        ApplyRenderScale(renderScale);
#endif
    }

    private void ApplyRenderScale(float renderScale)
    {
#if UNITY_IOS || UNITY_ANDROID
        if (Mathf.Approximately(_lastAppliedRenderScale, renderScale))
        {
            return;
        }

        // Mutating the active URP asset's renderScale takes effect on the next frame. Guard
        // against non-URP pipelines so this is a no-op rather than a crash if the asset changes.
        if ((QualitySettings.renderPipeline ?? GraphicsSettings.defaultRenderPipeline)
            is UniversalRenderPipelineAsset urp)
        {
            urp.renderScale = renderScale;
            _lastAppliedRenderScale = renderScale;
        }
#endif
    }

    private void ApplyMobileBudget(int targetFrameRate)
    {
#if UNITY_IOS || UNITY_ANDROID
        if (_lastAppliedFrameRate == targetFrameRate)
        {
            return;
        }

        QualitySettings.vSyncCount = 0;
        // Rendering quality belongs to the selected URP/Quality profile.  This
        // governor only owns timing and resolution: overwriting these globals on
        // every frame budget update silently removed contact shadows and AA from
        // every mobile race, regardless of the player's High/Balanced choice.

        Time.fixedDeltaTime = 1f / ActiveMobileFrameRate;
        Application.runInBackground = false;
        Application.targetFrameRate = targetFrameRate;
        Screen.sleepTimeout = SleepTimeout.SystemSetting;
        _lastAppliedFrameRate = targetFrameRate;
#endif
    }

    private static bool IsLowBattery()
    {
        return SystemInfo.batteryStatus == BatteryStatus.Discharging &&
               SystemInfo.batteryLevel >= 0f &&
               SystemInfo.batteryLevel <= 0.25f;
    }
}
