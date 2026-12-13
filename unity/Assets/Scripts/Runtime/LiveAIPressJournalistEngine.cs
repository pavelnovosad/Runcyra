using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Live AI Procedural Sports Press & International News Article Generator.
    /// Synthesizes dynamic press headlines, quotes, and full match reports across major global outlets
    /// (L'Équipe, Athletics Weekly, BBC Sport, NY Times) based on split times, margins, and records.
    /// </summary>
    public class LiveAIPressJournalistEngine : MonoBehaviour
    {
        [System.Serializable]
        public struct GeneratedPressArticle
        {
            public string newsOutletName;         // e.g. "L'Équipe"
            public string headlineTitle;
            public string leadParagraph;
            public float globalMediaHypeScore01;  // 0.0 to 1.0
            public float sponsorReachMultiplier;  // 1.1x to 3.0x
            public string trendingMediaQuote;
        }

        /// <summary>
        /// Pure static evaluation and generation of procedural sports press articles.
        /// </summary>
        public static GeneratedPressArticle GeneratePressArticle(
            string athleteName,
            string eventName,
            float recordedTimeOrDistance,
            bool isWorldRecord,
            bool isOlympicGold,
            float photoFinishMarginSec = 0.003f)
        {
            string outlet = isWorldRecord ? "The New York Times • Sports" : (isOlympicGold ? "BBC Sport" : "Athletics Weekly");
            string headline;
            string lead;
            float hype;
            float sponsorMult;

            if (isWorldRecord)
            {
                headline = $"ELECTRIC NIGHT: {athleteName.ToUpperInvariant()} SHATTERS WORLD RECORD IN {eventName.ToUpperInvariant()} ({recordedTimeOrDistance:F2})!";
                lead = $"{athleteName} entered the pantheon of track and field immortals tonight, defying human limits to clock an unprecedented {recordedTimeOrDistance:F2} in front of an electrified 80,000 crowd.";
                hype = 1.0f;
                sponsorMult = 3.0f;
            }
            else if (isOlympicGold)
            {
                headline = $"GOLDEN GLORY: {athleteName} Claims Olympic Crown in Breathtaking Photo-Finish!";
                lead = $"In a heart-stopping race separated by just {photoFinishMarginSec * 1000:F0} milliseconds, {athleteName} secured the Olympic gold medal with a blistering surge across the line.";
                hype = 0.88f;
                sponsorMult = 2.4f;
            }
            else
            {
                headline = $"{athleteName} Dominates {eventName} Field with Masterclass Performance";
                lead = $"A clinical display of pacing and biomechanical efficiency saw {athleteName} take victory tonight with a recorded mark of {recordedTimeOrDistance:F2}.";
                hype = 0.65f;
                sponsorMult = 1.4f;
            }

            string quote = $"\"{athleteName}: I executed our race plan to absolute perfection. The crowd gave me wings.\"";

            return new GeneratedPressArticle
            {
                newsOutletName = outlet,
                headlineTitle = headline,
                leadParagraph = lead,
                globalMediaHypeScore01 = hype,
                sponsorReachMultiplier = sponsorMult,
                trendingMediaQuote = quote
            };
        }
    }
}
