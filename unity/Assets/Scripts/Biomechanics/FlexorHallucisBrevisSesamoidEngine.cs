using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class SesamoidGlidingDynamics
    {
        public float fhbDualBellyTensionN = 820.0f; // Medial & lateral belly tension
        public float sesamoidCartilageStressReliefPercent = 38.5f; // Cushioning peak reduction
        public float subMetatarsalLubricationIndex01 = 0.98f; // Hydrodynamic synovial glide
        public float terminalToeLaunchForceBoostPercent = 18.2f; // Elevated pulley mechanical advantage
    }

    /// <summary>
    /// Master Flexor Hallucis Brevis (FHB) Sesamoid Pulley Gliding & Cartilage Shielding Engine.
    /// Simulates dual-belly m. flexor hallucis brevis tendon tension housing the sesamoid bones,
    /// optimizing the 1st metatarsal fulcrum height and shielding sub-metatarsal cartilage from impact.
    /// </summary>
    public class FlexorHallucisBrevisSesamoidEngine : MonoBehaviour
    {
        public static FlexorHallucisBrevisSesamoidEngine Instance { get; private set; }

        [Header("Flexor Hallucis Brevis Telemetry")]
        public SesamoidGlidingDynamics activeGliding = new SesamoidGlidingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SesamoidGlidingDynamics CalculateSesamoidGliding(float fhbActivation01, float groundReactionForceN)
        {
            activeGliding.fhbDualBellyTensionN = Mathf.Lerp(280.0f, 920.0f, fhbActivation01);

            // Active sesamoid cradle shields sub-metatarsal cartilage from high-impact crushing:
            activeGliding.sesamoidCartilageStressReliefPercent = Mathf.Lerp(12.0f, 42.5f, fhbActivation01);
            activeGliding.subMetatarsalLubricationIndex01 = Mathf.Lerp(0.80f, 0.99f, fhbActivation01);
            activeGliding.terminalToeLaunchForceBoostPercent = Mathf.Lerp(5.0f, 21.0f, fhbActivation01);

            Debug.Log($"[FHB Sesamoid Cradle] 🦶 KRÁTKÝ OHYBAČ PALCE & SEZAMSKÉ KŮSTKY (FHB): Tah svalových bříšek: {activeGliding.fhbDualBellyTensionN:F0} N | Ochrana chrupavky: -{activeGliding.sesamoidCartilageStressReliefPercent:F1}% | Kluzný index: {activeGliding.subMetatarsalLubricationIndex01 * 100f:F1}% (Zisk odrazu z palce: +{activeGliding.terminalToeLaunchForceBoostPercent:F1}%)!");
            return activeGliding;
        }
    }
}
