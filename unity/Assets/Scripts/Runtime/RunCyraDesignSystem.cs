using UnityEngine;

/// <summary>
/// RunCyra Visual Identity — single source of truth for colours, spacing, and material values.
/// All runtime UI and world-building code should reference these constants instead of hard-coding values.
/// Items 1-100 of the RunCyra upgrade plan (Visual Direction and Art Pillars).
/// </summary>
public static class RunCyraDesignSystem
{
    // ── CORE PALETTE ─────────────────────────────────────────────────────────
    // UI Charcoal family  (dark panels, overlays)
    public static readonly Color PanelDark      = new Color(0.08f, 0.09f, 0.10f, 0.92f);
    public static readonly Color PanelMid       = new Color(0.12f, 0.13f, 0.15f, 0.88f);
    public static readonly Color PanelLight     = new Color(0.18f, 0.20f, 0.23f, 0.82f);

    // Broadcast accent family (cyan / electric blue — timers, HUD bars, split markers)
    public static readonly Color BroadcastPrimary   = new Color(0.00f, 0.82f, 0.98f, 1.00f);
    public static readonly Color BroadcastSecondary = new Color(0.00f, 0.62f, 0.88f, 1.00f);
    public static readonly Color BroadcastDim       = new Color(0.00f, 0.45f, 0.65f, 1.00f);

    // Prestige accent family (gold — medals, achievements, world-tier, prestige rank)
    public static readonly Color PrestigeGold       = new Color(0.98f, 0.82f, 0.22f, 1.00f);
    public static readonly Color PrestigeSilver     = new Color(0.80f, 0.83f, 0.86f, 1.00f);
    public static readonly Color PrestigeBronze     = new Color(0.85f, 0.58f, 0.28f, 1.00f);

    // Race urgency family (red — fatigue, DQ, warnings)
    public static readonly Color UrgencyHigh    = new Color(0.98f, 0.22f, 0.18f, 1.00f);
    public static readonly Color UrgencyMid     = new Color(0.98f, 0.52f, 0.14f, 1.00f);
    public static readonly Color UrgencyLow     = new Color(0.98f, 0.75f, 0.14f, 1.00f);

    // Track surface
    public static readonly Color TrackDry       = new Color(0.78f, 0.32f, 0.18f, 1.00f);   // burnt-sienna tartan
    public static readonly Color TrackWet       = new Color(0.55f, 0.22f, 0.12f, 1.00f);   // darkened wet
    public static readonly Color LaneLine       = new Color(0.97f, 0.97f, 0.97f, 1.00f);   // bright white lane lines
    public static readonly Color InfieldGrass   = new Color(0.22f, 0.46f, 0.18f, 1.00f);   // maintained turf

    // Architecture
    public static readonly Color ConcreteDay    = new Color(0.74f, 0.72f, 0.70f, 1.00f);
    public static readonly Color ConcreteRain   = new Color(0.52f, 0.51f, 0.50f, 1.00f);
    public static readonly Color MetalDay       = new Color(0.76f, 0.78f, 0.80f, 1.00f);
    public static readonly Color MetalNight     = new Color(0.38f, 0.40f, 0.44f, 1.00f);
    public static readonly Color GlassBright    = new Color(0.68f, 0.84f, 0.92f, 0.55f);
    public static readonly Color GlassOvercast  = new Color(0.54f, 0.62f, 0.70f, 0.48f);

    // Seating bowl tiers
    public static readonly Color SeatLower      = new Color(0.22f, 0.30f, 0.62f, 1.00f);   // deep blue lower
    public static readonly Color SeatMiddle     = new Color(0.16f, 0.22f, 0.50f, 1.00f);
    public static readonly Color SeatUpper      = new Color(0.12f, 0.16f, 0.38f, 1.00f);

    // ── MEET TIER IDENTITIES ──────────────────────────────────────────────────
    public static readonly Color MeetTierLocal      = new Color(0.40f, 0.62f, 0.40f, 1.00f);   // grass green
    public static readonly Color MeetTierRegional   = new Color(0.82f, 0.55f, 0.18f, 1.00f);   // regional amber
    public static readonly Color MeetTierNational   = new Color(0.22f, 0.52f, 0.82f, 1.00f);   // national blue
    public static readonly Color MeetTierContinental= new Color(0.62f, 0.22f, 0.82f, 1.00f);   // continental purple
    public static readonly Color MeetTierWorld      = new Color(0.98f, 0.72f, 0.08f, 1.00f);   // world gold
    public static readonly Color MeetTierDiamond    = new Color(0.55f, 0.90f, 1.00f, 1.00f);   // diamond cyan

    // ── TYPOGRAPHY SCALE (font sizes) ────────────────────────────────────────
    public const int FontSizeDisplay   = 52;   // finish time hero number
    public const int FontSizeHeadline  = 36;   // event name, result headline
    public const int FontSizeBody      = 24;   // standard HUD copy
    public const int FontSizeCaption   = 18;   // labels, splits, weather
    public const int FontSizeTiny      = 14;   // secondary info, legal

    // ── SPACING ──────────────────────────────────────────────────────────────
    public const float SpacingTight    = 4f;
    public const float SpacingBase     = 8f;
    public const float SpacingMid      = 16f;
    public const float SpacingLoose    = 24f;
    public const float SpacingSection  = 40f;

    // ── HUD LAYOUT CONSTANTS ─────────────────────────────────────────────────
    public const float HudTopBannerHeight    = 52f;
    public const float HudBottomBarHeight    = 72f;
    public const float HudSideStatWidth      = 180f;
    public const float HudTimerFontSize      = 48f;
    public const float HudMobileScaleFactor  = 0.82f;

    // ── MATERIAL VALUES (for procedural/scripted materials) ──────────────────
    // Tartan track
    public const float TrackDrySmoothness    = 0.42f;
    public const float TrackWetSmoothness    = 0.74f;
    public const float TrackMetallic         = 0.04f;

    // Lane lines
    public const float LaneLineBrightness    = 0.96f;   // avoid blow-out

    // Concrete
    public const float ConcreteAlbedo        = 0.58f;
    public const float ConcreteRoughness     = 0.86f;

    // Metal (dark structural)
    public const float DarkMetalAlbedo       = 0.12f;
    public const float DarkMetalSmoothness   = 0.58f;

    // Metal (brushed highlight)
    public const float BrushedMetalAlbedo    = 0.62f;
    public const float BrushedMetalSmoothness= 0.72f;

    // Glass
    public const float GlassTint            = 0.55f;   // alpha
    public const float GlassSmoothness      = 0.94f;

    // Gold accents
    public const float GoldRoughness         = 0.22f;
    public const float GoldMetallic          = 0.88f;

    // Emissive
    public const float EmissiveBloomLow      = 0.8f;
    public const float EmissiveBloomMid      = 2.2f;
    public const float EmissiveBloomHigh     = 5.0f;

    // ── WEATHER COLOR GRADING ─────────────────────────────────────────────────
    public static readonly Color GradingClearDay    = new Color(1.04f, 1.01f, 0.96f, 1f);   // slightly warm
    public static readonly Color GradingDusk        = new Color(1.10f, 0.78f, 0.58f, 1f);   // warm golden
    public static readonly Color GradingNight       = new Color(0.72f, 0.82f, 1.04f, 1f);   // cool blue
    public static readonly Color GradingRain        = new Color(0.84f, 0.88f, 0.96f, 1f);   // desaturated cool
    public static readonly Color GradingCold        = new Color(0.90f, 0.94f, 1.06f, 1f);   // crisp cool
    public static readonly Color GradingHeat        = new Color(1.06f, 0.98f, 0.82f, 1f);   // heavy warm

    public static readonly float FogDensityClearDay     = 0.0030f;
    public static readonly float FogDensityDusk         = 0.0055f;
    public static readonly float FogDensityNight        = 0.0080f;
    public static readonly float FogDensityRain         = 0.0140f;
    public static readonly float FogDensityCold         = 0.0060f;
    public static readonly float FogDensityHeat         = 0.0045f;

    // ── MEET TIER COLOR LOOKUP ────────────────────────────────────────────────
    // ToLowerInvariant guards against capitalised tier strings (e.g. "Diamond" vs "diamond").
    public static Color MeetTierColor(string tier) => tier?.ToLowerInvariant() switch
    {
        "diamond"       => MeetTierDiamond,
        "world"         => MeetTierWorld,
        "continental"   => MeetTierContinental,
        "national"      => MeetTierNational,
        "regional"      => MeetTierRegional,
        _               => MeetTierLocal,
    };

    // ── FATIGUE / MOMENTUM SCREEN MOOD ───────────────────────────────────────
    public static Color FatigueMoodTint(float fatigue01) =>
        Color.Lerp(Color.white, new Color(0.78f, 0.62f, 0.62f, 1f), Mathf.Clamp01(fatigue01));

    public static Color MomentumMoodTint(float momentum01) =>
        Color.Lerp(Color.white, new Color(0.72f, 0.92f, 1.00f, 1f), Mathf.Clamp01(momentum01));

    // ── ALIASES (for backwards-compatibility with other services) ────────────
    public static readonly Color GoldAccent    = PrestigeGold;
    public static readonly Color DangerRed     = UrgencyHigh;
    public static readonly Color SuccessGreen  = new Color(0.10f, 0.88f, 0.32f, 1.00f);
    public static readonly Color BackgroundDeep= new Color(0.05f, 0.06f, 0.07f, 0.96f);

    // ── KIT RARITY COLOURS ────────────────────────────────────────────────────
    public static readonly Color RarityCommon       = new Color(0.70f, 0.72f, 0.74f, 1f);
    public static readonly Color RarityRare         = new Color(0.22f, 0.62f, 0.98f, 1f);
    public static readonly Color RarityEpic         = new Color(0.72f, 0.22f, 0.98f, 1f);
    public static readonly Color RarityChampionship = new Color(0.98f, 0.82f, 0.22f, 1f);

    public static Color RarityColor(string rarity) => rarity?.ToLowerInvariant() switch
    {
        "epic"           => RarityEpic,
        "rare"           => RarityRare,
        "championship"   => RarityChampionship,
        _                => RarityCommon,
    };

    // ── RHYTHM / PACE QUALITY COLOURS ─────────────────────────────────────────
    public static Color RhythmColor(float tapQuality01) => tapQuality01 switch
    {
        >= 0.82f => new Color(0.22f, 0.98f, 0.62f, 1f),   // elite green
        >= 0.58f => BroadcastPrimary,                       // locked cyan
        >= 0.35f => UrgencyLow,                             // searching amber
        _        => UrgencyHigh,                            // off red
    };

    // ── SAFE AREA HELPERS ─────────────────────────────────────────────────────
    // Minimum touch target size for mobile (44pt × 44pt Apple HIG)
    public const float MinTouchTargetPx = 88f;   // 44pt × 2x screen

    // ── SIGN SCALE GUIDE ──────────────────────────────────────────────────────
    public const float SignScaleLarge   = 3.5f;   // stadium naming, hero sign
    public const float SignScaleMid     = 2.0f;   // zone entrance, district ID
    public const float SignScaleSmall   = 0.9f;   // gate number, marshal station

    // ── ARCHITECTURE PROPORTION GUIDE ─────────────────────────────────────────
    public const float FacadeFinSpacing = 3.2f;
    public const float VomitoryWidth    = 4.8f;
    public const float SeatRowDepth     = 0.80f;
    public const float SeatRowRise      = 0.34f;
    public const float FloodlightHeight = 28f;

    // ── CROWD DISTRIBUTION ───────────────────────────────────────────────────
    public const float CrowdColorSaturationLow  = 0.35f;
    public const float CrowdColorSaturationHigh = 0.72f;
    public const float CrowdDensityLocal        = 0.40f;
    public const float CrowdDensityNational     = 0.72f;
    public const float CrowdDensityWorld        = 1.00f;

    // ── EMISSIVE USAGE GUIDE ─────────────────────────────────────────────────
    // Only these objects should use emissive: sponsor boards, floodlights, LED ribbon,
    // scoreboard, start-signal lights, finish flash, daily-challenge kiosk.
    // Never use emissive on: seating, concrete, grass, athlete body.
    public const float SponsorBoardEmissive      = 1.8f;
    public const float FloodlightEmissive        = 4.2f;
    public const float LEDRibbonEmissive         = 2.6f;
    public const float StartSignalGreenEmissive  = 3.2f;
    public const float FinishFlashEmissive       = 5.0f;
    public const float KioskEmissive             = 1.4f;
}
