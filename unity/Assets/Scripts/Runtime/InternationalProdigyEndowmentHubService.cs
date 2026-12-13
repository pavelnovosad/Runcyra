using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA International Prodigy Endowment & African/Caribbean Scouting Hub Service.
    /// Manages the champion's global talent scouting network (Iten Kenya & Kingston Jamaica):
    /// Funding 200+ elite scholarship athletes, +45% genetic fast-twitch prodigy discovery rate, and unlocking Olympic relay squads.
    /// </summary>
    public class InternationalProdigyEndowmentHubService : MonoBehaviour
    {
        [System.Serializable]
        public struct ProdigyHubState
        {
            public string hubLocationName;       // "Iten High-Altitude & Kingston Sprint Academy"
            public int activeScoutedProdigiesCount;// e.g. 200 athletes
            public float fastTwitchGeneticsDiscoveryRatePct;// +45.0%
            public bool isOlympicRelaySquadUnlocked;
            public string scoutingHubReport;
        }

        /// <summary>
        /// Pure static calculation of prodigy hub development and talent discovery.
        /// </summary>
        public static ProdigyHubState EvaluateProdigyHub(
            int scoutingTier,
            int careerOlympicGolds)
        {
            int tier = Mathf.Clamp(scoutingTier, 1, 5);
            int prodigies = 50 + (tier * 30);
            float rate = 25.0f + (tier * 4.0f); // Up to +45%
            bool relayUnlocked = careerOlympicGolds >= 3;

            string report = $"PRODIGY HUB [Tier {tier}]: {prodigies} Junior Talents Enrolled | ACTN3 Discovery: +{rate:F0}% | Relay Squad: {(relayUnlocked ? "UNLOCKED" : "LOCKED")}";

            return new ProdigyHubState
            {
                hubLocationName = "Iten & Kingston International Prodigy Hub",
                activeScoutedProdigiesCount = prodigies,
                fastTwitchGeneticsDiscoveryRatePct = rate,
                isOlympicRelaySquadUnlocked = relayUnlocked,
                scoutingHubReport = report
            };
        }
    }
}
