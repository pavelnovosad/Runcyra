using System;
using UnityEngine;

namespace RunCyra
{
    /// <summary>
    /// Marathon & Road Running Physics & Physiological Engine.
    /// Implements:
    /// 1. World Athletics Rule TR55 (Road Races: Marathon 42,195m, Half Marathon 21,097.5m).
    /// 2. World Athletics Rule TR31.21.2 (Course Record Eligibility: <= 1.0 m/km net elevation drop, <= 50% start/finish separation).
    /// 3. Minetti (2002) Grade-Adjusted Energy Cost of Running: Cr(i) = 155.4*i^5 - 30.4*i^4 - 32.8*i^3 + 43.4*i^2 + 13.6*i + 3.6 [J/(kg*m)].
    /// 4. Substrate oxidation (Glycogen vs. Fat burning) as a function of %VO2max.
    /// 5. World Athletics Rule TR55.8 (5km hydration/fueling stations) & "Hitting the Wall" glycogen depletion dynamics.
    /// 6. Pack drafting aerodynamic savings (Pugh 1971 / Polidori 2020).
    /// </summary>
    public static class MarathonRoadPacingStrategyEngine
    {
        public const float OfficialMarathonDistanceM = 42195.0f;
        public const float OfficialHalfMarathonDistanceM = 21097.5f;

        // Base flat metabolic cost of running (Minetti 2002)
        public const float FlatEnergyCostJPerKgM = 3.60f;

        // Baseline glycogen reserves (g)
        public const float StandardGlycogenCapacityGrams = 500.0f; // ~2000 kcal
        public const float CriticalGlycogenThresholdGrams = 100.0f; // Point where athlete 'hits the wall'

        public struct CourseCertification
        {
            public float totalDistanceM;
            public float startElevationM;
            public float finishElevationM;
            public float netElevationChangeM;
            public float elevationDropPerKmM;
            public float startFinishSeparationPercent;
            public bool isNetDropEligibleRuleTR31;
            public bool isSeparationEligibleRuleTR31;
            public bool isWorldRecordEligible;
            public string certificationNotes;
        }

        public struct MarathonPacingResult
        {
            public float totalDurationSec;
            public float averagePaceMinPerKm;
            public float gradeAdjustedPaceMinPerKm;
            public float finalGlycogenGrams;
            public float glycogenDepletionPercent;
            public bool hasHitTheWall;
            public float wallHitDistanceKm;
            public float exogenousCarbsConsumedGrams;
            public float draftingEnergySavingsPercent;
            public float draftingTimeSavedSec;
            public float totalCaloriesKcal;
            public CourseCertification courseCertification;
            public string tacticalDebrief;
        }

        /// <summary>
        /// Evaluates whether a road race course complies with World Athletics Rule TR31.21.2 for World Record eligibility.
        /// - Net elevation drop between start and finish cannot exceed 1 m/km (0.1%).
        /// - The straight-line distance between start and finish shall not exceed 50% of the race distance.
        /// </summary>
        public static CourseCertification EvaluateCourseLegality(
            float distanceM,
            float startElevationM,
            float finishElevationM,
            float startFinishDirectDistanceM)
        {
            float netChange = finishElevationM - startElevationM; // Negative means downhill
            float distanceKm = Mathf.Max(1.0f, distanceM / 1000.0f);
            float dropPerKm = netChange < 0f ? Mathf.Abs(netChange) / distanceKm : 0f;
            float separationPercent = (startFinishDirectDistanceM / distanceM) * 100.0f;

            // WA Rule TR31.21.2 limits:
            // 1. Net drop <= 1.0 m/km (e.g. max 42.2m drop on 42.195km marathon)
            // 2. Straight line separation <= 50.0%
            bool netDropLegal = dropPerKm <= 1.0001f;
            bool separationLegal = separationPercent <= 50.0001f;
            bool isEligible = netDropLegal && separationLegal;

            string notes;
            if (isEligible)
            {
                notes = $"WA Rule TR31.21.2 Certified: Drop {dropPerKm:F2}m/km (Limit 1.0m/km), Separation {separationPercent:F1}% (Limit 50%). Valid for official World Records.";
            }
            else
            {
                notes = "WA Rule TR31.21.2 Ineligible: ";
                if (!netDropLegal) notes += $"Excessive downhill drop ({dropPerKm:F2}m/km > 1.0m/km). ";
                if (!separationLegal) notes += $"Excessive point-to-point separation ({separationPercent:F1}% > 50%). ";
                notes += "Performance valid for course records only (e.g. Boston/Point-to-point).";
            }

            return new CourseCertification
            {
                totalDistanceM = distanceM,
                startElevationM = startElevationM,
                finishElevationM = finishElevationM,
                netElevationChangeM = netChange,
                elevationDropPerKmM = dropPerKm,
                startFinishSeparationPercent = separationPercent,
                isNetDropEligibleRuleTR31 = netDropLegal,
                isSeparationEligibleRuleTR31 = separationLegal,
                isWorldRecordEligible = isEligible,
                certificationNotes = notes
            };
        }

        /// <summary>
        /// Computes Minetti (2002) energy cost of running on a slope:
        /// Cr(i) = 155.4*i^5 - 30.4*i^4 - 32.8*i^3 + 43.4*i^2 + 13.6*i + 3.6 [J/(kg*m)]
        /// where i = grade (slope ratio: delta_h / delta_d).
        /// </summary>
        public static float ComputeMinettiEnergyCost(float gradeIncline)
        {
            float i = Mathf.Clamp(gradeIncline, -0.45f, 0.45f);
            float i2 = i * i;
            float i3 = i2 * i;
            float i4 = i3 * i;
            float i5 = i4 * i;

            float cost = 155.4f * i5 - 30.4f * i4 - 32.8f * i3 + 43.4f * i2 + 13.6f * i + FlatEnergyCostJPerKgM;
            return Mathf.Max(1.5f, cost); // Energetic cost never drops below minimum downhill recoil
        }

        /// <summary>
        /// Simulates full marathon or half-marathon pacing, carbohydrate oxidation, 5km hydration fueling,
        /// and drafting benefits under World Athletics rules.
        /// </summary>
        public static MarathonPacingResult SimulateRoadRace(
            float distanceM,
            float targetFlatPaceMinPerKm,
            float averageCourseGrade,
            float athleteMassKg,
            float vo2MaxMlKgMin,
            float fuelingGramsPerHour,
            bool isInDraftingPack,
            float startElevationM,
            float finishElevationM,
            float startFinishDirectDistanceM)
        {
            var cert = EvaluateCourseLegality(distanceM, startElevationM, finishElevationM, startFinishDirectDistanceM);

            // 1. Minetti Energy Cost & Grade-Adjusted Pace (GAP)
            float energyCostJ = ComputeMinettiEnergyCost(averageCourseGrade);
            float costRatio = energyCostJ / FlatEnergyCostJPerKgM;

            // In drafting pack: 5.5% energy reduction (Pugh 1971 / Polidori 2020)
            float draftingReduction = isInDraftingPack ? 0.055f : 0.0f;
            float effectiveCostRatio = costRatio * (1.0f - draftingReduction);

            // Effective actual pace adjusted for elevation and drafting
            float baseSpeedMps = 1000.0f / (targetFlatPaceMinPerKm * 60.0f);
            float actualSpeedMps = baseSpeedMps / Mathf.Pow(effectiveCostRatio, 0.75f);
            float actualPaceMinPerKm = 1000.0f / (actualSpeedMps * 60.0f);
            float gapMinPerKm = targetFlatPaceMinPerKm;

            // 2. Physiological Glycogen Depletion and Fueling Simulation
            // Marathon runs typically at 78% - 85% of VO2max for elite/sub-elite
            float intensityFraction = Mathf.Clamp(baseSpeedMps / 6.0f, 0.70f, 0.95f);
            // Carbohydrate oxidation rate (g/min) ~ proportional to (intensity - 0.35)
            float choOxidationRateGramsPerMin = Mathf.Max(0.5f, (intensityFraction - 0.35f) * 6.8f);

            float totalDistanceKm = distanceM / 1000.0f;
            float currentGlycogen = StandardGlycogenCapacityGrams;
            float totalCarbsConsumed = 0.0f;
            bool hitWall = false;
            float wallDistanceKm = -1.0f;

            // Step through kilometer by kilometer
            float cumulativeSeconds = 0.0f;
            for (float km = 1.0f; km <= totalDistanceKm; km += 1.0f)
            {
                float kmSpeedMps = actualSpeedMps;

                // Check 5km refueling stations (Rule TR55.8: official tables at 5km intervals)
                if (km % 5.0f == 0.0f && km < totalDistanceKm)
                {
                    // Ingest carbohydrates (e.g. 60g/hr = 14.4g per ~14.4 min 5k)
                    float splitTimeHours = (5000.0f / kmSpeedMps) / 3600.0f;
                    float ingested = fuelingGramsPerHour * splitTimeHours;
                    totalCarbsConsumed += ingested;
                    // Exogenous carb oxidation saves 85% equivalent of endogenous glycogen
                    currentGlycogen = Mathf.Min(StandardGlycogenCapacityGrams, currentGlycogen + ingested * 0.85f);
                }

                float kmTimeMin = (1000.0f / kmSpeedMps) / 60.0f;
                float kmCarbsBurned = choOxidationRateGramsPerMin * kmTimeMin;
                currentGlycogen -= kmCarbsBurned;

                // Check "Hitting the Wall" (Bonking)
                if (currentGlycogen <= CriticalGlycogenThresholdGrams && !hitWall)
                {
                    hitWall = true;
                    wallDistanceKm = km;
                }

                // If wall is hit, athlete suffers a 30% speed penalty due to shift to lipid oxidation
                if (hitWall)
                {
                    kmSpeedMps *= 0.70f;
                }

                cumulativeSeconds += 1000.0f / kmSpeedMps;
            }

            // Time saved via drafting: comparison with solo running
            float soloSpeedMps = baseSpeedMps / Mathf.Pow(costRatio, 0.75f);
            float soloTotalSec = distanceM / soloSpeedMps;
            float timeSavedSec = isInDraftingPack ? Mathf.Max(0f, soloTotalSec - cumulativeSeconds) : 0.0f;

            float finalGlycogenClamped = Mathf.Max(10.0f, currentGlycogen);
            float depletionPercent = ((StandardGlycogenCapacityGrams - finalGlycogenClamped) / StandardGlycogenCapacityGrams) * 100.0f;

            // Total energetic expenditure (kcal) = Cr * mass * distance / 4184 J/kcal
            float totalJoules = energyCostJ * athleteMassKg * distanceM;
            float totalKcal = totalJoules / 4184.0f;

            int hrs = (int)(cumulativeSeconds / 3600.0f);
            int mins = (int)((cumulativeSeconds % 3600.0f) / 60.0f);
            float secs = cumulativeSeconds % 60.0f;
            string timeFormatted = $"{hrs}:{mins:00}:{secs:05.2f}";

            string debrief = $"[MARATHON ROAD PACING DEBRIEF]\n" +
                             $"Distance: {totalDistanceKm:F2} km | Official Time: {timeFormatted} (Avg Pace: {actualPaceMinPerKm:F2} min/km, GAP: {gapMinPerKm:F2} min/km)\n" +
                             $"Elevation Grade: {averageCourseGrade * 100.0f:F1}% (Minetti Cr: {energyCostJ:F2} J/kg/m vs Flat: {FlatEnergyCostJPerKgM:F2})\n" +
                             $"Pack Drafting: {(isInDraftingPack ? $"ACTIVE (-5.5% drag, saved {timeSavedSec:F1}s)" : "SOLO")}\n" +
                             $"Fueling (Rule TR55.8): {totalCarbsConsumed:F0}g ingested | Final Glycogen: {finalGlycogenClamped:F0}g ({depletionPercent:F1}% depleted)\n" +
                             $"Status: {(hitWall ? $"⚠️ HIT THE WALL at {wallDistanceKm:F1} km (severe slowdown)" : "STABLE PACING (Full glycogen endurance)")}\n" +
                             $"Course Legality: {(cert.isWorldRecordEligible ? "LEGAL WORLD RECORD ELIGIBLE" : "NON-RATIFIABLE (Exceeds TR31 limits)")}";

            return new MarathonPacingResult
            {
                totalDurationSec = cumulativeSeconds,
                averagePaceMinPerKm = actualPaceMinPerKm,
                gradeAdjustedPaceMinPerKm = gapMinPerKm,
                finalGlycogenGrams = finalGlycogenClamped,
                glycogenDepletionPercent = depletionPercent,
                hasHitTheWall = hitWall,
                wallHitDistanceKm = wallDistanceKm,
                exogenousCarbsConsumedGrams = totalCarbsConsumed,
                draftingEnergySavingsPercent = draftingReduction * 100.0f,
                draftingTimeSavedSec = timeSavedSec,
                totalCaloriesKcal = totalKcal,
                courseCertification = cert,
                tacticalDebrief = debrief
            };
        }
    }
}
