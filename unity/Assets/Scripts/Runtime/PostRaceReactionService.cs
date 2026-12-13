using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>Emotional reaction an athlete plays after crossing the finish line.</summary>
    public enum PostRaceReaction
    {
        None = 0,
        /// <summary>Won the race — arms-up V, head back, bouncing jog.</summary>
        Celebration = 1,
        /// <summary>Solid run (podium or personal best) — hands on hips, catching breath.</summary>
        Relief = 2,
        /// <summary>Emptied the tank — bent over, hands on knees, heaving.</summary>
        Exhaustion = 3,
        /// <summary>Beaten and knows it — head down, shoulders slumped.</summary>
        Disappointment = 4,
        /// <summary>Epic/Legendary champion victory pose — Bolt's Lightning pose.</summary>
        ChampionPose = 5,
    }

    /// <summary>
    /// Pure-logic mapping from race outcome to the post-race reaction the
    /// procedural animator should play. Kept scene-free for unit testing.
    /// </summary>
    public static class PostRaceReactionService
    {
        /// <summary>Fatigue level above which the body language is dominated by exhaustion.</summary>
        public const float ExhaustionThreshold = 0.75f;

        /// <summary>First place out of the celebration; 4th or worse reads as a loss.</summary>
        public const int DisappointmentPlace = 4;

        public static PostRaceReaction Resolve(int place, float fatigue, bool isPersonalBest)
        {
            return Resolve(place, fatigue, isPersonalBest, false);
        }

        public static PostRaceReaction Resolve(int place, float fatigue, bool isPersonalBest, bool isEpicOrLegendary)
        {
            if (place <= 1)
            {
                return isEpicOrLegendary ? PostRaceReaction.ChampionPose : PostRaceReaction.Celebration;
            }
            if (isPersonalBest)
            {
                // Beaten but ran a lifetime best — that's a win over yourself.
                return PostRaceReaction.Relief;
            }
            if (fatigue >= ExhaustionThreshold)
            {
                return PostRaceReaction.Exhaustion;
            }
            return place >= DisappointmentPlace
                ? PostRaceReaction.Disappointment
                : PostRaceReaction.Relief;
        }
    }
}
