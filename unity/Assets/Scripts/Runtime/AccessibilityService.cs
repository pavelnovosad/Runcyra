using UnityEngine;
using TMPro;

namespace RunCyra.Core
{
    /// <summary>
    /// Accessibility service for RunCyra.
    ///
    /// Features:
    ///   Colorblind modes   : Protanopia, Deuteranopia, Tritanopia, Monochrome
    ///   Font scaling       : 80% / 100% / 120% / 150%
    ///   Motion reduction   : disables camera shake, particle flash, slow-motion
    ///   High contrast      : boosts UI element contrast ratios
    ///   Haptic feedback    : can be fully disabled
    ///   Tap zone size      : enlarge input zones for motor impairment
    ///   Screen reader hints: aria-style hint strings on UI elements
    ///   Subtitles          : enable/disable in-game commentary captions
    ///
    /// Colorblind remapping: shifts HUD colour palette so all information
    /// remains distinguishable. Applies via Shader.SetGlobalColor for
    /// performance (one set call affects all shaders using those properties).
    /// </summary>
    public class AccessibilityService : MonoBehaviour
    {
        public static AccessibilityService Instance { get; private set; }

        public enum ColorblindMode { None, Protanopia, Deuteranopia, Tritanopia, Monochrome }
        public enum FontScale       { Small = 80, Normal = 100, Large = 120, ExtraLarge = 150 }

        [Header("Current Settings")]
        public ColorblindMode colorblindMode  = ColorblindMode.None;
        public FontScale      fontScale        = FontScale.Normal;
        public bool           reducedMotion    = false;
        public bool           highContrast     = false;
        public bool           hapticsEnabled   = true;
        public bool           subtitlesEnabled = false;
        public float          tapZoneScale     = 1f;    // 1 = normal, 1.5 = 50% larger

        // ── Shader global property IDs ─────────────────────────────────────────────
        private static readonly int BroadcastPrimaryId  = Shader.PropertyToID("_GlobalBroadcastPrimary");
        private static readonly int DangerRedId         = Shader.PropertyToID("_GlobalDangerRed");
        private static readonly int SuccessGreenId      = Shader.PropertyToID("_GlobalSuccessGreen");
        private static readonly int GoldAccentId        = Shader.PropertyToID("_GlobalGoldAccent");

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            DontDestroyOnLoad(gameObject);
            LoadFromPrefs();
            ApplyAll();
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void SetColorblindMode(ColorblindMode mode)
        {
            colorblindMode = mode;
            PlayerPrefs.SetInt("a11y_colorblind", (int)mode);
            ApplyColorblindRemapping();
        }

        public void SetFontScale(FontScale scale)
        {
            fontScale = scale;
            PlayerPrefs.SetInt("a11y_font_scale", (int)scale);
            ApplyFontScale();
        }

        public void SetReducedMotion(bool reduced)
        {
            reducedMotion = reduced;
            PlayerPrefs.SetInt("a11y_reduced_motion", reduced ? 1 : 0);
            if (reduced)
            {
                // Restore normal time-scale if a slow-motion replay is running.
                if (Mathf.Abs(Time.timeScale - 1f) > 0.01f)
                    Time.timeScale = 1f;
            }
            // BroadcastCameraController respects AccessibilityService.Instance.AllowSlowMotion
            // and AllowCameraShake when building shots — no direct call needed here.
        }

        public void SetHighContrast(bool enabled)
        {
            highContrast = enabled;
            PlayerPrefs.SetInt("a11y_high_contrast", enabled ? 1 : 0);
            ApplyHighContrast();
        }

        public void SetHapticsEnabled(bool enabled)
        {
            hapticsEnabled = enabled;
            PlayerPrefs.SetInt("a11y_haptics", enabled ? 1 : 0);
        }

        public void SetSubtitlesEnabled(bool enabled)
        {
            subtitlesEnabled = enabled;
            PlayerPrefs.SetInt("a11y_subtitles", enabled ? 1 : 0);
        }

        public void SetTapZoneScale(float scale)
        {
            tapZoneScale = Mathf.Clamp(scale, 0.8f, 2.5f);
            PlayerPrefs.SetFloat("a11y_tap_zone", tapZoneScale);
        }

        public void ApplyAll()
        {
            ApplyColorblindRemapping();
            ApplyFontScale();
            ApplyHighContrast();
        }

        // ── Colorblind remapping ──────────────────────────────────────────────────
        private void ApplyColorblindRemapping()
        {
            Color primary, danger, success, gold;

            switch (colorblindMode)
            {
                case ColorblindMode.Protanopia:
                    // Red deficiency: shift red→yellow, keep blue/cyan
                    primary = RunCyraDesignSystem.BroadcastPrimary;    // cyan OK
                    danger  = new Color(0.90f, 0.80f, 0.00f);          // yellow instead of red
                    success = new Color(0.00f, 0.60f, 0.90f);          // blue instead of green
                    gold    = RunCyraDesignSystem.GoldAccent;
                    break;

                case ColorblindMode.Deuteranopia:
                    // Green deficiency: shift green→blue
                    primary = RunCyraDesignSystem.BroadcastPrimary;
                    danger  = new Color(0.95f, 0.40f, 0.00f);          // orange-red
                    success = new Color(0.00f, 0.55f, 0.95f);          // blue
                    gold    = RunCyraDesignSystem.GoldAccent;
                    break;

                case ColorblindMode.Tritanopia:
                    // Blue deficiency: shift blue→red/green
                    primary = new Color(0.95f, 0.50f, 0.00f);          // orange instead of cyan
                    danger  = new Color(0.90f, 0.10f, 0.30f);
                    success = new Color(0.10f, 0.85f, 0.10f);
                    gold    = new Color(0.60f, 0.40f, 0.00f);
                    break;

                case ColorblindMode.Monochrome:
                    primary = new Color(0.90f, 0.90f, 0.90f);
                    danger  = new Color(0.30f, 0.30f, 0.30f);
                    success = new Color(0.70f, 0.70f, 0.70f);
                    gold    = new Color(0.80f, 0.80f, 0.80f);
                    break;

                default:
                    primary = RunCyraDesignSystem.BroadcastPrimary;
                    danger  = RunCyraDesignSystem.DangerRed;
                    success = RunCyraDesignSystem.SuccessGreen;
                    gold    = RunCyraDesignSystem.GoldAccent;
                    break;
            }

            Shader.SetGlobalColor(BroadcastPrimaryId, primary);
            Shader.SetGlobalColor(DangerRedId,        danger);
            Shader.SetGlobalColor(SuccessGreenId,     success);
            Shader.SetGlobalColor(GoldAccentId,       gold);
        }

        // ── Font scale ────────────────────────────────────────────────────────────
        // Cache original design sizes so repeated calls always multiply from the baseline.
        private readonly System.Collections.Generic.Dictionary<TMP_Text, float> _originalFontSizes
            = new System.Collections.Generic.Dictionary<TMP_Text, float>();

        private void ApplyFontScale()
        {
            float multiplier = (int)fontScale / 100f;
            var allTMP = FindObjectsByType<TMP_Text>();
            foreach (var t in allTMP)
            {
                if (t == null) continue;

                // Record original size the first time we see this text component.
                if (!_originalFontSizes.TryGetValue(t, out float orig))
                {
                    orig = t.fontSize;
                    _originalFontSizes[t] = orig;
                }

                // Always scale from the original design size, not the current (already-scaled) size.
                t.fontSize = Mathf.Clamp(orig * multiplier, 10f, 80f);
            }

            // Purge stale entries (destroyed objects) to avoid memory leak.
            var stale = new System.Collections.Generic.List<TMP_Text>();
            foreach (var kv in _originalFontSizes)
                if (kv.Key == null) stale.Add(kv.Key);
            foreach (var k in stale) _originalFontSizes.Remove(k);
        }

        // ── High contrast ─────────────────────────────────────────────────────────
        private void ApplyHighContrast()
        {
            if (!highContrast) return;
            // Boost UI panel contrast by making backgrounds very dark
            // and text very bright — handled via shader global tint
            Shader.SetGlobalFloat("_UIContrastBoost", highContrast ? 1.4f : 1.0f);
        }

        // ── Motion reduction helpers ───────────────────────────────────────────────
        public bool AllowCameraShake    => !reducedMotion;
        public bool AllowSlowMotion     => !reducedMotion;
        public bool AllowParticleFlash  => !reducedMotion;
        public bool AllowHaptic         => hapticsEnabled;
        public bool ShowSubtitles       => subtitlesEnabled;
        public float TapZoneMultiplier  => tapZoneScale;

        // ── PlayerPrefs persistence ───────────────────────────────────────────────
        private void LoadFromPrefs()
        {
            colorblindMode   = (ColorblindMode)PlayerPrefs.GetInt("a11y_colorblind",    0);
            fontScale        = (FontScale)     PlayerPrefs.GetInt("a11y_font_scale",    100);
            reducedMotion    =                 PlayerPrefs.GetInt("a11y_reduced_motion", 0) == 1;
            highContrast     =                 PlayerPrefs.GetInt("a11y_high_contrast",  0) == 1;
            hapticsEnabled   =                 PlayerPrefs.GetInt("a11y_haptics",         1) == 1;
            subtitlesEnabled =                 PlayerPrefs.GetInt("a11y_subtitles",       0) == 1;
            tapZoneScale     =                 PlayerPrefs.GetFloat("a11y_tap_zone",     1f);
        }

        // ── Screen reader hint ─────────────────────────────────────────────────────
        /// <summary>Returns a human-readable description for screen readers.</summary>
        public static string GetHint(string uiElementId) => uiElementId switch
        {
            // General race controls
            "btn_race"             => "Start race button",
            "btn_train"            => "Go to training selection",
            "btn_calendar"         => "Open season calendar",
            "timer"                => "Race timer, updating live",
            "rhythm_bar"           => "Stride rhythm indicator",
            "speed_bar"            => "Current speed in metres per second",
            "fatigue_bar"          => "Energy remaining as a percentage",
            // Field event elements
            "approach_run_bar"     => "Approach run rhythm indicator — tap in sync with the beats",
            "board_marker"         => "Takeoff board marker — tap exactly as your foot hits the white line",
            "flight_arc"           => "Flight arc indicator — showing your jump trajectory",
            "landing_marker"       => "Landing tap zone — tap within the window to maximise your mark",
            "attempt_counter"      => "Current attempt number out of the maximum allowed",
            "field_distance"       => "Jump distance in metres for this attempt",
            "field_session_best"   => "Your best distance in this session",
            "field_wind_reading"   => "Wind speed in metres per second — positive is headwind",
            "field_foul_indicator" => "Foul indicator — your foot crossed the takeoff board",
            "field_pb_badge"       => "Personal best badge — this attempt beat your career record",
            "field_scoreboard"     => "Field event scoreboard showing all athletes and their best distances",
            // TJ-specific
            "tj_hop_bar"           => "Hop phase tap window — land on the same foot",
            "tj_step_bar"          => "Step phase tap window — land on the opposite foot",
            "tj_jump_bar"          => "Jump phase tap window — drive heels forward into the pit",
            _                      => uiElementId,
        };
    }
}
