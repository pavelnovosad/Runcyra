using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA World Athletics Shoe Regulation Compliance Solver (Rule TR 3).
    /// Enforces official World Athletics footwear regulations across all disciplines:
    /// 1. Maximum Sole Stack Height:
    ///    - Track events up to 800m (Sprints): 20.0 mm max
    ///    - Track events 800m and above (Distance/Steeplechase): 25.0 mm max
    ///    - Road events (Marathon, Half-Marathon, Race Walking): 40.0 mm max
    ///    - Field events (High Jump, Triple Jump): 20.0 mm / 25.0 mm max
    /// 2. Carbon-Fiber Plate Limit: Maximum 1 embedded rigid plate (no multi-tier stacked plates).
    /// 3. Bib Number Compliance: Front chest + back (or single bib for vertical jumps).
    /// </summary>
    public class WorldAthleticsShoeRegulationComplianceSolver : MonoBehaviour
    {
        public enum DisciplineShoeCategory
        {
            TrackSprintsUnder800m,
            TrackDistance800mPlus,
            RoadMarathonWalking,
            FieldVerticalJumps,
            FieldThrowsHorizontal
        }

        [System.Serializable]
        public struct ShoeComplianceReport
        {
            public float measuredSoleStackHeightMm;
            public float maxPermittedStackHeightMm;
            public int carbonPlatesCount;
            public bool isShoeFullyLegal;
            public bool isBibNumberCompliant;
            public string shoeComplianceLog;
        }

        /// <summary>
        /// Pure static calculation of World Athletics Rule TR 3 shoe homologation.
        /// </summary>
        public static ShoeComplianceReport EvaluateShoeCompliance(
            DisciplineShoeCategory category,
            float stackHeightMm,
            int carbonPlateLayersCount,
            int bibNumbersAttachedCount = 2)
        {
            float maxAllowed = category switch
            {
                DisciplineShoeCategory.TrackSprintsUnder800m => 20.0f,
                DisciplineShoeCategory.TrackDistance800mPlus => 25.0f,
                DisciplineShoeCategory.RoadMarathonWalking => 40.0f,
                DisciplineShoeCategory.FieldVerticalJumps => 20.0f,
                _ => 25.0f
            };

            bool heightLegal = stackHeightMm <= maxAllowed + 0.05f;
            bool plateLegal = carbonPlateLayersCount <= 1;
            bool bibLegal = (category == DisciplineShoeCategory.FieldVerticalJumps) ? (bibNumbersAttachedCount >= 1) : (bibNumbersAttachedCount >= 2);

            bool overallLegal = heightLegal && plateLegal && bibLegal;

            string log = overallLegal
                ? $"WA TR3 SHOE COMPLIANCE: APPROVED! Stack: {stackHeightMm:F1}mm (Max: {maxAllowed:F0}mm) | Carbon Plates: {carbonPlateLayersCount} | Bibs: {bibNumbersAttachedCount} [HOMOLOGATED]"
                : $"WA TR3 SHOE COMPLIANCE: ILLEGAL! {(heightLegal ? "" : $"[STACK HEIGHT EXCEEDED: {stackHeightMm:F1}mm > {maxAllowed:F0}mm] ")}{(plateLegal ? "" : $"[CARBON PLATES EXCEEDED: {carbonPlateLayersCount} > 1] ")}{(bibLegal ? "" : "[INSUFFICIENT BIB NUMBERS]")}";

            return new ShoeComplianceReport
            {
                measuredSoleStackHeightMm = stackHeightMm,
                maxPermittedStackHeightMm = maxAllowed,
                carbonPlatesCount = carbonPlateLayersCount,
                isShoeFullyLegal = overallLegal,
                isBibNumberCompliant = bibLegal,
                shoeComplianceLog = log
            };
        }
    }
}
