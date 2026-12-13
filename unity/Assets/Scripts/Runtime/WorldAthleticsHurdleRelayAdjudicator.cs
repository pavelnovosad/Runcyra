using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA World Athletics Hurdle & Relay Adjudicator (Rules TR 22, TR 23, TR 24).
    /// Enforces official hurdles, steeplechase, and relay regulations:
    /// - TR 22.6.1: Trailing leg clearance below the horizontal plane of the hurdle top bar -> DQ.
    /// - TR 22.6.2: Deliberate knocking down of hurdle with hands/foot -> DQ (accidental knockdown is legal).
    /// - TR 24.3: 30.0m takeover zone (baton position strictly inside the 30m zone box at handover moment).
    /// - TR 24.6: Dropped baton recovery (must be retrieved solely by the runner who dropped it).
    /// </summary>
    public class WorldAthleticsHurdleRelayAdjudicator : MonoBehaviour
    {
        [System.Serializable]
        public struct HurdleClearanceReport
        {
            public bool isHurdleClearanceLegal;
            public bool isTrailingLegInfraction;
            public bool isDeliberateKnockdown;
            public string hurdleJudgementVerdict;
        }

        [System.Serializable]
        public struct RelayExchangeReport
        {
            public float batonHandoverPositionMeters;// 0.0 to 30.0m
            public bool isExchangeInside30mZone;
            public bool isBatonRecoveredLegally;
            public bool isRelayExchangeLegal;
            public string relayJudgementVerdict;
        }

        /// <summary>
        /// Pure static calculation of hurdle clearance legality under TR 22.6.
        /// </summary>
        public static HurdleClearanceReport EvaluateHurdle(
            bool trailingLegBelowBarPlane,
            bool deliberateKnockdown,
            bool accidentalTouchKnockdown)
        {
            bool illegal = trailingLegBelowBarPlane || deliberateKnockdown;

            string verdict = illegal
                ? $"WA TR 22.6 HURDLE DQ: {(trailingLegBelowBarPlane ? "[TRAILING LEG OUTSIDE/BELOW BAR] " : "")}{(deliberateKnockdown ? "[INTENTIONAL HURDLE KNOCKDOWN]" : "")}"
                : $"WA TR 22.6 HURDLE CLEARANCE: LEGAL! {(accidentalTouchKnockdown ? "[Accidental Touch - No Infraction]" : "[Clean Clearance]")}";

            return new HurdleClearanceReport
            {
                isHurdleClearanceLegal = !illegal,
                isTrailingLegInfraction = trailingLegBelowBarPlane,
                isDeliberateKnockdown = deliberateKnockdown,
                hurdleJudgementVerdict = verdict
            };
        }

        /// <summary>
        /// Pure static calculation of relay baton exchange legality under TR 24.
        /// </summary>
        public static RelayExchangeReport EvaluateRelayExchange(
            float batonPositionIn30mZoneMeters,
            bool batonDropped,
            bool recoveredBySameAthlete)
        {
            bool inZone = batonPositionIn30mZoneMeters >= 0.0f && batonPositionIn30mZoneMeters <= 30.0f;
            bool batonLegal = !batonDropped || (batonDropped && recoveredBySameAthlete);
            bool overallLegal = inZone && batonLegal;

            string verdict = overallLegal
                ? $"WA TR 24 RELAY EXCHANGE: LEGAL! Baton passed at {batonPositionIn30mZoneMeters:F2}m inside 30.0m takeover zone."
                : $"WA TR 24 RELAY DQ: {(inZone ? "" : $"[OUTSIDE 30m ZONE: {batonPositionIn30mZoneMeters:F2}m] ")}{(batonLegal ? "" : "[BATON RETRIEVED BY WRONG ATHLETE]")}";

            return new RelayExchangeReport
            {
                batonHandoverPositionMeters = batonPositionIn30mZoneMeters,
                isExchangeInside30mZone = inZone,
                isBatonRecoveredLegally = batonLegal,
                isRelayExchangeLegal = overallLegal,
                relayJudgementVerdict = verdict
            };
        }
    }
}
