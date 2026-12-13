using System;
using UnityEngine;

namespace RunCyra.Bridge
{
    /// <summary>
    /// AAA Real-World Fitness to In-Game Athletic Progression Bridge.
    /// Ingests real-life GPS run telemetry from Flutter/Strava (kilometers, elevation gain, avg pace)
    /// and converts real physical effort into in-game Athletic XP, Stamina Recovery elixirs,
    /// and exclusive Legendary real-runner kit unlocks.
    /// </summary>
    public class RealWorldFitnessBridgeService : MonoBehaviour
    {
        [System.Serializable]
        public struct RealWorkoutPayload
        {
            public float distanceKm;
            public float durationSeconds;
            public float elevationGainMeters;
            public int averageHeartRate;
            public string activityDateIso;
        }

        [System.Serializable]
        public struct GameRewardResult
        {
            public int athleteXpEarned;
            public int staminaRestoredPoints;
            public int prestigePointsEarned;
            public float trainingFatigueDiscountPct; // In-game athlete recovers faster
            public bool unlockedRealRunnerBadge;
            public string rewardSummary;
        }

        /// <summary>
        /// Pure static calculation of in-game progression rewards earned from real running.
        /// </summary>
        public static GameRewardResult ProcessRealWorkout(RealWorkoutPayload payload, float totalLifetimeRealKm)
        {
            if (payload.distanceKm <= 0.1f)
            {
                return new GameRewardResult
                {
                    rewardSummary = "Workout too short to earn game rewards."
                };
            }

            // 1 km real run = 60 In-Game XP + 15 Bonus XP per 100m elevation
            int xp = Mathf.RoundToInt(payload.distanceKm * 60f + (payload.elevationGainMeters * 0.15f));

            // Stamina recovery: 5km real run restores full in-game stamina
            int stamina = Mathf.Clamp(Mathf.RoundToInt(payload.distanceKm * 20f), 10, 100);

            // Prestige points for dedicated runners
            int prestige = payload.distanceKm >= 5.0f ? 2 : 1;
            if (payload.distanceKm >= 10.0f) prestige += 3;

            // Faster in-game fatigue recovery rate based on real aerobic conditioning
            float fatigueDiscount = Mathf.Clamp(payload.distanceKm * 1.5f, 0f, 25f);

            bool milestoneBadge = (totalLifetimeRealKm + payload.distanceKm) >= 50.0f;
            string summary = $"Real Workout Synced: {payload.distanceKm:F1}km | +{xp} XP | +{stamina}% Stamina";

            return new GameRewardResult
            {
                athleteXpEarned = xp,
                staminaRestoredPoints = stamina,
                prestigePointsEarned = prestige,
                trainingFatigueDiscountPct = fatigueDiscount,
                unlockedRealRunnerBadge = milestoneBadge,
                rewardSummary = summary
            };
        }
    }
}
