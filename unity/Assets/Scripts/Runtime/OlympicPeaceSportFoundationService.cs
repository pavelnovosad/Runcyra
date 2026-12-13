using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Olympic Peace & Sport Global Humanitarian Foundation Service.
    /// Manages the champion's international sports-for-peace humanitarian foundation (under UNESCO / IOC patronage):
    /// Constructing 50+ synthetic athletic tracks in developing nations, Olympic Peace Torch relays, and +65% Global Diplomatic Prestige.
    /// </summary>
    public class OlympicPeaceSportFoundationService : MonoBehaviour
    {
        [System.Serializable]
        public struct PeaceFoundationState
        {
            public string foundationName;        // "The Cyra Global Olympic Peace & Sport Foundation"
            public int tracksConstructedCount;   // e.g. 52 running tracks
            public float humanitarianGrantCapitalEc;// 5,200,000 EC
            public float diplomaticPrestigeBonusPct;// +65.0%
            public bool isUnescoPartnered;
            public string peaceMissionLog;
        }

        /// <summary>
        /// Pure static calculation of peace foundation track building and diplomatic impact.
        /// </summary>
        public static PeaceFoundationState EvaluateFoundation(
            int completedTracks,
            int careerOlympicGolds)
        {
            int tracks = Mathf.Max(5, completedTracks);
            float capital = tracks * 100000f; // EC
            float prestige = Mathf.Clamp(30.0f + (tracks * 0.5f) + (careerOlympicGolds * 4.0f), 30.0f, 65.0f);

            string log = $"OLYMPIC PEACE & SPORT FOUNDATION: {tracks} Synthetic Tracks Built | Grants: {capital:N0} EC | Diplomatic Prestige: +{prestige:F0}% [UNESCO PARTNER]";

            return new PeaceFoundationState
            {
                foundationName = "The Cyra Global Olympic Peace & Sport Foundation",
                tracksConstructedCount = tracks,
                humanitarianGrantCapitalEc = capital,
                diplomaticPrestigeBonusPct = prestige,
                isUnescoPartnered = true,
                peaceMissionLog = log
            };
        }
    }
}
