using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class TricepsSuraeRfdProfile
    {
        public float peakIsometricForceNewtons = 3850.0f; // Peak gastrocnemius & soleus force
        public float rateOfForceDevelopmentNps = 18500.0f; // RFD in first 50ms
        public float explosiveForceAt50msNewtons = 1250.0f; // Early phase RFD
        public float neuralDischargeFrequencyHz = 140.0f; // High-frequency motor unit burst
    }

    /// <summary>
    /// Master Triceps Surae Muscle-Tendon Unit Rate of Force Development (RFD) Engine.
    /// Simulates explosive isometric force development in the first 50ms-100ms of ground contact,
    /// enabling sub-85ms sprint stance times and maximal propulsion.
    /// </summary>
    public class TricepsSuraeRfdExplosiveForceEngine : MonoBehaviour
    {
        public static TricepsSuraeRfdExplosiveForceEngine Instance { get; private set; }

        [Header("Triceps Surae RFD Telemetry")]
        public TricepsSuraeRfdProfile activeRfd = new TricepsSuraeRfdProfile();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TricepsSuraeRfdProfile EvaluateTricepsSuraeExplosiveness(float neuralDrive01, float muscleCrossSectionCm2 = 42.0f)
        {
            activeRfd.peakIsometricForceNewtons = (muscleCrossSectionCm2 * 28.0f) * Mathf.Lerp(0.85f, 1.15f, neuralDrive01);
            activeRfd.rateOfForceDevelopmentNps = (activeRfd.peakIsometricForceNewtons / 0.18f) * Mathf.Lerp(0.80f, 1.25f, neuralDrive01);
            activeRfd.explosiveForceAt50msNewtons = activeRfd.rateOfForceDevelopmentNps * 0.050f;
            activeRfd.neuralDischargeFrequencyHz = Mathf.Lerp(90.0f, 160.0f, neuralDrive01);

            Debug.Log($"[RFD Engine] ⚡ TRICEPS SURAE (LÝTKOVÝ SVAL): Max síla: {activeRfd.peakIsometricForceNewtons:F0} N | Nárůst síly (RFD): {activeRfd.rateOfForceDevelopmentNps:F0} N/s | Síla v prvních 50ms: {activeRfd.explosiveForceAt50msNewtons:F0} N!");
            return activeRfd;
        }
    }
}
