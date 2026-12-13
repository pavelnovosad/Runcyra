using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Real-Time Execution Biomechanical Feedback Matrix.
    /// Manages broadcast-grade live visual feedback badges during player interaction:
    /// Displays instantaneous HUD overlays: "PERFECT TIMING +0.03s", "36.2° OPTIMAL RELEASE", "98% CADENCE LOCK", "LACTATE CRITICAL".
    /// </summary>
    public class RealTimeExecutionBiomechanicalFeedbackMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct ExecutionFeedbackBadge
        {
            public string badgeTitle;           // e.g. "PERFECT RELEASE"
            public string telemetryValueText;   // e.g. "36.2° • 28.5 m/s"
            public Color badgeColorRgb;         // Green (0,1,0), Yellow (1,1,0), Red (1,0,0)
            public float displayDurationSeconds;// 2.5s
            public string fullHudOverlayString;
        }

        /// <summary>
        /// Pure static calculation of real-time execution feedback badges.
        /// </summary>
        public static ExecutionFeedbackBadge GenerateFeedbackBadge(
            string actionName,
            float executionScore01,
            string metricDetails)
        {
            Color col = executionScore01 >= 0.95f ? Color.green :
                        executionScore01 >= 0.80f ? Color.yellow : Color.red;

            string title = executionScore01 >= 0.95f ? $"PERFECT {actionName.ToUpper()}" :
                           executionScore01 >= 0.80f ? $"GOOD {actionName.ToUpper()}" : $"MISTIMED {actionName.ToUpper()}";

            string hud = $"[HUD FEEDBACK]: {title} ({metricDetails}) - Performance Multiplier: {executionScore01 * 100:F0}%";

            return new ExecutionFeedbackBadge
            {
                badgeTitle = title,
                telemetryValueText = metricDetails,
                badgeColorRgb = col,
                displayDurationSeconds = 2.5f,
                fullHudOverlayString = hud
            };
        }
    }
}
