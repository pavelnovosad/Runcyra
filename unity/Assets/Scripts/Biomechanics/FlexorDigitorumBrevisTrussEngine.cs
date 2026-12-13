using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FdbTrussDynamics
    {
        public float fdbMuscleTensionN = 540.0f; // Active muscular arch tension
        public float plantarFasciaStressShieldPercent = 24.5f; // Reduces fascia strain peak
        public float midfootArchStabilityIndex01 = 0.98f; // Dynamic truss rigidity
        public float pushOffStiffnessBoostPercent = 16.8f; // Stiff propulsion spring
    }

    /// <summary>
    /// Master Flexor Digitorum Brevis (FDB) Dynamic Arch Truss Reinforcement Engine.
    /// Simulates active muscular reinforcement of the longitudinal footarch truss acting in parallel
    /// synergy with the passive plantar fascia, shielding the fascia from rupture under 4.5kN loads.
    /// </summary>
    public class FlexorDigitorumBrevisTrussEngine : MonoBehaviour
    {
        public static FlexorDigitorumBrevisTrussEngine Instance { get; private set; }

        [Header("FDB Arch Truss Telemetry")]
        public FdbTrussDynamics activeTruss = new FdbTrussDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FdbTrussDynamics CalculateArchTrussReinforcement(float fdbActivation01, float groundReactionForceN)
        {
            activeTruss.fdbMuscleTensionN = Mathf.Lerp(180.0f, 620.0f, fdbActivation01);

            // Active muscle tension shields the plantar fascia from tensile overload:
            activeTruss.plantarFasciaStressShieldPercent = Mathf.Lerp(8.0f, 28.5f, fdbActivation01);
            activeTruss.midfootArchStabilityIndex01 = Mathf.Lerp(0.82f, 0.99f, fdbActivation01);
            activeTruss.pushOffStiffnessBoostPercent = Mathf.Lerp(5.0f, 19.5f, fdbActivation01);

            Debug.Log($"[FDB Arch Truss] 🦶 KRÁTKÝ OHYBAČ PRSTŮ (FDB): Svalový tah klenby: {activeTruss.fdbMuscleTensionN:F0} N | Odlehčení plantární fascie: -{activeTruss.plantarFasciaStressShieldPercent:F1}% | Stabilita středonoží: {activeTruss.midfootArchStabilityIndex01 * 100f:F1}% (Zisk tuhosti odrazu: +{activeTruss.pushOffStiffnessBoostPercent:F1}%)!");
            return activeTruss;
        }
    }
}
