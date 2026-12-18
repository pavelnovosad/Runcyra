using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Subdermal Vascular Dilation & Vein Engorgement Director.
    /// Simulates acute nitric oxide (NO) endothelial vasodilation and extreme systolic arterial surge (up to 195 mmHg):
    /// Prominent bulging superficial veins (Biceps, Forearms, Calves, Quads) with dynamic normal map depth displacement.
    /// </summary>
    public class SubdermalVascularDilationDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct VascularEngorgementState
        {
            public float systolicPressureMmHg;    // 120 (rest) to 195 mmHg (peak sprint)
            public float veinBulgeHeightMm;       // 0.2 to 3.4 mm
            public float vascularNormalMapOpacity01;// 0.0 to 0.95
            public bool isPeakVasodilationActive;
            public string vascularPhysiologySummary;
        }

        /// <summary>
        /// Pure static calculation of vascular vasodilation and vein engorgement.
        /// </summary>
        public static VascularEngorgementState CalculateVascularDilation(
            float heartRateBpm,
            float anaerobicEffort01)
        {
            float bp = 120.0f + (anaerobicEffort01 * 75.0f); // Up to 195 mmHg
            bool active = bp > 160.0f;

            float bulge = active ? Mathf.Lerp(0.5f, 3.2f, (bp - 160f) / 35f) : 0.2f;
            float opacity = active ? Mathf.Lerp(0.2f, 0.92f, (bp - 160f) / 35f) : 0.05f;

            string summary = active
                ? $"VASCULAR ENGORGEMENT: Blood Pressure {bp:F0} mmHg | Superficial Vein Bulge: {bulge:F1}mm (Nitric Oxide Dilation Active)"
                : $"NORMAL HEMODYNAMICS: Blood Pressure {bp:F0} mmHg | Veins Flat.";

            return new VascularEngorgementState
            {
                systolicPressureMmHg = bp,
                veinBulgeHeightMm = bulge,
                vascularNormalMapOpacity01 = opacity,
                isPeakVasodilationActive = active,
                vascularPhysiologySummary = summary
            };
        }
    }
}
