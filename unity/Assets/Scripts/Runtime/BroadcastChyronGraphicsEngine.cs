using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA World Athletics Broadcast Lower-Third Chyron & Scorebug Graphics Engine.
    /// Drives broadcast television overlay lower-thirds: Athlete intro titlecards with country flags,
    /// PB/SB stats, live speed trap radar (km/h), reaction time badges, and Olympic split deltas.
    /// </summary>
    public class BroadcastChyronGraphicsEngine : MonoBehaviour
    {
        public enum ChyronGraphicType
        {
            AthleteIntroCard,
            ReactionTimeBadge,
            SpeedTrapRadar,
            SectorSplitDelta,
            OfficialResultsBug
        }

        [System.Serializable]
        public struct ChyronOverlayPayload
        {
            public ChyronGraphicType graphicType;
            public string topHeaderTitle;        // e.g. "MEN'S 100M FINAL • LANE 4"
            public string primaryAthleteName;    // "David SPEED"
            public string countryIsoCode;        // "CZE"
            public string statsLineText;         // "PB: 9.72s | SB: 9.78s | WR #2"
            public string dynamicBadgeValue;     // "RT: 0.132s" or "44.2 km/h"
            public Color statusBadgeColor;       // Green for leading / fast RT, Red for slow
            public bool isVisibleOnScreen;
        }

        /// <summary>
        /// Pure static generator of broadcast lower-third chyron graphics payloads.
        /// </summary>
        public static ChyronOverlayPayload GenerateChyron(
            ChyronGraphicType type,
            string athleteName,
            string countryIso,
            float pbSeconds,
            float sbSeconds,
            int worldRank,
            float liveSpeedKmh = 0f,
            float reactionTimeMs = 0f,
            float splitDeltaSeconds = 0f)
        {
            string header = "WORLD ATHLETICS CHAMPIONSHIPS";
            string stats = $"PB: {pbSeconds:F2}s | SB: {sbSeconds:F2}s | World #{worldRank}";
            string badge = "";
            Color badgeColor = new Color(0.18f, 0.85f, 0.35f, 1.0f); // Default Broadcast Green

            switch (type)
            {
                case ChyronGraphicType.ReactionTimeBadge:
                    header = "REACTION TIME ANALYSIS";
                    badge = $"RT: {reactionTimeMs:F0}ms";
                    badgeColor = reactionTimeMs < 140f
                        ? new Color(0.18f, 0.85f, 0.35f, 1.0f) // Super fast green
                        : new Color(0.95f, 0.65f, 0.15f, 1.0f); // Average orange
                    break;

                case ChyronGraphicType.SpeedTrapRadar:
                    header = "SPEED TRAP • 60M MAXIMUM VELOCITY";
                    badge = $"{liveSpeedKmh:F1} km/h";
                    badgeColor = new Color(0.0f, 0.82f, 0.98f, 1.0f); // Cyan
                    break;

                case ChyronGraphicType.SectorSplitDelta:
                    header = "SECTOR 2 SPLIT (60M)";
                    string sign = splitDeltaSeconds <= 0f ? "" : "+";
                    badge = $"{sign}{splitDeltaSeconds:F2}s";
                    badgeColor = splitDeltaSeconds <= 0f
                        ? new Color(0.18f, 0.85f, 0.35f, 1.0f)
                        : new Color(0.95f, 0.20f, 0.15f, 1.0f);
                    break;

                case ChyronGraphicType.AthleteIntroCard:
                default:
                    header = "MEN'S 100M FINAL";
                    badge = $"WR #{worldRank}";
                    break;
            }

            return new ChyronOverlayPayload
            {
                graphicType = type,
                topHeaderTitle = header,
                primaryAthleteName = athleteName ?? "Athlete",
                countryIsoCode = countryIso ?? "CZE",
                statsLineText = stats,
                dynamicBadgeValue = badge,
                statusBadgeColor = badgeColor,
                isVisibleOnScreen = true
            };
        }
    }
}
