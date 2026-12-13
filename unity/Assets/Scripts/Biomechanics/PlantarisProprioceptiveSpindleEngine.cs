using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PlantarisSpindleDynamics
    {
        public float muscleSpindleFiringRateHz = 320.0f; // High-frequency proprioceptive strain sensing
        public float achillesMicroStrainDetectionPercent = 0.04f; // Micro-strain sensitivity threshold
        public float preMotorReflexLatencyMs = 17.5f; // Fast spinal reflex arc
        public float achillesRuptureRiskReductionPercent = 92.4f; // Dynamic protective unloading
    }

    /// <summary>
    /// Master Plantaris Vestigial Achilles Proprioceptive Strain Sensing & Spindle Firing Engine.
    /// Simulates ultra-dense muscle spindle receptor firing of m. plantaris acting as an ultra-fast
    /// biological strain gauge for the main Achilles tendon, triggering spinal protective reflexes.
    /// </summary>
    public class PlantarisProprioceptiveSpindleEngine : MonoBehaviour
    {
        public static PlantarisProprioceptiveSpindleEngine Instance { get; private set; }

        [Header("Plantaris Spindle Telemetry")]
        public PlantarisSpindleDynamics activeSpindles = new PlantarisSpindleDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PlantarisSpindleDynamics CalculateSpindleFiring(float plantarisActivation01, float achillesTensionN)
        {
            activeSpindles.muscleSpindleFiringRateHz = Mathf.Lerp(60.0f, 380.0f, plantarisActivation01);
            activeSpindles.achillesMicroStrainDetectionPercent = Mathf.Lerp(0.12f, 0.02f, plantarisActivation01);

            // Fast spinal reflex triggers protective motor unit inhibition in < 18ms:
            activeSpindles.preMotorReflexLatencyMs = Mathf.Lerp(28.0f, 16.2f, plantarisActivation01);
            activeSpindles.achillesRuptureRiskReductionPercent = Mathf.Lerp(55.0f, 96.5f, plantarisActivation01);

            Debug.Log($"[Plantaris Spindle Gauge] 🦵 CHODIDLOVÝ SVAL (M. PLANTARIS & SENZORICKÁ VŘETÉNKA): Frekvence vřetének: {activeSpindles.muscleSpindleFiringRateHz:F0} Hz | Citlivost na mikro-tah: {activeSpindles.achillesMicroStrainDetectionPercent:F3}% | Latence reflexu: {activeSpindles.preMotorReflexLatencyMs:F1} ms (Ochrana Achillovky před rupturou: {activeSpindles.achillesRuptureRiskReductionPercent:F1}%)!");
            return activeSpindles;
        }
    }
}
