using System;
using UnityEngine;

namespace RunCyra.Environment
{
    /// <summary>
    /// Master Olympic Park Monorail & Transit System Director.
    /// Controls elevated magnetic levitation monorail trains gliding along the perimeter track,
    /// illuminated transit guideways, and solar tram stops.
    /// </summary>
    public class OlympicParkTransitDirector : MonoBehaviour
    {
        [Header("Monorail Train")]
        public Transform monorailTrain;
        public float monorailSpeed = 18.0f; // m/s
        public float trackRadius = 160.0f;
        public float trackHeight = 16.0f;

        private float _currentAngle = 0f;

        private void Update()
        {
            if (monorailTrain == null) return;

            float angularSpeed = (monorailSpeed / trackRadius) * Mathf.Rad2Deg;
            _currentAngle += angularSpeed * Time.deltaTime;
            if (_currentAngle >= 360f) _currentAngle -= 360f;

            float rad = _currentAngle * Mathf.Deg2Rad;
            Vector3 pos = new Vector3(Mathf.Sin(rad) * trackRadius, trackHeight, Mathf.Cos(rad) * trackRadius);
            monorailTrain.position = pos;

            // Orient train tangent to circle
            Vector3 tangent = new Vector3(Mathf.Cos(rad), 0f, -Mathf.Sin(rad));
            monorailTrain.rotation = Quaternion.LookRotation(tangent);
        }
    }
}
