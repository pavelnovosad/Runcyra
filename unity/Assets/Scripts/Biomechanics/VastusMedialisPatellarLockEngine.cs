using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class VMODynamics
    {
        public float vmoTensionN = 2850.0f; // Terminal patellar centering tension
        public float patellarCenteringTorqueNm = 62.5f; // Medial Q-angle counter-torque
        public float lateralSubluxationDefensePercent = 94.8f; // Trochlear groove lock
        public float verticalKneeDriveStiffnessGainPercent = 16.4f; // Explosive plant stiffness
    }

    /// <summary>
    /// Master Vastus Medialis Oblique (VMO) Patellar Centering & Terminal Knee Extension Lock Engine.
    /// Simulates terminal knee extensor dynamic alignment by m. vastus medialis oblique fibers,
    /// tracking the patella medially within the femoral trochlea under high-G $5.8\text{kN}$ plant forces.
    /// </summary>
    public class VastusMedialisPatellarLockEngine : MonoBehaviour
    {
        public static VastusMedialisPatellarLockEngine Instance { get; private set; }

        [Header("VMO Telemetry")]
        public VMODynamics activeVMO = new VMODynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public VMODynamics CalculatePatellarLock(float vmoActivation01, float kneeExtensionTorqueNm)
        {
            activeVMO.vmoTensionN = Mathf.Lerp(850.0f, 3200.0f, vmoActivation01);
            activeVMO.patellarCenteringTorqueNm = Mathf.Lerp(22.0f, 74.0f, vmoActivation01);

            // Trochlear patellar lock against lateral Q-angle shear:
            activeVMO.lateralSubluxationDefensePercent = Mathf.Lerp(50.0f, 98.5f, vmoActivation01);
            activeVMO.verticalKneeDriveStiffnessGainPercent = Mathf.Lerp(4.0f, 18.2f, vmoActivation01);

            Debug.Log($"[VMO Patellar Lock] 🦵 ŠIKMÝ VNITŘNÍ SVAL STEHNA (M. VASTUS MEDIALIS OBLIQUE): Tah úponu čéšky: {activeVMO.vmoTensionN:F0} N | Centrovací moment: {activeVMO.patellarCenteringTorqueNm:F1} Nm | Fixace čéšky v žlábku: {activeVMO.lateralSubluxationDefensePercent:F1}% (Tuhost extenze kolene: +{activeVMO.verticalKneeDriveStiffnessGainPercent:F1}%)!");
            return activeVMO;
        }
    }
}
