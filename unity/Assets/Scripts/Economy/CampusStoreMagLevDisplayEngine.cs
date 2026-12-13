using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class MagLevDisplayDynamics
    {
        public float superconductorTemperatureC = -196.0f; // Liquid nitrogen cooling
        public float levitationFloatHeightMm = 45.0f; // Meissner flux-pinned height
        public float rotationFrictionTorqueNm = 0.0f; // Frictionless spin
        public float customerPrestigeAweMultiplier = 1.50f; // +50% store prestige
        public bool isMeissnerLevitationActive = true; // Floating state
    }

    /// <summary>
    /// Master Superconducting MagLev Display Physics Engine.
    /// Simulates liquid nitrogen (-196°C) YBCO ceramic superconductor Meissner effect,
    /// suspending gold sprint spikes at a stable 45 mm height with zero rotational friction and +50% prestige multiplier.
    /// </summary>
    public class CampusStoreMagLevDisplayEngine : MonoBehaviour
    {
        public static CampusStoreMagLevDisplayEngine Instance { get; private set; }

        [Header("MagLev Display Telemetry")]
        public MagLevDisplayDynamics activeMagLev = new MagLevDisplayDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public MagLevDisplayDynamics LevitateShoe(string spikeModel)
        {
            activeMagLev.superconductorTemperatureC = -196.0f;
            activeMagLev.levitationFloatHeightMm = 45.0f;
            activeMagLev.rotationFrictionTorqueNm = 0.0f;
            activeMagLev.customerPrestigeAweMultiplier = 1.50f;
            activeMagLev.isMeissnerLevitationActive = true;

            Debug.Log($"[Campus Pro-Shop Superconducting MagLev] 🧲 SUPRAVODIVÁ MAGNETICKÁ LEVITACE MEISSNEROVA EFEKTU (-196°C LN2): Vystavené tretry: {spikeModel} | Výška vznášení: {activeMagLev.levitationFloatHeightMm:F0} mm | Tření při rotaci: {activeMagLev.rotationFrictionTorqueNm:F1} N·m | Prestiž obchodu: +{(activeMagLev.customerPrestigeAweMultiplier - 1f) * 100f:F0}% (Vznášení v prostoru: STABILNÍ 🟢)!");
            return activeMagLev;
        }
    }
}
