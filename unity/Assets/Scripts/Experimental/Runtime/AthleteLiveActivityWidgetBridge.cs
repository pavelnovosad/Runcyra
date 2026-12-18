using System;
using UnityEngine;

namespace RunCyra.Bridge
{
    /// <summary>
    /// AAA Mobile Live Activity & Desktop Widget State Serializer Bridge.
    /// Serializes real-time athlete recovery status, next Diamond League countdown timers,
    /// and daily training challenges into JSON payloads for iOS Dynamic Island and Android Glance widgets.
    /// </summary>
    public class AthleteLiveActivityWidgetBridge : MonoBehaviour
    {
        [System.Serializable]
        public struct LiveWidgetPayload
        {
            public string athleteName;
            public int staminaPercent;
            public string recoveryStateLabel;     // "Fully Recovered", "Resting (45m)", "Exhausted"
            public string nextMeetCity;
            public string nextMeetCountdownText;
            public int worldRankingPosition;
            public string dailyQuestTitle;
            public float dailyQuestProgress01;
            public string widgetColorHex;
        }

        /// <summary>
        /// Pure static serializer creating structured widget state payload.
        /// </summary>
        public static LiveWidgetPayload BuildWidgetPayload(
            string athleteName,
            float currentStamina,
            float maxStamina,
            string nextMeetCity,
            int secondsToNextMeet,
            int rankingPos,
            string dailyQuest,
            float questProgress01)
        {
            int staminaPct = Mathf.Clamp(Mathf.RoundToInt((currentStamina / Mathf.Max(1f, maxStamina)) * 100f), 0, 100);
            
            string recoveryLabel;
            string colorHex;

            if (staminaPct >= 90)
            {
                recoveryLabel = "Peak Condition (100%)";
                colorHex = "#00D1FA"; // Broadcast Cyan
            }
            else if (staminaPct >= 50)
            {
                recoveryLabel = $"Recovering ({staminaPct}%)";
                colorHex = "#2ECC71"; // Green
            }
            else
            {
                recoveryLabel = $"Exhausted ({staminaPct}%)";
                colorHex = "#E74C3C"; // Red
            }

            int hours = secondsToNextMeet / 3600;
            int mins = (secondsToNextMeet % 3600) / 60;
            string countdown = hours > 0 ? $"{hours}h {mins}m" : $"{mins} mins";

            return new LiveWidgetPayload
            {
                athleteName = string.IsNullOrEmpty(athleteName) ? "RunCyra Athlete" : athleteName,
                staminaPercent = staminaPct,
                recoveryStateLabel = recoveryLabel,
                nextMeetCity = nextMeetCity ?? "Monaco",
                nextMeetCountdownText = countdown,
                worldRankingPosition = Mathf.Max(1, rankingPos),
                dailyQuestTitle = dailyQuest ?? "Sprint 3x 100m in sub-10.20s",
                dailyQuestProgress01 = Mathf.Clamp01(questProgress01),
                widgetColorHex = colorHex
            };
        }
    }
}
