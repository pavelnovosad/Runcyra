using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class BiodexBalanceDynamics
    {
        public float overallStabilityIndex = 1.42f; // Overall stability score (Lower is better)
        public float anteriorPosteriorStabilityIndex = 1.15f; // AP sway index
        public float medialLateralStabilityIndex = 0.85f; // ML sway index
        public float vestibularReactionLatencyMs = 34.0f; // Rapid proprioceptive correction
        public bool isSingleLegLandingStable = true; // Landing dynamic stability
    }

    /// <summary>
    /// Master Dynamic Multiaxial Postural Balance & Proprioception Stability Engine.
    /// Simulates 20° dynamic multiaxial tilt platform stability indices (APSI 1.15, MLSI 0.85),
    /// vestibular proprioceptive correction latency (34 ms), and single-leg landing stabilization.
    /// </summary>
    public class LaboratoryBiodexPosturalBalanceEngine : MonoBehaviour
    {
        public static LaboratoryBiodexPosturalBalanceEngine Instance { get; private set; }

        [Header("Balance SD Telemetry")]
        public BiodexBalanceDynamics activeBalance = new BiodexBalanceDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public BiodexBalanceDynamics EvaluateSingleLegStability(string athleteName, string limbSide, float measuredOverallIndex)
        {
            activeBalance.overallStabilityIndex = measuredOverallIndex;
            activeBalance.anteriorPosteriorStabilityIndex = measuredOverallIndex * 0.82f;
            activeBalance.medialLateralStabilityIndex = measuredOverallIndex * 0.60f;
            activeBalance.isSingleLegLandingStable = measuredOverallIndex <= 1.85f;

            Debug.Log($"[Lab Biodex Balance SD] ⚖️ MULTIAXIÁLNÍ BALANČNÍ PLOŠINA BIODEX: Atlet: {athleteName} ({limbSide.ToUpper()} NOHA) | Celkový index stability: {activeBalance.overallStabilityIndex:F2} | Předozadní index (APSI): {activeBalance.anteriorPosteriorStabilityIndex:F2} | Stranový index (MLSI): {activeBalance.medialLateralStabilityIndex:F2} (Dynamická stabilita: {(activeBalance.isSingleLegLandingStable ? "VÝBORNÁ 🟢" : "NESTABILNÍ")})!");
            return activeBalance;
        }
    }
}
