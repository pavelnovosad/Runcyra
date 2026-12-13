using System.Collections.Generic;
using TMPro;
using UnityEngine;
using UnityEngine.UI;

/// Builds and manages the season calendar UI for the career hub overlay.
/// Covers items 801-900 of the RunCyra upgrade plan.
public static class SeasonCalendarUIService
{
    // ── STRUCTS ───────────────────────────────────────────────────────────────

    public struct CalendarLayout
    {
        public Image            rootPanel;
        public TMP_Text         headerText;
        public TMP_Text         phaseLabel;
        public Transform        weekGrid;
        public Image            statsPanel;
        public TMP_Text         statsText;
        public TMP_Text         rankingText;
        public Image            energyBar;
        public Image            formBar;
        public Image            moraleBar;
        public Image            loadBar;
        public Image            nextMeetPanel;
        public TMP_Text         nextMeetText;
        public Image            challengePanel;
        public TMP_Text         challengeText;
    }

    public struct WeekCellData
    {
        public int    week;
        public string meetId;
        public string tier;
        public string round;
        public bool   isActive;
        public bool   isCompleted;
        public bool   isFuture;
        public string weekLabel;
    }

    // ── LAYOUT CONSTANTS ──────────────────────────────────────────────────────

    private const int   GridColumns         = 4;
    private const int   GridRows            = 3;
    private const int   TotalWeeks          = 12;
    private const float HeaderHeight        = 56f;
    private const float StatsPanelWidth     = 190f;
    private const float NextMeetHeight      = 64f;
    private const float ChallengePanelHeight= 56f;
    private const float CellPad             = 6f;
    private const float BarHeight           = 10f;
    private const float BarLabelFontSize    = 14;

    // ── BUILD ─────────────────────────────────────────────────────────────────

    /// Creates the full calendar overlay hierarchy under <paramref name="parent"/> and
    /// returns a <see cref="CalendarLayout"/> with references to every live widget.
    public static CalendarLayout BuildCalendarUI(Transform parent)
    {
        var layout = new CalendarLayout();

        // Root panel — full stretch inside parent
        layout.rootPanel = RuntimeUiFactory.CreatePanel(parent, "CalendarRoot", RunCyraDesignSystem.PanelDark);
        RuntimeUiFactory.Stretch(layout.rootPanel.rectTransform, 0f, 0f, 0f, 0f);

        var root = layout.rootPanel.transform;

        // ── Header strip ──────────────────────────────────────────────────────
        var headerPanel = RuntimeUiFactory.CreatePanel(root, "Header", RunCyraDesignSystem.PanelMid);
        var headerRect  = headerPanel.rectTransform;
        headerRect.anchorMin = new Vector2(0f, 1f);
        headerRect.anchorMax = new Vector2(1f, 1f);
        headerRect.offsetMin = new Vector2(0f, -HeaderHeight);
        headerRect.offsetMax = new Vector2(0f, 0f);

        layout.headerText = RuntimeUiFactory.CreateText(
            headerPanel.transform, "HeaderText", "SEASON — WEEK",
            RunCyraDesignSystem.FontSizeBody, TextAnchor.MiddleLeft);
        RuntimeUiFactory.Stretch(layout.headerText.rectTransform,
            RunCyraDesignSystem.SpacingMid, StatsPanelWidth + RunCyraDesignSystem.SpacingMid, 0f, 0f);

        layout.phaseLabel = RuntimeUiFactory.CreateText(
            headerPanel.transform, "PhaseLabel", "JUNIOR",
            RunCyraDesignSystem.FontSizeCaption, TextAnchor.MiddleRight);
        RuntimeUiFactory.Stretch(layout.phaseLabel.rectTransform,
            0f, RunCyraDesignSystem.SpacingMid, 0f, 0f);
        layout.phaseLabel.color = RunCyraDesignSystem.PrestigeGold;

        // ── Stats panel — right column ─────────────────────────────────────────
        layout.statsPanel = RuntimeUiFactory.CreatePanel(root, "StatsPanel", RunCyraDesignSystem.PanelMid);
        var statsRect = layout.statsPanel.rectTransform;
        statsRect.anchorMin = new Vector2(1f, 0f);
        statsRect.anchorMax = new Vector2(1f, 1f);
        statsRect.offsetMin = new Vector2(-StatsPanelWidth, NextMeetHeight + ChallengePanelHeight);
        statsRect.offsetMax = new Vector2(0f, -HeaderHeight);

        var statsTr = layout.statsPanel.transform;

        layout.rankingText = RuntimeUiFactory.CreateText(
            statsTr, "RankingText", "National #999 | World #9999",
            RunCyraDesignSystem.FontSizeTiny, TextAnchor.UpperCenter);
        var rankingRect = layout.rankingText.rectTransform;
        rankingRect.anchorMin = new Vector2(0f, 1f);
        rankingRect.anchorMax = new Vector2(1f, 1f);
        rankingRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingBase, -40f);
        rankingRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, -RunCyraDesignSystem.SpacingBase);
        layout.rankingText.color = RunCyraDesignSystem.BroadcastPrimary;

        layout.statsText = RuntimeUiFactory.CreateText(
            statsTr, "StatsText", "ATTRIBUTES",
            RunCyraDesignSystem.FontSizeTiny, TextAnchor.UpperLeft);
        var statsTextRect = layout.statsText.rectTransform;
        statsTextRect.anchorMin = new Vector2(0f, 1f);
        statsTextRect.anchorMax = new Vector2(1f, 1f);
        statsTextRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingBase, -80f);
        statsTextRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, -44f);

        // Stat bars
        layout.energyBar = BuildStatBar(statsTr, "EnergyBar",  "NRG", 0.00f, RunCyraDesignSystem.BroadcastPrimary);
        layout.formBar   = BuildStatBar(statsTr, "FormBar",    "FRM", 0.12f, RunCyraDesignSystem.PrestigeGold);
        layout.moraleBar = BuildStatBar(statsTr, "MoraleBar",  "MOR", 0.24f, new Color(0.4f, 0.8f, 0.7f, 1f));
        layout.loadBar   = BuildStatBar(statsTr, "LoadBar",    "LOD", 0.36f, RunCyraDesignSystem.UrgencyMid);

        // ── Week grid — centre region ─────────────────────────────────────────
        var gridGo = new GameObject("WeekGrid");
        gridGo.transform.SetParent(root, false);
        var gridRect = gridGo.AddComponent<RectTransform>();
        gridRect.anchorMin = new Vector2(0f, 0f);
        gridRect.anchorMax = new Vector2(1f, 1f);
        gridRect.offsetMin = new Vector2(0f, NextMeetHeight + ChallengePanelHeight);
        gridRect.offsetMax = new Vector2(-StatsPanelWidth, -HeaderHeight);
        layout.weekGrid = gridGo.transform;

        // Pre-build 12 week cells inside the grid
        BuildWeekCellObjects(layout.weekGrid);

        // ── Next meet panel — bottom bar ──────────────────────────────────────
        layout.nextMeetPanel = RuntimeUiFactory.CreatePanel(root, "NextMeetPanel", RunCyraDesignSystem.PanelMid);
        var nmRect = layout.nextMeetPanel.rectTransform;
        nmRect.anchorMin = new Vector2(0f, 0f);
        nmRect.anchorMax = new Vector2(1f, 0f);
        nmRect.offsetMin = new Vector2(0f, ChallengePanelHeight);
        nmRect.offsetMax = new Vector2(-StatsPanelWidth, ChallengePanelHeight + NextMeetHeight);

        layout.nextMeetText = RuntimeUiFactory.CreateText(
            layout.nextMeetPanel.transform, "NextMeetText", "Next: —",
            RunCyraDesignSystem.FontSizeCaption, TextAnchor.MiddleLeft);
        RuntimeUiFactory.Stretch(layout.nextMeetText.rectTransform,
            RunCyraDesignSystem.SpacingMid, RunCyraDesignSystem.SpacingMid, 0f, 0f);

        // ── Daily challenge panel — bottom strip ──────────────────────────────
        layout.challengePanel = RuntimeUiFactory.CreatePanel(root, "ChallengePanel", RunCyraDesignSystem.PanelMid);
        var cpRect = layout.challengePanel.rectTransform;
        cpRect.anchorMin = new Vector2(0f, 0f);
        cpRect.anchorMax = new Vector2(1f, 0f);
        cpRect.offsetMin = new Vector2(0f, 0f);
        cpRect.offsetMax = new Vector2(-StatsPanelWidth, ChallengePanelHeight);

        layout.challengeText = RuntimeUiFactory.CreateText(
            layout.challengePanel.transform, "ChallengeText", "Challenge: —",
            RunCyraDesignSystem.FontSizeTiny, TextAnchor.MiddleLeft);
        RuntimeUiFactory.Stretch(layout.challengeText.rectTransform,
            RunCyraDesignSystem.SpacingMid, RunCyraDesignSystem.SpacingMid, 0f, 0f);
        layout.challengeText.color = RunCyraDesignSystem.UrgencyLow;

        return layout;
    }

    // ── UPDATE ────────────────────────────────────────────────────────────────

    /// Populates every widget in <paramref name="layout"/> from <paramref name="state"/>.
    public static void UpdateCalendar(CalendarLayout layout, WorldGameState state)
    {
        if (state == null) return;

        // Header
        if (layout.headerText != null)
            layout.headerText.text = $"SEASON {state.season} — WEEK {state.seasonWeek}";

        if (layout.phaseLabel != null)
            layout.phaseLabel.text = CareerNarrativeService.GetPhaseDisplayName(state.careerPhase).ToUpper();

        // Rankings
        if (layout.rankingText != null)
            layout.rankingText.text = $"National #{state.nationalRank} | World #{state.worldRank}";

        // Stat bars
        FormatBarFill(layout.energyBar, state.energy  / 100f, RunCyraDesignSystem.BroadcastPrimary);
        FormatBarFill(layout.formBar,   state.form    / 100f, RunCyraDesignSystem.PrestigeGold);
        FormatBarFill(layout.moraleBar, state.morale  / 100f, new Color(0.4f, 0.8f, 0.7f, 1f));
        FormatBarFill(layout.loadBar,   state.trainingLoad / 100f, GetLoadColor(state.trainingLoad));

        // Stats text: athlete summary with PB in correct units for focus event
        if (layout.statsText != null)
        {
            string focusEvN = (state.focusEvent ?? "100m").ToUpperInvariant();
            bool isFieldFocus  = focusEvN == "LJ" || focusEvN == "LONG JUMP" ||
                                 focusEvN == "TJ" || focusEvN == "TRIPLE JUMP";
            bool isMiddleFocus = !isFieldFocus && (focusEvN == "800M" || focusEvN == "1500M");

            // Find PB for current focus event
            float pb = -1f;
            foreach (var pr in state.personalRecords)
            {
                if (string.Equals(pr.eventName, state.focusEvent, System.StringComparison.OrdinalIgnoreCase)
                    && pr.bestTime > 0f)
                { pb = pr.bestTime; break; }
            }
            string pbStr = pb > 0f
                ? FormatEventTime(pb, isFieldFocus, isMiddleFocus)
                : "—";
            string sbStr = "—";
            foreach (var pr in state.personalRecords)
            {
                if (string.Equals(pr.eventName, state.focusEvent, System.StringComparison.OrdinalIgnoreCase)
                    && pr.seasonBest > 0f && pr.seasonBestIn == state.season)
                { sbStr = FormatEventTime(pr.seasonBest, isFieldFocus, isMiddleFocus); break; }
            }

            layout.statsText.text =
                $"{state.athleteName ?? "Athlete"}\n" +
                $"{state.focusEvent}  PB {pbStr}  SB {sbStr}\n" +
                $"Wins {state.raceWins}  Podiums {state.podiumFinishes}  PBs {state.personalBestsSet}\n" +
                $"Fans {FormatFans(state.fans)}  Coins {state.coins}";
            layout.statsText.color = Color.white;
        }

        // Week cells
        var cells = BuildWeekCellsData(state);
        UpdateWeekCells(layout.weekGrid, state, cells);

        // Next meet
        if (layout.nextMeetPanel != null && layout.nextMeetText != null)
        {
            var nextEntry = FindNextCalendarEntry(state);
            if (nextEntry != null)
            {
                var meet = GameDataProvider.FindMeet(nextEntry.meetId);
                var meetName  = meet != null ? meet.displayName : nextEntry.meetId;
                var meetTier  = meet != null ? meet.tier        : "local";
                layout.nextMeetText.text  = $"Next: {meetName}  ·  Wk {nextEntry.week}  ·  {GetRoundAbbreviation(nextEntry.round)}";
                layout.nextMeetText.color = RunCyraDesignSystem.MeetTierColor(meetTier);
            }
            else
            {
                layout.nextMeetText.text  = "No upcoming meets this season.";
                layout.nextMeetText.color = Color.white;
            }
        }

        // Daily challenge
        if (layout.challengePanel != null && layout.challengeText != null)
        {
            // Field events (LJ/TJ): metres. Middle-distance (800m/1500m): m:ss. Track: seconds.
            string chalEvN    = (state.dailyChallengeEvent ?? string.Empty).ToUpperInvariant();
            bool chalIsField  = chalEvN == "LJ" || chalEvN == "LONG JUMP" ||
                                chalEvN == "TJ" || chalEvN == "TRIPLE JUMP";
            bool chalIsMidDis = !chalIsField && state.dailyChallengeTarget >= 60f;
            string chalTargetStr = FormatEventTime(state.dailyChallengeTarget, chalIsField, chalIsMidDis);

            if (state.dailyChallengeCompleted)
            {
                layout.challengeText.text  = $"CHALLENGE COMPLETE  ·  {state.dailyChallengeEvent}  ·  {chalTargetStr}  ✓";
                layout.challengeText.color = RunCyraDesignSystem.BroadcastPrimary;
            }
            else
            {
                layout.challengeText.text  = $"CHALLENGE  ·  {state.dailyChallengeEvent}  target {chalTargetStr}  ·  Streak {state.challengeStreak}";
                layout.challengeText.color = RunCyraDesignSystem.UrgencyLow;
            }
        }
    }

    /// Refreshes each week-cell child of <paramref name="weekGrid"/> using
    /// pre-computed <paramref name="cells"/> data.
    public static void UpdateWeekCells(Transform weekGrid, WorldGameState state, List<WeekCellData> cells)
    {
        if (weekGrid == null || cells == null) return;

        for (int i = 0; i < weekGrid.childCount && i < cells.Count; i++)
        {
            var cellTr  = weekGrid.GetChild(i);
            var cellData = cells[i];

            // Background colour on the cell's Image component
            var bg = cellTr.GetComponent<Image>();
            if (bg != null)
                bg.color = GetWeekCellColor(cellData);

            // Label: "W{n}\n{tier}\n{round}"
            var label = cellTr.GetComponentInChildren<TMP_Text>();
            if (label != null)
            {
                if (string.IsNullOrEmpty(cellData.meetId) || cellData.round == "travel")
                {
                    label.text = $"W{cellData.week}\n{GetRoundAbbreviation(cellData.round)}";
                }
                else
                {
                    label.text = $"W{cellData.week}\n{GetTierAbbreviation(cellData.tier)}\n{GetRoundAbbreviation(cellData.round)}";
                }

                // Fade completed cells
                label.color = cellData.isCompleted
                    ? new Color(1f, 1f, 1f, 0.45f)
                    : cellData.isActive
                        ? Color.white
                        : new Color(1f, 1f, 1f, 0.65f);

                label.fontSize = RunCyraDesignSystem.FontSizeTiny;
            }

            // Active cell gets a bright border outline — reuse a child Image named "Border" if present
            var borderTr = cellTr.Find("Border");
            if (borderTr != null)
            {
                var borderImg = borderTr.GetComponent<Image>();
                if (borderImg != null)
                    borderImg.color = cellData.isActive
                        ? RunCyraDesignSystem.BroadcastPrimary
                        : Color.clear;
            }
        }
    }

    // ── DATA BUILDERS ─────────────────────────────────────────────────────────

    /// Builds the list of <see cref="WeekCellData"/> for all 12 calendar weeks.
    public static List<WeekCellData> BuildWeekCellsData(WorldGameState state)
    {
        var result = new List<WeekCellData>(TotalWeeks);

        for (int w = 1; w <= TotalWeeks; w++)
        {
            // Find matching calendar entry
            SeasonCalendarEntry entry = null;
            if (state.seasonCalendar != null)
            {
                foreach (var e in state.seasonCalendar)
                {
                    if (e != null && e.week == w)
                    {
                        entry = e;
                        break;
                    }
                }
            }

            string meetId  = entry != null ? entry.meetId    : string.Empty;
            string round   = entry != null ? entry.round     : "training";
            string tier    = string.Empty;

            if (!string.IsNullOrEmpty(meetId))
            {
                var meet = GameDataProvider.FindMeet(meetId);
                if (meet != null) tier = meet.tier;
            }

            bool isCompleted = entry != null && entry.completed;
            bool isActive    = w == state.seasonWeek && !isCompleted;
            bool isFuture    = w > state.seasonWeek;

            var cell = new WeekCellData
            {
                week        = w,
                meetId      = meetId,
                tier        = tier,
                round       = round,
                isActive    = isActive,
                isCompleted = isCompleted,
                isFuture    = isFuture,
                weekLabel   = $"W{w}",
            };

            result.Add(cell);
        }

        return result;
    }

    // ── BAR HELPERS ───────────────────────────────────────────────────────────

    /// Sets the right-anchor of <paramref name="bar"/> to represent <paramref name="value01"/>
    /// filling from left to right, and applies <paramref name="color"/>.
    public static void FormatBarFill(Image bar, float value01, Color color)
    {
        if (bar == null) return;

        float clamped = Mathf.Clamp01(value01);
        bar.color     = color;

        var rect = bar.rectTransform;
        rect.anchorMin = new Vector2(0f, rect.anchorMin.y);
        rect.anchorMax = new Vector2(clamped, rect.anchorMax.y);
        rect.offsetMin = Vector2.zero;
        rect.offsetMax = Vector2.zero;
    }

    // ── COLOUR HELPERS ────────────────────────────────────────────────────────

    /// Returns the background colour for a week cell based on its state.
    public static Color GetWeekCellColor(WeekCellData cell)
    {
        if (cell.round == "travel")
            return new Color(0.82f, 0.62f, 0.18f, 0.55f);   // amber travel week

        if (cell.isActive)
            return new Color(
                RunCyraDesignSystem.BroadcastPrimary.r,
                RunCyraDesignSystem.BroadcastPrimary.g,
                RunCyraDesignSystem.BroadcastPrimary.b,
                0.28f);

        if (cell.isCompleted)
            return new Color(0.22f, 0.72f, 0.36f, 0.30f);   // faded tick green

        // Future or empty
        return new Color(
            RunCyraDesignSystem.PanelMid.r,
            RunCyraDesignSystem.PanelMid.g,
            RunCyraDesignSystem.PanelMid.b,
            0.50f);
    }

    // ── STRING HELPERS ────────────────────────────────────────────────────────

    /// Short tier code shown inside each week cell.
    public static string GetTierAbbreviation(string tier) => tier switch
    {
        "local"       => "LOC",
        "regional"    => "REG",
        "national"    => "NAT",
        "continental" => "CON",
        "world"       => "WLD",
        "diamond"     => "DIA",
        _             => "---",
    };

    /// Short round code shown inside each week cell.
    public static string GetRoundAbbreviation(string round) => round switch
    {
        "heats"      => "H",
        "heat"       => "H",
        "semi"       => "SF",
        "semifinal"  => "SF",
        "final"      => "F",
        "training"   => "TRN",
        "travel"     => "TRV",
        _            => "---",
    };

    /// Returns a colour for the training-load bar based on load intensity.
    public static Color GetLoadColor(int trainingLoad)
    {
        if (trainingLoad > 75) return RunCyraDesignSystem.UrgencyHigh;
        if (trainingLoad > 55) return RunCyraDesignSystem.UrgencyMid;
        if (trainingLoad > 35) return RunCyraDesignSystem.UrgencyLow;
        return RunCyraDesignSystem.BroadcastPrimary;
    }

    /// Formats a fan count using K/M shorthand (e.g. 1200 → "1.2K", 1500000 → "1.5M").
    private static string FormatFans(int fans)
    {
        if (fans >= 1_000_000) return $"{fans / 1_000_000f:0.0}M";
        if (fans >= 1_000)     return $"{fans / 1_000f:0.0}K";
        return fans.ToString();
    }

    // ── PRIVATE HELPERS ───────────────────────────────────────────────────────

    /// Creates 12 week-cell GameObjects inside <paramref name="weekGrid"/> arranged
    /// in a 4×3 grid using anchors.
    private static void BuildWeekCellObjects(Transform weekGrid)
    {
        for (int i = 0; i < TotalWeeks; i++)
        {
            int col = i % GridColumns;
            int row = GridRows - 1 - (i / GridColumns);   // top row = weeks 1-4

            float xMin = col       / (float)GridColumns;
            float xMax = (col + 1) / (float)GridColumns;
            float yMin = row       / (float)GridRows;
            float yMax = (row + 1) / (float)GridRows;

            var cellImage = RuntimeUiFactory.CreatePanel(weekGrid, $"Cell_W{i + 1}", RunCyraDesignSystem.PanelMid);
            var cellRect  = cellImage.rectTransform;
            cellRect.anchorMin = new Vector2(xMin, yMin);
            cellRect.anchorMax = new Vector2(xMax, yMax);
            cellRect.offsetMin = new Vector2(CellPad, CellPad);
            cellRect.offsetMax = new Vector2(-CellPad, -CellPad);

            // Inner label
            var label = RuntimeUiFactory.CreateText(
                cellImage.transform, "Label", $"W{i + 1}",
                RunCyraDesignSystem.FontSizeTiny, TextAnchor.MiddleCenter);
            RuntimeUiFactory.Stretch(label.rectTransform, 2f, 2f, 2f, 2f);

            // Border highlight (hidden by default)
            var borderImg = RuntimeUiFactory.CreatePanel(cellImage.transform, "Border", Color.clear);
            var borderRect = borderImg.rectTransform;
            borderRect.anchorMin = Vector2.zero;
            borderRect.anchorMax = Vector2.one;
            borderRect.offsetMin = new Vector2(-2f, -2f);
            borderRect.offsetMax = new Vector2(2f, 2f);
            borderImg.raycastTarget = false;
        }
    }

    /// Builds a labelled stat-bar row at a proportional vertical offset inside
    /// <paramref name="parent"/>. Returns the fill <see cref="Image"/>.
    private static Image BuildStatBar(Transform parent, string barName, string label, float anchorYNorm, Color color)
    {
        // Track background
        var trackGo = RuntimeUiFactory.CreatePanel(parent, barName + "_Track", new Color(0.08f, 0.09f, 0.10f, 0.70f));
        var trackRect = trackGo.rectTransform;
        trackRect.anchorMin = new Vector2(0f, 1f - anchorYNorm - 0.10f);
        trackRect.anchorMax = new Vector2(1f, 1f - anchorYNorm);
        trackRect.offsetMin = new Vector2(RunCyraDesignSystem.SpacingBase,  4f);
        trackRect.offsetMax = new Vector2(-RunCyraDesignSystem.SpacingBase, -4f);

        // Label
        var labelText = RuntimeUiFactory.CreateText(
            trackGo.transform, "BarLabel", label,
            (int)BarLabelFontSize, TextAnchor.MiddleLeft);
        labelText.rectTransform.anchorMin = new Vector2(0f, 0f);
        labelText.rectTransform.anchorMax = new Vector2(0.25f, 1f);
        labelText.rectTransform.offsetMin = new Vector2(2f, 0f);
        labelText.rectTransform.offsetMax = new Vector2(0f, 0f);
        labelText.color = new Color(1f, 1f, 1f, 0.65f);

        // Fill track container
        var fillTrack = RuntimeUiFactory.CreatePanel(trackGo.transform, "FillTrack", new Color(0.04f, 0.05f, 0.06f, 1f));
        fillTrack.rectTransform.anchorMin = new Vector2(0.26f, 0.15f);
        fillTrack.rectTransform.anchorMax = new Vector2(1f,    0.85f);
        fillTrack.rectTransform.offsetMin = Vector2.zero;
        fillTrack.rectTransform.offsetMax = Vector2.zero;

        // Fill bar inside track
        var fill = RuntimeUiFactory.CreatePanel(fillTrack.transform, "Fill", color);
        fill.rectTransform.anchorMin = new Vector2(0f, 0f);
        fill.rectTransform.anchorMax = new Vector2(1f, 1f);   // default full — UpdateCalendar adjusts
        fill.rectTransform.offsetMin = Vector2.zero;
        fill.rectTransform.offsetMax = Vector2.zero;

        return fill;
    }

    /// Formats a performance result for display.
    /// Field events: metres (e.g. "8.05m"). Middle distance: m:ss (e.g. "1:46.34"). Sprints: seconds (e.g. "9.84s").
    private static string FormatEventTime(float value, bool isField, bool isMiddle)
    {
        if (isField)  return $"{value:0.00}m";
        if (isMiddle)
        {
            int m = Mathf.FloorToInt(value / 60f);
            float s = value - m * 60f;
            return $"{m}:{s:00.00}";
        }
        return $"{value:0.00}s";
    }

    /// Returns the first upcoming (not completed) calendar entry at or after the
    /// current week, or null if none exists.
    private static SeasonCalendarEntry FindNextCalendarEntry(WorldGameState state)
    {
        if (state.seasonCalendar == null) return null;

        SeasonCalendarEntry best = null;
        foreach (var e in state.seasonCalendar)
        {
            if (e == null || e.completed) continue;
            if (e.week < state.seasonWeek)  continue;
            if (best == null || e.week < best.week)
                best = e;
        }

        return best;
    }
}
