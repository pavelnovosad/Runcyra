using System;
using UnityEngine;

namespace RunCyra.Cinematics
{
    /// <summary>
    /// Master 4-Point Suspended Cable Spider-Cam System Director.
    /// Drives dynamic cable-suspended aerial camera diving alongside the sprinters
    /// from 15m height down to 2.5m eye level over the 100m track.
    /// </summary>
    public class SpiderCam3DWireDirector : MonoBehaviour
    {
        [Header("Spider-Cam Rig")]
        public UnityEngine.Camera spiderCamera;
        public Transform cameraHead;
        public LineRenderer[] suspensionCables; // 4 corner roof anchor cables

        [Header("Flight Dynamics")]
        public float followSmoothTime = 0.15f;
        public float minFlightHeight = 2.4f;
        public float maxFlightHeight = 16.0f;

        private Vector3 _velocity;

        public void TrackRunner(Vector3 runnerPos, float runnerSpeedMps)
        {
            if (cameraHead == null) return;

            // Dive lower as runners reach top speed
            float targetHeight = Mathf.Lerp(maxFlightHeight, minFlightHeight, Mathf.Clamp01(runnerSpeedMps / 12.0f));
            Vector3 targetPos = runnerPos + new Vector3(0f, targetHeight, -3.5f);

            cameraHead.position = Vector3.SmoothDamp(cameraHead.position, targetPos, ref _velocity, followSmoothTime);
            cameraHead.LookAt(runnerPos + new Vector3(0f, 1.2f, 2.0f));
        }
    }
}
