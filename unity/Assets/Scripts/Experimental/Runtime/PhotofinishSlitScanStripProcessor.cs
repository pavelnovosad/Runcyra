using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Multi-Camera Slit-Scan Photofinish Strip Processor.
    /// Simulates official 1D high-speed finish line strip cameras (2,000 scanlines/sec):
    /// Analyzes the leading edge of athlete torso/clavicle to resolve margins of victory
    /// down to the 1/1000th of a second (e.g. 9.784s vs 9.787s).
    /// </summary>
    public class PhotofinishSlitScanStripProcessor : MonoBehaviour
    {
        [System.Serializable]
        public struct SlitScanAthleteEntry
        {
            public int laneNumber;
            public string athleteName;
            public float officialTimeSeconds;       // Rounded to 1/100th (e.g. 9.79s)
            public float exactThousandthsSeconds;    // Exact to 1/1000th (e.g. 9.784s)
            public int finishRank;                   // 1st, 2nd, 3rd...
            public float timeDeltaToWinnerMs;        // +0.00ms, +3.2ms...
            public int torsoContactPixelX;           // Scanline index along the time strip
        }

        [System.Serializable]
        public struct PhotofinishCompositeResult
        {
            public SlitScanAthleteEntry[] athleteResults;
            public float photoFinishStripWidthPixels; // e.g. 2000px = 1.0 second span
            public bool isMarginUnderFiveMilliseconds;// Dead-heat / photo review alert
            public string officialDecisionReport;
        }

        /// <summary>
        /// Pure static calculation of official slit-scan photofinish order.
        /// </summary>
        public static PhotofinishCompositeResult ProcessPhotofinish(
            (int lane, string name, float exactTorsoTimeSec)[] rawTimes,
            float scanlinesPerSecond = 2000f)
        {
            if (rawTimes == null || rawTimes.Length == 0)
            {
                return new PhotofinishCompositeResult
                {
                    athleteResults = new SlitScanAthleteEntry[0],
                    photoFinishStripWidthPixels = 0,
                    isMarginUnderFiveMilliseconds = false,
                    officialDecisionReport = "No finishers recorded"
                };
            }

            // Sort ascending by exact time
            var sorted = new (int lane, string name, float exactTime)[rawTimes.Length];
            Array.Copy(rawTimes, sorted, rawTimes.Length);
            Array.Sort(sorted, (a, b) => a.exactTime.CompareTo(b.exactTime));

            float winnerTime = sorted[0].exactTime;
            var entries = new SlitScanAthleteEntry[sorted.Length];

            for (int i = 0; i < sorted.Length; i++)
            {
                float t = sorted[i].exactTime;
                float deltaMs = (t - winnerTime) * 1000f;
                float officialRound = Mathf.Ceil(t * 100f) / 100f; // WA rounding rule up to next 0.01s

                // Torso scanline pixel along 2000 lines/sec strip
                int pixelX = Mathf.RoundToInt((t - winnerTime) * scanlinesPerSecond);

                entries[i] = new SlitScanAthleteEntry
                {
                    laneNumber = sorted[i].lane,
                    athleteName = sorted[i].name,
                    officialTimeSeconds = officialRound,
                    exactThousandthsSeconds = Mathf.Round(t * 1000f) / 1000f,
                    finishRank = i + 1,
                    timeDeltaToWinnerMs = deltaMs,
                    torsoContactPixelX = pixelX
                };
            }

            bool closeFinish = sorted.Length > 1 && (sorted[1].exactTime - sorted[0].exactTime) <= 0.005f;
            string decision = closeFinish
                ? $"PHOTO-FINISH REVIEW: Gold decided by {entries[1].timeDeltaToWinnerMs:F1}ms! ({entries[0].athleteName} {entries[0].exactThousandthsSeconds:F3}s vs {entries[1].athleteName} {entries[1].exactThousandthsSeconds:F3}s)"
                : $"CLEAR WIN: {entries[0].athleteName} wins in {entries[0].officialTimeSeconds:F2}s ({entries[0].exactThousandthsSeconds:F3}s)";

            return new PhotofinishCompositeResult
            {
                athleteResults = entries,
                photoFinishStripWidthPixels = scanlinesPerSecond,
                isMarginUnderFiveMilliseconds = closeFinish,
                officialDecisionReport = decision
            };
        }
    }
}
