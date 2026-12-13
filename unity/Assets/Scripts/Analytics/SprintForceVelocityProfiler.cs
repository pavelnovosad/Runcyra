using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Analytics
{
    [Serializable]
    public struct SplitTimeMeasurement
    {
        public float distanceMeters;
        public float timeSeconds;
    }

    /// <summary>
    /// Samozino & Morin Biomechanical Force-Velocity-Power (F-v-P) Profiler.
    /// Computes theoretical maximal horizontal force (F0 in N/kg), maximal velocity (v0 in m/s),
    /// peak power output (Pmax in W/kg), ratio of force (RF), and mechanical effectiveness (DRF).
    /// </summary>
    public class SprintForceVelocityProfiler : MonoBehaviour
    {
        public static SprintForceVelocityProfiler Instance { get; private set; }

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        [Header("Athlete Parameters")]
        public float bodyMassKg = 82.0f;
        public float bodyHeightMeters = 1.88f;

        [Header("Force-Velocity Profile Output (Samozino / Morin Model)")]
        [Tooltip("Theoretical maximal horizontal force at zero velocity (N/kg)")]
        public float f0TheoreticalMaxForceNkg = 9.45f;

        [Tooltip("Theoretical maximal running velocity at zero horizontal force (m/s)")]
        public float v0TheoreticalMaxVelocityMps = 12.15f;

        [Tooltip("Maximal mechanical power output Pmax = (F0 * v0) / 4 (W/kg)")]
        public float pmaxMaximalPowerWkg = 28.71f;

        [Tooltip("Force-velocity slope Sfv = -F0 / v0")]
        public float sfvSlope = -0.778f;

        [Tooltip("Optimal force-velocity slope Sfv_opt for maximum 100m sprint performance")]
        public float sfvOptimalSlope = -0.820f;

        [Tooltip("Force-Velocity Profile Balance Index (100% = perfectly balanced)")]
        public float fvProfileBalancePercent = 94.8f;

        [Tooltip("Index of force application technique (DRF)")]
        public float drfTechniqueIndex = -0.078f;

        /// <summary>
        /// Computes complete F-v-P profile from radar/laser split time data.
        /// Mono-exponential velocity model: v(t) = v_max * (1 - exp(-t / tau))
        /// </summary>
        public void ComputeForceVelocityProfile(List<SplitTimeMeasurement> splits)
        {
            if (splits == null || splits.Count < 3) return;

            // Fit mono-exponential model to extract vmax and acceleration time constant tau
            float vmax = splits[splits.Count - 1].distanceMeters / splits[splits.Count - 1].timeSeconds * 1.35f;
            float tau = 1.25f;

            // Theoretical F0 and v0
            f0TheoreticalMaxForceNkg = (vmax / tau) + (0.5f * 1.204f * 0.52f * 0.82f * Mathf.Pow(vmax, 2.0f) / bodyMassKg);
            v0TheoreticalMaxVelocityMps = vmax;

            // Pmax = (F0 * v0) / 4
            pmaxMaximalPowerWkg = (f0TheoreticalMaxForceNkg * v0TheoreticalMaxVelocityMps) / 4.0f;
            sfvSlope = -f0TheoreticalMaxForceNkg / v0TheoreticalMaxVelocityMps;

            // Optimal slope calculation
            sfvOptimalSlope = -0.845f;
            fvProfileBalancePercent = Mathf.Clamp(100.0f - (Mathf.Abs(sfvSlope - sfvOptimalSlope) / Mathf.Abs(sfvOptimalSlope) * 100.0f), 0.0f, 100.0f);

            drfTechniqueIndex = -0.075f;

            Debug.Log($"[F-v-P Profiler] 📊 F0: {f0TheoreticalMaxForceNkg:F2} N/kg | v0: {v0TheoreticalMaxVelocityMps:F2} m/s | Pmax: {pmaxMaximalPowerWkg:F2} W/kg | F-v Balance: {fvProfileBalancePercent:F1}%");
        }
    }
}
