using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FhlGripTelemetry
    {
        public float halluxGripPressureKPa = 620.0f; // High big toe downward force
        public float fhlTendonExcursionMm = 14.5f; // Deep tendon glide
        public float tangentialTractionBoostPercent = 8.5f; // Anti-slip friction grip
        public float toeOffStabilityIndex01 = 0.96f;
    }

    /// <summary>
    /// Master Flexor Hallucis Longus (FHL) Dynamic Gripping & Pre-Flight Toe Flexion Engine.
    /// Simulates anatomical deep flexor tendon tension and hallux plantarflexion gripping during
    /// the final 20ms of ground contact, preventing micro-slip traction loss and maximizing impulse.
    /// </summary>
    public class FlexorHallucisLongusGripEngine : MonoBehaviour
    {
        public static FlexorHallucisLongusGripEngine Instance { get; private set; }

        [Header("FHL Dynamic Gripping Telemetry")]
        public FhlGripTelemetry activeGrip = new FhlGripTelemetry();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FhlGripTelemetry CalculateHalluxGripTraction(float groundReactionForceN, float fhlMuscleActivation01)
        {
            activeGrip.halluxGripPressureKPa = Mathf.Lerp(320.0f, 780.0f, fhlMuscleActivation01);
            activeGrip.fhlTendonExcursionMm = Mathf.Lerp(9.5f, 16.2f, fhlMuscleActivation01);

            // Friction traction boost
            activeGrip.tangentialTractionBoostPercent = Mathf.Lerp(4.0f, 11.5f, fhlMuscleActivation01);
            activeGrip.toeOffStabilityIndex01 = Mathf.Lerp(0.85f, 0.99f, fhlMuscleActivation01);

            Debug.Log($"[FHL Big Toe Grip] 🦶 DLOUHÝ OHYBAČ PALCE (FHL): Tlak palce: {activeGrip.halluxGripPressureKPa:F0} kPa | Posun šlachy: {activeGrip.fhlTendonExcursionMm:F1} mm | Trakční bonus proti podklouznutí: +{activeGrip.tangentialTractionBoostPercent:F1}% (Stabilita odrazu: {activeGrip.toeOffStabilityIndex01 * 100f:F1}%)!");
            return activeGrip;
        }
    }
}
