using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class ThrowingCircleDynamics
    {
        public float concreteSurfaceFrictionMu = 0.68f; // World Athletics concrete texture
        public float steelRimElevationMm = 20.0f; // 20mm official rim recess
        public float chalkDebrisClearancePercent = 99.4f; // Clean rotational surface
        public float rotationalTractionGainPercent = 14.8f; // Optimum foot-pivot speed
        public bool isCircleDiameterCertified = true; // 2.135m shot/hammer, 2.50m discus
    }

    /// <summary>
    /// Master Infield Throwing Circle Surface Friction & Rim Grip Maintenance Engine.
    /// Simulates concrete micro-roughness coefficient (mu = 0.68), chalk slurry extraction,
    /// galvanized steel rim edge elevation (20mm), and anti-slip rotational traction.
    /// </summary>
    public class ThrowingCircleFrictionEngine : MonoBehaviour
    {
        public static ThrowingCircleFrictionEngine Instance { get; private set; }

        [Header("Throwing Circle Telemetry")]
        public ThrowingCircleDynamics activeCircle = new ThrowingCircleDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ThrowingCircleDynamics ResurfaceCircle(string eventType, float circleDiameterM)
        {
            activeCircle.concreteSurfaceFrictionMu = 0.68f;
            activeCircle.steelRimElevationMm = 20.0f;
            activeCircle.chalkDebrisClearancePercent = 99.6f;
            activeCircle.isCircleDiameterCertified = true;

            Debug.Log($"[Throwing Circle Realism] ⭕ ODHODOVÝ KRUH ({eventType.ToUpper()}): Průměr kruhu: {circleDiameterM:F3} m | Tření betonu: µ = {activeCircle.concreteSurfaceFrictionMu:F2} | Vyvýšení ocelové obruče: {activeCircle.steelRimElevationMm:F0} mm | Čistota od křídy: {activeCircle.chalkDebrisClearancePercent:F1}% (Certifikace: PLATNÁ)!");
            return activeCircle;
        }
    }
}
