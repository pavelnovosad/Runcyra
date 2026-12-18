using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA WADA Athlete Biological Passport (ABP) & Clean Sport Integrity Engine.
    /// Tracks longitudinal blood profiles (hematocrit HCT 42-49%, hemoglobin concentration),
    /// certifies legitimate natural altitude training adaptations from Kenyan hypoxic camps,
    /// and awards Clean Sport Integrity badges with +25% sponsor bonuses.
    /// </summary>
    public class WadaAntiDopingPassportService : MonoBehaviour
    {
        [System.Serializable]
        public struct BiologicalPassportEntry
        {
            public float hematocritPct;          // Normal: 42.0% - 49.5%
            public float hemoglobinGramsPerDl;   // Normal: 14.0 - 17.2 g/dL
            public int altitudeDaysInKenya;      // Validates legitimate natural RBC growth
            public bool isOfficiallyCertifiedClean;
            public float cleanSponsorPrestigeBonusPct;// +25%
            public string passportStatusReport;
        }

        /// <summary>
        /// Pure static evaluation of WADA blood passport parameters.
        /// </summary>
        public static BiologicalPassportEntry EvaluatePassport(
            float baseHctPct,
            int altitudeCampDays,
            bool hasPassedRandomOutofCompTest = true)
        {
            // Altitude hypoxic adaptation legitimately increases HCT by ~0.12% per day (up to +3.0%)
            float naturalHypoxicSurge = Mathf.Min(3.0f, altitudeCampDays * 0.12f);
            float currentHct = Mathf.Clamp(baseHctPct + naturalHypoxicSurge, 38f, 53f);

            // Hemoglobin is tightly coupled: ~ HCT / 3
            float hgb = currentHct / 2.85f;

            // WADA safety threshold is 50.0% HCT for elite endurance/sprint runners
            bool isClean = currentHct <= 50.0f && hasPassedRandomOutofCompTest;
            float sponsorBonus = isClean ? 25.0f : 0.0f;

            string report = isClean
                ? $"✅ WADA CERTIFIED CLEAN: HCT {currentHct:F1}% (Natural Altitude Gain: +{naturalHypoxicSurge:F1}%) | HGB {hgb:F1} g/dL | 100% Integrity"
                : $"⚠️ WADA INVESTIGATION: HCT {currentHct:F1}% exceeds safety threshold (50.0%). Re-testing required.";

            return new BiologicalPassportEntry
            {
                hematocritPct = currentHct,
                hemoglobinGramsPerDl = hgb,
                altitudeDaysInKenya = altitudeCampDays,
                isOfficiallyCertifiedClean = isClean,
                cleanSponsorPrestigeBonusPct = sponsorBonus,
                passportStatusReport = report
            };
        }
    }
}
