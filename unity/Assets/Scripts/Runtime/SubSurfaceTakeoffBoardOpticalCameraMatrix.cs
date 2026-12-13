using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Sub-Surface Sapphire Glass Takeoff Board Optical Camera Matrix (4000 fps).
    /// Simulates ultra-high-speed microscopic cameras embedded flush beneath scratch-proof sapphire glass inside the long/triple jump takeoff board:
    /// Captures outsole spike plate deflection, carbon fiber torsion, and micro-millimeter (0.05 mm) foul line toe overhang validation.
    /// </summary>
    public class SubSurfaceTakeoffBoardOpticalCameraMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct BoardCameraFootplantSnapshot
        {
            public float footplantImpactForceKn; // e.g. 8.5 kN
            public float toeClearanceToFoulLineMm;// e.g. +2.4 mm (Legal) or -0.5 mm (Foul)
            public bool isTakeoffLegal;
            public float cameraFrameRateFps;     // 4000.0 fps
            public string opticalBoardReport;
        }

        /// <summary>
        /// Pure static calculation of subsurface takeoff board optical inspection.
        /// </summary>
        public static BoardCameraFootplantSnapshot InspectBoardTakeoff(
            float toePositionRelativeFoulLineMm,
            float verticalImpactForceKn = 8.5f)
        {
            bool legal = toePositionRelativeFoulLineMm >= 0.0f;

            string report = legal
                ? $"SAPPHIRE BOARD CAM (4000 fps): LEGAL TAKEOFF (+{toePositionRelativeFoulLineMm:F2}mm margin before line) | Impact Force: {verticalImpactForceKn:F1} kN"
                : $"SAPPHIRE BOARD CAM (4000 fps): FOUL DETECTED ({Mathf.Abs(toePositionRelativeFoulLineMm):F2}mm past 0.00mm foul plane)!";

            return new BoardCameraFootplantSnapshot
            {
                footplantImpactForceKn = verticalImpactForceKn,
                toeClearanceToFoulLineMm = toePositionRelativeFoulLineMm,
                isTakeoffLegal = legal,
                cameraFrameRateFps = 4000.0f,
                opticalBoardReport = report
            };
        }
    }
}
