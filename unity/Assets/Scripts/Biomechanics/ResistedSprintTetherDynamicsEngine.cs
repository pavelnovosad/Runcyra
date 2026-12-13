using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class ForceVelocityPowerProfile
    {
        public float theoreticalMaxForceF0_Nkg = 9.85f; // N/kg
        public float theoreticalMaxVelocityV0_Mps = 11.75f; // m/s
        public float peakMechanicalPowerPmax_Wkg = 28.95f; // W/kg
        public float optimalSledResistanceLoadKg = 12.5f; // Load producing maximum power
    }

    /// <summary>
    /// Master Resisted Sprinting Elastic Tether & Force-Velocity Curve Profiler Engine.
    /// Simulates Samozino & Morin biomechanical model for horizontal sprinting force-velocity-power
    /// profiling, calculating pulling tension and neuromuscular adaptations during sled sprint sessions.
    /// </summary>
    public class ResistedSprintTetherDynamicsEngine : MonoBehaviour
    {
        public static ResistedSprintTetherDynamicsEngine Instance { get; private set; }

        [Header("Sled Resisted Sprint Status")]
        public ForceVelocityPowerProfile fvpProfile = new ForceVelocityPowerProfile();
        public float currentSledResistanceLoadKg = 15.0f;
        public float instantaneousTetherTensionNewtons = 0.0f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ForceVelocityPowerProfile ComputeSprintFVPProfile(float athleteBodyMassKg, float unresisted100mTimeSeconds)
        {
            // Morin & Samozino equations
            fvpProfile.theoreticalMaxVelocityV0_Mps = 100.0f / (unresisted100mTimeSeconds * 0.88f);
            fvpProfile.theoreticalMaxForceF0_Nkg = 8.5f + ((10.5f - unresisted100mTimeSeconds) * 1.5f);
            fvpProfile.peakMechanicalPowerPmax_Wkg = 0.25f * fvpProfile.theoreticalMaxForceF0_Nkg * fvpProfile.theoreticalMaxVelocityV0_Mps;
            fvpProfile.optimalSledResistanceLoadKg = athleteBodyMassKg * 0.16f; // ~16% of body mass for optimal power output

            instantaneousTetherTensionNewtons = currentSledResistanceLoadKg * 9.81f * 0.65f;

            Debug.Log($"[SprintFVP] ⚡ F-v-P Profil vytvořen! F0: {fvpProfile.theoreticalMaxForceF0_Nkg:F2} N/kg | V0: {fvpProfile.theoreticalMaxVelocityV0_Mps:F2} m/s | Pmax: {fvpProfile.peakMechanicalPowerPmax_Wkg:F1} W/kg | Optimální zátěž saní: {fvpProfile.optimalSledResistanceLoadKg:F1} kg!");
            return fvpProfile;
        }
    }
}
