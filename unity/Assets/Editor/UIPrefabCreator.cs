#if UNITY_EDITOR
using System.IO;
using UnityEditor;
using UnityEngine;
using UnityEngine.UI;
using TMPro;

namespace RunCyra.Editor
{
    /// <summary>
    /// Programmatically creates all game UI prefabs.
    ///
    /// Menu: Tools > RunCyra > Generate UI Prefabs
    ///
    /// Prefabs created in Assets/Prefabs/UI/:
    ///   HUDBroadcastPanel       ← race HUD (top banner + bottom bar)
    ///   PostRaceDebrief         ← debrief screen with 12 section slots
    ///   SeasonCalendarPanel     ← 4×3 week grid calendar
    ///   NarrativeMomentCard     ← story beat card (headline + body + CTA)
    ///   MainMenuBackground      ← full-screen menu with stadium backdrop
    ///   KitCustomiser           ← kit colour picker panel
    ///   StatRadarChart          ← hexagonal stat radar (6 attributes)
    ///   MeetResultsTable        ← 8-lane results with PB/WR highlights
    ///   SponsorCardWidget       ← sponsor deal offer card
    ///   AthleteProfileCard      ← mini-card with avatar + name + PB
    ///   LoadingScreen           ← branded loading with tip
    ///   SettingsPanel           ← quality / audio / control settings
    /// </summary>
    public static class UIPrefabCreator
    {
        private const string PREFAB_DIR = "Assets/Prefabs/UI";

        [MenuItem("Tools/RunCyra/Generate UI Prefabs", priority = 15)]
        public static void GenerateAllPrefabs()
        {
            EnsureDir(PREFAB_DIR);
            EnsureDir("Assets/Prefabs");

            CreateHUDBroadcastPanel();
            CreatePostRaceDebrief();
            CreateSeasonCalendarPanel();
            CreateNarrativeMomentCard();
            CreateKitCustomiser();
            CreateStatRadarChart();
            CreateMeetResultsTable();
            CreateSponsorCard();
            CreateAthleteProfileCard();
            CreateLoadingScreen();
            CreateSettingsPanel();

            AssetDatabase.Refresh();
            Debug.Log("[RunCyra] 11 UI prefabs generated in " + PREFAB_DIR);
            EditorUtility.DisplayDialog("RunCyra UI Prefabs",
                "Generated 11 UI prefabs in:\n" + PREFAB_DIR, "OK");
        }

        // ── HUD Broadcast Panel ───────────────────────────────────────────────────
        private static void CreateHUDBroadcastPanel()
        {
            var root    = MakeCanvas("HUDBroadcastPanel", 1920, 1080);
            var canvas  = root.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;

            // Top banner (meet info)
            var topBar  = MakePanel(root, "TopBanner",   new Rect(0, 0, 1, 0.06f), RunCyraDesignSystem.BackgroundDeep);
            MakeText(topBar, "MeetText",    "DIAMOND LEAGUE · ZURICH 2031",  24, TextAlignmentOptions.MidlineLeft,  new Rect(0.01f,0,0.5f,1));
            MakeText(topBar, "WeatherText", "☀ 24°C | +1.8 m/s",             20, TextAlignmentOptions.MidlineRight, new Rect(0.6f,0,0.39f,1));
            MakeText(topBar, "EventText",   "MEN'S 100M FINAL",               26, TextAlignmentOptions.Midline,      new Rect(0.3f,0,0.4f,1));

            // Lane strip
            var laneStrip = MakePanel(root, "LaneStrip", new Rect(0, 0.06f, 0.08f, 0.25f), RunCyraDesignSystem.BackgroundDeep);
            MakeText(laneStrip, "LaneLabel", "LANE 4", 22, TextAlignmentOptions.Midline, new Rect(0,0.5f,1,0.5f));
            MakeText(laneStrip, "NameLabel", "BOLT A.", 18, TextAlignmentOptions.Midline, new Rect(0,0,1,0.5f));

            // Timer
            var timerPanel = MakePanel(root, "TimerPanel", new Rect(0.88f, 0.06f, 0.12f, 0.14f), RunCyraDesignSystem.GoldAccent * 0.8f);
            MakeText(timerPanel, "Timer", "0.00", 42, TextAlignmentOptions.Midline, new Rect(0,0,1,0.7f));
            MakeText(timerPanel, "TimerLabel", "TIME", 14, TextAlignmentOptions.Midline, new Rect(0,0.75f,1,0.25f));

            // Speed/Fatigue bar (bottom-left)
            var speedPanel = MakePanel(root, "SpeedFatiguePanel", new Rect(0, 0.88f, 0.22f, 0.12f), RunCyraDesignSystem.PanelMid);
            MakeText(speedPanel, "SpeedLabel", "12.4 m/s", 24, TextAlignmentOptions.MidlineLeft, new Rect(0.02f,0.5f,0.5f,0.5f));
            MakeBar(speedPanel,  "SpeedBar",   RunCyraDesignSystem.BroadcastPrimary, new Rect(0.02f, 0.05f, 0.96f, 0.4f));
            MakeText(speedPanel, "FatigueLabel","ENERGY 87%", 16, TextAlignmentOptions.MidlineLeft, new Rect(0.02f,0,0.6f,0.5f));
            MakeBar(speedPanel,  "FatigueBar", RunCyraDesignSystem.DangerRed, new Rect(0.02f, 0.35f, 0.55f, 0.2f));

            // Rhythm indicator (tap zone)
            var rhythmPanel = MakePanel(root, "RhythmPanel", new Rect(0.35f, 0.88f, 0.30f, 0.12f), RunCyraDesignSystem.PanelMid);
            MakeText(rhythmPanel, "RhythmLabel", "TAP RHYTHM", 18, TextAlignmentOptions.Midline, new Rect(0,0.5f,1,0.5f));
            MakeBar(rhythmPanel,  "RhythmBar", RunCyraDesignSystem.SuccessGreen, new Rect(0.05f,0.1f,0.9f,0.35f));

            // Status overlay (centre)
            var status = MakePanel(root, "StatusOverlay", new Rect(0.3f, 0.38f, 0.40f, 0.12f), Color.clear);
            var statusText = MakeText(status, "StatusText", "", 52, TextAlignmentOptions.Midline, new Rect(0,0,1,1));
            statusText.color = RunCyraDesignSystem.BroadcastPrimary;

            SavePrefab(root, "HUDBroadcastPanel");
        }

        // ── Post Race Debrief ─────────────────────────────────────────────────────
        private static void CreatePostRaceDebrief()
        {
            var root = MakeCanvas("PostRaceDebrief", 1080, 1920);

            // Header
            var header = MakePanel(root, "Header", new Rect(0, 0.88f, 1, 0.12f), RunCyraDesignSystem.BackgroundDeep);
            MakeText(header, "Title", "RACE DEBRIEF", 36, TextAlignmentOptions.Midline, new Rect(0,0,1,1));

            // Result highlight
            var resultBox = MakePanel(root, "ResultHighlight", new Rect(0.05f, 0.74f, 0.90f, 0.13f), RunCyraDesignSystem.PanelMid);
            MakeText(resultBox, "Placement", "1ST PLACE", 32, TextAlignmentOptions.MidlineLeft,  new Rect(0.02f,0.5f,0.4f,0.5f));
            MakeText(resultBox, "Time",       "9.84",     48, TextAlignmentOptions.MidlineRight, new Rect(0.5f,0,0.48f,1));
            MakeText(resultBox, "PBBadge",    "PB",       22, TextAlignmentOptions.MidlineRight, new Rect(0.5f,0.55f,0.48f,0.45f));

            // Scrollable sections container (12 section slots)
            var sectionsRoot = MakePanel(root, "Sections", new Rect(0.02f, 0.05f, 0.96f, 0.68f), Color.clear);
            for (int i = 0; i < 8; i++)
            {
                float y = 1f - (i + 1f) / 8f;
                var section = MakePanel(sectionsRoot, $"Section_{i:00}", new Rect(0, y, 1f, 1f/8f - 0.01f), RunCyraDesignSystem.PanelMid);
                MakeText(section, "Label", $"Section {i+1}", 18, TextAlignmentOptions.MidlineLeft, new Rect(0.02f,0,0.4f,1));
                MakeText(section, "Value", "—",              22, TextAlignmentOptions.MidlineRight, new Rect(0.5f,0,0.48f,1));
            }

            // CTA button
            var cta = MakeButton(root, "ContinueBtn", "CONTINUE", new Rect(0.15f, 0.01f, 0.70f, 0.08f));

            SavePrefab(root, "PostRaceDebrief");
        }

        // ── Season Calendar Panel ─────────────────────────────────────────────────
        private static void CreateSeasonCalendarPanel()
        {
            var root = MakeCanvas("SeasonCalendarPanel", 1080, 1920);
            MakeText(root, "Title", "SEASON CALENDAR", 32, TextAlignmentOptions.Top, new Rect(0, 0.93f, 1, 0.07f));

            // 4 columns × 3 rows = 12 week cells
            float cw = 0.23f, ch = 0.12f, xOff = 0.01f;
            for (int row = 0; row < 3; row++)
            for (int col = 0; col < 4; col++)
            {
                int week = row * 4 + col;
                float x  = xOff + col * (cw + 0.01f);
                float y  = 0.90f - (row + 1) * (ch + 0.01f);
                var cell = MakePanel(root, $"WeekCell_{week:00}", new Rect(x, y, cw, ch), RunCyraDesignSystem.PanelMid);
                MakeText(cell, "WeekNum",  $"WK {week+1}", 14, TextAlignmentOptions.TopLeft, new Rect(0.05f,0.6f,0.9f,0.4f));
                MakeText(cell, "EventName","REST",         16, TextAlignmentOptions.Midline,  new Rect(0,0.1f,1,0.5f));
            }

            // Stats strip
            var stats = MakePanel(root, "StatsStrip", new Rect(0, 0.22f, 1, 0.10f), RunCyraDesignSystem.BackgroundDeep);
            string[] statNames = { "PB", "MEETS", "TRAINING LOAD", "FATIGUE" };
            for (int i = 0; i < statNames.Length; i++)
            {
                float x = i * 0.25f;
                MakeText(stats, statNames[i], statNames[i], 14, TextAlignmentOptions.Top,    new Rect(x, 0.55f, 0.25f, 0.45f));
                MakeText(stats, statNames[i]+"V", "—",      20, TextAlignmentOptions.Midline, new Rect(x, 0.05f, 0.25f, 0.5f));
            }

            // Next meet panel
            var nextMeet = MakePanel(root, "NextMeet", new Rect(0.02f, 0.09f, 0.96f, 0.12f), RunCyraDesignSystem.PanelMid);
            MakeText(nextMeet, "Label",   "NEXT MEET",      16, TextAlignmentOptions.MidlineLeft,  new Rect(0.02f,0.5f,0.25f,0.5f));
            MakeText(nextMeet, "MeetName","Berlin Indoor",  22, TextAlignmentOptions.MidlineLeft,  new Rect(0.02f,0,0.55f,0.5f));
            MakeText(nextMeet, "Tier",    "CONTINENTAL",    16, TextAlignmentOptions.MidlineRight, new Rect(0.6f,0,0.38f,0.5f));
            MakeText(nextMeet, "Date",    "WK 5 · FRI",     16, TextAlignmentOptions.MidlineRight, new Rect(0.6f,0.5f,0.38f,0.5f));

            MakeButton(root, "EnterBtn", "ENTER RACE", new Rect(0.15f, 0.01f, 0.70f, 0.07f));

            SavePrefab(root, "SeasonCalendarPanel");
        }

        // ── Narrative Moment Card ─────────────────────────────────────────────────
        private static void CreateNarrativeMomentCard()
        {
            var root = MakeCanvas("NarrativeMomentCard", 900, 600);
            var bg   = MakePanel(root, "Card", new Rect(0.05f, 0.05f, 0.90f, 0.90f), RunCyraDesignSystem.BackgroundDeep);

            // Accent bar (left edge, colour set at runtime)
            var accent = MakePanel(bg, "AccentBar", new Rect(0, 0, 0.04f, 1), RunCyraDesignSystem.BroadcastPrimary);

            MakeText(bg, "Headline", "A NEW CHAPTER BEGINS",           28, TextAlignmentOptions.TopLeft,    new Rect(0.06f,0.68f,0.92f,0.28f));
            MakeText(bg, "Body",     "Your performance at the Berlin Diamond League has caught the eye of the world's top sponsors.",
                                                                        18, TextAlignmentOptions.TopLeft,    new Rect(0.06f,0.25f,0.92f,0.44f));
            MakeButton(bg, "CtaBtn", "LEARN MORE",                               new Rect(0.06f, 0.05f, 0.40f, 0.18f));
            MakeButton(bg, "DismissBtn", "DISMISS",                              new Rect(0.52f, 0.05f, 0.40f, 0.18f));

            SavePrefab(root, "NarrativeMomentCard");
        }

        // ── Kit Customiser ────────────────────────────────────────────────────────
        private static void CreateKitCustomiser()
        {
            var root = MakeCanvas("KitCustomiser", 1080, 1920);
            MakeText(root, "Title", "KIT CUSTOMISER", 32, TextAlignmentOptions.Top, new Rect(0, 0.93f, 1, 0.07f));

            // Kit preview area
            var preview = MakePanel(root, "KitPreview", new Rect(0.15f, 0.58f, 0.70f, 0.34f), RunCyraDesignSystem.PanelMid);
            MakeText(preview, "PlaceholderLabel", "ATHLETE\nPREVIEW", 20, TextAlignmentOptions.Midline, new Rect(0,0,1,1));

            // Colour swatches
            var swatches = MakePanel(root, "ColourSwatches", new Rect(0.02f, 0.40f, 0.96f, 0.17f), Color.clear);
            string[] swatchLabels = { "PRIMARY", "SECONDARY", "ACCENT", "TRIM" };
            Color[]  swatchCols   = { new Color(0.05f,0.38f,0.92f), Color.white,
                                      RunCyraDesignSystem.GoldAccent, new Color(0.2f,0.2f,0.2f) };
            for (int i = 0; i < 4; i++)
            {
                float x = i * 0.25f;
                var sw = MakePanel(swatches, $"Swatch_{i}", new Rect(x+0.01f, 0.2f, 0.22f, 0.6f), swatchCols[i]);
                MakeText(swatches, $"SwatchLbl_{i}", swatchLabels[i], 12, TextAlignmentOptions.Top, new Rect(x, 0, 0.25f, 0.2f));
            }

            // Kit tier list
            var tierList = MakePanel(root, "KitTiers", new Rect(0.02f, 0.08f, 0.96f, 0.30f), Color.clear);
            string[] tiers = { "COMMON", "RARE", "EPIC", "CHAMPIONSHIP" };
            for (int i = 0; i < 4; i++)
            {
                float y = 1f - (i+1f)/4f;
                var row = MakePanel(tierList, $"KitRow_{i}", new Rect(0, y, 1, 0.24f), RunCyraDesignSystem.PanelMid);
                MakeText(row, "Name", $"Kit Name {i+1}", 20, TextAlignmentOptions.MidlineLeft,  new Rect(0.04f,0,0.5f,1));
                MakeText(row, "Tier", tiers[i],          16, TextAlignmentOptions.MidlineRight, new Rect(0.55f,0,0.3f,1));
                MakeButton(row, "EquipBtn", "EQUIP",            new Rect(0.86f, 0.15f, 0.12f, 0.7f));
            }

            MakeButton(root, "BackBtn", "BACK", new Rect(0.05f, 0.01f, 0.4f, 0.06f));

            SavePrefab(root, "KitCustomiser");
        }

        // ── Stat Radar Chart ──────────────────────────────────────────────────────
        private static void CreateStatRadarChart()
        {
            var root = MakeCanvas("StatRadarChart", 600, 600);
            var bg   = MakePanel(root, "ChartBg", new Rect(0, 0, 1, 1), RunCyraDesignSystem.PanelMid);

            // Centre labels for 6 stats at hexagonal positions
            string[] stats = { "SPEED", "ENDURANCE", "REACTION", "STRENGTH", "TECHNIQUE", "MENTAL" };
            float[]  angles = { 90, 30, -30, -90, -150, 150 };
            for (int i = 0; i < 6; i++)
            {
                float a  = angles[i] * Mathf.Deg2Rad;
                float cx = 0.5f + Mathf.Cos(a) * 0.42f - 0.08f;
                float cy = 0.5f + Mathf.Sin(a) * 0.42f - 0.04f;
                MakeText(bg, stats[i], stats[i], 13, TextAlignmentOptions.Midline, new Rect(cx, cy, 0.16f, 0.08f));
            }

            MakeText(bg, "Title", "ATHLETE STATS", 20, TextAlignmentOptions.Top, new Rect(0, 0.92f, 1, 0.08f));
            // Note: actual radar polygon drawn by RadarChartRenderer MonoBehaviour at runtime

            SavePrefab(root, "StatRadarChart");
        }

        // ── Meet Results Table ────────────────────────────────────────────────────
        private static void CreateMeetResultsTable()
        {
            var root = MakeCanvas("MeetResultsTable", 1080, 1920);
            MakeText(root, "Title", "RESULTS", 36, TextAlignmentOptions.Top, new Rect(0, 0.93f, 1, 0.07f));

            var table = MakePanel(root, "Table", new Rect(0.02f, 0.08f, 0.96f, 0.84f), Color.clear);

            // Header row
            var hdr = MakePanel(table, "Header", new Rect(0, 0.94f, 1, 0.06f), RunCyraDesignSystem.BackgroundDeep);
            MakeText(hdr, "PlaceHdr",  "#",       16, TextAlignmentOptions.Midline, new Rect(0, 0, 0.08f, 1));
            MakeText(hdr, "NameHdr",   "ATHLETE", 16, TextAlignmentOptions.MidlineLeft, new Rect(0.09f, 0, 0.42f, 1));
            MakeText(hdr, "TimeHdr",   "TIME",    16, TextAlignmentOptions.Midline, new Rect(0.55f, 0, 0.22f, 1));
            MakeText(hdr, "WindHdr",   "WIND",    16, TextAlignmentOptions.Midline, new Rect(0.78f, 0, 0.12f, 1));
            MakeText(hdr, "BadgeHdr",  "",        16, TextAlignmentOptions.Midline, new Rect(0.90f, 0, 0.10f, 1));

            // 8 result rows
            for (int i = 0; i < 8; i++)
            {
                float y  = 1f - (i + 2f) / 10f;
                Color bg = i == 0 ? RunCyraDesignSystem.GoldAccent * 0.3f : RunCyraDesignSystem.PanelMid;
                var row  = MakePanel(table, $"Row_{i:00}", new Rect(0, y, 1, 0.09f), bg);
                MakeText(row, "Place", $"{i+1}.", 22, TextAlignmentOptions.Midline, new Rect(0, 0, 0.08f, 1));
                MakeText(row, "Name",  $"Athlete {i+1}", 20, TextAlignmentOptions.MidlineLeft, new Rect(0.09f, 0, 0.42f, 1));
                MakeText(row, "Time",  "10.00",  26, TextAlignmentOptions.Midline, new Rect(0.55f, 0, 0.22f, 1));
                MakeText(row, "Wind",  "+1.2",   16, TextAlignmentOptions.Midline, new Rect(0.78f, 0, 0.12f, 1));
                MakeText(row, "Badge", i == 0 ? "WR" : (i == 1 ? "PB" : ""), 15, TextAlignmentOptions.Midline, new Rect(0.90f, 0, 0.10f, 1));
            }

            MakeButton(root, "BackBtn", "CONTINUE", new Rect(0.15f, 0.01f, 0.70f, 0.06f));
            SavePrefab(root, "MeetResultsTable");
        }

        // ── Sponsor Card ──────────────────────────────────────────────────────────
        private static void CreateSponsorCard()
        {
            var root = MakeCanvas("SponsorCard", 900, 500);
            var bg   = MakePanel(root, "Card", new Rect(0.04f, 0.06f, 0.92f, 0.88f), RunCyraDesignSystem.BackgroundDeep);
            var logoZone = MakePanel(bg, "LogoZone", new Rect(0, 0.5f, 0.35f, 0.5f), RunCyraDesignSystem.PanelMid);
            MakeText(logoZone, "Logo", "SPONSOR\nLOGO", 18, TextAlignmentOptions.Midline, new Rect(0,0,1,1));
            MakeText(bg, "SponsorName", "RUNTECH ATHLETICS",   24, TextAlignmentOptions.TopLeft,    new Rect(0.38f, 0.7f, 0.60f, 0.28f));
            MakeText(bg, "Offer",       "$5,000 / SEASON\n+EQUIPMENT BONUS", 18, TextAlignmentOptions.TopLeft, new Rect(0.38f, 0.42f, 0.60f, 0.28f));
            MakeText(bg, "Requirement","REQUIRE: CONT. TIER · TOP 3",  14, TextAlignmentOptions.BottomLeft, new Rect(0.38f, 0.28f, 0.60f, 0.14f));
            MakeButton(bg, "AcceptBtn", "ACCEPT", new Rect(0.05f, 0.04f, 0.42f, 0.22f));
            MakeButton(bg, "DeclineBtn","DECLINE",new Rect(0.53f, 0.04f, 0.42f, 0.22f));
            SavePrefab(root, "SponsorCard");
        }

        // ── Athlete Profile Card ──────────────────────────────────────────────────
        private static void CreateAthleteProfileCard()
        {
            var root = MakeCanvas("AthleteProfileCard", 320, 480);
            var bg   = MakePanel(root, "Card", new Rect(0, 0, 1, 1), RunCyraDesignSystem.PanelMid);
            var avatar = MakePanel(bg, "AvatarZone", new Rect(0.1f, 0.52f, 0.80f, 0.44f), RunCyraDesignSystem.BackgroundDeep);
            MakeText(avatar, "AvatarPlaceholder", "ATHLETE\nAVATAR", 14, TextAlignmentOptions.Midline, new Rect(0,0,1,1));
            MakeText(bg, "Name",    "ATHLETE NAME", 20, TextAlignmentOptions.Top,     new Rect(0.05f, 0.38f, 0.90f, 0.14f));
            MakeText(bg, "Nation",  "ZZZ",          14, TextAlignmentOptions.Top,     new Rect(0.05f, 0.30f, 0.90f, 0.08f));
            MakeText(bg, "PBLabel", "100m PB",      13, TextAlignmentOptions.MidlineLeft,  new Rect(0.05f, 0.18f, 0.45f, 0.10f));
            MakeText(bg, "PBValue", "10.00",        20, TextAlignmentOptions.MidlineRight, new Rect(0.50f, 0.18f, 0.45f, 0.10f));
            MakeText(bg, "Rank",    "#1 WORLD",     16, TextAlignmentOptions.Midline, new Rect(0.05f, 0.06f, 0.90f, 0.10f));
            SavePrefab(root, "AthleteProfileCard");
        }

        // ── Loading Screen ────────────────────────────────────────────────────────
        private static void CreateLoadingScreen()
        {
            var root = MakeCanvas("LoadingScreen", 1080, 1920);
            var bg   = MakePanel(root, "Bg", new Rect(0, 0, 1, 1), RunCyraDesignSystem.BackgroundDeep);
            MakeText(bg, "Logo",    "RUNCYRA",       72, TextAlignmentOptions.Midline, new Rect(0, 0.52f, 1, 0.15f));
            MakeText(bg, "Subtitle","ATHLETICS CAREER", 24, TextAlignmentOptions.Top,  new Rect(0, 0.50f, 1, 0.05f));
            MakeBar(bg, "LoadBar", RunCyraDesignSystem.BroadcastPrimary, new Rect(0.10f, 0.42f, 0.80f, 0.018f));
            MakeText(bg, "Tip",    "TIP: Reaction times below 0.150s give you a speed advantage off the blocks.",
                                   18, TextAlignmentOptions.Top, new Rect(0.08f, 0.28f, 0.84f, 0.12f));
            SavePrefab(root, "LoadingScreen");
        }

        // ── Settings Panel ────────────────────────────────────────────────────────
        private static void CreateSettingsPanel()
        {
            var root = MakeCanvas("SettingsPanel", 1080, 1920);
            MakeText(root, "Title", "SETTINGS", 36, TextAlignmentOptions.Top, new Rect(0, 0.93f, 1, 0.07f));

            string[] sections = { "VISUAL QUALITY", "AUDIO", "CONTROLS", "ACCESSIBILITY" };
            for (int s = 0; s < 4; s++)
            {
                float y = 0.88f - s * 0.22f;
                var sec = MakePanel(root, $"Section_{s}", new Rect(0.04f, y - 0.20f, 0.92f, 0.21f), RunCyraDesignSystem.PanelMid);
                MakeText(sec, "SecTitle", sections[s], 20, TextAlignmentOptions.TopLeft, new Rect(0.02f, 0.75f, 0.96f, 0.25f));
                MakeText(sec, "Row1Label", "Option 1",  16, TextAlignmentOptions.MidlineLeft, new Rect(0.02f, 0.4f, 0.60f, 0.3f));
                MakeText(sec, "Row1Value", "HIGH",      16, TextAlignmentOptions.MidlineRight, new Rect(0.65f, 0.4f, 0.33f, 0.3f));
                MakeText(sec, "Row2Label", "Option 2",  16, TextAlignmentOptions.MidlineLeft, new Rect(0.02f, 0.05f, 0.60f, 0.3f));
                MakeText(sec, "Row2Value", "ON",        16, TextAlignmentOptions.MidlineRight, new Rect(0.65f, 0.05f, 0.33f, 0.3f));
            }

            MakeButton(root, "BackBtn", "SAVE & BACK", new Rect(0.15f, 0.01f, 0.70f, 0.06f));
            SavePrefab(root, "SettingsPanel");
        }

        // ── Factory helpers ───────────────────────────────────────────────────────
        private static GameObject MakeCanvas(string name, int w, int h)
        {
            var go       = new GameObject(name);
            var canvas   = go.AddComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler   = go.AddComponent<CanvasScaler>();
            scaler.uiScaleMode            = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution    = new Vector2(w, h);
            scaler.matchWidthOrHeight     = 0.5f;
            go.AddComponent<GraphicRaycaster>();
            return go;
        }

        private static GameObject MakePanel(GameObject parent, string name, Rect anchorRect, Color color)
        {
            var go  = new GameObject(name);
            go.transform.SetParent(parent.transform, false);
            var img = go.AddComponent<Image>();
            img.color = color;
            var rt  = go.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(anchorRect.x, anchorRect.y);
            rt.anchorMax = new Vector2(anchorRect.x + anchorRect.width, anchorRect.y + anchorRect.height);
            rt.offsetMin = rt.offsetMax = Vector2.zero;
            return go;
        }

        private static TMP_Text MakeText(GameObject parent, string name, string text, float fontSize,
                                          TextAlignmentOptions align, Rect anchorRect)
        {
            var go  = new GameObject(name);
            go.transform.SetParent(parent.transform, false);
            var tmp = go.AddComponent<TextMeshProUGUI>();
            tmp.text           = text;
            tmp.fontSize       = fontSize;
            tmp.alignment      = align;
            tmp.color          = Color.white;
            tmp.textWrappingMode = TextWrappingModes.Normal;
            var rt = go.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(anchorRect.x, anchorRect.y);
            rt.anchorMax = new Vector2(anchorRect.x + anchorRect.width, anchorRect.y + anchorRect.height);
            rt.offsetMin = rt.offsetMax = Vector2.zero;
            return tmp;
        }

        private static GameObject MakeBar(GameObject parent, string name, Color color, Rect anchorRect)
        {
            var go  = MakePanel(parent, name, anchorRect, color);
            return go;
        }

        private static Button MakeButton(GameObject parent, string name, string label, Rect anchorRect)
        {
            var go  = MakePanel(parent, name, anchorRect, RunCyraDesignSystem.BroadcastPrimary);
            var btn = go.AddComponent<Button>();
            MakeText(go, "Label", label, 20, TextAlignmentOptions.Midline, new Rect(0, 0, 1, 1));
            return btn;
        }

        private static void SavePrefab(GameObject root, string prefabName)
        {
            string path = $"{PREFAB_DIR}/{prefabName}.prefab";
            PrefabUtility.SaveAsPrefabAsset(root, path);
            Object.DestroyImmediate(root);
        }

        private static void EnsureDir(string path)
        {
            if (!Directory.Exists(path)) Directory.CreateDirectory(path);
        }
    }
}
#endif
