using System;
using UnityEngine;
using UnityEngine.UI;
using TMPro;

public partial class StadiumRaceController
{
    [Header("Ghost Training Mode State")]
    private Transform _trainingGhostRoot;
    private GhostSession _activeGhostSession;
    private GameObject _ghostPanel;
    private Button _ghostToggleButton;
    private Button _ghostSourceButton;
    private TMP_Text _ghostToggleLabel;
    private TMP_Text _ghostSourceLabel;
    private TMP_Text _ghostDeltaText;
    private TMP_Text _ghostInfoText;
    private float _lastGhostDeltaSeconds;

    /// <summary>
    /// Initializes and attaches Ghost Training mode before or at the start of a race.
    /// Loads the requested ghost record (PB or Last Attempt) and stages the translucent ghost runner.
    /// </summary>
    private void InitGhostTrainingMode()
    {
        string discName = _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m";
        bool enabled = GhostTrainingManager.IsGhostEnabled;

        if (!enabled)
        {
            _activeGhostSession = null;
            if (_trainingGhostRoot != null)
            {
                _trainingGhostRoot.gameObject.SetActive(false);
            }
            UpdateGhostTrainingUI();
            return;
        }

        var source = GhostTrainingManager.ActiveSourceType;
        var record = GhostTrainingManager.LoadRun(discName, source);

        // Fallback to the other source if chosen source doesn't exist yet
        if (record == null)
        {
            var fallbackSource = source == GhostSourceType.BestTime ? GhostSourceType.LastAttempt : GhostSourceType.BestTime;
            record = GhostTrainingManager.LoadRun(discName, fallbackSource);
        }

        if (record != null && record.samples != null && record.samples.Count > 0)
        {
            _activeGhostSession = new GhostSession(record);
            Color ghostTint = record.isPersonalBest
                ? new Color(0.98f, 0.82f, 0.22f, 0.45f)  // Luminous Gold for PB
                : new Color(0.00f, 0.82f, 0.98f, 0.45f); // Luminous Cyan for Last Attempt

            if (_trainingGhostRoot == null)
            {
                var ghostAvatar = GhostTrainingManager.BuildGhostAvatar(_runnerVisualEffectsRoot, ghostTint);
                _trainingGhostRoot = ghostAvatar.transform;
            }
            else
            {
                var pulse = _trainingGhostRoot.GetComponent<GhostHologramPulseEffect>();
                if (pulse != null)
                {
                    pulse.SetBaseColor(ghostTint);
                }
            }

            Vector3 startPos = record.samples[0].LocalPosition + new Vector3(GhostTrainingManager.LateralOffset, 0f, 0f);
            _trainingGhostRoot.localPosition = startPos;
            _trainingGhostRoot.localRotation = record.samples[0].LocalRotation;
            _trainingGhostRoot.gameObject.SetActive(true);
        }
        else
        {
            _activeGhostSession = null;
            if (_trainingGhostRoot != null)
            {
                _trainingGhostRoot.gameObject.SetActive(false);
            }
        }

        UpdateGhostTrainingUI();
    }

    /// <summary>
    /// Synchronously steps the ghost replay forward during the live race and calculates real-time time delta.
    /// </summary>
    private void SyncGhostPlayback(float elapsed, float playerForwardDistance, float dt)
    {
        if (_trainingGhostRoot == null || !_trainingGhostRoot.gameObject.activeSelf || _activeGhostSession == null)
        {
            return;
        }

        if (_activeGhostSession.TryEvaluate(elapsed, out var sample))
        {
            _trainingGhostRoot.localPosition = sample.LocalPosition + new Vector3(GhostTrainingManager.LateralOffset, 0f, 0f);
            _trainingGhostRoot.localRotation = sample.LocalRotation;

            // Live time delta between player and ghost
            _lastGhostDeltaSeconds = _activeGhostSession.CalculateTimeDelta(_raceProgress, elapsed);

            if (_ghostDeltaText != null)
            {
                if (_lastGhostDeltaSeconds <= 0f)
                {
                    _ghostDeltaText.text = $"Δ GHOST: {Mathf.Abs(_lastGhostDeltaSeconds):F2}s AHEAD";
                    _ghostDeltaText.color = new Color(0.18f, 0.95f, 0.42f, 1.0f); // Bright green
                }
                else
                {
                    _ghostDeltaText.text = $"Δ GHOST: +{_lastGhostDeltaSeconds:F2}s BEHIND";
                    _ghostDeltaText.color = new Color(0.98f, 0.52f, 0.18f, 1.0f); // Vibrant orange
                }
            }
        }
    }

    /// <summary>
    /// Persists completed run telemetry for ghost training mode.
    /// </summary>
    private void SaveCompletedRaceGhost(float finishTime, bool isPB)
    {
        if (_replayRecorder == null || _replayRecorder.Samples.Count == 0) return;
        string discName = _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m";
        GhostTrainingManager.SaveRun(discName, finishTime, _reactionTime, _peakSpeed, runDistance, _replayRecorder.Samples, isPB);
        UpdateGhostTrainingUI();
    }

    /// <summary>
    /// Builds the Ghost Training UI panel in the HUD canvas.
    /// </summary>
    private void BuildGhostTrainingUI(Transform parent)
    {
        if (parent == null) return;

        // Create Ghost panel on top right area (below timer and broadcast banners)
        var panelImage = CreatePanel(parent, "GhostTrainingPanel", new Color(0.03f, 0.07f, 0.11f, 0.85f));
        _ghostPanel = panelImage.gameObject;
        var rect = _ghostPanel.GetComponent<RectTransform>();
        rect.anchorMin = new Vector2(0.81f, 0.65f);
        rect.anchorMax = new Vector2(0.97f, 0.81f);
        rect.offsetMin = Vector2.zero;
        rect.offsetMax = Vector2.zero;

        // Title
        var title = CreateText(_ghostPanel.transform, "GhostTitle", "GHOST PACER", 15, TextAnchor.UpperLeft);
        Stretch(title.rectTransform, 10f, 10f, 6f, 68f);
        title.color = new Color(0.00f, 0.85f, 1.00f, 0.95f);

        // Toggle button (ON / OFF)
        _ghostToggleButton = CreateButton(_ghostPanel.transform, "GhostToggleBtn", "GHOST: ON", new Color(0.12f, 0.32f, 0.45f, 0.95f), 13);
        var toggleRect = _ghostToggleButton.GetComponent<RectTransform>();
        toggleRect.anchorMin = new Vector2(0.06f, 0.44f);
        toggleRect.anchorMax = new Vector2(0.48f, 0.72f);
        toggleRect.offsetMin = Vector2.zero;
        toggleRect.offsetMax = Vector2.zero;
        _ghostToggleLabel = _ghostToggleButton.transform.Find("Label")?.GetComponent<TMP_Text>();
        _ghostToggleButton.onClick.AddListener(ToggleGhostEnabled);

        // Source selector (PB / LAST)
        _ghostSourceButton = CreateButton(_ghostPanel.transform, "GhostSourceBtn", "PB", new Color(0.18f, 0.24f, 0.32f, 0.95f), 13);
        var sourceRect = _ghostSourceButton.GetComponent<RectTransform>();
        sourceRect.anchorMin = new Vector2(0.52f, 0.44f);
        sourceRect.anchorMax = new Vector2(0.94f, 0.72f);
        sourceRect.offsetMin = Vector2.zero;
        sourceRect.offsetMax = Vector2.zero;
        _ghostSourceLabel = _ghostSourceButton.transform.Find("Label")?.GetComponent<TMP_Text>();
        _ghostSourceButton.onClick.AddListener(ToggleGhostSource);

        // Delta Text readout
        _ghostDeltaText = CreateText(_ghostPanel.transform, "GhostDeltaText", "Δ GHOST: READY", 14, TextAnchor.MiddleLeft);
        Stretch(_ghostDeltaText.rectTransform, 10f, 10f, 50f, 22f);
        _ghostDeltaText.color = new Color(0.70f, 0.82f, 0.90f, 1.0f);

        // Info Text (showing PB / Last time)
        _ghostInfoText = CreateText(_ghostPanel.transform, "GhostInfoText", "--", 12, TextAnchor.MiddleLeft);
        Stretch(_ghostInfoText.rectTransform, 10f, 10f, 72f, 4f);
        _ghostInfoText.color = new Color(0.55f, 0.65f, 0.75f, 0.85f);

        UpdateGhostTrainingUI();
    }

    private void ToggleGhostEnabled()
    {
        GhostTrainingManager.IsGhostEnabled = !GhostTrainingManager.IsGhostEnabled;
        InitGhostTrainingMode();
    }

    private void ToggleGhostSource()
    {
        var current = GhostTrainingManager.ActiveSourceType;
        GhostTrainingManager.ActiveSourceType = current == GhostSourceType.BestTime
            ? GhostSourceType.LastAttempt
            : GhostSourceType.BestTime;
        InitGhostTrainingMode();
    }

    private void UpdateGhostTrainingUI()
    {
        bool enabled = GhostTrainingManager.IsGhostEnabled;
        var source = GhostTrainingManager.ActiveSourceType;
        string discName = _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m";

        if (_ghostToggleLabel != null)
        {
            _ghostToggleLabel.text = enabled ? "GHOST: ON" : "GHOST: OFF";
        }
        if (_ghostToggleButton != null)
        {
            var img = _ghostToggleButton.GetComponent<Image>();
            if (img != null)
            {
                img.color = enabled ? new Color(0.12f, 0.48f, 0.65f, 0.95f) : new Color(0.22f, 0.24f, 0.26f, 0.85f);
            }
        }

        if (_ghostSourceLabel != null)
        {
            _ghostSourceLabel.text = source == GhostSourceType.BestTime ? "TARGET: PB" : "TARGET: LAST";
        }

        bool hasPB = GhostTrainingManager.HasGhostRecord(discName, GhostSourceType.BestTime);
        bool hasLast = GhostTrainingManager.HasGhostRecord(discName, GhostSourceType.LastAttempt);

        if (_ghostInfoText != null)
        {
            if (source == GhostSourceType.BestTime && hasPB)
            {
                var rec = GhostTrainingManager.LoadRun(discName, GhostSourceType.BestTime);
                _ghostInfoText.text = $"PB Target: {rec.finishTime:F2}s";
            }
            else if (source == GhostSourceType.LastAttempt && hasLast)
            {
                var rec = GhostTrainingManager.LoadRun(discName, GhostSourceType.LastAttempt);
                _ghostInfoText.text = $"Last Run: {rec.finishTime:F2}s";
            }
            else
            {
                _ghostInfoText.text = "No ghost recording yet";
            }
        }

        if (_ghostDeltaText != null && !_running)
        {
            _ghostDeltaText.text = enabled ? (hasPB || hasLast ? "GHOST: READY" : "GHOST: NO REC") : "GHOST: DISABLED";
            _ghostDeltaText.color = enabled && (hasPB || hasLast) ? new Color(0.00f, 0.82f, 0.98f, 1f) : new Color(0.6f, 0.6f, 0.6f, 0.8f);
        }
    }
}
