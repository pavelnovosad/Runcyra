using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class IliopsoasDynamics
    {
        public float iliopsoasTensileThrustN = 4250.0f; // Deep core hip flexor thrust
        public float hipFlexionTorqueNm = 310.0f; // Rapid thigh upward drive
        public float thighAngularAccelerationDegS2 = 1850.0f; // Explosive knee lift
        public float frontSideTurnoverFrequencyGainPercent = 14.2f; // High stride cadence
    }

    /// <summary>
    /// Master Iliopsoas Deep Core Hip Flexion & Explosive Knee Drive Engine.
    /// Simulates primary deep core hip flexor power output by m. psoas major and m. iliacus,
    /// driving explosive upward-forward knee drive in the early swing phase of maximum velocity sprinting.
    /// </summary>
    public class IliopsoasHipDriveEngine : MonoBehaviour
    {
        public static IliopsoasHipDriveEngine Instance { get; private set; }

        [Header("Iliopsoas Telemetry")]
        public IliopsoasDynamics activeIliopsoas = new IliopsoasDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public IliopsoasDynamics CalculateHipDrive(float iliopsoasActivation01, float cadenceHz)
        {
            activeIliopsoas.iliopsoasTensileThrustN = Mathf.Lerp(1400.0f, 4800.0f, iliopsoasActivation01);
            activeIliopsoas.hipFlexionTorqueNm = Mathf.Lerp(110.0f, 360.0f, iliopsoasActivation01);

            // Explosive knee drive turnover:
            activeIliopsoas.thighAngularAccelerationDegS2 = Mathf.Lerp(850.0f, 2150.0f, iliopsoasActivation01);
            activeIliopsoas.frontSideTurnoverFrequencyGainPercent = Mathf.Lerp(3.5f, 16.8f, iliopsoasActivation01);

            Debug.Log($"[Iliopsoas Hip Drive] 🦵 BEDROKYČLOKYČELNÍ SVAL (M. ILIOPSOAS & KINEMATICKÝ ZDVIH STEHNA): Tah svalu: {activeIliopsoas.iliopsoasTensileThrustN:F0} N | Flexní moment v kyčli: {activeIliopsoas.hipFlexionTorqueNm:F1} Nm | Úhlové zrychlení stehna: {activeIliopsoas.thighAngularAccelerationDegS2:F0}°/s² (Zisk kadence kroků: +{activeIliopsoas.frontSideTurnoverFrequencyGainPercent:F1}%)!");
            return activeIliopsoas;
        }
    }
}
