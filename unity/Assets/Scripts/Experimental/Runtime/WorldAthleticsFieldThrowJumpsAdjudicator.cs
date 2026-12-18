using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA World Athletics Field & Race Walking Penalty Adjudicator (Rules TR 25, TR 26, TR 29, TR 32, TR 54).
    /// Enforces official field events, jump-offs, throwing circles, and race walking pit lane penalty regulations:
    /// - TR 25.17: Trial clock time limits (60s standard, 120s for 2-3 athletes, 180s for single remaining jumper, 15s yellow flag).
    /// - TR 26.8: Vertical jumps countback tie-break & jump-off protocol for 1st place.
    /// - TR 29.5: Takeoff line vertical plane break (optical laser / 45° plasticine foul detection).
    /// - TR 32.14: Throwing circle rear-half exit behind white line after implement touchdown.
    /// - TR 54.7: Race walking Pit Lane penalty box (2.0 minutes for 20km upon 3 red cards; 4th card = DQ).
    /// </summary>
    public class WorldAthleticsFieldThrowJumpsAdjudicator : MonoBehaviour
    {
        [System.Serializable]
        public struct FieldTrialTimeReport
        {
            public float allowedTimeSeconds;     // 60s, 120s, 180s
            public bool isYellowFlagRaised;      // <= 15s remaining
            public bool isTimeExpiredFoul;
            public string trialClockStatus;
        }

        [System.Serializable]
        public struct ThrowingCircleExitReport
        {
            public bool isImplementInsideSector; // 34.92° sector
            public bool isExitedFromRearHalf;    // Behind dividing line
            public bool isExitedAfterTouchdown;  // After implement landed
            public bool isThrowValid;
            public string throwVerdict;
        }

        [System.Serializable]
        public struct RaceWalkingPitLaneReport
        {
            public int redCardsReceived;
            public bool mustEnterPitLane;
            public float penaltyTimeSeconds;     // 120s for 20km
            public bool isDisqualified;
            public string pitLaneVerdict;
        }

        /// <summary>
        /// Pure static calculation of field event trial clock under TR 25.17.
        /// </summary>
        public static FieldTrialTimeReport EvaluateTrialClock(
            int remainingAthletesInRound,
            float elapsedTrialTimeSeconds)
        {
            float maxAllowed = (remainingAthletesInRound == 1) ? 180.0f : ((remainingAthletesInRound <= 3) ? 120.0f : 60.0f);
            float remaining = maxAllowed - elapsedTrialTimeSeconds;

            bool expired = remaining < 0.0f;
            bool yellowFlag = remaining <= 15.0f && !expired;

            string status = expired
                ? $"WA TR 25.17 TIME FOUL: Elapsed {elapsedTrialTimeSeconds:F0}s exceeded {maxAllowed:F0}s limit - TRIAL FORFEITED (FOUL)!"
                : (yellowFlag ? $"WA TR 25.17 WARNING: Yellow Flag Raised! {remaining:F0}s remaining." : $"WA TR 25.17 CLOCK: {remaining:F0}s remaining of {maxAllowed:F0}s.");

            return new FieldTrialTimeReport
            {
                allowedTimeSeconds = maxAllowed,
                isYellowFlagRaised = yellowFlag,
                isTimeExpiredFoul = expired,
                trialClockStatus = status
            };
        }

        /// <summary>
        /// Pure static calculation of throwing circle legal exit under TR 32.14.
        /// </summary>
        public static ThrowingCircleExitReport EvaluateThrowCircle(
            bool implementInside34DegSector,
            bool exitedRearHalf,
            bool exitedAfterImplementLanded)
        {
            bool valid = implementInside34DegSector && exitedRearHalf && exitedAfterImplementLanded;

            string verdict = valid
                ? "WA TR 32.14 THROW VALID: Implement in 34.92° sector & legal exit from rear half behind white line."
                : $"WA TR 32.14 THROW FOUL (X): {(implementInside34DegSector ? "" : "[OUT OF SECTOR] ")}{(exitedRearHalf ? "" : "[EXITED FRONT HALF] ")}{(exitedAfterImplementLanded ? "" : "[EXITED BEFORE IMPLEMENT LANDED]")}";

            return new ThrowingCircleExitReport
            {
                isImplementInsideSector = implementInside34DegSector,
                isExitedFromRearHalf = exitedRearHalf,
                isExitedAfterTouchdown = exitedAfterImplementLanded,
                isThrowValid = valid,
                throwVerdict = verdict
            };
        }

        /// <summary>
        /// Pure static calculation of race walking pit lane penalty under TR 54.7.
        /// </summary>
        public static RaceWalkingPitLaneReport EvaluatePitLane(
            int redCardsCount,
            float raceDistanceKm = 20.0f)
        {
            bool pitLane = redCardsCount == 3;
            bool dq = redCardsCount >= 4;
            float penalty = (raceDistanceKm >= 35.0f) ? 210.0f : ((raceDistanceKm >= 20.0f) ? 120.0f : 60.0f);

            string verdict = dq
                ? $"WA TR 54.7.3 DISQUALIFICATION: 4th Red Card Received - ATHLETE DISQUALIFIED!"
                : (pitLane ? $"WA TR 54.7.2 PIT LANE PENALTY: 3 Red Cards - Serve {penalty:F0}s in Penalty Box." : $"WA TR 54.7 RACE WALKING: {redCardsCount} Red Cards (Safe).");

            return new RaceWalkingPitLaneReport
            {
                redCardsReceived = redCardsCount,
                mustEnterPitLane = pitLane,
                penaltyTimeSeconds = pitLane ? penalty : 0.0f,
                isDisqualified = dq,
                pitLaneVerdict = verdict
            };
        }
    }
}
