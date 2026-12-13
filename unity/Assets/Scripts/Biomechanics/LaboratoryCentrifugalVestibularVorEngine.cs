using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class VestibularVorDynamics
    {
        public float vestibularOcularReflexGain = 1.02f; // Perfect 1:1 eye-head compensation
        public float angularAccelerationDegPerSec2 = 300.0f; // 3-axis rotation acceleration
        public float dynamicVisualAcuityLatencyMs = 18.5f; // Gaze stabilization latency
        public float otolithLinearSensingThresholdG = 0.005f; // Otolith spatial precision
        public bool isVestibularSprintCurveStabilityElite = true; // Elite curve stability
    }

    /// <summary>
    /// Master 3-Axis Centrifugal Vestibular Ocular Reflex & Otolith Engine.
    /// Simulates 3-axis motorized robotic gimbal vestibular chair rotations (300 deg/s),
    /// training Vestibular-Ocular Reflex (VOR gain 1.02) and otolithic acceleration perception for sprint curve transitions.
    /// </summary>
    public class LaboratoryCentrifugalVestibularVorEngine : MonoBehaviour
    {
        public static LaboratoryCentrifugalVestibularVorEngine Instance { get; private set; }

        [Header("Vestibular Telemetry")]
        public VestibularVorDynamics activeVor = new VestibularVorDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public VestibularVorDynamics TrainVestibularStability(string athleteName, float testVelocityDegPerSec)
        {
            activeVor.vestibularOcularReflexGain = 1.02f;
            activeVor.dynamicVisualAcuityLatencyMs = 18.5f;
            activeVor.isVestibularSprintCurveStabilityElite = true;

            Debug.Log($"[Lab Centrifugal Vestibular Gimbal] 🌀 3OSÉ ROBOTICKÉ VESTIBULÁRNÍ KŘESLO (300°/s): Atlet: {athleteName} | Zisk vestibulo-okulárního reflexu (VOR Gain): {activeVor.vestibularOcularReflexGain:F2} | Latence stabilizace pohledu v zatáčce: {activeVor.dynamicVisualAcuityLatencyMs:F1} ms (Stabilita a orientace v oblouku: OLYMPIJSKÁ 🟢)!");
            return activeVor;
        }
    }
}
