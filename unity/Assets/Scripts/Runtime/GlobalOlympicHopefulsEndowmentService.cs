using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Global Olympic Hopefuls Endowment & Scholarship Foundation Service.
    /// Manages the champion's international charitable endowment: Funding full athletic scholarships,
    /// track facilities and spikes for 100+ youth prodigies across Africa, Caribbean, and Europe (+40% Philanthropic Karma).
    /// </summary>
    public class GlobalOlympicHopefulsEndowmentService : MonoBehaviour
    {
        [System.Serializable]
        public struct EndowmentFoundationState
        {
            public string foundationName;        // "The Cyra Olympic Hopefuls Global Endowment"
            public int activeScholarshipRecipients;// e.g. 120 prodigies
            public float totalEndowmentCapitalEc;// 3,500,000 EC
            public float philanthropicKarmaBonusPct;// +40.0%
            public bool isIocEndorsed;
            public string endowmentMissionReport;
        }

        /// <summary>
        /// Pure static calculation of endowment foundation impact and global karma.
        /// </summary>
        public static EndowmentFoundationState EvaluateEndowment(
            int fundedAthletesCount,
            int careerOlympicGolds)
        {
            int athletes = Mathf.Max(10, fundedAthletesCount);
            float capital = athletes * 28000f; // EC
            float karma = Mathf.Clamp(20.0f + (athletes * 0.15f) + (careerOlympicGolds * 4.0f), 20.0f, 40.0f);

            string report = $"OLYMPIC HOPEFULS FOUNDATION: {athletes} Full Scholarships Active | Endowment Fund: {capital:N0} EC | Global Karma: +{karma:F0}% [IOC ENDORSED]";

            return new EndowmentFoundationState
            {
                foundationName = "The Cyra Global Olympic Hopefuls Endowment",
                activeScholarshipRecipients = athletes,
                totalEndowmentCapitalEc = capital,
                philanthropicKarmaBonusPct = karma,
                isIocEndorsed = true,
                endowmentMissionReport = report
            };
        }
    }
}
