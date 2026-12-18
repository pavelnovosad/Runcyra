using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Youth Athletic Talent Scouting & National Academy Service.
    /// Manages global talent discovery at high-school/collegiate championships (Penn Relays, Kingston Champs),
    /// algorithmic talent potential grading (A+ to C), DNA biotype projection, and academy scholarship signings.
    /// </summary>
    public class YouthTalentScoutingAcademyService : MonoBehaviour
    {
        public enum TalentPotentialGrade
        {
            TierAPlus_FutureWorldRecordHolder,
            TierA_DiamondLeagueContender,
            TierB_NationalChampion,
            TierC_ClubProspect
        }

        [System.Serializable]
        public struct ScoutedProspectProfile
        {
            public string prospectName;
            public int ageYears;
            public string primaryDiscipline;
            public TalentPotentialGrade potentialGrade;
            public float rawSpeedMetric;          // e.g. 10.15s 100m at age 17
            public long scholarshipCostEc;        // e.g. 25,000 EC
            public string predictedDnaBiotype;    // "ACTN3 RR Pure Power"
            public string scoutingReportSummary;
        }

        /// <summary>
        /// Pure static evaluation and generation of scouted youth prospects.
        /// </summary>
        public static ScoutedProspectProfile ScoutProspect(
            string prospectName,
            int age,
            string discipline,
            float testMark,
            bool hasEliteDnaMarker = true)
        {
            TalentPotentialGrade grade;
            long cost;
            string dna = hasEliteDnaMarker ? "ACTN3 RR (Fast-Twitch 88%)" : "ACTN3 RX (Balanced)";

            if (testMark <= 10.20f && hasEliteDnaMarker)
            {
                grade = TalentPotentialGrade.TierAPlus_FutureWorldRecordHolder;
                cost = 45000;
            }
            else if (testMark <= 10.45f)
            {
                grade = TalentPotentialGrade.TierA_DiamondLeagueContender;
                cost = 25000;
            }
            else
            {
                grade = TalentPotentialGrade.TierB_NationalChampion;
                cost = 12000;
            }

            string report = $"SCOUT REPORT: {prospectName} ({age}yo, {discipline}): Mark {testMark:F2}s -> {grade} | DNA: {dna}";

            return new ScoutedProspectProfile
            {
                prospectName = prospectName,
                ageYears = age,
                primaryDiscipline = discipline,
                potentialGrade = grade,
                rawSpeedMetric = testMark,
                scholarshipCostEc = cost,
                predictedDnaBiotype = dna,
                scoutingReportSummary = report
            };
        }
    }
}
