using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA 360-Degree Matrix Bullet-Time Orbit Replay Rig.
    /// Simulates a circular array of 36 virtual synchronized high-speed cameras freezing time (0.01x timescale)
    /// and executing cinematic 360° rotational orbits around the athlete during photo-finish chest dips or pole vault bar clearances.
    /// </summary>
    public class MatrixBulletTimeReplayOrbitRig : MonoBehaviour
    {
        [System.Serializable]
        public struct BulletTimeCameraFrame
        {
            public Vector3 cameraWorldPosition;
            public Quaternion cameraLookAtRotation;
            public float timeDilationFactor;     // 0.01x (frozen) to 1.0x (real-time)
            public float orbitAngleDegrees;      // 0° to 360°
            public float cameraFocalLengthMm;    // 35mm to 85mm
            public bool isBulletTimeActive;
            public string shotDescription;
        }

        /// <summary>
        /// Pure static calculation of 360-degree bullet-time orbit camera positions.
        /// </summary>
        public static BulletTimeCameraFrame CalculateOrbitFrame(
            Vector3 athleteCenterOfMass,
            float orbitProgress01,
            float orbitRadiusMeters = 3.5f,
            float orbitElevationMeters = 1.2f,
            bool isFrozen = true)
        {
            float angleDeg = (orbitProgress01 % 1.0f) * 360f;
            float angleRad = angleDeg * Mathf.Deg2Rad;

            Vector3 camPos = new Vector3(
                athleteCenterOfMass.x + Mathf.Cos(angleRad) * orbitRadiusMeters,
                athleteCenterOfMass.y + orbitElevationMeters,
                athleteCenterOfMass.z + Mathf.Sin(angleRad) * orbitRadiusMeters
            );

            Vector3 toTarget = (athleteCenterOfMass - camPos).normalized;
            Quaternion lookRot = Quaternion.LookRotation(toTarget, Vector3.up);

            float timeScale = isFrozen ? 0.015f : 1.0f;
            float focalMm = Mathf.Lerp(45f, 65f, Mathf.Sin(orbitProgress01 * Mathf.PI));

            return new BulletTimeCameraFrame
            {
                cameraWorldPosition = camPos,
                cameraLookAtRotation = lookRot,
                timeDilationFactor = timeScale,
                orbitAngleDegrees = angleDeg,
                cameraFocalLengthMm = focalMm,
                isBulletTimeActive = isFrozen,
                shotDescription = $"Matrix 360° Bullet-Time: Orbit {angleDeg:F0}° @ {timeScale:F3}x Timescale (Focal {focalMm:F0}mm)"
            };
        }
    }
}
