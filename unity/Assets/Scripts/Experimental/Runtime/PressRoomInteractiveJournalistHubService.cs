using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Press Room Interactive Journalist Q&A & Media Reputation Hub.
    /// Drives multi-choice interactive post-race press interviews with distinct journalist personalities
    /// (Analytical Tactician, Sensationalist Tabloid, Supportive Fan, Skeptical Critic), affecting fame and sponsor value.
    /// </summary>
    public class PressRoomInteractiveJournalistHubService : MonoBehaviour
    {
        public enum JournalistPersona
        {
            AnalyticalTactician,
            SensationalistTabloid,
            SupportiveFan,
            SkepticalCritic
        }

        public enum AthleteResponseTone
        {
            HumbleTeamFirst,
            ConfidentAlphaChampion,
            TechnicalDataDriven,
            DefiantRebel
        }

        [System.Serializable]
        public struct PressInterviewExchangeResult
        {
            public JournalistPersona journalist;
            public string reporterQuestion;
            public AthleteResponseTone chosenResponse;
            public float fanFavorabilityDeltaPct; // e.g. +8.0%
            public float sponsorMarketValueDeltaPct;// e.g. +12.0%
            public string mediaReactionHeadline;
        }

        /// <summary>
        /// Pure static evaluation of press room dialogue impact.
        /// </summary>
        public static PressInterviewExchangeResult ProcessInterviewResponse(
            JournalistPersona persona,
            AthleteResponseTone tone,
            bool isVictor)
        {
            string question;
            switch (persona)
            {
                case JournalistPersona.SensationalistTabloid:
                    question = "There are whispers that your rivalry with the Olympic champ is boiling over. Was this personal tonight?";
                    break;
                case JournalistPersona.AnalyticalTactician:
                    question = "Your 60m-to-80m split was 1.62 seconds, 4% faster than your season average. Was that planned?";
                    break;
                case JournalistPersona.SkepticalCritic:
                    question = "You looked exhausted in the final 15 meters. Can your body withstand 3 rounds in Paris?";
                    break;
                case JournalistPersona.SupportiveFan:
                default:
                    question = "That was an unforgettable spectacle for the 80,000 fans tonight! How does it feel to achieve greatness?";
                    break;
            }

            float fanDelta = 0f;
            float sponsorDelta = 0f;
            string headline;

            switch (tone)
            {
                case AthleteResponseTone.ConfidentAlphaChampion:
                    fanDelta = isVictor ? +10.0f : -5.0f;
                    sponsorDelta = +15.0f;
                    headline = "CHAMPION'S SWAGGER: Athlete Declares Themselves Undisputed King of the Track!";
                    break;

                case AthleteResponseTone.TechnicalDataDriven:
                    fanDelta = +4.0f;
                    sponsorDelta = +10.0f;
                    headline = "MASTER OF METRICS: Data-Driven Approach Highlights Flawless Race Execution.";
                    break;

                case AthleteResponseTone.DefiantRebel:
                    fanDelta = +8.0f;
                    sponsorDelta = -4.0f;
                    headline = "DEFIANT SILENCE TO DOUBTERS: Athlete Fires Back at Media Critics.";
                    break;

                case AthleteResponseTone.HumbleTeamFirst:
                default:
                    fanDelta = +12.0f;
                    sponsorDelta = +8.0f;
                    headline = "GRACIOUS IN VICTORY: Athlete Credits Coach, Medical Staff & Fans Worldwide.";
                    break;
            }

            return new PressInterviewExchangeResult
            {
                journalist = persona,
                reporterQuestion = question,
                chosenResponse = tone,
                fanFavorabilityDeltaPct = fanDelta,
                sponsorMarketValueDeltaPct = sponsorDelta,
                mediaReactionHeadline = headline
            };
        }
    }
}
