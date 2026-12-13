using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Championship Broadcast Director AI (Virtual OB Van).
    /// Tracks race critical drama (leaders, overtakes, speed bursts) and dynamically
    /// operates virtual cameras (Helicam, Dolly Rail Cam, Steadycam Focus) while
    /// calculating precise real-time Bokeh Depth-of-Field focus distances.
    /// </summary>
    public class BroadcastDirectorAI : MonoBehaviour
    {
        public static BroadcastDirectorAI Instance { get; private set; }

        public enum CamMode { Helicam, DollyRail, SteadycamFocus, FaceZoomCut }

        [Header("Director Tuning")]
        public CamMode activeCameraMode = CamMode.DollyRail;
        public float cameraCutCooldown = 2.5f;

        [Header("Bokeh Focus Target")]
        public Transform focusTarget;

        private float _cutTimer;
        private UnityEngine.Camera _mainCam;

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            _mainCam = UnityEngine.Camera.main;
        }

        private void Start()
        {
            if (focusTarget == null)
            {
                // Fallback to tracking player runner
                var apa = Object.FindAnyObjectByType<RunCyra.Athlete.AthleteProceduralAnimation>();
                if (apa != null) focusTarget = apa.head ? apa.head : apa.transform;
            }
        }

        private void Update()
        {
            float dt = Time.deltaTime;
            _cutTimer += dt;

            // 1. Autonomously evaluate camera cut opportunities based on race timing
            if (StadiumRaceController.Instance != null && _cutTimer >= cameraCutCooldown)
            {
                EvaluateCameraCutDecision();
            }

            // 2. Perform smooth camera animations based on the active mode
            AnimateDirectorCamera(dt);

            // 3. Compute real-time Bokeh Depth-of-Field focus distance
            if (_mainCam != null && focusTarget != null)
            {
                float focusDistance = Vector3.Distance(_mainCam.transform.position, focusTarget.position);
                Shader.SetGlobalFloat("_TV_FocusDistance", focusDistance);
            }
        }

        private void EvaluateCameraCutDecision()
        {
            float playerZ = GetPlayerZ();
            _cutTimer = 0f;

            if (playerZ < 2f)
            {
                // Starting blocks: Extreme close-up of runner's intense gaze and breathing
                activeCameraMode = CamMode.FaceZoomCut;
            }
            else if (playerZ >= 2f && playerZ < 15f)
            {
                // Start launch phase: Helicam panoramic view for epic stadium scale
                activeCameraMode = CamMode.Helicam;
            }
            else if (playerZ > 96f)
            {
                // Crossing the finish line: Front-quarter zoom on face gasping/sweating
                activeCameraMode = CamMode.FaceZoomCut;
            }
            else if (playerZ > 82f && playerZ <= 96f)
            {
                // Finish approach: Front Steadycam focus on runners' emotional strain
                activeCameraMode = CamMode.SteadycamFocus;
            }
            else
            {
                // Mid-race: High-velocity lateral Dolly Rail tracking
                activeCameraMode = CamMode.DollyRail;
            }
        }

        private float GetPlayerZ()
        {
            if (StadiumRaceController.Instance != null && StadiumRaceController.Instance.runnerRoot != null)
            {
                return StadiumRaceController.Instance.runnerRoot.position.z;
            }
            return 0f;
        }

        private void AnimateDirectorCamera(float dt)
        {
            if (_mainCam == null || focusTarget == null) return;

            Vector3 targetCamPos = _mainCam.transform.position;
            Quaternion targetCamRot = _mainCam.transform.rotation;

            switch (activeCameraMode)
            {
                case CamMode.Helicam:
                    // High panoramic bird-eye rotation
                    targetCamPos = new Vector3(35f, 40f, GetPlayerZ() + 15f);
                    targetCamRot = Quaternion.Euler(45f, -135f, 0f);
                    break;

                case CamMode.DollyRail:
                    // Parallel lateral movement on a rail Dolly Cam
                    targetCamPos = new Vector3(-12f, 1.8f, GetPlayerZ() - 2.5f);
                    targetCamRot = Quaternion.Euler(5f, 75f, 0f);
                    break;

                case CamMode.SteadycamFocus:
                    // Low steadycam tracking runner from the front
                    targetCamPos = new Vector3(0.5f, 1.1f, GetPlayerZ() + 10f);
                    targetCamRot = Quaternion.Euler(-2f, 180f, 0f);
                    break;

                case CamMode.FaceZoomCut:
                    // Zoom extremely close to the runner's face from a front-quarter angle
                    targetCamPos = focusTarget.position + focusTarget.forward * 0.95f + focusTarget.up * 0.08f + focusTarget.right * 0.12f;
                    targetCamRot = Quaternion.LookRotation(-focusTarget.forward - focusTarget.right * 0.1f);
                    break;
            }

            // Smoothly interpolate camera transforms to avoid jarring jumps (faster cuts and locks)
            float lerpSpeed = activeCameraMode == CamMode.FaceZoomCut ? 15f : 6.5f;
            _mainCam.transform.position = Vector3.Lerp(_mainCam.transform.position, targetCamPos, dt * lerpSpeed);
            _mainCam.transform.rotation = Quaternion.Slerp(_mainCam.transform.rotation, targetCamRot, dt * lerpSpeed);
        }
    }
}
