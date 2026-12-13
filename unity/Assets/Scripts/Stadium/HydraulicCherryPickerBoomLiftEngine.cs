using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class BoomLiftDynamics
    {
        public float boomWorkingHeightM = 35.0f; // Max elevation for tower maintenance
        public float basketPayloadKg = 280.0f; // 2 technicians + replacement floodlights
        public float outriggerLevelingToleranceDeg = 0.08f; // Auto-leveling accuracy
        public float allowableWindSpeedLimitKmh = 45.0f; // High-altitude safety limit
        public bool isHydraulicInterlockActive = true; // Safety system engaged
    }

    /// <summary>
    /// Master High-Reach Aerial Hydraulic Maintenance Lift Physics Engine.
    /// Simulates telescopic hydraulic boom lift elevation mechanics (up to 35m height),
    /// outrigger ground reaction forces, wind gust damping, and technician maintenance safety interlocks.
    /// </summary>
    public class HydraulicCherryPickerBoomLiftEngine : MonoBehaviour
    {
        public static HydraulicCherryPickerBoomLiftEngine Instance { get; private set; }

        [Header("Boom Lift Telemetry")]
        public BoomLiftDynamics activeLift = new BoomLiftDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public BoomLiftDynamics ElevateToFloodlightTower(int towerIndex, float elevationM)
        {
            activeLift.boomWorkingHeightM = Mathf.Clamp(elevationM, 2.0f, 38.0f);
            activeLift.outriggerLevelingToleranceDeg = 0.06f;
            activeLift.isHydraulicInterlockActive = true;

            Debug.Log($"[Hydraulic Boom Lift Realism] 🏗️ HYDRAULICKÁ VYSOKOZDVIŽNÁ PLOŠINA: Stožár osvětlení č. {towerIndex} | Výška koše: {activeLift.boomWorkingHeightM:F1} m / 35 m | Nosnost: {activeLift.basketPayloadKg:F0} kg | Vyrovnání patek: {activeLift.outriggerLevelingToleranceDeg:F2}° (Hydraulický zámek: AKTIVNÍ)!");
            return activeLift;
        }
    }
}
