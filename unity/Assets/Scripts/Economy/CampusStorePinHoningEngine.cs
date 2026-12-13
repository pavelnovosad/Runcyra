using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PinHoningDynamics
    {
        public float diamondSpindleRpm = 12000.0f; // Ultra-high-speed diamond honing
        public float pinEdgeApexRadiusToleranceMm = 0.05f; // Razor sharp edge precision
        public float spindleConcentricityRunoutMm = 0.005f; // True rotational runout
        public float trackClawPenetrationBoostPercent = 22.0f; // Penetration bite enhancement
        public float tartanDamageAvoidancePercent = 100.0f; // Surface preservation
        public bool isPinDiamondHoned = true; // Honing complete
    }

    /// <summary>
    /// Master Spike Pin Diamond Honing & Edge Geometry Engine.
    /// Simulates 12,000 RPM diamond slurry rotary honing,
    /// sharpening titanium/ceramic spike pins to a 0.05 mm apex geometry, boosting track claw penetration (+22%) with 100% Tartan safety.
    /// </summary>
    public class CampusStorePinHoningEngine : MonoBehaviour
    {
        public static CampusStorePinHoningEngine Instance { get; private set; }

        [Header("Pin Honing Telemetry")]
        public PinHoningDynamics activeHoning = new PinHoningDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PinHoningDynamics HoneSpikePin(string pinMaterial, int pinCount)
        {
            activeHoning.diamondSpindleRpm = 12000.0f;
            activeHoning.pinEdgeApexRadiusToleranceMm = 0.05f;
            activeHoning.spindleConcentricityRunoutMm = 0.005f;
            activeHoning.trackClawPenetrationBoostPercent = 22.0f;
            activeHoning.tartanDamageAvoidancePercent = 100.0f;
            activeHoning.isPinDiamondHoned = true;

            Debug.Log($"[Campus Pro-Shop Diamond Honing Spindle] 💎 DIAMANTOVÉ BROUŠENÍ HROTŮ HŘEBŮ (12 000 RPM): Materiál: {pinMaterial} ({pinCount} ks) | Přesnost geometrie hrany: ±{activeHoning.pinEdgeApexRadiusToleranceMm:F2} mm | Házivost vřetena: {activeHoning.spindleConcentricityRunoutMm:F3} mm | Zvýšení penetrace do tartanu: +{activeHoning.trackClawPenetrationBoostPercent:F0}% (Ochrana povrchu dráhy: 100% 🟢)!");
            return activeHoning;
        }
    }
}
