using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class HalluxClearanceDynamics
    {
        public float ehbMuscleTensionN = 340.0f; // Active dorsal hallux lift
        public float halluxDorsiflexionAngleDeg = 18.2f; // Optimal toe lift angle
        public float swingPhaseGroundClearanceGainMm = 28.0f; // Stumble trip prevention
        public float windlassPreTensionLoadN = 2800.0f; // Immediate 1st ray ground support
    }

    /// <summary>
    /// Master Extensor Hallucis Brevis (EHB) Hallux Pre-Strike Clearance & Swing Trip Prevention Engine.
    /// Simulates intrinsic dorsal big toe extension during late swing phase, providing essential
    /// toe-ground clearance and pre-tensioning the 1st ray windlass mechanism prior to foot plant.
    /// </summary>
    public class ExtensorHallucisBrevisClearanceEngine : MonoBehaviour
    {
        public static ExtensorHallucisBrevisClearanceEngine Instance { get; private set; }

        [Header("Extensor Hallucis Brevis Telemetry")]
        public HalluxClearanceDynamics activeClearance = new HalluxClearanceDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public HalluxClearanceDynamics CalculateHalluxClearance(float ehbActivation01, float kneeDriveVelocityMs)
        {
            activeClearance.ehbMuscleTensionN = Mathf.Lerp(110.0f, 390.0f, ehbActivation01);
            activeClearance.halluxDorsiflexionAngleDeg = Mathf.Lerp(6.0f, 21.5f, ehbActivation01);

            // Ground clearance prevents fatal stumble trips during maximum velocity sprint cycle:
            activeClearance.swingPhaseGroundClearanceGainMm = Mathf.Lerp(8.0f, 32.0f, ehbActivation01);
            activeClearance.windlassPreTensionLoadN = Mathf.Lerp(1200.0f, 3100.0f, ehbActivation01);

            Debug.Log($"[EHB Hallux Clearance] 🦶 KRÁTKÝ NATAHOVAČ PALCE (EHB): Dorzální tah: {activeClearance.ehbMuscleTensionN:F0} N | Zdvih palce: {activeClearance.halluxDorsiflexionAngleDeg:F1}° | Světlá výška nad dráhou: +{activeClearance.swingPhaseGroundClearanceGainMm:F1} mm (Předpětí klenby: {activeClearance.windlassPreTensionLoadN:F0} N)!");
            return activeClearance;
        }
    }
}
