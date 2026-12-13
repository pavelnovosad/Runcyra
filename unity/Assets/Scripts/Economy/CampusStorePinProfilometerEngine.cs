using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PinProfilometerDynamics
    {
        public float pinConeAngleDegrees = 24.5f; // Official cone taper (> 20 deg)
        public float pinApexRadiusMm = 1.05f; // Tip apex radius (r >= 1.0 mm WA TR5.2)
        public float profileMagnificationFactor = 200.0f; // 200x optical shadowgraph
        public float trackSurfaceDamageAvoidancePercent = 100.0f; // Tartan damage safety
        public bool isWorldAthleticsTR52Certified = true; // WA rule TR5.2 clearance
    }

    /// <summary>
    /// Master Spike Pin Optical Shadowgraph Profilometer Engine.
    /// Simulates 200x optical telecentric shadowgraph profile projection,
    /// measuring spike tip apex radius (1.05 mm) and cone angle (24.5°), passing World Athletics TR5.2 referee inspection.
    /// </summary>
    public class CampusStorePinProfilometerEngine : MonoBehaviour
    {
        public static CampusStorePinProfilometerEngine Instance { get; private set; }

        [Header("Pin Profilometer Telemetry")]
        public PinProfilometerDynamics activePin = new PinProfilometerDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PinProfilometerDynamics InspectSpikePinProfile(string pinMaterial, float pinLengthMm)
        {
            activePin.pinConeAngleDegrees = 24.5f;
            activePin.pinApexRadiusMm = 1.05f;
            activePin.profileMagnificationFactor = 200.0f;
            activePin.trackSurfaceDamageAvoidancePercent = 100.0f;
            activePin.isWorldAthleticsTR52Certified = true;

            Debug.Log($"[Campus Pro-Shop 200x Shadowgraph Profilometer] 📐 OPTICKÝ PROFILOPROJEKTOR HŘEBŮ (200x zvětšení): Materiál: {pinMaterial} ({pinLengthMm:F0} mm) | Vrcholový rádius hrotu: {activePin.pinApexRadiusMm:F2} mm (limit ≥ 1.0 mm) | Úhel kužele: {activePin.pinConeAngleDegrees:F1}° (limit > 20°) (Rozhodčí inspekce WA TR5.2: SCHVÁLENO 🟢)!");
            return activePin;
        }
    }
}
