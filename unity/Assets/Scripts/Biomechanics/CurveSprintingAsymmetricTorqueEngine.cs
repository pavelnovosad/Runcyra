using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class CurveSprintKinematics
    {
        public int laneNumber = 1; // Lane 1 (R=36.5m) to Lane 8 (R=45.38m)
        public float curveRadiusMeters = 36.5f;
        public float centripetalLeanAngleDeg = 18.2f; // Inward body lean angle
        public float leftLegGroundContactMs = 89.0f; // Longer inside plant duration
        public float rightLegGroundContactMs = 81.0f; // Shorter outside drive duration
        public float curveTimePenaltySeconds = 0.115f; // Time lost vs straight sprint
    }

    /// <summary>
    /// Master Curve Sprinting Asymmetric Torsional Torque & Centripetal Compensation Engine.
    /// Simulates 200m/400m curve running mechanics, centripetal acceleration lean angle,
    /// asymmetric bilateral step ground contact duration, and lane-dependent curve friction losses.
    /// </summary>
    public class CurveSprintingAsymmetricTorqueEngine : MonoBehaviour
    {
        public static CurveSprintingAsymmetricTorqueEngine Instance { get; private set; }

        [Header("Curve Sprinting Kinematics Telemetry")]
        public CurveSprintKinematics activeCurve = new CurveSprintKinematics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CurveSprintKinematics EvaluateCurveSprinting(int lane, float sprintSpeedMps)
        {
            activeCurve.laneNumber = Mathf.Clamp(lane, 1, 8);
            // Lane radius: R = 36.5m + (lane - 1) * 1.22m
            activeCurve.curveRadiusMeters = 36.5f + ((activeCurve.laneNumber - 1) * 1.22f);

            // Centripetal lean angle: tan(theta) = v^2 / (g * R)
            float vSqOverGR = (sprintSpeedMps * sprintSpeedMps) / (9.81f * activeCurve.curveRadiusMeters);
            activeCurve.centripetalLeanAngleDeg = Mathf.Atan(vSqOverGR) * Mathf.Rad2Deg;

            // Inside (left) leg needs longer ground contact to generate lateral centripetal force:
            float baseContactMs = 82.0f;
            float asymmetryOffset = Mathf.Lerp(8.0f, 3.5f, (activeCurve.laneNumber - 1) / 7.0f);
            activeCurve.leftLegGroundContactMs = baseContactMs + asymmetryOffset;
            activeCurve.rightLegGroundContactMs = baseContactMs - (asymmetryOffset * 0.25f);

            // Curve penalty in 200m bend:
            activeCurve.curveTimePenaltySeconds = Mathf.Lerp(0.125f, 0.045f, (activeCurve.laneNumber - 1) / 7.0f);

            Debug.Log($"[Curve Sprinting] 🏃 ZATÁČKA (DRÁHA {activeCurve.laneNumber}): Poloměr R={activeCurve.curveRadiusMeters:F2} m | Náklon těla do zatáčky: {activeCurve.centripetalLeanAngleDeg:F1}° | Časová penalizace zatáčky: +{activeCurve.curveTimePenaltySeconds:F3} s | Kontakt levé nohy: {activeCurve.leftLegGroundContactMs:F0} ms vs pravé: {activeCurve.rightLegGroundContactMs:F0} ms!");
            return activeCurve;
        }
    }
}
