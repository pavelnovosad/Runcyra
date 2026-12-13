using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race German Chamomile Bisabolol & Blue Azulene Calming Gel Director.
    /// Simulates post-race skin soothing using German chamomile bisabolol & blue azulene liposomal emulsion:
    /// Calms cutaneous erythema (+70%), relieves windburn stinging sensation (-55%), and provides a velvety matte porcelain skin finish.
    /// </summary>
    public class PostRaceChamomileAzuleneCalmingDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ChamomileAzuleneState
        {
            public float erythemaCalmingBoostPct;// +70.0%
            public float windburnReliefPct;      // +55.0%
            public float velvetyMatteFinish01;   // 0.93
            public bool isCalmingGelActive;
            public string chamomileClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of chamomile bisabolol and azulene gel therapy.
        /// </summary>
        public static ChamomileAzuleneState EvaluateCalmingTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float erythema = 35.0f + ((mins / 30.0f) * 35.0f); // Up to +70%
            float windburn = 25.0f + ((mins / 30.0f) * 30.0f); // Up to +55%
            float matte = 0.65f + ((mins / 30.0f) * 0.28f);    // Up to 0.93

            string summary = $"CHAMOMILE & AZULENE GEL: {mins} Mins | Erythema Calming: +{erythema:F0}% | Windburn Defense: +{windburn:F0}% | Velvet Finish: {matte * 100:F0}%";

            return new ChamomileAzuleneState
            {
                erythemaCalmingBoostPct = erythema,
                windburnReliefPct = windburn,
                velvetyMatteFinish01 = matte,
                isCalmingGelActive = true,
                chamomileClinicalSummary = summary
            };
        }
    }
}
