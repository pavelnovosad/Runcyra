using TMPro;
using UnityEngine;
using UnityEngine.UI;

/// <summary>
/// Builds and manages a broadcast-quality race HUD for RunCyra.
/// Constructs the full 3-zone layout (top banner, bottom bar, centred overlay)
/// using RuntimeUiFactory and RunCyraDesignSystem constants, then exposes
/// targeted update methods so race systems can drive the display without
/// knowing the underlying GameObject hierarchy.
/// </summary>
public static class RaceBroadcastHudService
{
    // ── PUBLIC LAYOUT STRUCT ─────────────────────────────────────────────────

    /// <summary>
    /// All panel and text references produced by BuildBroadcastHud.
    /// Pass this struct into every Update* method.
    /// </summary>
    public struct BroadcastHudLayout
    {
        // Root
        public Image rootPanel;

        // Zone 1 — Top banner
        public Image   topBanner;
        public TextMeshProUGUI meetIdentityText;   // "Meet Name · Event · Round"
        public Image   laneStripPanel;
        public TextMeshProUGUI laneText;            // "LANE 4 — CYRA JOHNSON"
        public TextMeshProUGUI rivalText;           // "rivals: ..."

        // Zone 2 — Bottom bar
        public Image   timerPanel;
        public TextMeshProUGUI timerText;           // "00:09.84"
        public Image   speedBar;                   // fill image (child of a track)
        public Image   fatigueBar;                 // fill image
        public Image   rhythmBar;                  // fill image
        public TextMeshProUGUI weatherText;         // "☁ 1.2 m/s NW  Legal"
        public TextMeshProUGUI pbDeltaText;         // "+0.12  PB: 10.22"

        // Zone 3 — Centred status overlay
        public Image   statusOverlay;
        public TextMeshProUGUI statusText;

        // Finish summary panel (replaces status overlay on finish)
        public Image   finishPanel;
        public TextMeshProUGUI finishHeadline;      // "GOLD  1st"
        public TextMeshProUGUI finishResultText;    // "10.18"
        public TextMeshProUGUI finishDetailsText;   // "PB · World Championships · Final"
        public Button  replayButton;
        public Button  returnButton;
        public Button  runAgainButton;

        // Coach feedback strip (bottom of overlay)
        public Image   coachFeedbackPanel;
        public TextMeshProUGUI coachFeedbackText;

        // Countdown / set / react labels (share the statusOverlay space)
        public TextMeshProUGUI countdownText;

        // Pre-race lineup panel
        public Image   lineupPanel;
        public TextMeshProUGUI lineupText;

        // Pre-race athlete bio card
        public Image   bioCardPanel;
        public TextMeshProUGUI bioCardTitle;
        public TextMeshProUGUI bioCardStats;
        public TextMeshProUGUI bioCardRank;
    }

    // ── BUILD ────────────────────────────────────────────────────────────────

    /// <summary>
    /// Creates the full broadcast HUD as children of <paramref name="canvas"/>.
    /// Call once when the race scene is loaded; cache the returned layout.
    /// </summary>
    public static BroadcastHudLayout BuildBroadcastHud(Transform canvas)
    {
        var layout = new BroadcastHudLayout();

        // ── Root ─────────────────────────────────────────────────────────────
        layout.rootPanel = RuntimeUiFactory.CreatePanel(canvas, "BroadcastHud_Root", Color.clear);
        RuntimeUiFactory.Stretch(layout.rootPanel.GetComponent<RectTransform>(), 0, 0, 0, 0);

        var root = layout.rootPanel.transform;

        // ── Zone 1: Top Banner ───────────────────────────────────────────────
        layout.topBanner = RuntimeUiFactory.CreatePanel(root, "TopBanner", RunCyraDesignSystem.PanelDark);
        var topRect = layout.topBanner.GetComponent<RectTransform>();
        topRect.anchorMin = new Vector2(0f, 1f);
        topRect.anchorMax = new Vector2(1f, 1f);
        topRect.pivot     = new Vector2(0.5f, 1f);
        topRect.offsetMin = new Vector2(0f, -RunCyraDesignSystem.HudTopBannerHeight);
        topRect.offsetMax = new Vector2(0f, 0f);

        var topT = layout.topBanner.transform;

        // Meet identity — left-aligned in top banner
        layout.meetIdentityText = RuntimeUiFactory.CreateText(
            topT, "MeetIdentityText", "Meet · Event · Round",
            RunCyraDesignSystem.FontSizeCaption, TextAnchor.MiddleLeft);
        layout.meetIdentityText.color = RunCyraDesignSystem.BroadcastPrimary;
        var midRect = layout.meetIdentityText.GetComponent<RectTransform>();
        midRect.anchorMin = new Vector2(0f, 0f);
        midRect.anchorMax = new Vector2(0.6f, 1f);
        midRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingMid, 0f);
        midRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, 0f);

        // Lane strip — right side of top banner
        layout.laneStripPanel = RuntimeUiFactory.CreatePanel(topT, "LaneStrip", RunCyraDesignSystem.PanelMid);
        var laneStripRect = layout.laneStripPanel.GetComponent<RectTransform>();
        laneStripRect.anchorMin = new Vector2(0.6f, 0f);
        laneStripRect.anchorMax = new Vector2(1f, 1f);
        laneStripRect.offsetMin = new Vector2(0f, RunCyraDesignSystem.SpacingTight);
        laneStripRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, -RunCyraDesignSystem.SpacingTight);

        var laneT = layout.laneStripPanel.transform;

        layout.laneText = RuntimeUiFactory.CreateText(
            laneT, "LaneText", "LANE — ATHLETE",
            RunCyraDesignSystem.FontSizeCaption, TextAnchor.MiddleLeft);
        layout.laneText.color = Color.white;
        var laneTextRect = layout.laneText.GetComponent<RectTransform>();
        laneTextRect.anchorMin = new Vector2(0f, 0.5f);
        laneTextRect.anchorMax = new Vector2(1f, 1f);
        laneTextRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingBase, 0f);
        laneTextRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, 0f);

        layout.rivalText = RuntimeUiFactory.CreateText(
            laneT, "RivalText", "",
            RunCyraDesignSystem.FontSizeTiny, TextAnchor.MiddleLeft);
        layout.rivalText.color = RunCyraDesignSystem.BroadcastDim;
        var rivalTextRect = layout.rivalText.GetComponent<RectTransform>();
        rivalTextRect.anchorMin = new Vector2(0f, 0f);
        rivalTextRect.anchorMax = new Vector2(1f, 0.5f);
        rivalTextRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingBase, 0f);
        rivalTextRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, 0f);

        // ── Zone 2: Bottom Bar ───────────────────────────────────────────────
        layout.timerPanel = RuntimeUiFactory.CreatePanel(root, "BottomBar", RunCyraDesignSystem.PanelDark);
        var botRect = layout.timerPanel.GetComponent<RectTransform>();
        botRect.anchorMin = new Vector2(0f, 0f);
        botRect.anchorMax = new Vector2(1f, 0f);
        botRect.pivot     = new Vector2(0.5f, 0f);
        botRect.offsetMin = new Vector2(0f, 0f);
        botRect.offsetMax = new Vector2(0f, RunCyraDesignSystem.HudBottomBarHeight);

        var botT = layout.timerPanel.transform;

        // Timer — left block
        layout.timerText = RuntimeUiFactory.CreateText(
            botT, "TimerText", "00:00.00",
            (int)RunCyraDesignSystem.HudTimerFontSize, TextAnchor.MiddleCenter);
        layout.timerText.color = RunCyraDesignSystem.BroadcastPrimary;
        var timerRect = layout.timerText.GetComponent<RectTransform>();
        timerRect.anchorMin = new Vector2(0f, 0f);
        timerRect.anchorMax = new Vector2(0.22f, 1f);
        timerRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingMid, 0f);
        timerRect.offsetMax = new Vector2(0f, 0f);

        // Bar group — centre block
        var barGroupGo = new GameObject("BarGroup");
        barGroupGo.transform.SetParent(botT, false);
        var barGroupRect = barGroupGo.AddComponent<RectTransform>();
        barGroupRect.anchorMin = new Vector2(0.22f, 0f);
        barGroupRect.anchorMax = new Vector2(0.68f, 1f);
        barGroupRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingBase, RunCyraDesignSystem.SpacingMid);
        barGroupRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, -RunCyraDesignSystem.SpacingMid);

        layout.speedBar   = BuildBar(barGroupGo.transform, "SpeedBar",   RunCyraDesignSystem.BroadcastPrimary,   0, 3);
        layout.fatigueBar = BuildBar(barGroupGo.transform, "FatigueBar", RunCyraDesignSystem.UrgencyHigh,        1, 3);
        layout.rhythmBar  = BuildBar(barGroupGo.transform, "RhythmBar",  RunCyraDesignSystem.PrestigeGold,       2, 3);

        // Weather — right of bars
        layout.weatherText = RuntimeUiFactory.CreateText(
            botT, "WeatherText", "— —",
            RunCyraDesignSystem.FontSizeTiny, TextAnchor.MiddleLeft);
        layout.weatherText.color = RunCyraDesignSystem.BroadcastDim;
        var weatherRect = layout.weatherText.GetComponent<RectTransform>();
        weatherRect.anchorMin = new Vector2(0.68f, 0.5f);
        weatherRect.anchorMax = new Vector2(0.88f, 1f);
        weatherRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingBase, 0f);
        weatherRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, 0f);

        // PB delta — far right
        layout.pbDeltaText = RuntimeUiFactory.CreateText(
            botT, "PbDeltaText", "",
            RunCyraDesignSystem.FontSizeTiny, TextAnchor.MiddleRight);
        layout.pbDeltaText.color = RunCyraDesignSystem.PrestigeGold;
        var pbRect = layout.pbDeltaText.GetComponent<RectTransform>();
        pbRect.anchorMin = new Vector2(0.68f, 0f);
        pbRect.anchorMax = new Vector2(0.88f, 0.5f);
        pbRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingBase, 0f);
        pbRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, 0f);

        // ── Zone 3: Centred Status Overlay ───────────────────────────────────
        layout.statusOverlay = RuntimeUiFactory.CreatePanel(root, "StatusOverlay", Color.clear);
        var overlayRect = layout.statusOverlay.GetComponent<RectTransform>();
        overlayRect.anchorMin = new Vector2(0.2f, 0.3f);
        overlayRect.anchorMax = new Vector2(0.8f, 0.7f);
        overlayRect.offsetMin = Vector2.zero;
        overlayRect.offsetMax = Vector2.zero;

        layout.statusOverlay.gameObject.SetActive(false);

        var overlayT = layout.statusOverlay.transform;

        layout.statusText = RuntimeUiFactory.CreateText(
            overlayT, "StatusText", "",
            RunCyraDesignSystem.FontSizeHeadline, TextAnchor.MiddleCenter);
        layout.statusText.color = Color.white;
        RuntimeUiFactory.Stretch(layout.statusText.GetComponent<RectTransform>(), 0, 0, 0, 0);

        layout.countdownText = RuntimeUiFactory.CreateText(
            overlayT, "CountdownText", "",
            RunCyraDesignSystem.FontSizeDisplay, TextAnchor.MiddleCenter);
        layout.countdownText.color = RunCyraDesignSystem.BroadcastPrimary;
        RuntimeUiFactory.Stretch(layout.countdownText.GetComponent<RectTransform>(), 0, 0, 0, 0);
        layout.countdownText.gameObject.SetActive(false);

        // ── Finish Summary Panel ─────────────────────────────────────────────
        layout.finishPanel = RuntimeUiFactory.CreatePanel(root, "FinishPanel", RunCyraDesignSystem.PanelDark);
        var finishRect = layout.finishPanel.GetComponent<RectTransform>();
        finishRect.anchorMin = new Vector2(0.15f, 0.2f);
        finishRect.anchorMax = new Vector2(0.85f, 0.85f);
        finishRect.offsetMin = Vector2.zero;
        finishRect.offsetMax = Vector2.zero;
        layout.finishPanel.gameObject.SetActive(false);

        var finT = layout.finishPanel.transform;

        layout.finishHeadline = RuntimeUiFactory.CreateText(
            finT, "FinishHeadline", "",
            RunCyraDesignSystem.FontSizeHeadline, TextAnchor.MiddleCenter);
        layout.finishHeadline.color = RunCyraDesignSystem.PrestigeGold;
        var fhRect = layout.finishHeadline.GetComponent<RectTransform>();
        fhRect.anchorMin = new Vector2(0f, 0.6f);
        fhRect.anchorMax = new Vector2(1f, 1f);
        fhRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingLoose, 0f);
        fhRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingLoose, -RunCyraDesignSystem.SpacingBase);

        layout.finishResultText = RuntimeUiFactory.CreateText(
            finT, "FinishResultText", "",
            RunCyraDesignSystem.FontSizeDisplay, TextAnchor.MiddleCenter);
        layout.finishResultText.color = RunCyraDesignSystem.BroadcastPrimary;
        var frRect = layout.finishResultText.GetComponent<RectTransform>();
        frRect.anchorMin = new Vector2(0f, 0.35f);
        frRect.anchorMax = new Vector2(1f, 0.62f);
        frRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingLoose, 0f);
        frRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingLoose, 0f);

        layout.finishDetailsText = RuntimeUiFactory.CreateText(
            finT, "FinishDetailsText", "",
            RunCyraDesignSystem.FontSizeCaption, TextAnchor.MiddleCenter);
        layout.finishDetailsText.color = Color.white;
        var fdRect = layout.finishDetailsText.GetComponent<RectTransform>();
        fdRect.anchorMin = new Vector2(0f, 0.22f);
        fdRect.anchorMax = new Vector2(1f, 0.37f);
        fdRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingLoose, 0f);
        fdRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingLoose, 0f);

        // Finish buttons
        float btnY1 = 0.12f, btnY0 = 0.02f;
        layout.replayButton  = BuildFinishButton(finT, "ReplayBtn",   "Replay",    0.02f, 0.32f, btnY0, btnY1, RunCyraDesignSystem.PanelLight);
        layout.runAgainButton = BuildFinishButton(finT, "RunAgainBtn", "Run Again", 0.34f, 0.65f, btnY0, btnY1, RunCyraDesignSystem.BroadcastSecondary);
        layout.returnButton  = BuildFinishButton(finT, "ReturnBtn",   "Return",    0.67f, 0.97f, btnY0, btnY1, RunCyraDesignSystem.PanelLight);

        // ── Coach Feedback Strip ─────────────────────────────────────────────
        layout.coachFeedbackPanel = RuntimeUiFactory.CreatePanel(root, "CoachFeedback", RunCyraDesignSystem.PanelMid);
        var cfRect = layout.coachFeedbackPanel.GetComponent<RectTransform>();
        cfRect.anchorMin = new Vector2(0.1f, 0f);
        cfRect.anchorMax = new Vector2(0.9f, 0f);
        cfRect.pivot     = new Vector2(0.5f, 0f);
        cfRect.offsetMin = new Vector2(0f, RunCyraDesignSystem.HudBottomBarHeight + RunCyraDesignSystem.SpacingBase);
        cfRect.offsetMax = new Vector2(0f, RunCyraDesignSystem.HudBottomBarHeight + RunCyraDesignSystem.SpacingBase + 36f);
        layout.coachFeedbackPanel.gameObject.SetActive(false);

        layout.coachFeedbackText = RuntimeUiFactory.CreateText(
            layout.coachFeedbackPanel.transform, "CoachText", "",
            RunCyraDesignSystem.FontSizeTiny, TextAnchor.MiddleCenter);
        layout.coachFeedbackText.color = RunCyraDesignSystem.PrestigeGold;
        RuntimeUiFactory.Stretch(layout.coachFeedbackText.GetComponent<RectTransform>(),
            RunCyraDesignSystem.SpacingBase, RunCyraDesignSystem.SpacingBase, 0f, 0f);

        // ── Pre-race Lineup Panel ────────────────────────────────────────────
        layout.lineupPanel = RuntimeUiFactory.CreatePanel(root, "LineupPanel", RunCyraDesignSystem.PanelMid);
        var lpRect = layout.lineupPanel.GetComponent<RectTransform>();
        lpRect.anchorMin = new Vector2(0.05f, 0.25f);
        lpRect.anchorMax = new Vector2(0.35f, 0.75f);
        lpRect.offsetMin = Vector2.zero;
        lpRect.offsetMax = Vector2.zero;
        layout.lineupPanel.gameObject.SetActive(false);

        layout.lineupText = RuntimeUiFactory.CreateText(
            layout.lineupPanel.transform, "LineupText", "",
            RunCyraDesignSystem.FontSizeTiny, TextAnchor.UpperLeft);
        layout.lineupText.color = Color.white;
        RuntimeUiFactory.Stretch(layout.lineupText.GetComponent<RectTransform>(),
            RunCyraDesignSystem.SpacingBase, RunCyraDesignSystem.SpacingBase,
            RunCyraDesignSystem.SpacingBase, RunCyraDesignSystem.SpacingBase);

        // ── Pre-race Athlete Bio Card ────────────────────────────────────────────
        layout.bioCardPanel = RuntimeUiFactory.CreatePanel(root, "BioCardPanel", RunCyraDesignSystem.PanelMid);
        var bcRect = layout.bioCardPanel.GetComponent<RectTransform>();
        bcRect.anchorMin = new Vector2(0.08f, 0.25f);
        bcRect.anchorMax = new Vector2(0.48f, 0.75f);
        bcRect.offsetMin = Vector2.zero;
        bcRect.offsetMax = Vector2.zero;
        layout.bioCardPanel.gameObject.SetActive(false);

        var bcT = layout.bioCardPanel.transform;

        layout.bioCardTitle = RuntimeUiFactory.CreateText(
            bcT, "BioCardTitle", "ATHLETE BIO",
            RunCyraDesignSystem.FontSizeHeadline, TextAnchor.UpperLeft);
        layout.bioCardTitle.color = RunCyraDesignSystem.PrestigeGold;
        var bctRect = layout.bioCardTitle.GetComponent<RectTransform>();
        bctRect.anchorMin = new Vector2(0f, 0.82f);
        bctRect.anchorMax = new Vector2(1f, 1f);
        bctRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingLoose, 0f);
        bctRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingLoose, -RunCyraDesignSystem.SpacingBase);

        layout.bioCardStats = RuntimeUiFactory.CreateText(
            bcT, "BioCardStats", "",
            RunCyraDesignSystem.FontSizeCaption, TextAnchor.UpperLeft);
        layout.bioCardStats.color = Color.white;
        var bcsRect = layout.bioCardStats.GetComponent<RectTransform>();
        bcsRect.anchorMin = new Vector2(0f, 0.25f);
        bcsRect.anchorMax = new Vector2(1f, 0.80f);
        bcsRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingLoose, 0f);
        bcsRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingLoose, 0f);

        layout.bioCardRank = RuntimeUiFactory.CreateText(
            bcT, "BioCardRank", "",
            RunCyraDesignSystem.FontSizeTiny, TextAnchor.LowerLeft);
        layout.bioCardRank.color = RunCyraDesignSystem.BroadcastDim;
        var bcrRect = layout.bioCardRank.GetComponent<RectTransform>();
        bcrRect.anchorMin = new Vector2(0f, 0f);
        bcrRect.anchorMax = new Vector2(1f, 0.22f);
        bcrRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingLoose, RunCyraDesignSystem.SpacingBase);
        bcrRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingLoose, 0f);

        return layout;
    }

    // ── UPDATE METHODS ────────────────────────────────────────────────────────

    /// <summary>
    /// Updates the top banner with meet and event identity.
    /// <paramref name="tier"/> drives the accent colour: "world", "continental", "national", or "local".
    /// </summary>
    public static void UpdateMeetIdentityStrip(
        ref BroadcastHudLayout layout,
        string meetName, string eventName, string tier, string round)
    {
        if (layout.meetIdentityText == null) return;
        layout.meetIdentityText.text  = $"{meetName}  ·  {eventName}  ·  {round}";
        layout.meetIdentityText.color = RunCyraDesignSystem.MeetTierColor(tier);
        layout.topBanner.color        = RunCyraDesignSystem.PanelDark;
    }

    /// <summary>
    /// Updates the lane strip with athlete, PB and rival information.
    /// </summary>
    public static void UpdateLaneStrip(
        ref BroadcastHudLayout layout,
        int laneNumber, string athleteName, string pb, string[] rivalNames)
    {
        if (layout.laneText == null) return;
        layout.laneText.text  = $"LANE {laneNumber}  —  {athleteName.ToUpper()}   PB {pb}";
        layout.rivalText.text = rivalNames is { Length: > 0 }
            ? "rivals: " + string.Join("  ·  ", rivalNames)
            : "";
    }

    /// <summary>
    /// Drives the race timer display.
    /// <paramref name="phase"/> one of: "idle", "set", "running", "finish".
    /// </summary>
    public static void UpdateTimerPanel(
        ref BroadcastHudLayout layout,
        float elapsed, bool isRunning, string phase)
    {
        if (layout.timerText == null) return;

        int mins    = (int)(elapsed / 60f);
        float secs  = elapsed - mins * 60f;
        layout.timerText.text  = $"{mins:00}:{secs:00.00}";
        layout.timerText.color = isRunning
            ? RunCyraDesignSystem.BroadcastPrimary
            : RunCyraDesignSystem.BroadcastDim;
    }

    /// <summary>
    /// Updates the three metric bars and applies rhythm colour coding.
    /// All values should be in [0, 1].
    /// </summary>
    public static void UpdateSpeedFatigue(
        ref BroadcastHudLayout layout,
        float speed01, float fatigue01, float rhythmQuality)
    {
        SetBarFill(layout.speedBar,   Mathf.Clamp01(speed01));
        SetBarFill(layout.fatigueBar, Mathf.Clamp01(fatigue01));
        SetBarFill(layout.rhythmBar,  Mathf.Clamp01(rhythmQuality));

        if (layout.fatigueBar != null)
            layout.fatigueBar.color = RunCyraDesignSystem.FatigueMoodTint(fatigue01);

        if (layout.rhythmBar != null)
            layout.rhythmBar.color = RunCyraDesignSystem.RhythmColor(rhythmQuality);
    }

    /// <summary>
    /// Updates the weather strip. <paramref name="isLegal"/> colours the wind value green/amber.
    /// </summary>
    public static void UpdateWeatherStrip(
        ref BroadcastHudLayout layout,
        string weatherLabel, float wind, bool isLegal)
    {
        if (layout.weatherText == null) return;
        string windStr  = wind >= 0f ? $"+{wind:0.0}" : $"{wind:0.0}";
        string legal    = isLegal ? "Legal" : "Wind-assisted";
        layout.weatherText.text  = $"{weatherLabel}  {windStr} m/s  {legal}";
        layout.weatherText.color = isLegal ? RunCyraDesignSystem.BroadcastDim : RunCyraDesignSystem.UrgencyMid;
    }

    /// <summary>
    /// Shows live PB delta.
    /// Track events: negative delta means ahead of PB (gold); positive means behind (urgency).
    /// Field events: positive delta means farther than PB (gold); negative means shorter (urgency).
    /// <paramref name="isFieldEvent"/> must be true for Long Jump / Triple Jump.
    /// </summary>
    public static void UpdatePBDelta(
        ref BroadcastHudLayout layout,
        float currentTime, float personalBest, bool isFieldEvent = false)
    {
        if (layout.pbDeltaText == null) return;
        // For track: delta < 0 → ahead of PB (gold). For field: delta > 0 → beyond PB (gold).
        float  delta    = currentTime - personalBest;
        string sign     = delta >= 0f ? "+" : "";
        string unit     = isFieldEvent ? "m" : "s";
        string pbFmt    = isFieldEvent ? $"{personalBest:0.00}m" : FormatRaceTime(personalBest);
        layout.pbDeltaText.text  = $"{sign}{delta:0.00}{unit}  PB {pbFmt}";
        // Gold when improving: track needs delta ≤ 0 (faster); field needs delta ≥ 0 (farther).
        bool improving = isFieldEvent ? delta >= 0f : delta <= 0f;
        layout.pbDeltaText.color = improving
            ? RunCyraDesignSystem.PrestigeGold
            : RunCyraDesignSystem.UrgencyMid;
    }

    /// <summary>
    /// Replaces the status overlay with a full finish summary.
    /// <paramref name="medal"/> one of: "gold", "silver", "bronze", or "".
    /// <paramref name="tier"/> drives the tier colour in details.
    /// <paramref name="isFieldEvent"/> true for Long Jump / Triple Jump (result is distance, not time).
    /// </summary>
    public static void ShowFinishSummary(
        ref BroadcastHudLayout layout,
        float finishTime, int place, string medal, bool isPersonalBest, string tier,
        bool isFieldEvent = false)
    {
        HideRacePhaseMessages(ref layout);

        layout.finishPanel.gameObject.SetActive(true);

        string placeStr = place switch { 1 => "1st", 2 => "2nd", 3 => "3rd", _ => $"{place}th" };
        string medalStr = (medal ?? string.Empty).ToLowerInvariant() switch
        {
            "gold"   => "GOLD",
            "silver" => "SILVER",
            "bronze" => "BRONZE",
            _        => ""
        };
        layout.finishHeadline.text  = medalStr.Length > 0 ? $"{medalStr}  ·  {placeStr}" : placeStr;
        layout.finishHeadline.color = MedalColor(medal);

        layout.finishResultText.text = FormatRaceResult(finishTime, isFieldEvent);
        layout.finishDetailsText.text = BuildFinishDetails(isPersonalBest, tier);

        Color tierCol = RunCyraDesignSystem.MeetTierColor(tier);
        layout.finishPanel.color = Color.Lerp(RunCyraDesignSystem.PanelDark, tierCol, 0.08f);
    }

    /// <summary>Displays a large countdown number over the track.</summary>
    public static void ShowCountdown(ref BroadcastHudLayout layout, int seconds)
    {
        HideRacePhaseMessages(ref layout);
        layout.statusOverlay.gameObject.SetActive(true);
        layout.countdownText.gameObject.SetActive(true);
        layout.statusText.gameObject.SetActive(false);
        layout.countdownText.text  = seconds > 0 ? seconds.ToString() : "GO!";
        layout.countdownText.color = seconds > 0
            ? RunCyraDesignSystem.BroadcastPrimary
            : RunCyraDesignSystem.PrestigeGold;
        layout.statusOverlay.color = new Color(0f, 0f, 0f, 0.45f);
    }

    /// <summary>Displays the FALSE START overlay.</summary>
    public static void ShowFalseStart(ref BroadcastHudLayout layout)
    {
        ShowStatusMessage(ref layout, "FALSE START", RunCyraDesignSystem.UrgencyHigh,
            new Color(0.98f, 0.22f, 0.18f, 0.55f));
    }

    /// <summary>Displays the DISQUALIFIED overlay.</summary>
    public static void ShowDisqualification(ref BroadcastHudLayout layout)
    {
        ShowStatusMessage(ref layout, "DISQUALIFIED", RunCyraDesignSystem.UrgencyHigh,
            new Color(0.15f, 0.04f, 0.04f, 0.80f));
    }

    /// <summary>Displays the SET message (pre-start crouch phase).</summary>
    public static void ShowSetMessage(ref BroadcastHudLayout layout)
    {
        ShowStatusMessage(ref layout, "SET", RunCyraDesignSystem.BroadcastPrimary,
            new Color(0f, 0f, 0f, 0.35f));
    }

    /// <summary>Displays the REACT prompt at the starting signal.</summary>
    public static void ShowReactMessage(ref BroadcastHudLayout layout)
    {
        ShowStatusMessage(ref layout, "REACT!", RunCyraDesignSystem.PrestigeGold,
            new Color(0f, 0f, 0f, 0.25f));
    }

    /// <summary>
    /// Shows a coach tip in the feedback strip above the bottom bar.
    /// Hides automatically when HideRacePhaseMessages is called.
    /// </summary>
    public static void ShowCoachFeedback(ref BroadcastHudLayout layout, string tip)
    {
        if (layout.coachFeedbackPanel == null) return;
        layout.coachFeedbackText.text = tip;
        layout.coachFeedbackPanel.gameObject.SetActive(true);
    }

    /// <summary>
    /// Hides all transient race-phase overlays: status, countdown, finish, coach feedback,
    /// and lineup, but leaves the top banner and bottom bar intact.
    /// </summary>
    public static void HideRacePhaseMessages(ref BroadcastHudLayout layout)
    {
        if (layout.statusOverlay != null)
            layout.statusOverlay.gameObject.SetActive(false);
        if (layout.finishPanel != null)
            layout.finishPanel.gameObject.SetActive(false);
        if (layout.coachFeedbackPanel != null)
            layout.coachFeedbackPanel.gameObject.SetActive(false);
        if (layout.lineupPanel != null)
            layout.lineupPanel.gameObject.SetActive(false);
        if (layout.countdownText != null)
            layout.countdownText.gameObject.SetActive(false);
        if (layout.bioCardPanel != null)
            layout.bioCardPanel.gameObject.SetActive(false);
    }

    /// <summary>
    /// Displays the pre-race glassmorphic bio card for the player athlete.
    /// </summary>
    public static void ShowAthletePreRaceCard(
        ref BroadcastHudLayout layout,
        string name, string countryCode, string pb, int worldRanking, string specialties)
    {
        if (layout.bioCardPanel == null) return;
        
        layout.bioCardTitle.text = $"{name.ToUpper()} ({countryCode})";
        layout.bioCardStats.text = $"PERSONAL BEST: {pb}\n\nSPECIALTIES:\n{specialties}";
        layout.bioCardRank.text  = $"WORLD RANKING: #{worldRanking}  ·  STATUS: ACTIVE";
        
        layout.bioCardPanel.gameObject.SetActive(true);
    }

    // ── PRIVATE HELPERS ───────────────────────────────────────────────────────

    private static void ShowStatusMessage(
        ref BroadcastHudLayout layout,
        string message, Color textColor, Color bgColor)
    {
        HideRacePhaseMessages(ref layout);
        layout.statusOverlay.gameObject.SetActive(true);
        layout.statusText.gameObject.SetActive(true);
        layout.countdownText.gameObject.SetActive(false);
        layout.statusText.text  = message;
        layout.statusText.color = textColor;
        layout.statusOverlay.color = bgColor;
    }

    /// <summary>
    /// Creates a horizontal fill bar at a given slot index inside <paramref name="parent"/>.
    /// Returns the fill Image so callers can update its fillAmount and color.
    /// </summary>
    private static Image BuildBar(Transform parent, string name, Color fillColor, int slot, int totalSlots)
    {
        float slotHeight = 1f / totalSlots;
        float yMin = 1f - (slot + 1) * slotHeight;
        float yMax = 1f - slot * slotHeight;

        // Track background
        var trackGo = new GameObject(name + "_Track");
        trackGo.transform.SetParent(parent, false);
        var trackRect = trackGo.AddComponent<RectTransform>();
        trackRect.anchorMin = new Vector2(0f, yMin);
        trackRect.anchorMax = new Vector2(1f, yMax);
        trackRect.offsetMin = new Vector2(0f, 2f);
        trackRect.offsetMax = new Vector2(0f, -2f);
        var trackImg = trackGo.AddComponent<Image>();
        trackImg.color = RunCyraDesignSystem.PanelLight;

        // Fill child
        var fillGo = new GameObject(name + "_Fill");
        fillGo.transform.SetParent(trackGo.transform, false);
        var fillRect = fillGo.AddComponent<RectTransform>();
        fillRect.anchorMin = Vector2.zero;
        fillRect.anchorMax = Vector2.one;
        fillRect.offsetMin = Vector2.zero;
        fillRect.offsetMax = Vector2.zero;
        var fillImg = fillGo.AddComponent<Image>();
        fillImg.color     = fillColor;
        fillImg.type      = Image.Type.Filled;
        fillImg.fillMethod = Image.FillMethod.Horizontal;
        fillImg.fillAmount = 0f;

        return fillImg;
    }

    /// <summary>
    /// Field event variant of ShowFinishSummary.
    /// Replaces the result text with the best legal mark from FieldEventScoreboardService
    /// and shows the attempt summary (e.g. "Attempt 3 of 6  ·  5 valid") in the details row.
    /// </summary>
    public static void ShowFieldEventFinishSummary(
        ref BroadcastHudLayout layout,
        int place, string medal, bool isPersonalBest, string tier,
        string eventName)
    {
        HideRacePhaseMessages(ref layout);
        layout.finishPanel.gameObject.SetActive(true);

        var board = FieldEventScoreboardService.GetPlayerBoard();

        string placeStr = place switch { 1 => "1st", 2 => "2nd", 3 => "3rd", _ => $"{place}th" };
        string medalStr = (medal ?? string.Empty).ToLowerInvariant() switch
        {
            "gold"   => "GOLD",
            "silver" => "SILVER",
            "bronze" => "BRONZE",
            _        => "",
        };
        layout.finishHeadline.text  = medalStr.Length > 0 ? $"{medalStr}  ·  {placeStr}" : placeStr;
        layout.finishHeadline.color = MedalColor(medal);

        // Result: best legal distance, or "NM" if no legal mark
        string bestStr = board.bestMark > 0f
            ? $"{board.bestMark:0.00}m"
            : "NM";
        if (board.hasPB)  bestStr += "  PB";
        if (board.hasWR)  bestStr += "  WR";
        layout.finishResultText.text = bestStr;

        // Details: PB flag + attempt summary + wind note
        int validCount = 0;
        int foulCount  = 0;
        foreach (var a in board.attempts)
        {
            if (a.result == FieldEventScoreboardService.AttemptResult.Valid  ||
                a.result == FieldEventScoreboardService.AttemptResult.NoMark)  validCount++;
            if (a.result == FieldEventScoreboardService.AttemptResult.Foul)    foulCount++;
        }
        string attemptSummary = $"{validCount}/{FieldEventScoreboardService.MaxAttempts} valid";
        if (foulCount > 0) attemptSummary += $"  ·  {foulCount} foul{(foulCount > 1 ? "s" : "")}";
        string tierStr = BuildFinishDetails(isPersonalBest, tier);
        layout.finishDetailsText.text = $"{tierStr}\n{attemptSummary}";

        Color tierCol = RunCyraDesignSystem.MeetTierColor(tier);
        layout.finishPanel.color = Color.Lerp(RunCyraDesignSystem.PanelDark, tierCol, 0.08f);
    }

    /// <summary>
    /// Updates the timer panel for field events to show the current attempt number
    /// instead of the elapsed time clock (which is less meaningful during jump attempts).
    /// </summary>
    public static void UpdateFieldAttemptPanel(
        ref BroadcastHudLayout layout,
        int currentAttempt, int maxAttempts, float sessionBest, bool isFoul)
    {
        if (layout.timerText == null) return;
        string bestStr = sessionBest > 0f ? $"{sessionBest:0.00}m" : "—";
        layout.timerText.text = isFoul
            ? $"FOUL · {currentAttempt}/{maxAttempts}"
            : $"{currentAttempt}/{maxAttempts}  BEST {bestStr}";
        layout.timerText.color = isFoul ? RunCyraDesignSystem.UrgencyHigh : RunCyraDesignSystem.BroadcastPrimary;
    }

    private static void SetBarFill(Image fillImage, float value)
    {
        if (fillImage != null)
            fillImage.fillAmount = value;
    }

    private static Button BuildFinishButton(
        Transform parent, string name, string label,
        float xMin, float xMax, float yMin, float yMax,
        Color color)
    {
        var btn = RuntimeUiFactory.CreateButton(parent, name, label, color,
            RunCyraDesignSystem.FontSizeCaption);
        var rect = btn.GetComponent<RectTransform>();
        rect.anchorMin = new Vector2(xMin, yMin);
        rect.anchorMax = new Vector2(xMax, yMax);
        rect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingBase, 0f);
        rect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, 0f);
        return btn;
    }

    /// <summary>
    /// Formats a race result for display.
    /// Field events (isField=true): shows distance as "8.05m".
    /// Track events: shows time as "9.84" or "1:44.82" for distances ≥ 60 s.
    /// </summary>
    private static string FormatRaceResult(float value, bool isField)
    {
        if (value <= 0f) return "—";
        if (isField) return $"{value:0.00}m";
        return FormatRaceTime(value);
    }

    /// <summary>
    /// Formats a track race time as "9.84" for sprint events or "1:44.82" for events ≥ 60 s.
    /// Mirrors the logic in PostRaceDebriefService so all HUD displays are consistent.
    /// </summary>
    private static string FormatRaceTime(float seconds)
    {
        if (seconds <= 0f) return "—";
        if (seconds < 60f) return $"{seconds:0.00}";
        int   mins = (int)(seconds / 60f);
        float secs = seconds - mins * 60f;
        return $"{mins}:{secs:00.00}";
    }

    private static Color MedalColor(string medal) => (medal ?? string.Empty).ToLowerInvariant() switch
    {
        "gold"   => RunCyraDesignSystem.PrestigeGold,
        "silver" => RunCyraDesignSystem.PrestigeSilver,
        "bronze" => RunCyraDesignSystem.PrestigeBronze,
        _        => Color.white,
    };

    private static string BuildFinishDetails(bool isPersonalBest, string tier)
    {
        string pbStr   = isPersonalBest ? "PB  ·  " : "";
        // ToLowerInvariant guards against "Diamond" vs "diamond" mismatches from callers.
        string tierStr = tier?.ToLowerInvariant() switch
        {
            "diamond"     => "Diamond League",
            "world"       => "World Championships",
            "continental" => "Continental Championships",
            "national"    => "National Championships",
            "regional"    => "Regional Championships",
            _             => "Local Meet",
        };
        return $"{pbStr}{tierStr}";
    }
}
