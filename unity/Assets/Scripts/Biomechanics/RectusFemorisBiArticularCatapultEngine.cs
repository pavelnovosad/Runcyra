using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class RFBiArticularDynamics
    {
        public float rectusFemorisTensionN = 3150.0f; // Bi-articular catapult thrust
        public float aiisHipFlexionTorqueNm = 145.0f; // Rapid thigh elevation
        public float lateSwingLegWhipVelocityMs = 11.25f; // Forward leg whip speed
        public float sprintStrideLengthGainPercent = 18.2f; // Extended forward reach
    }

    /// <summary>
    /// Master Rectus Femoris Bi-Articular Catapult & Forward Leg Whip Engine.
    /// Simulates simultaneous AIIS hip flexion torque and knee extension power transfer
    /// by the bi-articular m. rectus femoris, driving explosive forward leg whip in late swing.
    /// </summary>
    public class RectusFemorisBiArticularCatapultEngine : MonoBehaviour
    {
        public static RectusFemorisBiArticularCatapultEngine Instance { get; private set; }

        [Header("Rectus Femoris Telemetry")]
        public RFBiArticularDynamics activeRF = new RFBiArticularDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public RFBiArticularDynamics CalculateLegWhip(float rfActivation01, float swingPhaseThighAngularSpeedRadS)
        {
            activeRF.rectusFemorisTensionN = Mathf.Lerp(1050.0f, 3600.0f, rfActivation01);
            activeRF.aiisHipFlexionTorqueNm = Mathf.Lerp(45.0f, 168.0f, rfActivation01);

            // Bi-articular forward whip release:
            activeRF.lateSwingLegWhipVelocityMs = Mathf.Lerp(7.2f, 12.4f, rfActivation01);
            activeRF.sprintStrideLengthGainPercent = Mathf.Lerp(4.5f, 21.0f, rfActivation01);

            Debug.Log($"[Rectus Femoris Catapult] 🦵 PŘÍMÝ SVAL STEHENNÍ (M. RECTUS FEMORIS & BI-ARTIKULÁRNÍ BIČ): Tah svalu: {activeRF.rectusFemorisTensionN:F0} N | Ohyb v kyčli: {activeRF.aiisHipFlexionTorqueNm:F1} Nm | Rychlost biče nohy: {activeRF.lateSwingLegWhipVelocityMs:F2} m/s (Zisk délky kroku: +{activeRF.sprintStrideLengthGainPercent:F1}%)!");
            return activeRF;
        }
    }
}
