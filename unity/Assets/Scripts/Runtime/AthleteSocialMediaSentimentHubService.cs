using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athlete Social Media Viral Feed & Fanbase Sentiment Hub.
    /// Simulates digital athlete lifestyle, viral follower surges (+50k per Olympic Gold),
    /// trending hashtags (#RunCyra, #WorldRecord), and dynamic sponsor reach multipliers.
    /// </summary>
    public class AthleteSocialMediaSentimentHubService : MonoBehaviour
    {
        [System.Serializable]
        public struct SocialMediaPostSummary
        {
            public string platformHandle;       // "@DavidSpeed_Official"
            public string postContentText;
            public long totalFollowersCount;
            public int viralLikesCount;
            public int viralRetweetsCount;
            public float sponsorImpressionMultiplier;// 1.0x to 2.8x
            public string trendingHashtag;
        }

        /// <summary>
        /// Pure static evaluation of social media viral sentiment and follower growth.
        /// </summary>
        public static SocialMediaPostSummary GeneratePost(
            string athleteName,
            string eventContext,
            long currentFollowers,
            bool isNewWorldRecord,
            bool isOlympicVictory)
        {
            long newFollowers = currentFollowers +
                               (isNewWorldRecord ? 75000 : 0) +
                               (isOlympicVictory ? 50000 : 8000);

            string hashtag = isNewWorldRecord ? "#WorldRecord #RunCyra" : (isOlympicVictory ? "#OlympicChampion #Gold" : "#DiamondLeague");
            string handle = $"@{athleteName.Replace(" ", "")}_Official";

            string text = isNewWorldRecord
                ? $"⚡ HISTORY HAS BEEN WRITTEN! Just broke the World Record in {eventContext}! Thank you to all my fans worldwide! {hashtag}"
                : $"🥇 Unbelievable night! Took gold at {eventContext}. The work never stops! {hashtag}";

            int likes = (int)(newFollowers * (isNewWorldRecord ? 0.28f : 0.12f));
            int shares = (int)(likes * 0.35f);
            float sponsorMult = isNewWorldRecord ? 2.8f : (isOlympicVictory ? 2.2f : 1.3f);

            return new SocialMediaPostSummary
            {
                platformHandle = handle,
                postContentText = text,
                totalFollowersCount = newFollowers,
                viralLikesCount = likes,
                viralRetweetsCount = shares,
                sponsorImpressionMultiplier = sponsorMult,
                trendingHashtag = hashtag
            };
        }
    }
}
