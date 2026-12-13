using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PeroneusLockDynamics
    {
        public float peroneusLongusTorqueNm = 32.0f; // Eversion locking torque
        public float firstRayPlantarDepressionN = 1850.0f; // Firm 1st metatarsal track anchoring
        public float cuboidPulleyMechanicalAdvantage = 1.22f; // Anatomical lateral pulley ratio
        public float lateralColumnStiffnessKNm = 420.0f; // Anti-sprain rigidity
        public bool isLateralColumnRigidLocked = true;
    }

    /// <summary>
    /// Master Peroneus Longus Lateral Column & Cuboid Pulley Mechanical Lock Engine.
    /// Simulates lateral ankle eversion stabilization, cuboid bone pulley force redirection,
    /// and 1st ray ground anchoring preventing ankle inversion rollover during extreme curve running.
    /// </summary>
    public class PeroneusLongusCuboidLockEngine : MonoBehaviour
    {
        public static PeroneusLongusCuboidLockEngine Instance { get; private set; }

        [Header("Peroneus Longus Telemetry")]
        public PeroneusLockDynamics activeLock = new PeroneusLockDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PeroneusLockDynamics CalculateCuboidPulleyLock(float eversionActivation01, float groundReactionForceN)
        {
            activeLock.peroneusLongusTorqueNm = Mathf.Lerp(18.0f, 44.0f, eversionActivation01);
            activeLock.firstRayPlantarDepressionN = groundReactionForceN * Mathf.Lerp(0.42f, 0.58f, eversionActivation01);

            activeLock.cuboidPulleyMechanicalAdvantage = 1.15f + (0.12f * eversionActivation01);
            activeLock.lateralColumnStiffnessKNm = Mathf.Lerp(280.0f, 520.0f, eversionActivation01);
            activeLock.isLateralColumnRigidLocked = (eversionActivation01 >= 0.35f);

            Debug.Log($"[Peroneus Longus Lock] 🦶 DLOUHÝ LÝTKOVÝ SVAL & KUBOIDNÍ KLADKA: Everzní moment: {activeLock.peroneusLongusTorqueNm:F1} Nm | Přitlačení 1. metatarzu k dráze: {activeLock.firstRayPlantarDepressionN:F0} N | Tuhost vnějšího sloupce: {activeLock.lateralColumnStiffnessKNm:F0} kN/m (Zamčeno: {activeLock.isLateralColumnRigidLocked})!");
            return activeLock;
        }
    }
}
