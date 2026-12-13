using System;
using System.Collections.Generic;
using TMPro;
using UnityEngine;
using UnityEngine.UI;

/// <summary>
/// Partial class for StadiumRaceController handling:
/// - Categorized discipline selector (Sprints, Hurdles, Distance, Jumps, Throws) with zero overflow
/// - Screen.safeArea adaptivity for modern mobile displays
/// - Interactive field event aim gauge HUD overlays
/// - Field event scoreboard summaries
/// </summary>
public partial class StadiumRaceController
{
    private DisciplineCategory _selectedCategory = DisciplineCategory.Sprints;
    private readonly List<Button> _categoryTabButtons = new List<Button>();
    private Transform _disciplineButtonContainer;
    private TextMeshProUGUI _aimGaugeText;
    private Image _aimGaugeBarFill;
    private GameObject _aimGaugeRoot;

    /// <summary>
    /// Builds the modern categorized discipline drawer with tabs and responsive buttons.
    /// </summary>
    private void BuildCategorizedDisciplinePanel(Transform parent)
    {
        _disciplineButtons.Clear();
        _categoryTabButtons.Clear();

        // Main background panel with dark luxury styling
        var panel = CreatePanel(parent, "DisciplineDrawerPanel", RunCyraDesignSystem.PanelDark);
        var panelRect = panel.GetComponent<RectTransform>();
        panelRect.anchorMin = new Vector2(0.04f, 0.03f);
        panelRect.anchorMax = new Vector2(0.96f, 0.16f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        // Top category tabs row
        var tabContainer = new GameObject("CategoryTabs");
        tabContainer.transform.SetParent(panel.transform, false);
        var tabRect = tabContainer.AddComponent<RectTransform>();
        tabRect.anchorMin = new Vector2(0.02f, 0.62f);
        tabRect.anchorMax = new Vector2(0.98f, 0.94f);
        tabRect.offsetMin = Vector2.zero;
        tabRect.offsetMax = Vector2.zero;

        var categories = (DisciplineCategory[])Enum.GetValues(typeof(DisciplineCategory));
        float tabWidth = 1.0f / categories.Length;

        for (int i = 0; i < categories.Length; i++)
        {
            var cat = categories[i];
            string catLabel = cat switch
            {
                DisciplineCategory.Sprints => "SPRINTS",
                DisciplineCategory.Hurdles => "HURDLES",
                DisciplineCategory.Distance => "DISTANCE",
                DisciplineCategory.Jumps => "JUMPS",
                DisciplineCategory.Throws => "THROWS",
                _ => cat.ToString().ToUpperInvariant()
            };

            var tabBtn = CreateButton(tabContainer.transform, $"Tab_{cat}", catLabel, RunCyraDesignSystem.PanelMid, 14);
            var btnRect = tabBtn.GetComponent<RectTransform>();
            btnRect.anchorMin = new Vector2(i * tabWidth + 0.008f, 0.05f);
            btnRect.anchorMax = new Vector2((i + 1) * tabWidth - 0.008f, 0.95f);
            btnRect.offsetMin = Vector2.zero;
            btnRect.offsetMax = Vector2.zero;

            tabBtn.onClick.AddListener(() => SwitchDisciplineCategory(cat));
            _categoryTabButtons.Add(tabBtn);
        }

        // Bottom sub-row: active category's discipline items container
        var subRow = new GameObject("DisciplineItemsRow");
        subRow.transform.SetParent(panel.transform, false);
        var subRect = subRow.AddComponent<RectTransform>();
        subRect.anchorMin = new Vector2(0.02f, 0.06f);
        subRect.anchorMax = new Vector2(0.98f, 0.56f);
        subRect.offsetMin = Vector2.zero;
        subRect.offsetMax = Vector2.zero;
        _disciplineButtonContainer = subRow.transform;

        // Build the aim gauge HUD in parent canvas for throws/jumps
        BuildAimGaugeHud(parent);

        // Populate the initial category
        RefreshDisciplineCategoryView();
    }

    /// <summary>
    /// Switches the active category and re-populates the discipline row cleanly.
    /// </summary>
    public void SwitchDisciplineCategory(DisciplineCategory category)
    {
        _selectedCategory = category;
        RefreshDisciplineCategoryView();
    }

    /// <summary>
    /// Refreshes tab colors and creates evenly-spaced, non-overflowing buttons for the selected category.
    /// </summary>
    private void RefreshDisciplineCategoryView()
    {
        if (_disciplineButtonContainer == null) return;

        // Update Tab visual highlights
        var categories = (DisciplineCategory[])Enum.GetValues(typeof(DisciplineCategory));
        for (int i = 0; i < _categoryTabButtons.Count; i++)
        {
            bool isCurrent = categories[i] == _selectedCategory;
            var img = _categoryTabButtons[i].GetComponent<Image>();
            if (img != null)
            {
                img.color = isCurrent ? RunCyraDesignSystem.BroadcastPrimary : RunCyraDesignSystem.PanelMid;
            }
            var txt = _categoryTabButtons[i].GetComponentInChildren<TextMeshProUGUI>();
            if (txt != null)
            {
                txt.color = isCurrent ? Color.black : Color.white;
                txt.fontStyle = isCurrent ? FontStyles.Bold : FontStyles.Normal;
            }
        }

        // Destroy previous discipline buttons in container
        foreach (Transform child in _disciplineButtonContainer)
        {
            Destroy(child.gameObject);
        }
        _disciplineButtons.Clear();

        // Filter disciplines matching the selected category
        var matchingProfiles = new List<DisciplineProfile>();
        for (int i = 0; i < DisciplineProfiles.Length; i++)
        {
            if (DisciplineProfiles[i].Category == _selectedCategory)
            {
                matchingProfiles.Add(DisciplineProfiles[i]);
            }
        }

        if (matchingProfiles.Count == 0) return;

        float itemWidth = 1.0f / matchingProfiles.Count;
        for (int i = 0; i < matchingProfiles.Count; i++)
        {
            var profile = matchingProfiles[i];
            bool isSelected = string.Equals(_currentDiscipline?.Name, profile.Name, StringComparison.OrdinalIgnoreCase);

            Color btnColor = isSelected ? RunCyraDesignSystem.PrestigeGold : RunCyraDesignSystem.PanelLight;
            var btn = CreateButton(_disciplineButtonContainer, $"Disc_{profile.Label}", profile.Label, btnColor, 15);
            var rect = btn.GetComponent<RectTransform>();
            rect.anchorMin = new Vector2(i * itemWidth + 0.012f, 0.08f);
            rect.anchorMax = new Vector2((i + 1) * itemWidth - 0.012f, 0.92f);
            rect.offsetMin = Vector2.zero;
            rect.offsetMax = Vector2.zero;

            var txt = btn.GetComponentInChildren<TextMeshProUGUI>();
            if (txt != null)
            {
                txt.color = isSelected ? Color.black : Color.white;
                txt.fontStyle = isSelected ? FontStyles.Bold : FontStyles.Normal;
            }

            string discName = profile.Name;
            btn.onClick.AddListener(() =>
            {
                SelectDiscipline(discName);
                RefreshDisciplineCategoryView();
            });
            _disciplineButtons.Add(btn);
        }
    }

    /// <summary>
    /// Builds the launch angle aim gauge HUD for throws and jumps.
    /// </summary>
    private void BuildAimGaugeHud(Transform parent)
    {
        _aimGaugeRoot = new GameObject("AimGaugeOverlay");
        _aimGaugeRoot.transform.SetParent(parent, false);
        var rootRect = _aimGaugeRoot.AddComponent<RectTransform>();
        rootRect.anchorMin = new Vector2(0.32f, 0.18f);
        rootRect.anchorMax = new Vector2(0.68f, 0.28f);
        rootRect.offsetMin = Vector2.zero;
        rootRect.offsetMax = Vector2.zero;

        var bg = CreatePanel(_aimGaugeRoot.transform, "GaugeBg", RunCyraDesignSystem.PanelDark);
        RuntimeUiFactory.Stretch(bg.rectTransform, 0, 0, 0, 0);

        _aimGaugeText = CreateText(_aimGaugeRoot.transform, "GaugeText", "AIM: 35.0° (OPT: 35.0°)", 18, TextAnchor.MiddleCenter);
        RuntimeUiFactory.Stretch(_aimGaugeText.rectTransform, 0, 0, 22f, 0);

        var track = CreatePanel(_aimGaugeRoot.transform, "GaugeTrack", new Color(0.1f, 0.12f, 0.15f, 0.9f));
        var trackRect = track.rectTransform;
        trackRect.anchorMin = new Vector2(0.08f, 0.15f);
        trackRect.anchorMax = new Vector2(0.92f, 0.35f);
        trackRect.offsetMin = Vector2.zero;
        trackRect.offsetMax = Vector2.zero;

        var fill = CreatePanel(track.transform, "GaugeFill", RunCyraDesignSystem.BroadcastPrimary);
        var fillRect = fill.rectTransform;
        fillRect.anchorMin = new Vector2(0f, 0f);
        fillRect.anchorMax = new Vector2(0.5f, 1f);
        fillRect.offsetMin = Vector2.zero;
        fillRect.offsetMax = Vector2.zero;
        _aimGaugeBarFill = fill;

        _aimGaugeRoot.SetActive(false);
    }

    /// <summary>
    /// Updates the angle gauge live readout and fill bar.
    /// </summary>
    public void UpdateAimGaugeHud(float currentAngle, float optimalAngle)
    {
        if (_aimGaugeRoot != null && !_aimGaugeRoot.activeSelf)
        {
            _aimGaugeRoot.SetActive(true);
        }

        if (_aimGaugeText != null)
        {
            float delta = Mathf.Abs(currentAngle - optimalAngle);
            string colTag = delta <= 2f ? "<color=#00e676>" : (delta <= 5f ? "<color=#ffd600>" : "<color=#ff5252>");
            _aimGaugeText.text = $"{colTag}LAUNCH ANGLE: {currentAngle:0.0}°</color> · [TAP TO LOCK]";
        }

        if (_aimGaugeBarFill != null)
        {
            float norm = AimGaugeNormalized;
            _aimGaugeBarFill.rectTransform.anchorMax = new Vector2(Mathf.Clamp01(norm), 1f);
        }
    }

    /// <summary>
    /// Hides the aim gauge when throw or jump flight begins.
    /// </summary>
    public void HideAimGaugeHud()
    {
        if (_aimGaugeRoot != null)
        {
            _aimGaugeRoot.SetActive(false);
        }
    }

    /// <summary>
    /// Applies device safe area offsets to prevent UI clipping on notched / punch-hole phones.
    /// </summary>
    public void ApplySafeArea(RectTransform targetCanvasRect)
    {
        if (targetCanvasRect == null) return;

        Rect safeArea = Screen.safeArea;
        Vector2 anchorMin = safeArea.position;
        Vector2 anchorMax = safeArea.position + safeArea.size;

        anchorMin.x /= Screen.width;
        anchorMin.y /= Screen.height;
        anchorMax.x /= Screen.width;
        anchorMax.y /= Screen.height;

        targetCanvasRect.anchorMin = anchorMin;
        targetCanvasRect.anchorMax = anchorMax;
    }
}
