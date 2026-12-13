using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class CustomFittingDynamics
    {
        public float footArchHeightMm = 24.5f; // Precision 3D laser scan arch index
        public float plantarPressurePeakKPa = 1120.0f; // Forefoot pressure hotspot
        public float milledCarbonPlateStiffnessNPerMm = 7.8f; // Bespoke carbon plate stiffness
        public float energyReturnEfficiencyGainPercent = 4.2f; // Propulsion surge from custom insole
        public bool isBespokeFittingCompleted = true; // Tailored fitting state
    }

    /// <summary>
    /// Master In-Store Biomechanical Footwear Customizer Engine.
    /// Simulates in-store 3D optical foot scanning (0.1 mm precision) and rapid 5-axis CNC carbon insole milling,
    /// tuning spike plate stiffness (7.8 N/mm) for +4.2% energy return on race day.
    /// </summary>
    public class CampusStoreCustomFittingEngine : MonoBehaviour
    {
        public static CampusStoreCustomFittingEngine Instance { get; private set; }

        [Header("Custom Fitting Telemetry")]
        public CustomFittingDynamics activeFitting = new CustomFittingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CustomFittingDynamics MillCustomCarbonInsole(string athleteName, float measuredArchMm)
        {
            activeFitting.footArchHeightMm = measuredArchMm;
            activeFitting.milledCarbonPlateStiffnessNPerMm = 7.8f;
            activeFitting.energyReturnEfficiencyGainPercent = 4.2f;
            activeFitting.isBespokeFittingCompleted = true;

            Debug.Log($"[Campus Pro-Shop 3D Scanner & CNC] 🔬 3D SKEN CHODIDLA A CNC FRÉZOVÁNÍ KARBONU: Atlet: {athleteName} | Výška klenby: {activeFitting.footArchHeightMm:F1} mm | Tuhost vyfrézované karbonové vložky: {activeFitting.milledCarbonPlateStiffnessNPerMm:F1} N/mm | Nárůst návratnosti energie: +{activeFitting.energyReturnEfficiencyGainPercent:F1}% (Bespoke závodní fitting: DOKONALÝ 🟢)!");
            return activeFitting;
        }
    }
}
