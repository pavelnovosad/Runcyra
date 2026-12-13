using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Custom Stadium Architecture & Tartan Surface Builder.
    /// Customizes athletic track themes (Berlin Blue, Paris Purple, Tokyo Red, Midnight Onyx, Emerald Green),
    /// spectator stand tiers, 360-degree LED ribbon animations, and sponsor banner placements.
    /// </summary>
    public class StadiumCustomizerTrackBuilderService : MonoBehaviour
    {
        public enum TartanColorTheme
        {
            BerlinBlue,        // Iconic Olympic Blue (Olympiastadion Berlin)
            ParisPurple,       // Avant-Garde Lavender Purple (Stade de France 2024)
            TokyoClassicRed,   // Traditional Terracotta Brick Red (National Stadium Tokyo)
            MidnightOnyx,      // Stealth High-Contrast Carbon Black & Neon Cyan
            EmeraldGreen       // Forest Emerald Green (Hayward Field Eugene)
        }

        public enum StadiumArchitectureTier
        {
            LocalClub5k,
            NationalArena25k,
            ContinentalBowl50k,
            DiamondMegastructure90k
        }

        [System.Serializable]
        public struct StadiumCustomStyle
        {
            public TartanColorTheme theme;
            public StadiumArchitectureTier architectureTier;
            public Color trackMainColor;
            public Color trackInfieldColor;
            public Color laneLineColor;
            public Color stadiumSeatColor;
            public Color ledRibbonGlowColor;
            public float surfaceRoughnessPbr;
            public float surfaceMetallicPbr;
            public string themeDisplayName;
        }

        /// <summary>
        /// Pure static factory creating PBR material and visual parameters for any stadium configuration.
        /// </summary>
        public static StadiumCustomStyle BuildStadiumStyle(TartanColorTheme theme, StadiumArchitectureTier tier)
        {
            Color mainTrack;
            Color infield;
            Color lines;
            Color ledGlow;
            string name;

            switch (theme)
            {
                case TartanColorTheme.BerlinBlue:
                    mainTrack = new Color(0.0f, 0.40f, 0.80f);
                    infield = new Color(0.0f, 0.52f, 0.95f);
                    lines = Color.white;
                    ledGlow = new Color(0.0f, 0.82f, 0.98f);
                    name = "Berlin Olympiastadion Blue";
                    break;

                case TartanColorTheme.ParisPurple:
                    mainTrack = new Color(0.48f, 0.30f, 0.62f);
                    infield = new Color(0.62f, 0.45f, 0.78f);
                    lines = new Color(0.95f, 0.90f, 1.0f);
                    ledGlow = new Color(0.85f, 0.45f, 0.95f);
                    name = "Paris 2024 Stade Lavender";
                    break;

                case TartanColorTheme.TokyoClassicRed:
                    mainTrack = new Color(0.70f, 0.14f, 0.14f);
                    infield = new Color(0.80f, 0.22f, 0.22f);
                    lines = Color.white;
                    ledGlow = new Color(1.0f, 0.84f, 0.0f);
                    name = "Tokyo Classic Terracotta Red";
                    break;

                case TartanColorTheme.MidnightOnyx:
                    mainTrack = new Color(0.10f, 0.10f, 0.14f);
                    infield = new Color(0.15f, 0.15f, 0.20f);
                    lines = new Color(0.0f, 0.82f, 0.98f);
                    ledGlow = new Color(0.0f, 0.95f, 0.85f);
                    name = "Midnight Stealth Onyx";
                    break;

                case TartanColorTheme.EmeraldGreen:
                default:
                    mainTrack = new Color(0.11f, 0.54f, 0.35f);
                    infield = new Color(0.18f, 0.68f, 0.44f);
                    lines = new Color(1.0f, 0.95f, 0.80f);
                    ledGlow = new Color(0.30f, 0.90f, 0.50f);
                    name = "Hayward Field Emerald Green";
                    break;
            }

            Color seatColor = tier switch
            {
                StadiumArchitectureTier.LocalClub5k => new Color(0.3f, 0.3f, 0.35f),
                StadiumArchitectureTier.NationalArena25k => new Color(0.15f, 0.25f, 0.45f),
                StadiumArchitectureTier.ContinentalBowl50k => new Color(0.6f, 0.15f, 0.15f),
                StadiumArchitectureTier.DiamondMegastructure90k => new Color(0.08f, 0.08f, 0.12f),
                _ => Color.gray
            };

            return new StadiumCustomStyle
            {
                theme = theme,
                architectureTier = tier,
                trackMainColor = mainTrack,
                trackInfieldColor = infield,
                laneLineColor = lines,
                stadiumSeatColor = seatColor,
                ledRibbonGlowColor = ledGlow,
                surfaceRoughnessPbr = 0.62f,
                surfaceMetallicPbr = 0.05f,
                themeDisplayName = name
            };
        }
    }
}
