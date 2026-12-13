using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 4x400m Mixed Relay Gender Strategy, Visual Handoff & Position Scramble Engine.
    /// Simulates Olympic mixed relay order combinations (Male-Female-Female-Male vs Male-Male-Female-Female),
    /// visual baton exchange deceleration under 38 km/h incoming speed, and track position scramble at leg 2/3 break-line.
    /// </summary>
    public class MixedRelay4x400TacticsService : MonoBehaviour
    {
        public enum MixedRelayLegOrderStrategy
        {
            Standard_M_F_F_M,  // Male, Female, Female, Male (Most common Olympic tactical setup)
            FrontLoaded_M_M_F_F,// Male, Male, Female, Female (Aggressive early gap creation)
            Chaser_F_M_F_M     // Female, Male, Female, Male (Late surge strategy)
        }

        [System.Serializable]
        public struct MixedRelayLegExchangeState
        {
            public int legIndex;                 // 1, 2, 3, or 4 (400m each)
            public string incomingRunnerGender;  // "Male" (44.5s pace) or "Female" (49.5s pace)
            public float handoffLossTimeSeconds; // +0.08s (clean) to +0.45s (fumbled visual reach)
            public int trackPositionIntoBreakLine;// 1st, 2nd, 3rd
            public bool isBatonDropDisqualification;
            public string relayLegSummary;
        }

        /// <summary>
        /// Pure static calculation of 4x400m mixed relay exchange dynamics and tactical pacing.
        /// </summary>
        public static MixedRelayLegExchangeState EvaluateMixedRelayLeg(
            MixedRelayLegOrderStrategy strategy,
            int legNumber,
            float incomingSpeedKmh = 36.5f,
            bool isSmoothHandoff = true)
        {
            string gender;
            switch (strategy)
            {
                case MixedRelayLegOrderStrategy.FrontLoaded_M_M_F_F:
                    gender = legNumber <= 2 ? "Male" : "Female";
                    break;
                case MixedRelayLegOrderStrategy.Chaser_F_M_F_M:
                    gender = (legNumber % 2 == 1) ? "Female" : "Male";
                    break;
                case MixedRelayLegOrderStrategy.Standard_M_F_F_M:
                default:
                    gender = (legNumber == 1 || legNumber == 4) ? "Male" : "Female";
                    break;
            }

            float handoffLoss = isSmoothHandoff ? 0.09f : 0.42f;
            int pos = strategy == MixedRelayLegOrderStrategy.FrontLoaded_M_M_F_F && legNumber <= 2 ? 1 : 2;

            string summary = $"4x400 MIXED RELAY [Leg {legNumber}/4 - {gender}]: Speed: {incomingSpeedKmh:F1} km/h | Handoff Loss: +{handoffLoss:F2}s | Order: {strategy}";

            return new MixedRelayLegExchangeState
            {
                legIndex = legNumber,
                incomingRunnerGender = gender,
                handoffLossTimeSeconds = handoffLoss,
                trackPositionIntoBreakLine = pos,
                isBatonDropDisqualification = false,
                relayLegSummary = summary
            };
        }
    }
}
