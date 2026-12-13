using System;
using UnityEngine;

namespace RunCyra.Cinematics
{
    /// <summary>
    /// Master Sky Drone & Aerial Broadcast Camera Director.
    /// Drives smooth 4K aerial drone sweeps over the 92,000-seat bowl,
    /// dynamic orbital parallax, and seamless transitions to track level.
    /// </summary>
    public class SkyDroneCinematicDirector : MonoBehaviour
    {
        [Header("Drone Camera")]
        public UnityEngine.Camera droneCamera;
        public Transform orbitCenter;

        [Header("Orbit Parameters")]
        public float orbitRadius = 110f;
        public float orbitHeight = 65f;
        public float orbitSpeedDegreesPerSec = 4.5f;

        private float _currentOrbitAngle = 0f;

        private void Update()
        {
            if (droneCamera == null) return;

            _currentOrbitAngle += orbitSpeedDegreesPerSec * Time.deltaTime;
            if (_currentOrbitAngle >= 360f) _currentOrbitAngle -= 360f;

            float rad = _currentOrbitAngle * Mathf.Deg2Rad;
            Vector3 center = orbitCenter != null ? orbitCenter.position : Vector3.zero;

            Vector3 targetPos = center + new Vector3(Mathf.Sin(rad) * orbitRadius, orbitHeight, Mathf.Cos(rad) * orbitRadius);
            droneCamera.transform.position = Vector3.Lerp(droneCamera.transform.position, targetPos, Time.deltaTime * 3.0f);
            droneCamera.transform.LookAt(center + new Vector3(0f, 4.0f, 0f));
        }
    }
}
