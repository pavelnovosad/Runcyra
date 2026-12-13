using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Global Broadcast 4K Media & Podcast Studio Network Service.
    /// Manages the champion's private multimedia production network: Post-race 4K livestream broadcasts,
    /// podcast studio (5M+ subscribers), and 85,000 EC/week streaming sponsor advertising revenue.
    /// </summary>
    public class ChampionGlobalBroadcastMediaNetworkService : MonoBehaviour
    {
        [System.Serializable]
        public struct BroadcastNetworkState
        {
            public string showTitle;              // e.g. "The Fast Lane with Cyra • 4K Live"
            public int globalSubscriberCountMillions;// e.g. 6M
            public float weeklyStreamingRevenueEc;// 85,000 EC
            public float mediaCharismaBonusPct;   // +32%
            public string broadcastTransmissionReport;
        }

        /// <summary>
        /// Pure static calculation of broadcast studio performance and streaming revenue.
        /// </summary>
        public static BroadcastNetworkState EvaluateMediaNetwork(
            int subscriberCountMillions,
            int careerOlympicGolds)
        {
            int subs = Mathf.Max(1, subscriberCountMillions);
            float revenue = (subs * 12500f) + (careerOlympicGolds * 4000f);
            float charisma = Mathf.Clamp(15.0f + (subs * 2.8f), 15.0f, 40.0f);

            string report = $"MEDIA BROADCAST NETWORK: {subs}M Global Subscribers | Weekly Ad Revenue: {revenue:N0} EC | Charisma Boost: +{charisma:F0}%";

            return new BroadcastNetworkState
            {
                showTitle = "The Fast Lane with Cyra • 4K Worldwide Stream",
                globalSubscriberCountMillions = subs,
                weeklyStreamingRevenueEc = revenue,
                mediaCharismaBonusPct = charisma,
                broadcastTransmissionReport = report
            };
        }
    }
}
