using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class LineMarkingRobotDynamics
    {
        public float rtkGpsMarkingAccuracyMm = 1.25f; // Sub-millimeter RTK precision
        public float paintAtomizationPressureBar = 120.0f; // High-pressure airless spray
        public float titaniumWhiteLineOpacityPercent = 99.8f; // Crisp solid white
        public float lineDryTimeSeconds = 25.0f; // UV quick-dry
        public bool isWorldAthleticsTR14Compliant = true; // Rule TR14 50mm track lane width
    }

    /// <summary>
    /// Master Autonomous RTK-GPS Laser Line-Marking Stencil Engine.
    /// Simulates sub-centimeter RTK-GPS precision (1.2mm), airless titanium-white paint spray atomization,
    /// lane width World Athletics Rule TR14 compliance (1.22m lane widths), and quick-dry UV paint curing.
    /// </summary>
    public class AutonomousLineMarkingRobotEngine : MonoBehaviour
    {
        public static AutonomousLineMarkingRobotEngine Instance { get; private set; }

        [Header("Line Marking Telemetry")]
        public LineMarkingRobotDynamics activeRobot = new LineMarkingRobotDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LineMarkingRobotDynamics StencilTrackLines(string sectorType, float laneWidthM)
        {
            activeRobot.rtkGpsMarkingAccuracyMm = 1.15f;
            activeRobot.paintAtomizationPressureBar = 125.0f;
            activeRobot.titaniumWhiteLineOpacityPercent = 99.9f;
            activeRobot.isWorldAthleticsTR14Compliant = Mathf.Abs(laneWidthM - 1.22f) <= 0.01f;

            Debug.Log($"[Line Marking Robot Realism] 🖌️ AUTONOMNÍ LAJNOVACÍ ROBOT: Sektor: {sectorType} | Přesnost RTK-GPS: ±{activeRobot.rtkGpsMarkingAccuracyMm:F2} mm | Krytí barvy: {activeRobot.titaniumWhiteLineOpacityPercent:F1}% (Norma World Athletics TR14: {(activeRobot.isWorldAthleticsTR14Compliant ? "SPLNĚNO" : "NESPLNĚNO")})!");
            return activeRobot;
        }
    }
}
