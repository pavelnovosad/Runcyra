using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FirstRayLoadDistribution
    {
        public float totalPlantarGroundReactionForceN = 3400.0f;
        public float firstRayMetatarsalLoadN = 2150.0f; // >60% of vertical force through 1st ray
        public float sesamoidPulleyLeverageMultiplier = 1.14f; // +14% mechanical advantage
        public float medialForceVectorAngleDeg = 6.5f; // Medial propulsion alignment
    }

    /// <summary>
    /// Master 1st Ray Hallux-Sesamoid Load Transfer & Toe-Off Propulsion Engine.
    /// Simulates terminal stance force consolidation through the 1st metatarsophalangeal complex,
    /// sesamoid bone pulley mechanical advantage, and explosive forward toe-off launch.
    /// </summary>
    public class MetatarsalFirstRayPropulsionEngine : MonoBehaviour
    {
        public static MetatarsalFirstRayPropulsionEngine Instance { get; private set; }

        [Header("1st Ray Biomechanics Telemetry")]
        public FirstRayLoadDistribution activeFirstRay = new FirstRayLoadDistribution();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FirstRayLoadDistribution CalculateFirstRayPropulsion(float totalVerticalGrfN, float ankleSupinationStiffness01)
        {
            activeFirstRay.totalPlantarGroundReactionForceN = totalVerticalGrfN;

            // Efficient push-off shifts >60% load onto 1st metatarsal head + sesamoids:
            float loadConcentrationRatio = Mathf.Lerp(0.52f, 0.68f, ankleSupinationStiffness01);
            activeFirstRay.firstRayMetatarsalLoadN = totalVerticalGrfN * loadConcentrationRatio;

            activeFirstRay.sesamoidPulleyLeverageMultiplier = 1.08f + (0.08f * ankleSupinationStiffness01);
            activeFirstRay.medialForceVectorAngleDeg = Mathf.Lerp(4.5f, 8.0f, ankleSupinationStiffness01);

            float effectivePropulsionN = activeFirstRay.firstRayMetatarsalLoadN * activeFirstRay.sesamoidPulleyLeverageMultiplier;

            Debug.Log($"[1st Ray Propulsion] 🦶 1. METATARZUS & SEZAMSKÉ KOSTI: Tlak pod palcem: {activeFirstRay.firstRayMetatarsalLoadN:F0} N ({loadConcentrationRatio * 100f:F1}% zátěže) | Mechanická výhoda: {activeFirstRay.sesamoidPulleyLeverageMultiplier:F2}x ➔ Efektivní propulze: {effectivePropulsionN:F0} N!");
            return activeFirstRay;
        }
    }
}
