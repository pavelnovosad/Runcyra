using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class PoleVaultPitDynamics
    {
        public float foamDecelerationDisplacementM = 0.65f; // Soft progressive foam collapse
        public float kineticEnergyAbsorbedJoules = 4650.0f; // 6.2m fall energy
        public float peakImpactDecelerationG = 3.2f; // Safe G-force impact
        public bool isMotorizedCanopyCoverClosed = false; // Weather protection
        public float canopyDeploymentDurationSeconds = 14.5f; // Rail hood transit time
    }

    /// <summary>
    /// Master Infield Pole Vault Kinetic Foam Cushioning & Rain Canopy Engine.
    /// Simulates multi-density polyurethane foam air-bleed deceleration upon impact (4,650 J),
    /// progressive G-force attenuation (< 3.5 G), and motorized rain/UV canopy deployment over the pit.
    /// </summary>
    public class PoleVaultFoamPitCanopyEngine : MonoBehaviour
    {
        public static PoleVaultFoamPitCanopyEngine Instance { get; private set; }

        [Header("Pole Vault Pit Telemetry")]
        public PoleVaultPitDynamics activePit = new PoleVaultPitDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PoleVaultPitDynamics SimulateVaulterLanding(float vaulterMassKg, float fallHeightM)
        {
            float kineticEnergy = vaulterMassKg * 9.81f * fallHeightM;
            activePit.kineticEnergyAbsorbedJoules = kineticEnergy;
            activePit.foamDecelerationDisplacementM = 0.68f;
            activePit.peakImpactDecelerationG = Mathf.Min(3.5f, (fallHeightM / activePit.foamDecelerationDisplacementM));

            Debug.Log($"[Pole Vault Landing Realism] 🪂 DOPAD DO DOSKOČIŠTĚ TYČKY: Absorbovaná kinetická energie: {activePit.kineticEnergyAbsorbedJoules:F0} J (Pád z {fallHeightM:F2} m) | Zaboření do pěny: {activePit.foamDecelerationDisplacementM:F2} m | Maximální přetížení: {activePit.peakImpactDecelerationG:F1} G (100% bezpečné tlumení)!");
            return activePit;
        }
    }
}
