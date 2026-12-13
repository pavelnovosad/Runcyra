using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athlete Circadian Rhythm & International Flight Jet Lag Solver.
    /// Simulates multi-time-zone travel fatigue (e.g. Eugene to Tokyo, +16h shift),
    /// melatonin sleep optimization, and peak biological performance clock tuning for finals.
    /// </summary>
    public class CircadianRhythmJetLagTravelService : MonoBehaviour
    {
        [System.Serializable]
        public struct CircadianReadinessState
        {
            public int timeZoneDeltaHours;        // e.g. +7 hours
            public int acclimatizationDaysSpent;  // e.g. 4 days
            public float circadianAdaptation01;   // 0.0 to 1.0 (1.0 = 100% adapted)
            public float reactionTimePenaltyMs;   // +0ms (adapted) to +35ms (severe jet lag)
            public bool isPeakPerformanceWindow;  // True if race falls within 17:00-20:00 body clock
            public string circadianTravelReport;
        }

        /// <summary>
        /// Pure static calculation of circadian rhythm adaptation and jet lag penalties.
        /// </summary>
        public static CircadianReadinessState EvaluateCircadianAdaptation(
            int timeZoneDeltaHours,
            int daysSpentAtDestination,
            bool tookMelatoninSupplements = true,
            int localRaceHour = 19)
        {
            int absTz = Mathf.Abs(timeZoneDeltaHours);

            // Rule of thumb: Body adapts ~1 hour per day without supplements, 1.5h/day with melatonin
            float adaptationRatePerDay = tookMelatoninSupplements ? 1.5f : 1.0f;
            float totalAdaptedHours = daysSpentAtDestination * adaptationRatePerDay;

            float remainingJetLagHours = Mathf.Max(0f, absTz - totalAdaptedHours);
            float adapt01 = absTz == 0 ? 1.0f : Mathf.Clamp01(1.0f - (remainingJetLagHours / absTz));

            float rtPenalty = remainingJetLagHours * 3.5f; // ~3.5ms slower reaction per unadapted hour

            // Peak biological performance occurs in the late afternoon/early evening (16:00 to 20:00)
            bool peakWindow = localRaceHour >= 16 && localRaceHour <= 21 && adapt01 > 0.85f;

            string report = adapt01 >= 0.95f
                ? $"CIRCADIAN CLOCK SYNCED: 100% Acclimatized to UTC{timeZoneDeltaHours:+0;-0} | Peak Window Active!"
                : $"JET LAG ALERT: {remainingJetLagHours:F1}h unadapted | Reaction Penalty +{rtPenalty:F1}ms (Melatonin: {tookMelatoninSupplements})";

            return new CircadianReadinessState
            {
                timeZoneDeltaHours = timeZoneDeltaHours,
                acclimatizationDaysSpent = daysSpentAtDestination,
                circadianAdaptation01 = adapt01,
                reactionTimePenaltyMs = rtPenalty,
                isPeakPerformanceWindow = peakWindow,
                circadianTravelReport = report
            };
        }
    }
}
