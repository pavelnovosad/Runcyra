using System.Collections;
using UnityEngine;
using RunCyra.Athlete;

namespace RunCyra.Camera
{
    /// <summary>
    /// AAA CineDrone Broadcast Director & TV Replay System.
    /// Simulates a physical flying TV camera drone tracking the running athlete.
    /// Features:
    ///   - Physics-based drone mass & inertia simulation (SmoothDamp tracking lag)
    ///   - Aerodynamic lens vibration & camera shake (Perlin noise)
    ///   - Dynamic focal zoom (Field of View framing based on distance and speed)
    ///   - Auto-orchestrated TV broadcast director: intercepts the camera automatically
    ///     during the middle sprint (25% to 75% progress) for elite visual realism.
    /// </summary>
    public class CineDroneCameraTrack : MonoBehaviour
    {
        public static CineDroneCameraTrack Instance { get; private set; }

        [Header("Drone Physics")]
        public bool isDroneActive = false;
        public float droneMass = 12f;
        public float smoothTime = 0.42f; // Simulation inertia lag
        public Vector3 followOffset = new Vector3(-5.5f, 2.8f, -4.5f); // Beautiful side-tracking drone perspective

        [Header("Lens Vibration & Sway")]
        [Range(0f, 0.5f)] public float shakeAmplitude = 0.07f;
        public float shakeFrequency = 9.0f;

        [Header("Focal Zoom Framing")]
        public float minFov = 30f; // Telephoto zoom framing
        public float maxFov = 55f; // Wide stadium panoramic view
        public float fovSmoothTime = 0.25f;

        // ── Private State ────────────────────────────────────────────────────────
        private UnityEngine.Camera _mainCamera;
        private Transform _athleteTransform;
        private Vector3 _dronePosition;
        private Vector3 _droneVelocity;
        private float _fovVelocity;
        private float _timeAccumulator;
        private float _baseFov;
        private Vector3 _preDroneCamPos;
        private Quaternion _preDroneCamRot;

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        private void Start()
        {
            _mainCamera = UnityEngine.Camera.main;
            if (_mainCamera != null)
            {
                _baseFov = _mainCamera.fieldOfView;
                _dronePosition = _mainCamera.transform.position;
            }

            FindAthlete();
        }

        private void FindAthlete()
        {
            if (StadiumRaceController.Instance != null && StadiumRaceController.Instance.ProceduralAnimation != null)
            {
                _athleteTransform = StadiumRaceController.Instance.ProceduralAnimation.transform;
            }
        }

        private void Update()
        {
            if (_athleteTransform == null)
            {
                FindAthlete();
                return;
            }

            _timeAccumulator += Time.deltaTime;
            float dt = Time.deltaTime;

            // 1. Auto-orchestrated TV broadcast sequence trigger
            if (StadiumRaceController.Instance != null && StadiumRaceController.Instance.ProceduralAnimation != null)
            {
                float zPos = _athleteTransform.position.z;
                float progress = Mathf.Clamp01(zPos / 100f);

                // Drone takes over on back straight (25% to 75% race progress)
                bool shouldBeActive = progress > 0.25f && progress < 0.75f && !StadiumRaceController.Instance.ProceduralAnimation.inBlocks;
                if (shouldBeActive != isDroneActive)
                {
                    ToggleDroneMode(shouldBeActive);
                }
            }

            if (!isDroneActive || _mainCamera == null) return;

            // 2. Physics-based Drone Position Inertia (SmoothDamp tracking)
            Vector3 targetPosition = _athleteTransform.position + _athleteTransform.TransformDirection(followOffset);
            _dronePosition = Vector3.SmoothDamp(_dronePosition, targetPosition, ref _droneVelocity, smoothTime);

            // 3. High-Frequency Lens Vibration & Wind Sway (Perlin Noise)
            float noiseX = Mathf.PerlinNoise(_timeAccumulator * shakeFrequency, 0f) * 2f - 1f;
            float noiseY = Mathf.PerlinNoise(0f, _timeAccumulator * shakeFrequency) * 2f - 1f;
            Vector3 vibration = new Vector3(noiseX, noiseY, 0f) * shakeAmplitude;

            _mainCamera.transform.position = _dronePosition + _mainCamera.transform.TransformDirection(vibration);

            // 4. Dynamic Focal Zoom (adjust Field of View based on tracking speed)
            float athleteSpeed = StadiumRaceController.Instance.ProceduralAnimation.speed;
            float targetFov = Mathf.Lerp(maxFov, minFov, Mathf.Clamp01(athleteSpeed / 11.5f));
            _mainCamera.fieldOfView = Mathf.SmoothDamp(_mainCamera.fieldOfView, targetFov, ref _fovVelocity, fovSmoothTime);

            // 5. Focus Tracking (drone camera rotates smoothly to follow athlete chest)
            Vector3 focusPoint = _athleteTransform.position + Vector3.up * 1.35f; // Look at chest level
            Quaternion lookRot = Quaternion.LookRotation(focusPoint - _mainCamera.transform.position);
            _mainCamera.transform.rotation = Quaternion.Slerp(_mainCamera.transform.rotation, lookRot, dt * 10f);
        }

        /// <summary>
        /// Triggers CineDrone mode on and off.
        /// </summary>
        public void ToggleDroneMode(bool active)
        {
            if (active == isDroneActive) return;
            isDroneActive = active;

            if (_mainCamera == null) return;

            if (active)
            {
                // Save camera state before drone takeover so we can restore smoothly
                _preDroneCamPos = _mainCamera.transform.position;
                _preDroneCamRot = _mainCamera.transform.rotation;
                _dronePosition = _mainCamera.transform.position;
            }
            else
            {
                // Restore base field of view
                _mainCamera.fieldOfView = _baseFov;
            }
        }

        /// <summary>
        /// Unit-test helper to check that the drone camera is tracking within bounds.
        /// </summary>
        public float GetCameraFovForTest()
        {
            return _mainCamera != null ? _mainCamera.fieldOfView : 0f;
        }
    }
}
