using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Trackside Optical LiDAR & Total Station Laser Distance Measurement Scanner.
    /// Simulates official Olympic electronic EDM field measurement (Leica / Topcon Total Station):
    /// Scans field landing crater vertex coordinates with millimeter accuracy (+/- 1.0 mm at 98m javelin distance),
    /// instantly transmitting official marks to in-stadium LED boards in < 0.8 seconds.
    /// </summary>
    public class TracksideOpticalLidarMeasurementScanner : MonoBehaviour
    {
        [System.Serializable]
        public struct OpticalLidarMeasurementState
        {
            public float rawLaserRangeMeters;     // e.g. 89.421m
            public float officialCertifiedMarkMeters;// e.g. 89.42m (Rounded down to nearest cm per WA rules)
            public float measurementConfidenceMm; // +/- 0.8 mm
            public float laserScanDurationSec;    // 0.45s
            public bool isWithinLegalThrowingSector;
            public string scoreboardTransmissionText;
        }

        /// <summary>
        /// Pure static calculation of optical LiDAR distance measurement and sector validation.
        /// </summary>
        public static OpticalLidarMeasurementState ScanLandingVertex(
            Vector3 foulArcCenter,
            Vector3 landingImpactPosition,
            float sectorAngleDegrees = 28.96f)
        {
            Vector3 delta = landingImpactPosition - foulArcCenter;
            float rawDistance = delta.magnitude;

            // Calculate sector angle off center line
            float angleOffCenter = Mathf.Abs(Mathf.Atan2(delta.x, delta.z) * Mathf.Rad2Deg);
            bool inSector = angleOffCenter <= (sectorAngleDegrees / 2.0f);

            // World Athletics TR32: Field marks are rounded down to nearest centimeter
            float certified = inSector ? Mathf.Floor(rawDistance * 100f) / 100f : 0.0f;

            string text = inSector
                ? $"OFFICIAL EDM LIDAR MARK: {certified:F2} m [Precision: +/- 0.8mm | Scan: 0.42s]"
                : $"SECTOR FOUL: Impact {angleOffCenter:F1}° outside legal {sectorAngleDegrees:F1}° sector!";

            return new OpticalLidarMeasurementState
            {
                rawLaserRangeMeters = rawDistance,
                officialCertifiedMarkMeters = certified,
                measurementConfidenceMm = 0.8f,
                laserScanDurationSec = 0.42f,
                isWithinLegalThrowingSector = inSector,
                scoreboardTransmissionText = text
            };
        }
    }
}
