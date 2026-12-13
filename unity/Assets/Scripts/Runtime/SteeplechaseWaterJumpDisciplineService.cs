using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 3000m Steeplechase Water Jump & Fixed Barrier Physics Engine.
    /// Simulates 0.914m heavy wooden barrier foot-plant vs clearing leap, 3.66m sloped water pit immersion (70cm to 0cm),
    /// hydrodynamic water drag resistance, and wet spike mass surge (+85g per shoe).
    /// </summary>
    public class SteeplechaseWaterJumpDisciplineService : MonoBehaviour
    {
        public enum WaterJumpTechnique
        {
            TopBarrierStepPlant, // Traditional: Plant one foot on top of heavy barrier and launch deep
            DirectHurdleClearance// Dangerous/Aggressive: Flying clear over the barrier without touching
        }

        [System.Serializable]
        public struct WaterJumpExecutionResult
        {
            public WaterJumpTechnique techniqueUsed;
            public float landingWaterDepthCm;      // 0cm (dry lip edge) to 60cm (deep pit plunge)
            public float waterDragDecelerationMps; // Momentum loss in water
            public float wetShoeAddedWeightGrams;  // +60g to +95g
            public bool isCleanExit;               // True if maintained balance on exit slope
            public string steeplechaseReport;
        }

        /// <summary>
        /// Pure static calculation of steeplechase barrier clearance and water pit splashdown.
        /// </summary>
        public static WaterJumpExecutionResult CalculateWaterJump(
            WaterJumpTechnique technique,
            float entrySpeedMps,
            float jumpPushOffForceNewtons,
            float athleteMassKg = 68f)
        {
            // Landing depth: Pit is 3.66m long, depth linearly decreases from 70cm under barrier to 0cm at exit
            // Strong push off barrier (> 1400 N) achieves ~ 3.2m jump distance -> shallow water (10cm depth)
            float jumpDistanceM = (jumpPushOffForceNewtons / 1500f) * 3.4f;
            jumpDistanceM = Mathf.Clamp(jumpDistanceM, 1.8f, 3.8f);

            // Water depth at landing point (0 at 3.66m)
            float depthFraction = 1.0f - Mathf.Clamp01(jumpDistanceM / 3.66f);
            float landingDepthCm = depthFraction * 70.0f;

            // Water drag scales with depth
            float dragLoss = (landingDepthCm / 70f) * 1.85f; // m/s lost

            // Wet shoe mass surge
            float wetGrams = Mathf.Lerp(45f, 95f, landingDepthCm / 70f);
            bool cleanExit = landingDepthCm < 35.0f;

            string report = cleanExit
                ? $"WATER JUMP (CLEAN): {jumpDistanceM:F2}m leap | Water Depth: {landingDepthCm:F1}cm | Drag Loss: -{dragLoss:F2} m/s"
                : $"WATER JUMP (DEEP PLUNGE): {jumpDistanceM:F2}m leap | Water Depth: {landingDepthCm:F1}cm | Heavy Drag: -{dragLoss:F2} m/s";

            return new WaterJumpExecutionResult
            {
                techniqueUsed = technique,
                landingWaterDepthCm = landingDepthCm,
                waterDragDecelerationMps = dragLoss,
                wetShoeAddedWeightGrams = wetGrams,
                isCleanExit = cleanExit,
                steeplechaseReport = report
            };
        }
    }
}
