using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Scientific Aerodynamic Drag Solver.
    /// Calculates complex air resistance and aerodynamic efficiency profiles based on runner lean,
    /// jersey roughness, and equipped kit synergy perks.
    /// </summary>
    public class WindTunnelDragSolver : MonoBehaviour
    {
        public static WindTunnelDragSolver Instance { get; private set; }

        [Header("Aerodynamics Parameters")]
        public float airDensity = 1.204f; // kg/m^3 at 20°C sea level
        public float defaultCd = 0.92f;   // Human sprinter drag coefficient (IAAF values)
        public float frontalArea = 0.52f; // m^2 frontal cross-section of typical athlete

        [Header("Test State")]
        public float currentDragCoefficient;
        public float calculatedDragForce;
        public float aerodynamicEfficiencyScore;

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        /// <summary>
        /// Solves the precise aerodynamic profile of the runner.
        /// Formula: F_D = 0.5 * rho * v^2 * C_d * A
        /// </summary>
        public float SolveDragForce(float windSpeedMs, float leanAngleDeg, float gearDragModifier, bool hasAeroSynergy)
        {
            // 1. Posture reduction: forward lean cuts frontal cross-section area
            // Sprinter leaning at 20 degrees has ~8% lower effective frontal area than standing straight.
            float leanFactor = Mathf.Cos(leanAngleDeg * Mathf.Deg2Rad);
            float effectiveArea = frontalArea * Mathf.Lerp(0.85f, 1.0f, leanFactor);

            // 2. Base Drag Coefficient (Cd) modified by active gear sets
            // Air Glide perk reduces defaultCd by a hard 4%.
            float cd = defaultCd * gearDragModifier;
            if (hasAeroSynergy)
            {
                cd *= 0.96f; // Additional 4% reduction for Aero Elite Synergy Set!
            }

            currentDragCoefficient = cd;

            // 3. Solve aerodynamic drag equation (force in Newtons)
            calculatedDragForce = 0.5f * airDensity * Mathf.Pow(windSpeedMs, 2) * cd * effectiveArea;

            // 4. Calculate efficiency score (0 to 100)
            // Baseline 100 is perfectly streamlined sprint pose (e.g. Cd = 0.78, Area = 0.44)
            float rawEfficiency = 1.0f / (cd * effectiveArea);
            aerodynamicEfficiencyScore = Mathf.Clamp(rawEfficiency * 42f, 30f, 100f);

            GameLog.Log($"[AeroSolver] WindSpeed: {windSpeedMs:F1} m/s | Lean: {leanAngleDeg:F1}° | Cd: {cd:F3} | Drag Force: {calculatedDragForce:F2} N | Aero Efficiency: {aerodynamicEfficiencyScore:F1}/100");

            return calculatedDragForce;
        }
    }
}
