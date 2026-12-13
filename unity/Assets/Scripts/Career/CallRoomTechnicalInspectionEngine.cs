using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// World Athletics Rule TR5.2 & TR4 Call Room Equipment Scrutiny & Compliance Engine.
    /// Simulates official pre-competition technical inspection in the stadium call room:
    /// - TR5.2: Spike pin length, count (max 11 pins), and geometric profile (pyramid/compression vs prohibited needles).
    /// - TR4: Uniform & sponsor logo dimensions (max 40 cm² manufacturer logo, max 120 cm² federation sponsor).
    /// - Dual bib identification transponder RFID check.
    /// </summary>
    public static class CallRoomTechnicalInspectionEngine
    {
        public enum InspectionVerdict
        {
            ClearedGreenBadge,      // 100% compliant with World Athletics TR5.2 & TR4
            WarningTapeOverRequired, // Minor branding overflow; logo taped over, cleared to race
            DisqualifiedNonCompliant // Illegal spike length or unresolvable gear infringement
        }

        [Serializable]
        public struct CallRoomInspectionResult
        {
            public bool isClearedForTrack;
            public InspectionVerdict verdict;
            public string disciplineName;
            public float measuredSpikeLengthMm;
            public float maxAllowedSpikeLengthMm;
            public int spikePinCount;
            public bool isSpikeGeometryLegal;
            public float manufacturerLogoAreaCm2;
            public float sponsorBadgeAreaCm2;
            public bool isBrandingCompliant;
            public bool isBibTransponderActive;
            public string inspectionDocketNumber;
            public string inspectionSummary;
        }

        public const float MaxTrackSpikeLengthMm = 9.0f;       // World Athletics synthetic track limit for sprints/distance
        public const float MaxFieldSpikeLengthMm = 12.0f;      // High Jump and Javelin allow up to 12.0mm
        public const int MaxAllowedPinsPerShoe = 11;           // World Athletics Rule TR5.2
        public const float MaxManufacturerLogoCm2 = 40.0f;     // Rule TR4 allowable manufacturer logo
        public const float MaxFederationSponsorCm2 = 120.0f;   // Rule TR4 allowable national federation sponsor

        /// <summary>
        /// Conducts official World Athletics Call Room pre-event equipment scrutiny.
        /// </summary>
        public static CallRoomInspectionResult ConductInspection(
            string discipline,
            float spikeLengthMm,
            int pinCount,
            bool isPyramidOrCompression,
            float manufacturerLogoCm2,
            float sponsorBadgeCm2,
            bool transponderActive)
        {
            string cleanDiscipline = string.IsNullOrEmpty(discipline) ? "100m" : discipline.Trim();
            bool isHighJumpOrJavelin = cleanDiscipline.IndexOf("High Jump", StringComparison.OrdinalIgnoreCase) >= 0 ||
                                       cleanDiscipline.IndexOf("HJ", StringComparison.OrdinalIgnoreCase) >= 0 ||
                                       cleanDiscipline.IndexOf("Javelin", StringComparison.OrdinalIgnoreCase) >= 0 ||
                                       cleanDiscipline.IndexOf("JT", StringComparison.OrdinalIgnoreCase) >= 0;

            float maxSpikeAllowed = isHighJumpOrJavelin ? MaxFieldSpikeLengthMm : MaxTrackSpikeLengthMm;

            bool spikeLengthLegal = spikeLengthMm <= maxSpikeAllowed + 0.05f;
            bool pinCountLegal = pinCount <= MaxAllowedPinsPerShoe;
            bool spikeGeometryLegal = isPyramidOrCompression;
            bool spikesFullyLegal = spikeLengthLegal && pinCountLegal && spikeGeometryLegal;

            bool manufacturerLogoLegal = manufacturerLogoCm2 <= MaxManufacturerLogoCm2;
            bool sponsorBadgeLegal = sponsorBadgeCm2 <= MaxFederationSponsorCm2;
            bool brandingFullyLegal = manufacturerLogoLegal && sponsorBadgeLegal;

            InspectionVerdict verdict;
            bool cleared;

            if (!spikesFullyLegal || !transponderActive)
            {
                verdict = InspectionVerdict.DisqualifiedNonCompliant;
                cleared = false;
            }
            else if (!brandingFullyLegal)
            {
                // Minor branding violation under TR4 can be resolved by referee taping over oversized emblem
                verdict = InspectionVerdict.WarningTapeOverRequired;
                cleared = true;
            }
            else
            {
                verdict = InspectionVerdict.ClearedGreenBadge;
                cleared = true;
            }

            string docket = $"WA-CR-{Math.Abs((discipline + spikeLengthMm.ToString("F1")).GetHashCode()) % 90000 + 10000}";

            string statusText = verdict switch
            {
                InspectionVerdict.ClearedGreenBadge => "CLEARED FOR TRACK ENTRANCE [GREEN BADGE]",
                InspectionVerdict.WarningTapeOverRequired => "OFFICIAL WARNING: OVERSIZED BRANDING TAPED OVER [RULE TR4]",
                _ => "DISQUALIFIED: NON-COMPLIANT SPIKES OR INACTIVE RFID TRANSPONDER [RULE TR5.2]"
            };

            string summary = $"[CALL ROOM DOCKET {docket}] Event: {cleanDiscipline} | Status: {statusText} | " +
                             $"Spikes: {spikeLengthMm:F1}mm/{maxSpikeAllowed:F1}mm ({pinCount} pins, {(spikeGeometryLegal ? "Legal Pyramid" : "Illegal Needle")}) | " +
                             $"Logos: Mfr {manufacturerLogoCm2:F1}cm² (max 40), Sponsor {sponsorBadgeCm2:F1}cm² (max 120) | " +
                             $"RFID: {(transponderActive ? "ACTIVE" : "FAULT")}";

            return new CallRoomInspectionResult
            {
                isClearedForTrack = cleared,
                verdict = verdict,
                disciplineName = cleanDiscipline,
                measuredSpikeLengthMm = spikeLengthMm,
                maxAllowedSpikeLengthMm = maxSpikeAllowed,
                spikePinCount = pinCount,
                isSpikeGeometryLegal = spikeGeometryLegal,
                manufacturerLogoAreaCm2 = manufacturerLogoCm2,
                sponsorBadgeAreaCm2 = sponsorBadgeCm2,
                isBrandingCompliant = brandingFullyLegal,
                isBibTransponderActive = transponderActive,
                inspectionDocketNumber = docket,
                inspectionSummary = summary
            };
        }
    }
}
