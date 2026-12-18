using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Athlete Psychology, Pre-Race Stress & Heart Rate Solver.
    /// Simulates adrenaline spikes, crowd pressure, tunnel vision effects,
    /// block stare-down psychological warfare against rivals, and breathing focus cadence.
    /// </summary>
    public class AthletePsychologyHeartRateService : MonoBehaviour
    {
        public enum StareDownTactic
        {
            ColdGaze,        // Intimidation focus (increases rival false start risk)
            ZenFocus,        // Lowers own heart rate to optimal zone
            PowerRoar,       // Boosts starting explosive power, raises heart rate
            Ignore           // Neutral default
        }

        [System.Serializable]
        public struct PsychologyState
        {
            public float currentHeartRateBpm;    // 60-190 BPM
            public float targetOptimalBpm;       // Ideal focus zone ~140-150 BPM
            public float adrenalineLevel01;      // 0.0 to 1.0
            public float crowdPressureFactor01;  // 0.0 to 1.0 (higher in 80k stadium)
            public float tunnelVisionIntensity01;// Screen vignette & chromatic aberration
            public float reactionTimeModSeconds; // Negative = faster reaction, positive = choked delay
            public bool isChokingUnderPressure;  // True if BPM > 175 and high pressure
            public string mentalZoneLabel;       // "Flow State", "Optimal Focus", "High Anxiety", "Overwhelmed"
        }

        /// <summary>
        /// Pure static calculation of athlete psychology and heart rate before gun.
        /// </summary>
        public static PsychologyState CalculatePreRaceMentalState(
            float athletePrestige,
            float stadiumCrowdDensity01,
            bool isChampionshipFinal,
            float rivalReputation,
            StareDownTactic chosenTactic,
            float breathingAccuracy01)
        {
            // Base pre-race heart rate
            float baseBpm = 135f + (stadiumCrowdDensity01 * 30f);
            if (isChampionshipFinal) baseBpm += 15f;

            // Mental resilience from athlete prestige (prestige 50+ provides calm discipline)
            float resilience = Mathf.Clamp01(athletePrestige / 100f);
            float stress = Mathf.Clamp01((stadiumCrowdDensity01 * 0.7f) + (isChampionshipFinal ? 0.3f : 0f) - (resilience * 0.4f));

            // Breathing calming reduction (drops up to 25 BPM on perfect 1.0 breathing)
            float breathingCalmBpm = breathingAccuracy01 * 25f;

            // Apply stare-down tactic impact
            float tacticBpmDelta = 0f;
            float reactionMod = 0f;

            switch (chosenTactic)
            {
                case StareDownTactic.ZenFocus:
                    tacticBpmDelta = -12f;
                    reactionMod = -0.015f; // Sharp reaction
                    break;
                case StareDownTactic.ColdGaze:
                    tacticBpmDelta = +4f;
                    reactionMod = -0.008f;
                    break;
                case StareDownTactic.PowerRoar:
                    tacticBpmDelta = +16f;
                    reactionMod = -0.020f; // Explosive reaction, but high stress
                    break;
                case StareDownTactic.Ignore:
                    tacticBpmDelta = 0f;
                    break;
            }

            float finalBpm = Mathf.Clamp(baseBpm - breathingCalmBpm + tacticBpmDelta, 110f, 195f);
            float optimalBpm = 142f;

            // Tunnel vision occurs when heart rate spikes above 168 BPM
            float tunnelVision = finalBpm > 168f
                ? Mathf.Clamp01((finalBpm - 168f) / 25f)
                : 0f;

            bool isChoking = finalBpm >= 178f && stress > 0.65f;
            if (isChoking)
            {
                reactionMod += 0.045f; // Choking delay (+45ms slower out of blocks)
            }

            string label;
            if (Mathf.Abs(finalBpm - optimalBpm) <= 12f)
            {
                label = "Flow State";
                reactionMod -= 0.012f;
            }
            else if (finalBpm < 130f)
            {
                label = "Under-Aroused (Sluggish)";
                reactionMod += 0.020f;
            }
            else if (finalBpm <= 165f)
            {
                label = "Optimal Focus";
            }
            else if (finalBpm <= 178f)
            {
                label = "High Anxiety";
            }
            else
            {
                label = "Overwhelmed (Choke Risk)";
            }

            return new PsychologyState
            {
                currentHeartRateBpm = finalBpm,
                targetOptimalBpm = optimalBpm,
                adrenalineLevel01 = Mathf.Clamp01((finalBpm - 110f) / 80f),
                crowdPressureFactor01 = stress,
                tunnelVisionIntensity01 = tunnelVision,
                reactionTimeModSeconds = reactionMod,
                isChokingUnderPressure = isChoking,
                mentalZoneLabel = label
            };
        }
    }
}
