using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Real-Time AI Trackside Voice Coach & Tactical Dispatcher.
    /// Analyzes live split velocity, cornering centripetal angle, heart rate spikes,
    /// and opponent overtaking threats to deliver high-priority contextual audio instructions.
    /// </summary>
    public class RealTimeVoiceCoachService : MonoBehaviour
    {
        public enum CoachInstructionType
        {
            CurveShortenStride,
            KickHomeStraight,
            RivalAttackAlert,
            RelaxShouldersBreathing,
            RhythmMaintenance,
            MaintainDraftPocket
        }

        [System.Serializable]
        public struct CoachTacticalCue
        {
            public CoachInstructionType instructionType;
            public string voiceLineText;
            public int priorityLevel;           // 1 to 5 (5 is critical finish/danger)
            public float recommendedPaceAdjustmentPct; // e.g. +5% for final kick
            public Color hudCueColor;
        }

        /// <summary>
        /// Pure static tactical decision engine for live coach voice instruction.
        /// </summary>
        public static CoachTacticalCue EvaluateRaceContext(
            float trackProgress01,
            bool isInCurve,
            float heartRateBpm,
            bool rivalOvertakingOnRight,
            bool inDraftZone,
            int perfectCadenceStreak)
        {
            // Highest priority: Home straight final sprint (>80% distance)
            if (trackProgress01 >= 0.80f)
            {
                return new CoachTacticalCue
                {
                    instructionType = CoachInstructionType.KickHomeStraight,
                    voiceLineText = "HOME STRAIGHT! KICK WITH EVERYTHING YOU HAVE!",
                    priorityLevel = 5,
                    recommendedPaceAdjustmentPct = +6.0f,
                    hudCueColor = new Color(0.91f, 0.30f, 0.24f) // Red
                };
            }

            // Overtaking threat alert
            if (rivalOvertakingOnRight)
            {
                return new CoachTacticalCue
                {
                    instructionType = CoachInstructionType.RivalAttackAlert,
                    voiceLineText = "Rival surging on your shoulder! Hold your line!",
                    priorityLevel = 4,
                    recommendedPaceAdjustmentPct = +2.5f,
                    hudCueColor = new Color(0.95f, 0.77f, 0.06f) // Amber
                };
            }

            // Curve technique
            if (isInCurve)
            {
                return new CoachTacticalCue
                {
                    instructionType = CoachInstructionType.CurveShortenStride,
                    voiceLineText = "Stay tight to the rail, lean into the bend!",
                    priorityLevel = 3,
                    recommendedPaceAdjustmentPct = 0.0f,
                    hudCueColor = new Color(0.0f, 0.82f, 0.98f) // Cyan
                };
            }

            // High heart rate warning
            if (heartRateBpm > 175f)
            {
                return new CoachTacticalCue
                {
                    instructionType = CoachInstructionType.RelaxShouldersBreathing,
                    voiceLineText = "Relax your shoulders, breathe in rhythm!",
                    priorityLevel = 3,
                    recommendedPaceAdjustmentPct = -1.0f,
                    hudCueColor = new Color(0.95f, 0.77f, 0.06f) // Amber
                };
            }

            // Default: rhythm praise
            return new CoachTacticalCue
            {
                instructionType = CoachInstructionType.RhythmMaintenance,
                voiceLineText = perfectCadenceStreak >= 5
                    ? "Flawless cadence! Keep locking into that rhythm!"
                    : "Steady pace, conserve energy for the turn.",
                priorityLevel = 1,
                recommendedPaceAdjustmentPct = 0.0f,
                hudCueColor = new Color(0.18f, 0.80f, 0.44f) // Green
            };
        }
    }
}
