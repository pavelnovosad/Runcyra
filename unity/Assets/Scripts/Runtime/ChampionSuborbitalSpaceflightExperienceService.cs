using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Suborbital Spaceflight Experience & Zero-Gravity Overview Effect Service.
    /// Simulates an ultra-exclusive commercial astronaut suborbital spaceflight past the Kármán Line (100 km altitude):
    /// 4 minutes of pure zero-gravity floating, Earth curvature overview effect, and ultimate +40% Global Prestige Aura.
    /// </summary>
    public class ChampionSuborbitalSpaceflightExperienceService : MonoBehaviour
    {
        [System.Serializable]
        public struct SuborbitalSpaceflightReport
        {
            public string spacecraftVesselName;   // e.g. "VSS CYRA APOGEE • Suborbital"
            public float peakApogeeAltitudeKm;   // 106.5 km (Past Kármán Line)
            public float zeroGravityFloatMinutes;// 4.2 mins
            public bool isAstronautWingsAwarded; // True (FAA/Commercial Astronaut)
            public float globalPrestigeMultiplier;// 1.40x (+40%)
            public long spaceflightTicketCostEc;  // 250,000 EC
            public string astronautMissionLog;
        }

        /// <summary>
        /// Pure static calculation of suborbital spaceflight mission parameters and prestige boost.
        /// </summary>
        public static SuborbitalSpaceflightReport BookSpaceflightMission(
            int totalCareerOlympicGoldMedals,
            long totalPrestigePoints)
        {
            bool eligible = totalCareerOlympicGoldMedals >= 3 || totalPrestigePoints >= 15000;

            float apogee = 106.8f; // km
            float zeroG = 4.2f;    // minutes
            float prestige = eligible ? 1.40f : 1.0f;
            long cost = 250000;

            string log = eligible
                ? $"MISSION ACCOMPLISHED: Reached Apogee {apogee:F1} km! Experienced Overview Effect in Zero-G ({zeroG:F1} mins) | Commercial Astronaut Wings Awarded (+40% Prestige)"
                : "LAUNCH CLEARANCE DENIED: Requires minimum 3 Olympic Gold Medals or 15,000 Prestige Points to secure suborbital seat.";

            return new SuborbitalSpaceflightReport
            {
                spacecraftVesselName = "VSS CYRA APOGEE • Suborbital Rocketplane",
                peakApogeeAltitudeKm = apogee,
                zeroGravityFloatMinutes = zeroG,
                isAstronautWingsAwarded = eligible,
                globalPrestigeMultiplier = prestige,
                spaceflightTicketCostEc = cost,
                astronautMissionLog = log
            };
        }
    }
}
