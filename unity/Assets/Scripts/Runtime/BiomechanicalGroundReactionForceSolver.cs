using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA 3D Ground Reaction Force (GRF) Vector Integration Solver.
    /// Integrates F_GRF(t) = [F_x (propulsion/braking), F_y (lateral centripetal), F_z (vertical)]^T across stance contact time t_c,
    /// enforcing Coulomb friction cone constraints (mu_dry=0.90, mu_wet=0.65, mu_frost=0.48, mu_hot=0.92) and centripetal curve balance.
    /// </summary>
    public class BiomechanicalGroundReactionForceSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct GroundReactionForceState3D
        {
            public Vector3 forceVectorNewtons;       // [Fx, Fy, Fz] in Newtons
            public float verticalForcePeakKn;        // 3.2 to 4.4 kN peak vertical force
            public float horizontalImpulseNs;        // Net horizontal impulse per step
            public float lateralCentripetalForceN;   // Centripetal balancing force in curves
            public float contactTimeSec;             // 0.080s to 0.150s stance contact duration
            public float slipRiskRatio01;            // 0.0 (safe) to 1.0 (imminent slip)
            public bool isSlipping;                  // True if tangential force exceeds Coulomb limit
            public string grfTelemetryNote;
        }

        [Header("Telemetry")]
        [SerializeField] private GroundReactionForceState3D _latestState;
        public GroundReactionForceState3D LatestState => _latestState;

        /// <summary>
        /// Pure static calculation of 3D ground reaction forces and friction constraints during stance.
        /// </summary>
        public static GroundReactionForceState3D Calculate3DForce(
            float athleteMassKg,
            float forwardSpeedMps,
            float contactPhase01, // 0.0 to 1.0 within stance duration
            float contactTimeSec,
            float surfaceFrictionCoeff = 0.90f,
            bool isInCurve = false,
            float curveRadiusMeters = 36.5f)
        {
            float m = Mathf.Max(45f, athleteMassKg);
            float v = Mathf.Max(0f, forwardSpeedMps);
            float tc = Mathf.Clamp(contactTimeSec, 0.070f, 0.200f);
            float t = Mathf.Clamp01(contactPhase01) * tc;
            float mu = Mathf.Max(0.10f, surfaceFrictionCoeff);

            // 1. Vertical Force Fz(t) (Supporting body mass and launching into flight apex)
            // Peak vertical force scales from 3.2 kN up to ~4.4 kN at elite sprint speeds (12.4 m/s)
            float peakFz = m * 9.81f * (1.0f + 3.2f * (v / 12.42f));
            float fz = peakFz * Mathf.Sin(Mathf.PI * (t / tc));

            // 2. Horizontal Force Fx(t) [Biphasic: Initial Braking -> Powerful Propulsion]
            float peakBraking = m * 9.81f * 0.85f * (v / 12.42f);
            float peakPropulsion = m * 9.81f * 1.65f * (1.0f - 0.25f * (v / 12.42f));
            float fx = -peakBraking * Mathf.Sin(2f * Mathf.PI * (t / tc)) + peakPropulsion * (t / tc);

            // 3. Lateral / Centripetal Force Fy(t) (Curve inward balancing)
            float fy = 0f;
            if (isInCurve && v > 1.0f)
            {
                float r = Mathf.Max(10f, curveRadiusMeters > 0.1f ? curveRadiusMeters : 36.5f);
                fy = (m * v * v) / r;
            }

            // 4. Coulomb Friction Constraint (Tangential force <= mu * Fz)
            float maxFrictionForce = mu * Mathf.Max(10f, fz);
            float tangentialForceMagnitude = Mathf.Sqrt(fx * fx + fy * fy);
            float slipRisk = Mathf.Clamp01((tangentialForceMagnitude - (maxFrictionForce * 0.70f)) / (maxFrictionForce * 0.30f + 1e-4f));
            bool slipping = tangentialForceMagnitude > maxFrictionForce;

            if (slipping)
            {
                // Traction loss under slipping
                fx *= (1.0f - 0.65f * slipRisk);
            }

            float netImpulse = fx * tc;
            string note = $"3D GRF: Fz={fz:F0}N (Peak {peakFz / 1000f:F2}kN) | Fx={fx:F0}N | Fy={fy:F0}N | SlipRisk={(slipRisk * 100f):F0}%";

            return new GroundReactionForceState3D
            {
                forceVectorNewtons = new Vector3(fx, fy, fz),
                verticalForcePeakKn = peakFz / 1000f,
                horizontalImpulseNs = netImpulse,
                lateralCentripetalForceN = fy,
                contactTimeSec = tc,
                slipRiskRatio01 = slipRisk,
                isSlipping = slipping,
                grfTelemetryNote = note
            };
        }

        public void UpdateForce(float massKg, float speedMps, float phase01, float contactTime, float friction, bool inCurve, float radius)
        {
            _latestState = Calculate3DForce(massKg, speedMps, phase01, contactTime, friction, inCurve, radius);
        }
    }
}
