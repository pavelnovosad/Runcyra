using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class VIDynamics
    {
        public float viDeepRectilinearTensionN = 2980.0f; // Pure longitudinal extensor thrust
        public float articularisGenusCapsuleRetractionN = 240.0f; // Synovial plica elevation
        public float suprapatellarImpingementDefensePercent = 99.2f; // Zero capsule pinch
        public float terminalExtensionAngularVelocityGainPercent = 13.5f; // Rapid swing finish
    }

    /// <summary>
    /// Master Vastus Intermedius Deep Rectilinear Thrust & Articularis Genus Synovial Shield Engine.
    /// Simulates pure linear extension along the femoral diaphysis by m. vastus intermedius, coupled
    /// with m. articularis genus actively retracting the suprapatellar synovial capsule out of the joint space.
    /// </summary>
    public class VastusIntermediusDeepThrustEngine : MonoBehaviour
    {
        public static VastusIntermediusDeepThrustEngine Instance { get; private set; }

        [Header("Vastus Intermedius Telemetry")]
        public VIDynamics activeVI = new VIDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public VIDynamics CalculateDeepThrust(float viActivation01, float kneeExtensionAngularVelocityDegS)
        {
            activeVI.viDeepRectilinearTensionN = Mathf.Lerp(900.0f, 3350.0f, viActivation01);
            activeVI.articularisGenusCapsuleRetractionN = Mathf.Lerp(75.0f, 290.0f, viActivation01);

            // Active synovial capsule elevation:
            activeVI.suprapatellarImpingementDefensePercent = Mathf.Lerp(65.0f, 99.8f, viActivation01);
            activeVI.terminalExtensionAngularVelocityGainPercent = Mathf.Lerp(3.0f, 15.8f, viActivation01);

            Debug.Log($"[Vastus Intermedius Thrust] 🦵 PŘÍMÝ HLUBOKÝ SVAL STEHNA (M. VASTUS INTERMEDIUS & ARTICULARIS GENUS): Hluboký tah: {activeVI.viDeepRectilinearTensionN:F0} N | Zdvih kloubního pouzdra: {activeVI.articularisGenusCapsuleRetractionN:F0} N | Ochrana před skřípnutím synovie: {activeVI.suprapatellarImpingementDefensePercent:F1}% (Rychlost dopnutí kolene: +{activeVI.terminalExtensionAngularVelocityGainPercent:F1}%)!");
            return activeVI;
        }
    }
}
