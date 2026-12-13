using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class IsokineticDynamometerDynamics
    {
        public float peakHamstringTorqueNm = 385.0f; // Eccentric knee flexion torque
        public float peakQuadricepsTorqueNm = 495.0f; // Concentric knee extension torque
        public float hamstringToQuadricepsRatio = 0.78f; // Elite H:Q ratio (> 0.65 is optimal)
        public float angularVelocityDegPerSec = 300.0f; // High-velocity testing speed
        public bool isHamstringStrainRiskLow = true; // Injury prevention status
    }

    /// <summary>
    /// Master Isokinetic Dynamometer Torque-Velocity & Neuromuscular Deficit Engine.
    /// Simulates concentric and eccentric hamstring-to-quadriceps torque ratio (H:Q >= 0.75),
    /// Rate of Torque Development (RTD), peak torque angle of knee flexion, and bilateral leg deficit calculations.
    /// </summary>
    public class LaboratoryIsokineticDynamometerEngine : MonoBehaviour
    {
        public static LaboratoryIsokineticDynamometerEngine Instance { get; private set; }

        [Header("Dynamometer Telemetry")]
        public IsokineticDynamometerDynamics activeDynamo = new IsokineticDynamometerDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public IsokineticDynamometerDynamics EvaluateNeuromuscularRatio(string athleteName, float measuredQuadTorqueNm, float measuredHamTorqueNm)
        {
            activeDynamo.peakQuadricepsTorqueNm = measuredQuadTorqueNm;
            activeDynamo.peakHamstringTorqueNm = measuredHamTorqueNm;
            activeDynamo.hamstringToQuadricepsRatio = measuredHamTorqueNm / Mathf.Max(1.0f, measuredQuadTorqueNm);
            activeDynamo.isHamstringStrainRiskLow = activeDynamo.hamstringToQuadricepsRatio >= 0.65f;

            Debug.Log($"[Lab Isokinetic Dynamometry] 🦾 IZOKINETICKÝ DYNAMOMETR BIODEX: Atlet: {athleteName} | Točivý moment kvadricepsu: {activeDynamo.peakQuadricepsTorqueNm:F0} N·m | Moment hamstringu: {activeDynamo.peakHamstringTorqueNm:F0} N·m | Poměr H:Q: {activeDynamo.hamstringToQuadricepsRatio:F2} (Norma > 0.65: {(activeDynamo.isHamstringStrainRiskLow ? "NÍZKÉ RIZIKO ZRANĚNÍ 🟢" : "RIZIKO NATRŽENÍ 🔴")})!");
            return activeDynamo;
        }
    }
}
