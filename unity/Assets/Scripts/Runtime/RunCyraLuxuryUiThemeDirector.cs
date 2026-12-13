using System;
using UnityEngine;

namespace RunCyra.UI
{
    /// <summary>
    /// AAA Luxury Glassmorphic UI Theme & Rolling Odometer Counter Director.
    /// Manages luxury dark-mode design tokens (Onyx, Olympic Gold, Broadcast Cyan),
    /// frosted glass panel blur and specular rim highlights, and smooth currency odometer rolling interpolation.
    /// </summary>
    public class RunCyraLuxuryUiThemeDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct GlassmorphicPanelStyle
        {
            public Color backgroundFill;         // Semi-transparent dark slate
            public Color borderRimColor;         // Subtle glowing specular rim
            public float backdropBlurRadius;     // 12px to 28px
            public float cornerRadius;           // 14px to 20px
            public float shadowElevation;        // Ambient drop shadow
            public string stylePresetLabel;
        }

        /// <summary>
        /// Pure static calculation of animated odometer rolling digit values.
        /// </summary>
        public static long InterpolateCurrencyOdometer(long currentDisplayed, long targetAmount, float deltaTime, float speedMultiplier = 8f)
        {
            if (currentDisplayed == targetAmount) return targetAmount;

            float step = (targetAmount - currentDisplayed) * Mathf.Clamp01(deltaTime * speedMultiplier);
            if (Mathf.Abs(step) < 1f)
            {
                return targetAmount;
            }

            return currentDisplayed + (long)Mathf.Round(step);
        }

        /// <summary>
        /// Pure static style provider for glassmorphic cards.
        /// </summary>
        public static GlassmorphicPanelStyle GetGlassStyle(bool isHighlightedGold = false)
        {
            Color bg = new Color(0.06f, 0.08f, 0.12f, 0.78f); // Frosted Onyx Glass
            Color rim = isHighlightedGold
                ? new Color(1.0f, 0.84f, 0.0f, 0.65f) // Glowing Gold Rim
                : new Color(0.0f, 0.82f, 0.98f, 0.35f); // Electric Cyan Rim

            return new GlassmorphicPanelStyle
            {
                backgroundFill = bg,
                borderRimColor = rim,
                backdropBlurRadius = 18f,
                cornerRadius = 16f,
                shadowElevation = 8f,
                stylePresetLabel = isHighlightedGold ? "Gold Luxury Glass" : "Frosted Cyan Glass"
            };
        }
    }
}
