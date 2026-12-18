using System.Collections;
using System.Collections.Generic;
using RunCyra;
using TMPro;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.UI;

public class MainMapSceneController : MonoBehaviour
{
    public static MainMapSceneController Instance { get; private set; }

    [Header("Scene Names")]
    public string stadiumSceneName = "StadiumScene";
    public string labOverlayName = "LabOverlay";
    public string shopOverlayName = "ShopOverlay";
    public string museumOverlayName = "MuseumOverlay";

    [Header("World Root")]
    public Transform worldRoot;
    public Camera worldCamera;

    private WorldGameState _state;
    private string _activeOverlayScene;
    private bool _loadingScene;
    private TMP_Text _zoneHintText;
    private TMP_Text _careerText;
    private TMP_Text _tutorialText;
    private TMP_Text _zoneDetailText;
    private Vector3 _cameraTargetPosition;
    private Quaternion _cameraTargetRotation;
    private float _cameraTargetFov = 50f;
    private Vector3 _transitionStartPos;
    private Quaternion _transitionStartRot;
    private float _transitionStartFov;
    private float _transitionT = 1.0f;
    private bool _isTransitioning = false;
    private WorldMapCameraController _mapCameraRig;
    private readonly Dictionary<string, Button> _zoneButtons = new();
    private readonly Dictionary<string, Image> _zoneButtonFrames = new();
    private string _selectedZoneId;

    private void Awake()
    {
        Instance = this;
        worldCamera ??= Camera.main;
        worldRoot ??= GameObject.Find("WorldRoot")?.transform;
    }

    private void Start()
    {
        UnityPerformanceBootstrap.Apply();
        _state = WorldGameStateStore.Load();
        EnsureDailyChallenge(_state);
        CareerProgressionService.EnsureSeasonCalendar(_state);
        SponsorContractService.EnsureBestAvailableContract(_state);
        WorldGameStateStore.Save(_state);
        WorldRuntimeEnhancer.EnhanceCampus(worldRoot);
        _selectedZoneId = string.IsNullOrEmpty(_state.selectedZone) ? "stadium" : _state.selectedZone;
        WorldRuntimeEnhancer.SetCampusZoneFocus(worldRoot, _selectedZoneId);
        ApplyAtmosphere();
        ApplyCameraPose();
        BuildCampusHud();
        ShowTutorialIfNeeded();
        NotifyReady();
        StartCoroutine(NotifyReadyAfterFrame());
    }

    private void OnDestroy()
    {
        if (Instance == this)
        {
            Instance = null;
        }
    }

    private void Update()
    {
        UpdateCampusCamera();
    }

    private IEnumerator NotifyReadyAfterFrame()
    {
        yield return null;
        NotifyReady();
    }

    public void ApplyBootstrap(FlutterUnityBridge.WorldBootstrap bootstrap)
    {
        if (bootstrap == null)
        {
            return;
        }

        _state ??= WorldGameStateStore.Load();

        // Capture previous focus event before overwriting (for tutorial trigger below).
        string prevFocusEvN = (_state.focusEvent ?? string.Empty).ToUpperInvariant();
        bool prevIsField = prevFocusEvN == "LJ" || prevFocusEvN == "LONG JUMP" ||
                           prevFocusEvN == "TJ" || prevFocusEvN == "TRIPLE JUMP";

        _state.athleteName = bootstrap.athleteName;
        _state.focusEvent = bootstrap.focusEvent;
        _state.raceStrategy = bootstrap.raceStrategy;
        _state.runnerGender = bootstrap.runnerGender;
        _state.runnerKitKey = bootstrap.runnerKitKey;
        _state.runnerKitColorValue = bootstrap.runnerKitColorValue;
        _state.season = bootstrap.season;
        _state.seasonWeek = bootstrap.seasonWeek;
        _state.energy = bootstrap.energy;
        _state.morale = bootstrap.morale;
        _state.form = bootstrap.form;
        _state.prestige = bootstrap.prestige;
        _state.fans = bootstrap.fans;
        _state.initialAtmosphere = bootstrap.initialAtmosphere;
        CareerProgressionService.EnsureSeasonCalendar(_state);
        SponsorContractService.EnsureBestAvailableContract(_state);
        WorldGameStateStore.Save(_state);

        // If player just switched their focus event to a field event for the first time,
        // trigger the field event tutorial overlay.
        string newFocusEvN = (_state.focusEvent ?? string.Empty).ToUpperInvariant();
        bool newIsField = newFocusEvN == "LJ" || newFocusEvN == "LONG JUMP" ||
                          newFocusEvN == "TJ" || newFocusEvN == "TRIPLE JUMP";
        if (newIsField && !prevIsField && !RunCyra.Core.TutorialSequenceService.IsFieldTutorialComplete)
        {
            bool isTJ = newFocusEvN == "TJ" || newFocusEvN == "TRIPLE JUMP";
            RunCyra.Core.TutorialSequenceService.Instance?.TryStartFieldEventTutorial(isTJ);
        }

        ApplyAtmosphere();
    }

    public void OnZoneSelected(string zoneId)
    {
        _state ??= WorldGameStateStore.Load();
        _state.selectedZone = zoneId;
        _selectedZoneId = zoneId;
        WorldGameStateStore.Save(_state);

        var bridge = FindAnyObjectByType<FlutterUnityBridge>();
        if (bridge != null)
        {
            bridge.SelectZone(zoneId);
        }

        if (_zoneHintText != null)
        {
            _zoneHintText.text = $"Selected {FormatZone(zoneId)}";
        }
        if (_zoneDetailText != null)
        {
            _zoneDetailText.text = BuildZoneHeroText(zoneId, _state);
        }
        UpdateCameraTargetForZone(zoneId, false);
        UpdateZoneVisualSelection();
        WorldRuntimeEnhancer.SetCampusZoneFocus(worldRoot, zoneId);
        UpdateCareerHud();
    }

    public void OpenZone(string zoneId)
    {
        _state ??= WorldGameStateStore.Load();
        _state.selectedZone = zoneId;
        WorldGameStateStore.Save(_state);

        if (zoneId == "stadium")
        {
            LoadStadium();
            return;
        }

        LoadOverlay(zoneId);
    }

    public void OnCloseRequested()
    {
        Application.Quit();
    }

    public void OnBootstrapJson(string json)
    {
        if (!FlutterUnityBridge.VerifyBootstrapPayload(json, out var bootstrap))
        {
            GameLog.Error("[MainMapSceneController] Rejecting unverified OnBootstrapJson payload.");
            return;
        }

        ApplyBootstrap(bootstrap);
    }

    private void ApplyCameraPose()
    {
        if (worldCamera == null)
        {
            return;
        }

        _mapCameraRig = worldCamera.GetComponent<WorldMapCameraController>();
        if (_mapCameraRig != null)
        {
            _mapCameraRig.target ??= GameObject.Find("MapFocus")?.transform ?? worldRoot;
            _mapCameraRig.distance = 34f;
            _mapCameraRig.minDistance = 24f;
            _mapCameraRig.maxDistance = 52f;
            _mapCameraRig.yaw = 8f;
            _mapCameraRig.pitch = 30f;
            _mapCameraRig.enableIdleOrbit = false;
            _mapCameraRig.enabled = false;
        }

        worldCamera.transform.position = new Vector3(24f, 28f, -40f);
        worldCamera.transform.rotation = Quaternion.Euler(30f, -28f, 0f);
        worldCamera.fieldOfView = 44f;
    }

    private void ApplyAtmosphere()
    {
        if (_state == null)
        {
            return;
        }

        RenderSettings.fog = true;
        RenderSettings.fogMode = FogMode.ExponentialSquared;
        RenderSettings.fogDensity = 0.008f;

        switch (_state.initialAtmosphere)
        {
            case "night":
                RenderSettings.ambientLight = new Color(0.16f, 0.20f, 0.30f);
                RenderSettings.fogColor = new Color(0.05f, 0.08f, 0.16f);
                break;
            case "dawn":
                RenderSettings.ambientLight = new Color(0.54f, 0.45f, 0.42f);
                RenderSettings.fogColor = new Color(0.82f, 0.64f, 0.52f);
                break;
            case "dusk":
                RenderSettings.ambientLight = new Color(0.44f, 0.39f, 0.50f);
                RenderSettings.fogColor = new Color(0.60f, 0.48f, 0.58f);
                break;
            default:
                RenderSettings.ambientLight = new Color(0.62f, 0.66f, 0.70f);
                RenderSettings.fogColor = new Color(0.72f, 0.80f, 0.90f);
                break;
        }
    }

    private void NotifyReady()
    {
        var bridge = FindAnyObjectByType<FlutterUnityBridge>();
        if (bridge != null)
        {
            bridge.SendToFlutterRaw("{\"type\":\"world_ready\",\"scene\":\"MainMapScene\"}");
        }
    }

    private void LoadStadium()
    {
        if (_loadingScene)
        {
            return;
        }

        WorldSelectionBubble.Instance?.Hide();
        StartCoroutine(LoadSceneSingleAsync(stadiumSceneName));
    }

    private IEnumerator LoadSceneSingleAsync(string sceneName)
    {
        _loadingScene = true;
        var bridge = FindAnyObjectByType<FlutterUnityBridge>();
        bridge?.SendToFlutterRaw(RunCyra.Core.MiniJSONHelper.Serialize(
            new Dictionary<string, object>
            {
                ["type"] = "scene_loading",
                ["scene"] = sceneName ?? string.Empty
            }));

        var operation = SceneManager.LoadSceneAsync(sceneName, LoadSceneMode.Single);
        if (operation != null)
        {
            while (!operation.isDone)
            {
                yield return null;
            }
        }

        _loadingScene = false;
    }

    private void LoadOverlay(string zoneId)
    {
        var sceneName = zoneId switch
        {
            "lab" => labOverlayName,
            "shop" => shopOverlayName,
            "museum" => museumOverlayName,
            "gym" => labOverlayName,
            "recovery" => labOverlayName,
            "coach" => labOverlayName,
            "nutrition" => labOverlayName,
            "travel" => labOverlayName,
            "media" => labOverlayName,
            _ => labOverlayName,
        };

        if (!string.IsNullOrEmpty(_activeOverlayScene) && _activeOverlayScene != sceneName && SceneManager.GetSceneByName(_activeOverlayScene).isLoaded)
        {
            SceneManager.UnloadSceneAsync(_activeOverlayScene);
        }

        if (SceneManager.GetSceneByName(sceneName).isLoaded)
        {
            _activeOverlayScene = sceneName;
            return;
        }

        WorldSelectionBubble.Instance?.Hide();
        _activeOverlayScene = sceneName;
        StartCoroutine(LoadOverlayRoutine(zoneId, sceneName));
    }

    private IEnumerator LoadOverlayRoutine(string zoneId, string sceneName)
    {
        var operation = SceneManager.LoadSceneAsync(sceneName, LoadSceneMode.Additive);
        if (operation != null)
        {
            while (!operation.isDone)
            {
                yield return null;
            }
        }

        yield return null;
        var scene = SceneManager.GetSceneByName(sceneName);
        if (!scene.isLoaded)
        {
            yield break;
        }

        var roots = scene.GetRootGameObjects();
        for (var i = 0; i < roots.Length; i++)
        {
            var overlay = roots[i].GetComponentInChildren<WorldOverlayController>(true);
            if (overlay != null)
            {
                var config = GetZoneOverlayConfig(zoneId);
                overlay.Configure(zoneId, config.title, config.body);
                break;
            }
        }
    }

    private void BuildCampusHud()
    {
        WorldRuntimeEnhancer.EnsureEventSystem();

        var existingHud = GameObject.Find("CampusCommandHud");
        if (existingHud != null)
        {
            Destroy(existingHud);
        }
        _zoneButtons.Clear();
        _zoneButtonFrames.Clear();

        var canvasGo = new GameObject("CampusCommandHud");
        var canvas = canvasGo.AddComponent<Canvas>();
        canvas.renderMode = RenderMode.ScreenSpaceOverlay;
        canvas.sortingOrder = 20;
        var scaler = canvasGo.AddComponent<CanvasScaler>();
        scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
        scaler.referenceResolution = new Vector2(1170f, 2532f);
        scaler.matchWidthOrHeight = 0.62f;
        canvasGo.AddComponent<GraphicRaycaster>();

        var topInfo = CreatePanel(canvasGo.transform, "TopInfoPanel", new Color(0.015f, 0.035f, 0.055f, 0.72f));
        var topInfoRect = topInfo.rectTransform;
        topInfoRect.anchorMin = new Vector2(0.05f, 0.79f);
        topInfoRect.anchorMax = new Vector2(0.95f, 0.93f);
        topInfoRect.offsetMin = Vector2.zero;
        topInfoRect.offsetMax = Vector2.zero;

        var panel = CreatePanel(canvasGo.transform, "ZonePanel", new Color(0.015f, 0.035f, 0.055f, 0.78f));
        var panelRect = panel.rectTransform;
        panelRect.anchorMin = new Vector2(0.05f, 0.04f);
        panelRect.anchorMax = new Vector2(0.95f, 0.145f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        _zoneHintText = CreateText(topInfo.transform, "ZoneHint", "Choose your next stop", 24, TextAnchor.MiddleLeft);
        Stretch(_zoneHintText.rectTransform, 24f, 24f, 12f, 74f);

        _zoneDetailText = CreateText(topInfo.transform, "ZoneDetail", "", 17, TextAnchor.UpperLeft);
        Stretch(_zoneDetailText.rectTransform, 24f, 360f, 52f, 20f);

        _careerText = CreateText(topInfo.transform, "CareerSummary", "", 17, TextAnchor.MiddleRight);
        Stretch(_careerText.rectTransform, 390f, 24f, 12f, 14f);

        var zones = new[]
        {
            ("stadium", "Stadium", new Color(0.90f, 0.24f, 0.20f, 0.96f)),
            ("lab", "Lab", new Color(0.12f, 0.70f, 0.95f, 0.96f)),
            ("shop", "Shop", new Color(0.96f, 0.68f, 0.20f, 0.96f)),
            ("museum", "Museum", new Color(0.36f, 0.78f, 0.52f, 0.96f)),
            ("gym", "Gym", new Color(0.86f, 0.24f, 0.38f, 0.96f)),
            ("recovery", "Recovery", new Color(0.34f, 0.82f, 0.72f, 0.96f)),
            ("coach", "Coach", new Color(0.46f, 0.45f, 0.92f, 0.96f)),
            ("nutrition", "Nutrition", new Color(0.42f, 0.76f, 0.28f, 0.96f)),
            ("travel", "Travel", new Color(0.20f, 0.52f, 0.90f, 0.96f)),
            ("media", "Media", new Color(0.92f, 0.44f, 0.84f, 0.96f)),
        };

        for (var i = 0; i < zones.Length; i++)
        {
            var zone = zones[i];
            var slot = CreatePanel(panel.transform, $"{zone.Item1}_Slot", new Color(zone.Item3.r * 0.34f, zone.Item3.g * 0.34f, zone.Item3.b * 0.34f, 0.46f));
            var slotRect = slot.rectTransform;
            var row = i / 5;
            var col = i % 5;
            var left = 0.02f + col * 0.192f;
            slotRect.anchorMin = new Vector2(left, row == 0 ? 0.52f : 0.10f);
            slotRect.anchorMax = new Vector2(left + 0.17f, row == 0 ? 0.88f : 0.46f);
            slotRect.offsetMin = Vector2.zero;
            slotRect.offsetMax = Vector2.zero;

            var button = CreateButton(slot.transform, $"Open{zone.Item2}", zone.Item2, zone.Item3);
            var rect = button.GetComponent<RectTransform>();
            rect.anchorMin = new Vector2(0.04f, 0.08f);
            rect.anchorMax = new Vector2(0.96f, 0.92f);
            rect.offsetMin = Vector2.zero;
            rect.offsetMax = Vector2.zero;
            var label = button.transform.Find("Label")?.GetComponent<TMP_Text>();
            if (label != null)
            {
                label.fontSize = zone.Item2.Length > 8 ? 15 : 18;
            }
            var zoneId = zone.Item1;
            _zoneButtons[zoneId] = button;
            _zoneButtonFrames[zoneId] = slot;
            button.onClick.AddListener(() =>
            {
                OnZoneSelected(zoneId);
                OpenZone(zoneId);
            });
        }

        var qualityButton = CreateButton(panel.transform, "QualityButton", "Quality", new Color(0.16f, 0.18f, 0.24f, 0.96f));
        var qualityRect = qualityButton.GetComponent<RectTransform>();
        qualityRect.anchorMin = new Vector2(0.82f, 0.54f);
        qualityRect.anchorMax = new Vector2(0.97f, 0.90f);
        qualityRect.offsetMin = Vector2.zero;
        qualityRect.offsetMax = Vector2.zero;
        qualityButton.onClick.AddListener(CycleQualityPreset);

        _tutorialText = CreateText(canvasGo.transform, "TutorialHint", "", 24, TextAnchor.MiddleCenter);
        var tutorialRect = _tutorialText.rectTransform;
        tutorialRect.anchorMin = new Vector2(0.10f, 0.74f);
        tutorialRect.anchorMax = new Vector2(0.90f, 0.81f);
        tutorialRect.offsetMin = Vector2.zero;
        tutorialRect.offsetMax = Vector2.zero;

        UpdateCareerHud();
        UpdateZoneVisualSelection();
        UpdateCameraTargetForZone(_selectedZoneId, true);
    }

    private void CycleQualityPreset()
    {
        _state ??= WorldGameStateStore.Load();
        _state.qualityPreset = (_state.qualityPreset + 1) % 3;
        WorldGameStateStore.Save(_state);
        UnityPerformanceBootstrap.ApplyPreset(_state.qualityPreset);
        if (_zoneHintText != null)
        {
            _zoneHintText.text = $"Quality: {FormatQuality(_state.qualityPreset)}";
        }
        UpdateCareerHud();
    }

    private void ShowTutorialIfNeeded()
    {
        _state ??= WorldGameStateStore.Load();
        if (_state.tutorialSeen || _tutorialText == null)
        {
            return;
        }

        _tutorialText.text = "Welcome to the athletics campus. Choose Stadium for races, Lab for form, Shop for kits, Museum for legacy rewards.";
        _state.tutorialSeen = true;
        WorldGameStateStore.Save(_state);
        StartCoroutine(HideTutorialHint());
    }

    private IEnumerator HideTutorialHint()
    {
        yield return new WaitForSeconds(5f);
        if (_tutorialText != null)
        {
            _tutorialText.text = string.Empty;
        }
    }

    private void UpdateCareerHud()
    {
        if (_careerText == null)
        {
            return;
        }

        _state ??= WorldGameStateStore.Load();
        // Field events (Long Jump / Triple Jump): target is a distance (higher = better), show "> Xm".
        // Track events: target is a time (lower = better), show "< Xs".
        // Middle-distance events format as m:ss.xx; sprint/hurdle events as 00.00s.
        string chalEvN    = (_state.dailyChallengeEvent ?? string.Empty).ToUpperInvariant();
        bool isChalField  = chalEvN == "LJ" || chalEvN == "LONG JUMP" || chalEvN == "TJ" || chalEvN == "TRIPLE JUMP";
        bool isChalMiddle = !isChalField && _state.dailyChallengeTarget >= 60f;
        string chalOp     = isChalField ? ">" : "<";
        string chalTarget;
        if (isChalField)
            chalTarget = $"{_state.dailyChallengeTarget:0.00}m";
        else if (isChalMiddle)
        {
            int cm = Mathf.FloorToInt(_state.dailyChallengeTarget / 60f);
            float cs = _state.dailyChallengeTarget - cm * 60f;
            chalTarget = $"{cm}:{cs:00.00}";
        }
        else
            chalTarget = $"{_state.dailyChallengeTarget:00.00}s";
        _careerText.text =
            $"Week {_state.seasonWeek}  |  {_state.careerPhase}  |  {FormatQuality(_state.qualityPreset)}\n" +
            $"Coins {_state.coins}  Fans {_state.fans}  Prestige {_state.prestige}\n" +
            $"Meet {FormatZoneMeet(_state.activeMeetId)}  |  Daily {_state.dailyChallengeEvent} {chalOp} {chalTarget}";

        if (_zoneDetailText != null)
        {
            _zoneDetailText.text = BuildZoneHeroText(_state.selectedZone, _state);
        }

        _selectedZoneId = string.IsNullOrEmpty(_state.selectedZone) ? _selectedZoneId : _state.selectedZone;
        UpdateZoneVisualSelection();
        WorldRuntimeEnhancer.SetCampusZoneFocus(worldRoot, _selectedZoneId);
    }

    private void UpdateCampusCamera()
    {
        if (worldCamera == null)
        {
            return;
        }

        Vector3 basePos;
        Quaternion baseRot;
        float baseFov;

        if (_isTransitioning)
        {
            _transitionT += Time.deltaTime * 1.5f; // transition speed
            if (_transitionT >= 1f)
            {
                _transitionT = 1f;
                _isTransitioning = false;
            }

            Vector3 p0 = _transitionStartPos;
            Vector3 p2 = _cameraTargetPosition;
            float dist = Vector3.Distance(p0, p2);
            Vector3 p1 = (p0 + p2) * 0.5f + Vector3.up * (dist * 0.4f);

            float u = 1f - _transitionT;
            basePos = u * u * p0 + 2f * u * _transitionT * p1 + _transitionT * _transitionT * p2;

            baseRot = Quaternion.Slerp(_transitionStartRot, _cameraTargetRotation, _transitionT);
            baseFov = Mathf.Lerp(_transitionStartFov, _cameraTargetFov, _transitionT);
        }
        else
        {
            basePos = _cameraTargetPosition;
            baseRot = _cameraTargetRotation;
            baseFov = _cameraTargetFov;
        }

        // Add wind vibration and idle breathing sway
        float noiseX = (Mathf.PerlinNoise(Time.time * 15f, 0f) - 0.5f) * 0.08f;
        float noiseY = (Mathf.PerlinNoise(0f, Time.time * 15f) - 0.5f) * 0.08f;
        float noiseZ = (Mathf.PerlinNoise(Time.time * 10f, Time.time * 10f) - 0.5f) * 0.08f;
        Vector3 windVibration = new Vector3(noiseX, noiseY, noiseZ);

        float swayX = Mathf.Sin(Time.time * 1.2f) * 0.12f;
        float swayY = Mathf.Cos(Time.time * 0.8f) * 0.08f;
        Vector3 breathingSway = new Vector3(swayX, swayY, 0f);

        worldCamera.transform.position = basePos + windVibration + breathingSway;
        worldCamera.transform.rotation = baseRot;
        worldCamera.fieldOfView = baseFov;
    }

    private void UpdateCameraTargetForZone(string zoneId, bool snap)
    {
        if (worldCamera == null)
        {
            return;
        }

        var pose = GetZoneCameraPose(zoneId);
        _cameraTargetPosition = pose.position;
        _cameraTargetRotation = pose.rotation;
        _cameraTargetFov = pose.fov;

        if (snap)
        {
            worldCamera.transform.position = _cameraTargetPosition;
            worldCamera.transform.rotation = _cameraTargetRotation;
            worldCamera.fieldOfView = _cameraTargetFov;
            _transitionT = 1.0f;
            _isTransitioning = false;
        }
        else
        {
            _transitionStartPos = worldCamera.transform.position;
            _transitionStartRot = worldCamera.transform.rotation;
            _transitionStartFov = worldCamera.fieldOfView;
            _transitionT = 0f;
            _isTransitioning = true;
        }
    }

    private (Vector3 position, Quaternion rotation, float fov) GetZoneCameraPose(string zoneId)
    {
        return zoneId switch
        {
            "stadium" => (new Vector3(0f, 17.5f, -25f), Quaternion.Euler(24f, 0f, 0f), 42f),
            "lab" => (new Vector3(-15f, 10.5f, -18f), Quaternion.Euler(20f, 28f, 0f), 39f),
            "shop" => (new Vector3(16.5f, 10f, -18f), Quaternion.Euler(20f, -28f, 0f), 39f),
            "museum" => (new Vector3(-22f, 9f, 8f), Quaternion.Euler(18f, 44f, 0f), 38f),
            "gym" => (new Vector3(-17f, 9.5f, -28f), Quaternion.Euler(20f, 30f, 0f), 39f),
            "recovery" => (new Vector3(18f, 8.8f, -27f), Quaternion.Euler(18f, -30f, 0f), 37f),
            "coach" => (new Vector3(-18.5f, 8.8f, -15f), Quaternion.Euler(18f, 38f, 0f), 37f),
            "nutrition" => (new Vector3(15f, 8.5f, -14f), Quaternion.Euler(18f, -38f, 0f), 37f),
            "travel" => (new Vector3(0f, 9.8f, -5f), Quaternion.Euler(20f, 0f, 0f), 40f),
            "media" => (new Vector3(-9f, 8.6f, -0.5f), Quaternion.Euler(16f, 20f, 0f), 37f),
            _ => (new Vector3(0f, 18f, -28f), Quaternion.Euler(26f, 0f, 0f), 42f),
        };
    }

    private static string BuildZoneHeroText(string zoneId, WorldGameState state)
    {
        state ??= new WorldGameState();
        return zoneId switch
        {
            "stadium" => $"Race day focus  |  {_statefulEvent(state)}  |  Lane form {_statefulMood(state)}",
            "lab" => $"Biomechanics and split analytics  |  Form {state.form}/100  |  Coach cue {FallbackZone(state.lastCoachTip, "Run a scan to unlock the next detail.")}",
            "shop" => $"Appearance and sponsor identity  |  Kit {state.runnerKitKey}  |  Contract {FallbackZone(state.currentContractId, "academy path")}",
            "museum" => $"Legacy wall and ceremony hall  |  Medals {state.goldMedals + state.silverMedals + state.bronzeMedals}  |  Records {state.personalRecords.Count}",
            "gym" => $"Explosive power development  |  Speed Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed)}/100  |  Strength Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength)}/100",
            "recovery" => $"Energy reset and injury control  |  Energy {state.energy}/100  |  Status {state.injuryStatus}",
            "coach" => $"Season plan and championship pacing  |  Mental Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.MentalFocus)}/100  |  Load {state.trainingLoad}/100",
            "nutrition" => $"Fueling and race-day readiness  |  Endurance Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance)}/100  |  Weather {state.currentWeather}",
            "travel" => $"Meeting calendar and invitation ladder  |  National #{state.nationalRank}  |  World #{state.worldRank}",
            "media" => $"Fans, prestige and sponsor reach  |  Fans {state.fans}  |  Prestige {state.prestige}",
            _ => $"Campus command hub  |  Week {state.seasonWeek}  |  Next meet {FormatZoneMeet(state.activeMeetId)}",
        };
    }

    private void UpdateZoneVisualSelection()
    {
        foreach (var pair in _zoneButtons)
        {
            var isSelected = string.Equals(pair.Key, _selectedZoneId, System.StringComparison.OrdinalIgnoreCase);
            var buttonImage = pair.Value != null ? pair.Value.GetComponent<Image>() : null;
            if (buttonImage != null)
            {
                var baseColor = buttonImage.color;
                buttonImage.color = isSelected
                    ? new Color(Mathf.Clamp01(baseColor.r + 0.08f), Mathf.Clamp01(baseColor.g + 0.08f), Mathf.Clamp01(baseColor.b + 0.08f), 1f)
                    : new Color(baseColor.r * 0.92f, baseColor.g * 0.92f, baseColor.b * 0.92f, 0.96f);
            }

            if (_zoneButtonFrames.TryGetValue(pair.Key, out var frame) && frame != null)
            {
                frame.color = isSelected
                    ? new Color(0.96f, 0.72f, 0.22f, 0.32f)
                    : new Color(0.05f, 0.10f, 0.16f, 0.26f);
            }

            if (pair.Value != null)
            {
                pair.Value.transform.localScale = isSelected ? Vector3.one * 1.03f : Vector3.one;
            }
        }

        if (_zoneHintText != null)
        {
            _zoneHintText.text = $"Campus focus  |  {FormatZone(_selectedZoneId)}";
        }
    }

    private static string _statefulEvent(WorldGameState state)
    {
        return string.IsNullOrEmpty(state.focusEvent) ? "100m" : state.focusEvent;
    }

    private static string _statefulMood(WorldGameState state)
    {
        return state.form >= 75 ? "sharp" : state.form >= 55 ? "building" : "work needed";
    }

    private static string FallbackZone(string value, string fallback)
    {
        return string.IsNullOrEmpty(value) ? fallback : value.Replace('_', ' ');
    }

    private static string FormatZoneMeet(string meetId)
    {
        return string.IsNullOrEmpty(meetId) ? "Local opener" : meetId.Replace('_', ' ');
    }

    private static string FormatQuality(int preset)
    {
        return preset switch
        {
            0 => "Battery",
            2 => "High",
            _ => "Balanced",
        };
    }

    private static void EnsureDailyChallenge(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        // Pool is discipline-aware so all athlete types get relevant daily challenges.
        // Field challenges use a distance target (higher = better); track challenges use time (lower = better).
        // Gender-aware hurdle event: women run 100m hurdles, men run 110m hurdles.
        bool isFemalePlayer = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        string hurdleChallenge = isFemalePlayer ? "100m Hurdles" : "110m Hurdles";
        string focEvN = (state.focusEvent ?? string.Empty).ToUpperInvariant();
        bool focusIsField  = focEvN == "LJ" || focEvN == "LONG JUMP" ||
                             focEvN == "TJ" || focEvN == "TRIPLE JUMP";
        bool focusIsMiddle = focEvN == "800M" || focEvN == "1500M";

        string[] events;
        int index;
        if (focusIsField)
        {
            // Field athletes: mostly their own event, with cross-training sprints occasionally.
            events = new[] { focEvN == "TJ" || focEvN == "TRIPLE JUMP" ? "TJ" : "LJ",
                             focEvN == "TJ" || focEvN == "TRIPLE JUMP" ? "TJ" : "LJ",
                             "200m", "400m" };
            index  = Mathf.Abs((state.season * 17 + state.seasonWeek * 7) % events.Length);
            // Bias toward field event every other week
            if (state.seasonWeek % 2 == 0 && index >= 2) index = 0;
        }
        else if (focusIsMiddle)
        {
            // Middle-distance athletes: 400m gateway + their own distances. 800m weighted 2×.
            events = new[] { "400m", "800m", "1500m", "800m" };
            index  = Mathf.Abs((state.season * 17 + state.seasonWeek * 7) % events.Length);
        }
        else
        {
            // Sprint / hurdle athletes: default sprint+hurdle pool including LJ/TJ cross-training.
            events = new[] { "60m", "100m", "200m", "400m", hurdleChallenge, "LJ", "TJ" };
            index  = Mathf.Abs((state.season * 17 + state.seasonWeek * 7) % events.Length);
        }

        var expectedEvent = events[index];
        if (string.Equals(state.dailyChallengeEvent, expectedEvent, System.StringComparison.OrdinalIgnoreCase)
            && state.dailyChallengeTarget > 0f)
        {
            return;
        }

        state.dailyChallengeEvent = expectedEvent;
        // All targets gender-differentiated at ~112–113 % of WR (accessible local-level standard).
        state.dailyChallengeTarget = expectedEvent switch
        {
            // Men 100m WR 9.58s → 10.75s. Women 100m WR 10.49s → 11.75s.
            "100m"             => isFemalePlayer ? 11.75f : 10.75f,
            // Men 60m WR 6.34s → 7.35s. Women 60m WR 6.92s → 7.75s.
            "60m"              => isFemalePlayer ?  7.75f :  7.35f,
            // Men 200m WR 19.19s → 21.80s. Women 200m WR 21.34s → 23.90s.
            "200m"             => isFemalePlayer ? 23.90f : 21.80f,
            // Men 400m WR 43.03s → 49.80s. Women 400m WR 47.60s → 53.30s.
            "400m"             => isFemalePlayer ? 53.30f : 49.80f,
            // Middle distance: ~113 % of WR.
            // Men 800m WR 1:40.91 (100.91s) → 114s. Women 800m WR 1:53.28 (113.28s) → 128s.
            "800m"             => isFemalePlayer ? 128.0f : 114.0f,
            // Men 1500m WR 3:26 (206s) → 234s. Women 1500m WR 3:50 (230s) → 260s.
            "1500m"            => isFemalePlayer ? 260.0f : 234.0f,
            "110m Hurdles"     => 14.20f,
            "100m Hurdles"     => isFemalePlayer ? 13.30f : 14.20f,  // women: 13.30s; men same as 110H
            // Field event targets are gender-differentiated to keep challenge difficulty equivalent.
            // Men  LJ WR 8.95m: target 6.80m ≈ 76 % of WR.  Women LJ WR 7.52m: target 5.50m ≈ 73 %.
            // Men  TJ WR 18.29m: target 14.50m ≈ 79 %.       Women TJ WR 15.67m: target 11.50m ≈ 73 %.
            "LJ"               => isFemalePlayer ? 5.50f : 6.80f,
            "TJ"               => isFemalePlayer ? 11.50f : 14.50f,
            _                  => isFemalePlayer ? 11.75f : 10.75f,  // 100m fallback
        };
        state.dailyChallengeCompleted = false;
        WorldGameStateStore.Save(state);
    }

    private static string FormatZone(string zoneId)
    {
        return zoneId switch
        {
            "stadium" => "Stadium",
            "lab" => "Lab",
            "shop" => "Shop",
            "museum" => "Museum",
            "gym" => "Gym",
            "recovery" => "Recovery Center",
            "coach" => "Coach Office",
            "nutrition" => "Nutrition Center",
            "travel" => "Travel Office",
            "media" => "Media Center",
            _ => zoneId,
        };
    }

    private static (string title, string body) GetZoneOverlayConfig(string zoneId)
    {
        return zoneId switch
        {
            "gym" => ("Performance Gym", "Build start power, max velocity strength and resilience."),
            "recovery" => ("Recovery Center", "Manage energy, tissue readiness and injury risk before the next meet."),
            "coach" => ("Coach Office", "Review the season plan, tactical cue and championship targets."),
            "nutrition" => ("Nutrition Center", "Tune race-day fueling for energy, recovery and heat/rain resilience."),
            "travel" => ("Travel Office", "Choose the next meet path and unlock bigger invitations."),
            "media" => ("Media Center", "Grow fans, prestige and sponsor value through appearances."),
            "shop" => ("Runner Shop", "Unlock and equip performance gear, sponsor kits and cosmetics."),
            "museum" => ("Records Museum", "Review trophies, records, milestones and legacy rewards."),
            _ => ("Upgrade Laboratory", "Tune technique, split analytics and athletic performance."),
        };
    }

    private static Image CreatePanel(Transform parent, string name, Color color)
    {
        return RuntimeUiFactory.CreatePanel(parent, name, color);
    }

    private static Button CreateButton(Transform parent, string name, string label, Color color)
    {
        return RuntimeUiFactory.CreateButton(parent, name, label, color, 24);
    }

    private static TextMeshProUGUI CreateText(Transform parent, string name, string value, int fontSize, TextAnchor alignment)
    {
        return RuntimeUiFactory.CreateText(parent, name, value, fontSize, alignment);
    }

    private static void Stretch(RectTransform rect, float left, float right, float top, float bottom)
    {
        RuntimeUiFactory.Stretch(rect, left, right, top, bottom);
    }
}
