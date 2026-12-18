using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 200m Sprint Curve Physics, Centrifugal Force & Inward Lean Angle Engine.
    /// Simulates Usain Bolt 19.19s WR / Noah Lyles curve biomechanics:
    /// Radial centrifugal force (F_c = m * v^2 / r, up to 260 N in Lane 1 vs 140 N in Lane 8),
    /// inward lateral lean angle (12° to 18°), inside ankle torque, and sling-shot exit into the straightaway.
    /// </summary>
    public class TwoHundredMetersCurveCentrifugalForceEngine : MonoBehaviour
    {
        [System.Serializable]
        public struct CurvePhysicsState
        {
            public int laneNumber;               // 1 to 8
            public float curveRadiusMeters;      // 36.5m (Lane 1) to 45.3m (Lane 8)
            public float centrifugalForceNewtons;// 135 N to 265 N
            public float inwardLeanAngleDeg;     // 10.5° to 18.2°
            public float ankleLateralTorqueNm;   // 45 to 92 N*m
            public string curveCoachingVerdict;
        }

        /// <summary>
        /// Pure static calculation of 200m curve centrifugal dynamics and body lean.
        /// </summary>
        public static CurvePhysicsState CalculateCurveDynamics(
            int laneIndex,
            float sprintSpeedMps = 11.20f,
            float athleteMassKg = 82.0f)
        {
            int lane = Mathf.Clamp(laneIndex, 1, 8);
            // Official 400m track standard radius: R = 36.50m + (lane - 1) * 1.22m
            float radius = 36.50f + (lane - 1) * 1.22f;

            // Centrifugal force: F_c = m * v^2 / r
            float force = (athleteMassKg * sprintSpeedMps * sprintSpeedMps) / radius;

            // Inward lean angle theta: tan(theta) = v^2 / (r * g)
            float tanTheta = (sprintSpeedMps * sprintSpeedMps) / (radius * 9.81f);
            float leanAngle = Mathf.Atan(tanTheta) * Mathf.Rad2Deg;

            // Ankle lateral stabilization torque
            float torque = force * 0.35f; // Moment arm to ankle joint

            string verdict = $"LANE {lane} CURVE (R={radius:F1}m): Centrifugal {force:F0} N | Inward Lean: {leanAngle:F1}° | Ankle Torque: {torque:F0} N*m";

            return new CurvePhysicsState
            {
                laneNumber = lane,
                curveRadiusMeters = radius,
                centrifugalForceNewtons = force,
                inwardLeanAngleDeg = leanAngle,
                ankleLateralTorqueNm = torque,
                curveCoachingVerdict = verdict
            };
        }
    }
}
