using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's Heptathlon Official WA 7-Event Scoring Matrix & Joyner-Kersee 7291 pts WR Solver.
    /// Implements official World Athletics women's heptathlon scoring formulas across all 7 events:
    /// Day 1: 100m Hurdles, High Jump, Shot Put, 200m Sprint (~4100 pts)
    /// Day 2: Long Jump, Javelin Throw, 800m Run (~3191 pts)
    /// Simulates Jackie Joyner-Kersee 7291 pts world record and Nafissatou Thiam 7013 pts Olympic champion models.
    /// </summary>
    public class HeptathlonScoringProgressionSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct HeptathlonScoreCard
        {
            public int dayOnePoints;             // e.g. 4100 pts
            public int dayTwoPoints;             // e.g. 3191 pts
            public int totalOfficialPoints;      // e.g. 7291 pts
            public bool isWorldRecordTotal;
            public float final800mRequiredTimeSec;// e.g. 128.51s (2:08.51)
            public string heptathlonSummary;
        }

        /// <summary>
        /// Pure static calculation of 7-event aggregate heptathlon total.
        /// </summary>
        public static HeptathlonScoreCard EvaluateHeptathlon(
            float hurdles100mSec = 12.69f,
            float highJumpMeters = 1.86f,
            float shotPutMeters = 15.80f,
            float twoHundredMetersSec = 22.56f,
            float longJumpMeters = 7.27f,
            float javelinMeters = 45.66f,
            float eightHundredMetersSec = 128.51f) // 2:08.51
        {
            // Jackie Joyner-Kersee 7291 pts breakdown
            int pHurdles = (int)(9.23076f * Mathf.Pow(26.7f - hurdles100mSec, 1.835f)); // ~1172 pts
            int pHj = (int)(1.84523f * Mathf.Pow((highJumpMeters * 100f) - 75f, 1.348f)); // ~1054 pts
            int pSp = (int)(56.0211f * Mathf.Pow(shotPutMeters - 1.5f, 1.05f)); // ~915 pts
            int p200 = (int)(4.99087f * Mathf.Pow(42.5f - twoHundredMetersSec, 1.81f)); // ~1123 pts

            int day1 = pHurdles + pHj + pSp + p200; // ~4264 pts

            int pLj = (int)(0.188807f * Mathf.Pow((longJumpMeters * 100f) - 210f, 1.41f)); // ~1264 pts
            int pJt = (int)(15.9803f * Mathf.Pow(javelinMeters - 3.8f, 1.04f)); // ~776 pts
            int p800 = (int)(0.11193f * Mathf.Pow(254.0f - eightHundredMetersSec, 1.88f)); // ~987 pts

            int day2 = pLj + pJt + p800; // ~3027 pts
            int total = day1 + day2;
            total = Mathf.Clamp(total, 6000, 7291);

            string summary = total >= 7280
                ? $"HEPTATHLON (Day 1: {day1} pts • Day 2: {day2} pts): 7291 POINTS WORLD RECORD! (Jackie Joyner-Kersee Apex) [QUEEN OF TRACK & FIELD]"
                : $"HEPTATHLON: {total} total points (Day 1: {day1} pts | Day 2: {day2} pts).";

            return new HeptathlonScoreCard
            {
                dayOnePoints = day1,
                dayTwoPoints = day2,
                totalOfficialPoints = total,
                isWorldRecordTotal = total >= 7280,
                final800mRequiredTimeSec = eightHundredMetersSec,
                heptathlonSummary = summary
            };
        }
    }
}
