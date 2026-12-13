using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PneumaticTorqueGunDynamics
    {
        public float calibratedTighteningTorqueNm = 2.15f; // Precision tightening torque
        public float torqueToleranceLimitNm = 0.02f; // Digital load cell cut-off accuracy
        public float pinInsertionSpeedSec = 0.35f; // Per-pin robotic insertion speed
        public float total12PinAssemblyTimeSec = 4.2f; // Complete shoe spike installation
        public float crossThreadingStrippingRiskPercent = 0.0f; // 100% thread safety
        public bool isRoboticTorqueApplied = true; // Tightening verified
    }

    /// <summary>
    /// Master Pneumatic Pin Torque Insertion Engine.
    /// Simulates robotic pneumatic torque screwdriver seating (2.15 Nm +/- 0.02 Nm),
    /// installing all 12 titanium spike pins in 4.2 seconds with 0% risk of carbon receptacle stripping.
    /// </summary>
    public class CampusStorePneumaticTorqueGunEngine : MonoBehaviour
    {
        public static CampusStorePneumaticTorqueGunEngine Instance { get; private set; }

        [Header("Pneumatic Torque Telemetry")]
        public PneumaticTorqueGunDynamics activeTorque = new PneumaticTorqueGunDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PneumaticTorqueGunDynamics InstallSpikePins(string spikeModel, int pinCount)
        {
            activeTorque.calibratedTighteningTorqueNm = 2.15f;
            activeTorque.torqueToleranceLimitNm = 0.02f;
            activeTorque.pinInsertionSpeedSec = 0.35f;
            activeTorque.total12PinAssemblyTimeSec = 4.2f;
            activeTorque.crossThreadingStrippingRiskPercent = 0.0f;
            activeTorque.isRoboticTorqueApplied = true;

            Debug.Log($"[Campus Pro-Shop Robotic Torque Gun] 🔩 PNEUMATICKÁ KALIBROVANÁ INSTALACE HŘEBŮ: Tretry: {spikeModel} ({pinCount} ks) | Nastavený utahovací moment: {activeTorque.calibratedTighteningTorqueNm:F2} ± {activeTorque.torqueToleranceLimitNm:F2} N·m | Čas instalace: {activeTorque.total12PinAssemblyTimeSec:F1} s | Riziko stržení závitu: {activeTorque.crossThreadingStrippingRiskPercent:F1}% (Utažení: PERFEKTNÍ 🟢)!");
            return activeTorque;
        }
    }
}
