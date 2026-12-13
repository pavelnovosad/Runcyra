using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Alpine Edelweiss Stem Cell & Bio-Placenta Dermal Director.
    /// Simulates alpine botanical cellular recovery: Leontopodium alpinum flower stem cells & bio-placenta
    /// peptide growth factors, +65% cellular UV/sunburn repair, +70% collagen matrix synthesis, and velvety porcelain finish.
    /// </summary>
    public class PostRaceAlpineEdelweissStemCellDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct EdelweissStemCellState
        {
            public float uvDamageRepairPct;      // +65.0%
            public float collagenSynthesisBoostPct;// +70.0%
            public float porcelainFinishLuster01;// 0.95
            public bool isEdelweissSerumActive;
            public string edelweissClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of alpine edelweiss stem cell infusion.
        /// </summary>
        public static EdelweissStemCellState EvaluateEdelweissTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float uv = 35.0f + ((mins / 30.0f) * 30.0f);       // Up to +65%
            float collagen = 40.0f + ((mins / 30.0f) * 30.0f); // Up to +70%
            float luster = 0.65f + ((mins / 30.0f) * 0.30f);   // Up to 0.95

            string summary = $"EDELWEISS STEM CELL FACIAL: {mins} Mins | UV Repair: +{uv:F0}% | Collagen: +{collagen:F0}% | Porcelain Finish: {luster * 100:F0}%";

            return new EdelweissStemCellState
            {
                uvDamageRepairPct = uv,
                collagenSynthesisBoostPct = collagen,
                porcelainFinishLuster01 = luster,
                isEdelweissSerumActive = true,
                edelweissClinicalSummary = summary
            };
        }
    }
}
