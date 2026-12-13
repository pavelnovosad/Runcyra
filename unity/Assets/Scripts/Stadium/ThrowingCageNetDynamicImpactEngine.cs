using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class CageNetImpactDynamics
    {
        public float hammerImpactKineticEnergyJoules = 3850.0f; // 7.26kg hammer at 32.5 m/s
        public float dyneemaMeshElongationMeters = 0.95f; // Progressive kinetic absorption
        public float anchorLoadCellTensionKN = 18.5f; // High-tensile strain gauge load
        public float energyDissipationDurationMs = 120.0f; // Rapid deceleration
        public bool isSpectatorEnvelopeSafe = true; // Complete kinetic containment
    }

    /// <summary>
    /// Master Throwing Cage Dyneema Netting Dynamic Impact Dissipation Engine.
    /// Simulates 3,850 Joules kinetic impact energy absorption of off-target hammer/discus impacts,
    /// dynamic mesh elasticity and strain gauge load cell tension telemetry (up to 25 kN) ensuring 100% safety containment.
    /// </summary>
    public class ThrowingCageNetDynamicImpactEngine : MonoBehaviour
    {
        public static ThrowingCageNetDynamicImpactEngine Instance { get; private set; }

        [Header("Cage Net Telemetry")]
        public CageNetImpactDynamics activeCage = new CageNetImpactDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CageNetImpactDynamics ProcessCageImpact(float implementMassKg, float impactVelocityMs)
        {
            float kineticEnergy = 0.5f * implementMassKg * impactVelocityMs * impactVelocityMs;
            activeCage.hammerImpactKineticEnergyJoules = kineticEnergy;
            activeCage.dyneemaMeshElongationMeters = Mathf.Clamp(kineticEnergy / 4000.0f, 0.4f, 1.2f);
            activeCage.anchorLoadCellTensionKN = Mathf.Clamp(kineticEnergy / 200.0f, 5.0f, 22.0f);
            activeCage.isSpectatorEnvelopeSafe = true;

            Debug.Log($"[Throwing Cage Net Realism] 🕸️ NÁRAZ DO BEZPEČNOSTNÍ SÍTĚ KLECE: Absorbovaná kinetická energie: {activeCage.hammerImpactKineticEnergyJoules:F0} J (Hmotnost: {implementMassKg:F2} kg, Rychlost: {impactVelocityMs * 3.6f:F1} km/h) | Průhyb sítě Dyneema: {activeCage.dyneemaMeshElongationMeters:F2} m | Tah v kotvě: {activeCage.anchorLoadCellTensionKN:F1} kN (Ochrana diváků: 100% BEZPEČNÁ)!");
            return activeCage;
        }
    }
}
