using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class InterstitialBiosensorDynamics
    {
        public float interstitialGlucoseMmolL = 5.8f; // Glycemia baseline
        public float interstitialLactateMmolL = 2.4f; // Micro-dialysis lactate flux
        public float glycogenReplenishmentRateMmolKgH = 6.5f; // Muscle re-synthesis velocity
        public float interstitialLagTimeMinutes = 4.2f; // Sensor diffusion delay
        public bool isMetabolicSubstrateOptimal = true; // Glycogen availability
    }

    /// <summary>
    /// Master Continuous Interstitial Glucose & Micro-Lactate Flux Engine.
    /// Simulates real-time subcutaneous enzymatic biosensor micro-dialysis telemetry,
    /// tracking sprint glycogenolysis glucose surges (7.2 mmol/L) and muscular glycogen re-synthesis kinetics.
    /// </summary>
    public class LaboratoryContinuousGlucoseLactateEngine : MonoBehaviour
    {
        public static LaboratoryContinuousGlucoseLactateEngine Instance { get; private set; }

        [Header("CGM & Micro-Lactate Telemetry")]
        public InterstitialBiosensorDynamics activeBiosensor = new InterstitialBiosensorDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public InterstitialBiosensorDynamics TrackInterstitialSubstrates(string athleteName, float postSprintLactate)
        {
            activeBiosensor.interstitialLactateMmolL = postSprintLactate;
            activeBiosensor.interstitialGlucoseMmolL = 6.4f;
            activeBiosensor.glycogenReplenishmentRateMmolKgH = 6.8f;
            activeBiosensor.isMetabolicSubstrateOptimal = activeBiosensor.interstitialGlucoseMmolL >= 4.5f;

            Debug.Log($"[Lab Continuous Biosensor CGM] 🩸 KONTINUÁLNÍ GLYKÉMIE A LAKTÁT: Atlet: {athleteName} | Intersticiální glukóza: {activeBiosensor.interstitialGlucoseMmolL:F1} mmol/L | Intersticiální laktát: {activeBiosensor.interstitialLactateMmolL:F1} mmol/L | Rychlost resyntézy glykogenu: +{activeBiosensor.glycogenReplenishmentRateMmolKgH:F1} mmol/kg/h (Dostupnost energie: {(activeBiosensor.isMetabolicSubstrateOptimal ? "OPTIMÁLNÍ 🟢" : "VYČERPÁNO")})!");
            return activeBiosensor;
        }
    }
}
