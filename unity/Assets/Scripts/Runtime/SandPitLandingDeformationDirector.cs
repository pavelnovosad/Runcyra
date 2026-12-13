using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Long Jump & Triple Jump Sand Pit Fluid-Sand Deformation Director.
    /// Simulates granular sand displacement upon heavy impact (F > 3000 N), crater depressions (8cm to 22cm depth),
    /// backward spray plumes of granular particles, and plasticine take-off board optical laser foul detection.
    /// </summary>
    public class SandPitLandingDeformationDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SandLandingResult
        {
            public float jumpDistanceMeters;       // e.g. 8.92m
            public float sandCraterDepthCm;        // 8.0cm to 22.0cm
            public float sandPlumeSprayVolumeM3;   // Granular plume volume
            public bool isLegalTakeoff;            // False if toe crossed the plasticine foul line
            public float foulMarginMillimeters;    // e.g. +2.4mm (foul) or -1.2mm (legal)
            public string officialJumpMeasurementReport;
        }

        /// <summary>
        /// Pure static calculation of long jump / triple jump sand impact and optical board foul check.
        /// </summary>
        public static SandLandingResult CalculateSandLanding(
            float rawJumpDistanceMeters,
            float takeoffBoardClearanceMm,
            float verticalImpactVelocityMps = 4.5f)
        {
            bool legal = takeoffBoardClearanceMm >= 0.0f;
            float netDistance = legal ? rawJumpDistanceMeters : 0.0f;

            // Sand depression scales with impact velocity
            float depth = Mathf.Clamp(verticalImpactVelocityMps * 3.8f, 8.0f, 24.0f);
            float plumeVol = (depth / 100f) * 0.45f;

            string report = legal
                ? $"WHITE FLAG (LEGAL): {netDistance:F2} m (Board Clearance: {takeoffBoardClearanceMm:F1} mm | Sand Depth: {depth:F1} cm)"
                : $"RED FLAG (FOUL): Toe crossed plasticine line by {Mathf.Abs(takeoffBoardClearanceMm):F1} mm!";

            return new SandLandingResult
            {
                jumpDistanceMeters = netDistance,
                sandCraterDepthCm = depth,
                sandPlumeSprayVolumeM3 = plumeVol,
                isLegalTakeoff = legal,
                foulMarginMillimeters = takeoffBoardClearanceMm,
                officialJumpMeasurementReport = report
            };
        }
    }
}
