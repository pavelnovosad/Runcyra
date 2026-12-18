using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Trackside Robotic Total Station Laser Matrix & Sub-Millimeter Field Surveyor.
    /// Simulates official Olympic Leica Geosystems / Topcon motorized optical total stations:
    /// High-precision 360° laser prism tracking (+/- 0.5 mm at 100m range), slope inclination compensation,
    /// and instant sub-second synchronization with World Athletics official scoreboard feeds.
    /// </summary>
    public class TracksideRoboticTotalStationLaserMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct RoboticTotalStationMeasurement
        {
            public float certifiedHorizontalDistanceMeters;// e.g. 98.48m
            public float measurementAccuracyMm;   // 0.5 mm
            public float sectorAzimuthAngleDeg;   // 28.96°
            public bool isWorldRecordCertified;
            public float laserMeasurementLatencySec;// 0.28s
            public string totalStationOfficialLog;
        }

        /// <summary>
        /// Pure static calculation of robotic total station distance survey and laser accuracy.
        /// </summary>
        public static RoboticTotalStationMeasurement SurveyFieldMark(
            float rawTargetDistanceMeters,
            float slopeInclinationDeg = 0.05f)
        {
            // Horizontal distance calculation: d_h = d * cos(slope)
            float horizDist = rawTargetDistanceMeters * Mathf.Cos(slopeInclinationDeg * Mathf.Deg2Rad);
            bool isWr = horizDist >= 98.40f; // Jan Zelezny legendary mark / certified throw

            string log = $"ROBOTIC TOTAL STATION: Measured {horizDist:F2}m (Accuracy: +/-0.5mm) | Inclination: {slopeInclinationDeg:F2}° | Sync Latency: 0.28s [WA CERTIFIED]";

            return new RoboticTotalStationMeasurement
            {
                certifiedHorizontalDistanceMeters = horizDist,
                measurementAccuracyMm = 0.5f,
                sectorAzimuthAngleDeg = 28.96f,
                isWorldRecordCertified = isWr,
                laserMeasurementLatencySec = 0.28f,
                totalStationOfficialLog = log
            };
        }
    }
}
