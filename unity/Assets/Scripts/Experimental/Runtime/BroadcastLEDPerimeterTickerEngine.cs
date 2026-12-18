using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Animated Broadcast LED Perimeter Ribbon & Timing Ticker Engine.
    /// Drives high-intensity LED ribbon billboards around the 400m oval:
    /// Live race split times, official timing sponsor tickers, speed pulse chevrons,
    /// and stadium-wide world record flashing animations.
    /// </summary>
    public class BroadcastLEDPerimeterTickerEngine : MonoBehaviour
    {
        public enum RibbonMode
        {
            SponsorRotation,
            LiveRaceTimingTicker,
            WorldRecordPaceAlert,
            ChampionshipVictoryGold
        }

        [System.Serializable]
        public struct LedRibbonState
        {
            public RibbonMode currentMode;
            public string headlineText;          // e.g. "OMEGA OFFICIAL TIMING | LEADER: 9.68s"
            public Color primaryLedColor;
            public Color secondaryAccentColor;
            public float scrollSpeedUv;          // Horizontal texture scroll rate
            public float emissionIntensityNits;  // Emissive bloom brightness
            public bool isFlashingStrobe;
            public string statusSummary;
        }

        /// <summary>
        /// Pure static evaluation of perimeter LED ribbon state based on race context.
        /// </summary>
        public static LedRibbonState EvaluateRibbon(
            RibbonMode mode,
            float elapsedRaceTimeSec,
            bool isUnderWorldRecordPace,
            string leaderAthleteName)
        {
            string text;
            Color primary;
            Color accent;
            float scroll = 0.25f;
            float nits = 1.2f;
            bool strobe = false;

            if (isUnderWorldRecordPace)
            {
                mode = RibbonMode.WorldRecordPaceAlert;
            }

            switch (mode)
            {
                case RibbonMode.WorldRecordPaceAlert:
                    text = $"⚡ WORLD RECORD PACE ⚡ {leaderAthleteName.ToUpperInvariant()} - DELTA -0.08s ⚡";
                    primary = new Color(1.0f, 0.05f, 0.05f, 1.0f); // Pulsing Red/Yellow
                    accent = new Color(1.0f, 0.85f, 0.0f, 1.0f);
                    scroll = 0.85f;
                    nits = 2.8f;
                    strobe = true;
                    break;

                case RibbonMode.ChampionshipVictoryGold:
                    text = $"🏆 DIAMOND LEAGUE CHAMPION: {leaderAthleteName.ToUpperInvariant()} 🏆";
                    primary = new Color(1.0f, 0.80f, 0.15f, 1.0f); // Gold
                    accent = new Color(0.95f, 0.95f, 0.95f, 1.0f);
                    scroll = 0.40f;
                    nits = 2.2f;
                    strobe = false;
                    break;

                case RibbonMode.LiveRaceTimingTicker:
                    int secs = Mathf.FloorToInt(elapsedRaceTimeSec);
                    int centis = Mathf.FloorToInt((elapsedRaceTimeSec - secs) * 100f);
                    text = $"OFFICIAL TIMING ⏱️ {secs:00}:{centis:00} | 1. {leaderAthleteName.ToUpperInvariant()}";
                    primary = new Color(0.0f, 0.82f, 0.98f, 1.0f); // Broadcast Cyan
                    accent = Color.white;
                    scroll = 0.15f;
                    nits = 1.6f;
                    break;

                case RibbonMode.SponsorRotation:
                default:
                    text = "WORLD ATHLETICS • WANDA DIAMOND LEAGUE • OMEGA • PUMA • NIKE";
                    primary = new Color(0.90f, 0.90f, 0.90f, 1.0f);
                    accent = new Color(0.15f, 0.45f, 0.90f, 1.0f);
                    scroll = 0.20f;
                    nits = 1.0f;
                    break;
            }

            return new LedRibbonState
            {
                currentMode = mode,
                headlineText = text,
                primaryLedColor = primary,
                secondaryAccentColor = accent,
                scrollSpeedUv = scroll,
                emissionIntensityNits = nits,
                isFlashingStrobe = strobe,
                statusSummary = $"LED [{mode}]: {text} (Nits: {nits:F1})"
            };
        }
    }
}
