using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class EdmThrowMeasurement
    {
        public string disciplineName = "HOD DISKEM (DISCUS)";
        public Vector2 prismImpactCoordinates = new Vector2(42.5f, 58.2f);
        public float circleInnerRadiusMeters = 1.25f; // 1.25m for discus, 1.0675m for hammer/shot
        public float officialMeasuredDistanceMeters = 72.15f; // Euclidean distance minus circle radius
        public bool isWithinLandingSector = true;
    }

    /// <summary>
    /// Master Discus / Hammer Landing Impact Crater & Electronic Distance Measurement (EDM) Engine.
    /// Computes sub-millimeter electronic laser distance measurements from the center of the throwing circle
    /// to the optical 360° retroreflective prism mark located at the implement impact point.
    /// </summary>
    public class ThrowingFieldEdmMeasurementEngine : MonoBehaviour
    {
        public static ThrowingFieldEdmMeasurementEngine Instance { get; private set; }

        [Header("EDM Field Measurement Telemetry")]
        public EdmThrowMeasurement activeMeasurement = new EdmThrowMeasurement();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public EdmThrowMeasurement MeasureImpactDistance(string discipline, Vector2 circleCenter, Vector2 impactPrismPos, float circleRadius)
        {
            activeMeasurement.disciplineName = discipline;
            activeMeasurement.prismImpactCoordinates = impactPrismPos;
            activeMeasurement.circleInnerRadiusMeters = circleRadius;

            // Euclidean distance: d = sqrt((x2 - x1)^2 + (y2 - y1)^2) - R_circle
            float grossDistance = Vector2.Distance(circleCenter, impactPrismPos);
            activeMeasurement.officialMeasuredDistanceMeters = grossDistance - circleRadius;

            // Check within 34.92° official landing sector (angle from center line < 17.46°)
            Vector2 displacement = impactPrismPos - circleCenter;
            float angleDeg = Mathf.Abs(Mathf.Atan2(displacement.x, displacement.y) * Mathf.Rad2Deg);
            activeMeasurement.isWithinLandingSector = (angleDeg <= 17.46f);

            string validStatus = activeMeasurement.isWithinLandingSector ? "🟢 PLATNÝ POKUS V SEKTORU" : "🔴 VÝSEČ (NEPLATNÝ POKUS)";
            Debug.Log($"[EDM Laser] 📏 OFICIÁLNÍ VÝKON ({discipline}): {activeMeasurement.officialMeasuredDistanceMeters:F2} m ({validStatus}) | Vzdálenost od středu: {grossDistance:F2} m | Poloměr kruhu: -{circleRadius:F2} m!");

            return activeMeasurement;
        }
    }
}
