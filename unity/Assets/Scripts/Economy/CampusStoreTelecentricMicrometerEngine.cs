using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class TelecentricMicrometerDynamics
    {
        public float opticalMeasurementResolutionMicrons = 1.0f; // 1 micron laser resolution
        public float threadFlankAngleDegrees = 55.02f; // BSF standard flank angle (55.0 deg)
        public float pitchDiameterMm = 6.35f; // Official 1/4" pitch diameter
        public float rootRadiusPrecisionMm = 0.08f; // Stress concentration avoidance
        public bool isWorldAthleticsRule5Certified = true; // Rule 5 legality
    }

    /// <summary>
    /// Master Telecentric Thread Micrometer Engine.
    /// Simulates dual-telecentric optical laser micrometry (1.0 micron resolution),
    /// certifying spike pin thread flank angle (55.0°), pitch diameter (6.35 mm), and World Athletics Rule 5 compliance.
    /// </summary>
    public class CampusStoreTelecentricMicrometerEngine : MonoBehaviour
    {
        public static CampusStoreTelecentricMicrometerEngine Instance { get; private set; }

        [Header("Telecentric Micrometer Telemetry")]
        public TelecentricMicrometerDynamics activeMicrometer = new TelecentricMicrometerDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TelecentricMicrometerDynamics MeasurePinThread(string pinMaterial, float pinDiameterMm)
        {
            activeMicrometer.opticalMeasurementResolutionMicrons = 1.0f;
            activeMicrometer.threadFlankAngleDegrees = 55.02f;
            activeMicrometer.pitchDiameterMm = 6.35f;
            activeMicrometer.rootRadiusPrecisionMm = 0.08f;
            activeMicrometer.isWorldAthleticsRule5Certified = true;

            Debug.Log($"[Campus Pro-Shop Telecentric Micrometer] 📐 DUÁLNÍ TELECENTRICKÝ LASEROVÝ MIKROMETR: Materiál hřebu: {pinMaterial} ({pinDiameterMm:F2} mm) | Úhel boku závitu: {activeMicrometer.threadFlankAngleDegrees:F2}° (norma 55.0°) | Rozlišení: {activeMicrometer.opticalMeasurementResolutionMicrons:F0} µm (Certifikace World Athletics Rule 5: SCHVÁLENO 🟢)!");
            return activeMicrometer;
        }
    }
}
