using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;

public partial class StadiumRaceController
{
    [Header("Stadium Photo Mode State")]
    private Button _hudPhotoButton;
    private GameObject _photoModeOverlayRoot;
    private TMP_Text _photoModeControlsHelpText;
    private TMP_Text _photoModeStatusFeedbackText;
    private Image _photoFilterTintOverlay;
    private Button _photoShutterButton;
    private Button _photoCloseButton;

    /// <summary>
    /// Initializes and builds the Photo Mode trigger button in the main race HUD canvas.
    /// </summary>
    private void BuildPhotoModeUI(Transform parent)
    {
        // 1. Add HUD trigger button (floating camera button near Pause)
        var photoBtn = CreateButton(parent, "PhotoModeTriggerButton", "📷 Foto", new Color(0.10f, 0.14f, 0.20f, 0.90f));
        var photoRect = photoBtn.GetComponent<RectTransform>();
        photoRect.anchorMin = new Vector2(0.87f, 0.67f);
        photoRect.anchorMax = new Vector2(0.96f, 0.73f);
        photoRect.offsetMin = Vector2.zero;
        photoRect.offsetMax = Vector2.zero;
        photoBtn.onClick.AddListener(TogglePhotoMode);
        _hudPhotoButton = photoBtn;

        // 2. Build full-screen Photo Mode UI Overlay
        BuildPhotoModeOverlay(parent);
    }

    /// <summary>
    /// Builds the rich glassmorphic controls and filter selection bar for Photo Mode.
    /// </summary>
    private void BuildPhotoModeOverlay(Transform parent)
    {
        var overlayGo = new GameObject("PhotoModeOverlayRoot");
        overlayGo.transform.SetParent(parent, false);
        var overlayRect = overlayGo.AddComponent<RectTransform>();
        overlayRect.anchorMin = Vector2.zero;
        overlayRect.anchorMax = Vector2.one;
        overlayRect.offsetMin = Vector2.zero;
        overlayRect.offsetMax = Vector2.zero;

        // Viewport Filter Tint Image (renders subtle live color grade over the screen)
        var tintGo = new GameObject("FilterTintOverlay");
        tintGo.transform.SetParent(overlayGo.transform, false);
        var tintRect = tintGo.AddComponent<RectTransform>();
        tintRect.anchorMin = Vector2.zero;
        tintRect.anchorMax = Vector2.one;
        tintRect.offsetMin = Vector2.zero;
        tintRect.offsetMax = Vector2.zero;
        _photoFilterTintOverlay = tintGo.AddComponent<Image>();
        _photoFilterTintOverlay.color = Color.clear;
        _photoFilterTintOverlay.raycastTarget = false;

        // Top Bar: Title & Exit
        var topBar = CreatePanel(overlayGo.transform, "PhotoTopBar", new Color(0.04f, 0.06f, 0.09f, 0.85f));
        var topRect = topBar.GetComponent<RectTransform>();
        topRect.anchorMin = new Vector2(0.03f, 0.88f);
        topRect.anchorMax = new Vector2(0.97f, 0.97f);
        topRect.offsetMin = Vector2.zero;
        topRect.offsetMax = Vector2.zero;

        var titleText = CreateText(topBar.transform, "PhotoTitle", "📸 CYBER-ATHLETICS FOTOREŽIM", 20, TextAnchor.MiddleLeft);
        titleText.color = new Color(0.96f, 0.82f, 0.22f);
        titleText.fontStyle = FontStyles.Bold;
        var titleRect = titleText.GetComponent<RectTransform>();
        titleRect.anchorMin = new Vector2(0.02f, 0.1f);
        titleRect.anchorMax = new Vector2(0.60f, 0.9f);
        titleRect.offsetMin = Vector2.zero;
        titleRect.offsetMax = Vector2.zero;

        var closeBtn = CreateButton(topBar.transform, "PhotoCloseBtn", "✖ Zpět do závodu", new Color(0.20f, 0.24f, 0.30f, 0.90f));
        var closeRect = closeBtn.GetComponent<RectTransform>();
        closeRect.anchorMin = new Vector2(0.78f, 0.15f);
        closeRect.anchorMax = new Vector2(0.98f, 0.85f);
        closeRect.offsetMin = Vector2.zero;
        closeRect.offsetMax = Vector2.zero;
        closeBtn.onClick.AddListener(ClosePhotoMode);
        _photoCloseButton = closeBtn;

        // Bottom Controls Toolbar
        var bottomBar = CreatePanel(overlayGo.transform, "PhotoBottomBar", new Color(0.04f, 0.06f, 0.09f, 0.88f));
        var bottomRect = bottomBar.GetComponent<RectTransform>();
        bottomRect.anchorMin = new Vector2(0.03f, 0.03f);
        bottomRect.anchorMax = new Vector2(0.97f, 0.20f);
        bottomRect.offsetMin = Vector2.zero;
        bottomRect.offsetMax = Vector2.zero;

        // Controls Help line
        _photoModeControlsHelpText = CreateText(
            bottomBar.transform,
            "ControlsHelpText",
            "🖱️ Levé tlačítko: Rotace (Orbit)  |  Kolečko / Q-E: Zoom  |  Pravé tlačítko / Shift: Pan  |  F: Změna filtru  |  Mezerník: Vyfotit",
            13,
            TextAnchor.MiddleCenter
        );
        _photoModeControlsHelpText.color = new Color(0.78f, 0.85f, 0.94f);
        var helpRect = _photoModeControlsHelpText.GetComponent<RectTransform>();
        helpRect.anchorMin = new Vector2(0.02f, 0.70f);
        helpRect.anchorMax = new Vector2(0.98f, 0.96f);
        helpRect.offsetMin = Vector2.zero;
        helpRect.offsetMax = Vector2.zero;

        // Filter Pills Row
        float btnStartX = 0.02f;
        float btnW = 0.11f;
        var filters = new[]
        {
            ("NORMÁLNÍ", PhotoFilterType.Natural),
            ("CYBER WARM", PhotoFilterType.CyberWarm),
            ("CYBER FROST", PhotoFilterType.CyberFrost),
            ("MONOCHROME", PhotoFilterType.MonochromeNoir),
            ("OBSIDIAN GOLD", PhotoFilterType.ObsidianGold)
        };

        for (int i = 0; i < filters.Length; i++)
        {
            var (label, fType) = filters[i];
            var fBtn = CreateButton(bottomBar.transform, $"FilterBtn_{fType}", label, new Color(0.12f, 0.16f, 0.24f, 0.90f));
            var fRect = fBtn.GetComponent<RectTransform>();
            fRect.anchorMin = new Vector2(btnStartX + i * (btnW + 0.01f), 0.15f);
            fRect.anchorMax = new Vector2(btnStartX + (i + 1) * btnW + i * 0.01f, 0.62f);
            fRect.offsetMin = Vector2.zero;
            fRect.offsetMax = Vector2.zero;

            fBtn.onClick.AddListener(() =>
            {
                PhotoModeController.Instance?.SetFilter(fType);
                UpdateFilterPreviewUI();
            });
        }

        // Template / Aspect Ratio Pills (Square, Story, Banner)
        float tmplStartX = 0.62f;
        float tmplW = 0.07f;
        var templates = new[]
        {
            ("1:1", SocialShareTemplate.Square1x1),
            ("9:16", SocialShareTemplate.Story9x16),
            ("16:9", SocialShareTemplate.Banner16x9)
        };
        for (int i = 0; i < templates.Length; i++)
        {
            var (tLabel, tType) = templates[i];
            var tBtn = CreateButton(bottomBar.transform, $"TmplBtn_{tType}", tLabel, new Color(0.16f, 0.20f, 0.28f, 0.90f));
            var tRect = tBtn.GetComponent<RectTransform>();
            tRect.anchorMin = new Vector2(tmplStartX + i * (tmplW + 0.01f), 0.15f);
            tRect.anchorMax = new Vector2(tmplStartX + (i + 1) * tmplW + i * 0.01f, 0.62f);
            tRect.offsetMin = Vector2.zero;
            tRect.offsetMax = Vector2.zero;
            tBtn.onClick.AddListener(() =>
            {
                PhotoModeController.Instance?.SetTemplate(tType);
                SetStatus($"Zvolen formát: {tLabel}");
            });
        }

        // Shutter / Snap Button
        var shutterBtn = CreateButton(bottomBar.transform, "PhotoShutterBtn", "📸 VYFOTIT A SDÍLET", new Color(0.96f, 0.78f, 0.12f, 0.95f));
        var shutterRect = shutterBtn.GetComponent<RectTransform>();
        shutterRect.anchorMin = new Vector2(0.86f, 0.12f);
        shutterRect.anchorMax = new Vector2(0.98f, 0.65f);
        shutterRect.offsetMin = Vector2.zero;
        shutterRect.offsetMax = Vector2.zero;
        shutterBtn.onClick.AddListener(TriggerPhotoCapture);
        _photoShutterButton = shutterBtn;

        // Feedback Text Label
        _photoModeStatusFeedbackText = CreateText(overlayGo.transform, "PhotoStatusFeedback", "", 15, TextAnchor.MiddleCenter);
        _photoModeStatusFeedbackText.color = Color.white;
        var feedbackRect = _photoModeStatusFeedbackText.GetComponent<RectTransform>();
        feedbackRect.anchorMin = new Vector2(0.10f, 0.21f);
        feedbackRect.anchorMax = new Vector2(0.90f, 0.26f);
        feedbackRect.offsetMin = Vector2.zero;
        feedbackRect.offsetMax = Vector2.zero;

        _photoModeOverlayRoot = overlayGo;
        _photoModeOverlayRoot.SetActive(false);
    }

    /// <summary>
    /// Opens or closes the Photo Mode.
    /// </summary>
    public void TogglePhotoMode()
    {
        if (PhotoModeController.Instance != null && PhotoModeController.Instance.IsActive)
        {
            ClosePhotoMode();
        }
        else
        {
            OpenPhotoMode();
        }
    }

    /// <summary>
    /// Enters Photo Mode: freezes physics & time, hides HUDs, enables orbit camera.
    /// </summary>
    public void OpenPhotoMode()
    {
        if (PhotoModeController.Instance == null)
        {
            var go = new GameObject("PhotoModeController");
            go.AddComponent<PhotoModeController>();
        }

        // Collect HUD elements to hide
        var uisToHide = new List<GameObject>();
        if (_broadcastHudLayout.rootPanel != null) uisToHide.Add(_broadcastHudLayout.rootPanel.gameObject);
        if (_ghostPanel != null) uisToHide.Add(_ghostPanel);
        if (_replayControlBar != null) uisToHide.Add(_replayControlBar);
        if (_replaysManagerPanel != null) uisToHide.Add(_replaysManagerPanel);
        if (_hudPhotoButton != null) uisToHide.Add(_hudPhotoButton.gameObject);
        if (_pauseButton != null) uisToHide.Add(_pauseButton.gameObject);
        if (_backButton != null) uisToHide.Add(_backButton.gameObject);
        if (BroadcastOverlay.Instance != null)
        {
            BroadcastOverlay.Instance.HideLowerThird();
        }

        _raceCamera ??= Camera.main;
        Transform focusTarget = runnerRoot != null ? runnerRoot : transform;

        PhotoModeController.Instance.EnterPhotoMode(_raceCamera, focusTarget, uisToHide.ToArray());

        if (_photoModeOverlayRoot != null)
        {
            _photoModeOverlayRoot.SetActive(true);
        }

        UpdateFilterPreviewUI();
        SetStatus("Fotorežim aktivován. Nastavte kameru a stiskněte Vyfotit.");
    }

    /// <summary>
    /// Exits Photo Mode: unfreezes simulation and restores HUD.
    /// </summary>
    public void ClosePhotoMode()
    {
        if (PhotoModeController.Instance != null)
        {
            PhotoModeController.Instance.ExitPhotoMode();
        }

        if (_photoModeOverlayRoot != null)
        {
            _photoModeOverlayRoot.SetActive(false);
        }

        if (_hudPhotoButton != null)
        {
            _hudPhotoButton.gameObject.SetActive(true);
        }

        SetStatus("Fotorežim ukončen.");
        UpdateRaceCamera(false);
    }

    private void UpdateFilterPreviewUI()
    {
        if (_photoFilterTintOverlay == null || PhotoModeController.Instance == null) return;
        _photoFilterTintOverlay.color = PhotoModeController.GetFilterColorTint(PhotoModeController.Instance.CurrentFilter);
    }

    /// <summary>
    /// Captures the photograph, writes PNG, and triggers the Flutter social sharing bridge.
    /// </summary>
    private void TriggerPhotoCapture()
    {
        if (PhotoModeController.Instance == null) return;

        // Temporarily hide overlay so UI doesn't appear in the captured image
        if (_photoModeOverlayRoot != null)
        {
            _photoModeOverlayRoot.SetActive(false);
        }

        string athleteName = !string.IsNullOrEmpty(_state?.athleteName) ? _state.athleteName : "Athlete";
        string discName = _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m";

        bool success = PhotoModeController.Instance.CaptureAndShare(athleteName, discName, (path) =>
        {
            if (_photoModeOverlayRoot != null)
            {
                _photoModeOverlayRoot.SetActive(true);
            }

            if (_photoModeStatusFeedbackText != null)
            {
                string fn = System.IO.Path.GetFileName(path);
                _photoModeStatusFeedbackText.text = $"✅ Snímek '{fn}' úspěšně vyfocen a odeslán do Flutteru!";
            }
            TriggerHaptic("success");
            _audioSvc?.Play(AudioEventService.AudioEventType.ButtonTap);
        });

        if (!success && _photoModeOverlayRoot != null)
        {
            _photoModeOverlayRoot.SetActive(true);
        }
    }
}
