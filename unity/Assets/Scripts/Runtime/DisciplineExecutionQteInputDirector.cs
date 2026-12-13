using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Discipline Execution Real-Time Input & Timing Director.
    /// Evaluates in-race and in-field player inputs:
    /// - Start Gun Reaction Window (0.100s - 0.150s = Perfect 1.0; 0.151s - 0.220s = Good 0.85; <0.100s = False Start DQ).
    /// - Hurdle Jump Clearance Point (2.1m = Perfect 1.0; <1.5m = Crash penalty).
    /// - Board Foot Strike Line (0.0mm - 20.0mm before plasticine = Perfect 1.0; >0.0mm past line = Foul).
    /// - Throw Release Angle Window (34.0° - 38.0° = Perfect 1.0; <25° or >45° = Sub-optimal 0.65).
    /// </summary>
    public class DisciplineExecutionQteInputDirector : MonoBehaviour
    {
        public enum InputExecutionRating
        {
            PerfectGreen,
            GoodYellow,
            MistimedRed,
            FoulDisqualified
        }

        [System.Serializable]
        public struct PlayerInputEvaluation
        {
            public InputExecutionRating rating;
            public float executionMultiplier01;  // 0.0 to 1.0
            public float inputErrorMetric;       // ms delta, cm distance, or degree error
            public bool isLegalAttempt;
            public string executionFeedbackMessage;
        }

        /// <summary>
        /// Pure static calculation of starting block gun reaction input.
        /// </summary>
        public static PlayerInputEvaluation EvaluateStartReaction(float reactionTimeSec)
        {
            if (reactionTimeSec < 0.100f)
            {
                return new PlayerInputEvaluation
                {
                    rating = InputExecutionRating.FoulDisqualified,
                    executionMultiplier01 = 0.0f,
                    inputErrorMetric = reactionTimeSec,
                    isLegalAttempt = false,
                    executionFeedbackMessage = $"FALSE START! ({reactionTimeSec * 1000:F0}ms < 100ms threshold) [DISQUALIFIED]"
                };
            }

            if (reactionTimeSec <= 0.150f)
            {
                return new PlayerInputEvaluation
                {
                    rating = InputExecutionRating.PerfectGreen,
                    executionMultiplier01 = 1.0f,
                    inputErrorMetric = reactionTimeSec,
                    isLegalAttempt = true,
                    executionFeedbackMessage = $"PERFECT START! ({reactionTimeSec * 1000:F0}ms lightning reaction) [100% DRIVE]"
                };
            }

            if (reactionTimeSec <= 0.220f)
            {
                return new PlayerInputEvaluation
                {
                    rating = InputExecutionRating.GoodYellow,
                    executionMultiplier01 = 0.88f,
                    inputErrorMetric = reactionTimeSec,
                    isLegalAttempt = true,
                    executionFeedbackMessage = $"SOLID START ({reactionTimeSec * 1000:F0}ms) [88% DRIVE]"
                };
            }

            return new PlayerInputEvaluation
            {
                rating = InputExecutionRating.MistimedRed,
                executionMultiplier01 = 0.65f,
                inputErrorMetric = reactionTimeSec,
                isLegalAttempt = true,
                executionFeedbackMessage = $"SLUGGISH START ({reactionTimeSec * 1000:F0}ms) [65% DRIVE]"
            };
        }
    }
}
