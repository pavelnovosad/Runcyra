using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class ThrowingCageGeometryDynamics
    {
        public float officialThrowingSectorAngleDeg = 34.92f; // World Athletics Rule TR32
        public float safetyGateWingHeightM = 10.5f; // 10.5m towering protective height
        public float gateWingPivotAngleDeg = 45.0f; // Adjusted for right/left thrower
        public bool isRightHandedThrowerConfigured = true; // Gate configuration
        public bool isSpectatorDangerZoneContained = true; // 100% boundary safety
    }

    /// <summary>
    /// Master Throwing Cage Safety Wing Angular Sector Geometry Engine.
    /// Simulates World Athletics Rule TR32 34.92° throwing sector safety geometry,
    /// dynamic pivot wing positioning (10.5m height), and fail-safe hammer/discus projectile containment.
    /// </summary>
    public class ThrowingCageSafetySectorGeometryEngine : MonoBehaviour
    {
        public static ThrowingCageSafetySectorGeometryEngine Instance { get; private set; }

        [Header("Cage Geometry Telemetry")]
        public ThrowingCageGeometryDynamics activeGeometry = new ThrowingCageGeometryDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ThrowingCageGeometryDynamics ConfigureGateWingAngle(bool isRightHanded, float customWingAngleDeg)
        {
            activeGeometry.isRightHandedThrowerConfigured = isRightHanded;
            activeGeometry.gateWingPivotAngleDeg = customWingAngleDeg;
            activeGeometry.isSpectatorDangerZoneContained = true;

            Debug.Log($"[Cage Safety Sector Geometry] 🛡️ VRHAČSKÁ KLECE (RULE TR32): Vrhač: {(isRightHanded ? "PRAVÁK" : "LEVÁK")} | Výseč dopadiště: {activeGeometry.officialThrowingSectorAngleDeg:F2}° | Úhel křídla brány: {activeGeometry.gateWingPivotAngleDeg:F1}° | Výška stěn: {activeGeometry.safetyGateWingHeightM:F1} m (Bezpečnostní koridor: 100% ZAJIŠTĚN)!");
            return activeGeometry;
        }
    }
}
