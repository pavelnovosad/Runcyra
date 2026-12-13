using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA TV-Broadcast Augmented Reality & Leaderboard Graphics Renderer.
    /// Projects AR lanes readouts, virtual WR lines on the track, TV scoreboard HUD overlays,
    /// and manages a Picture-in-Picture Slit-Scan Photo-Finish camera.
    /// </summary>
    public class BroadcastOverlayRenderer : MonoBehaviour
    {
        public static BroadcastOverlayRenderer Instance { get; private set; }

        [Header("Broadcast Customization")]
        public string channelLogo = "CYRA SPORTS TV";
        public bool paris2024Style = true;

        [Header("AR Virtual Projections")]
        public Color worldRecordLineColor = new Color(1f, 0.15f, 0.15f, 0.75f); // Red WR line
        public Color playerBestLineColor = new Color(0.15f, 0.65f, 1f, 0.65f);    // Blue PB line

        [Header("Photo-Finish Slit-Scan")]
        public RenderTexture photoFinishTexture;
        public UnityEngine.Camera slitScanCamera;
        [Range(0, 1)] public float pipWindowOpacity = 0.9f;

        private float _worldRecordDistance;
        private float _worldRecordSpeed = 10.43f; // ~9.58s for 100m equivalent
        private float _raceTimer;
        private bool _raceActive;

        private float _windSpeed = 1.8f; // tailwind in m/s
        private bool _windDirectionTail = true;

        private List<string> _leaderboardEntries = new List<string>();

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        private void Start()
        {
            SetupSlitScanCamera();
        }

        private void SetupSlitScanCamera()
        {
            if (slitScanCamera == null)
            {
                var camGo = new GameObject("TV_SlitScan_Camera");
                camGo.transform.SetParent(transform, false);
                // Position precisely at the finish line (e.g. z = 100m depending on track geometry)
                camGo.transform.position = new Vector3(0f, 1.2f, 100f);
                camGo.transform.rotation = Quaternion.Euler(0f, -90f, 0f); // Looking straight across lanes

                slitScanCamera = camGo.AddComponent<UnityEngine.Camera>();
                slitScanCamera.fieldOfView = 22f;
                slitScanCamera.orthographic = true;
                slitScanCamera.orthographicSize = 4.8f;
                slitScanCamera.aspect = 0.05f; // extremely narrow slit-scan aspect ratio
                slitScanCamera.enabled = false;
            }

            if (photoFinishTexture == null)
            {
                // High-frequency slit-scan render target
                photoFinishTexture = new RenderTexture(512, 512, 16);
                photoFinishTexture.name = "TV_PhotoFinish_RenderTexture";
                slitScanCamera.targetTexture = photoFinishTexture;
            }
        }

        public void StartBroadcastRace(float wrSpeed, float windVal)
        {
            _worldRecordSpeed = wrSpeed;
            _windSpeed = Mathf.Abs(windVal);
            _windDirectionTail = windVal >= 0f;
            _worldRecordDistance = 0f;
            _raceTimer = 0f;
            _raceActive = true;
            
            if (slitScanCamera) slitScanCamera.enabled = false;
        }

        public void EndBroadcastRace()
        {
            _raceActive = false;
            if (slitScanCamera) slitScanCamera.enabled = false;
        }

        private void Update()
        {
            if (!_raceActive) return;

            float dt = Time.deltaTime;
            _raceTimer += dt;

            // 1. Advance the AR World Record line position
            _worldRecordDistance += _worldRecordSpeed * dt;

            // 2. Manage photo-finish camera activation near finish line
            if (UnityEngine.Camera.main != null)
            {
                // If player is within 5 meters of the finish line (z = 100m), activate PIP Slit-Scan
                float playerZ = GetPlayerZDistance();
                if (playerZ > 95f && playerZ < 105f)
                {
                    if (slitScanCamera && !slitScanCamera.enabled)
                    {
                        slitScanCamera.enabled = true;
                    }
                }
                else
                {
                    if (slitScanCamera && slitScanCamera.enabled)
                    {
                        slitScanCamera.enabled = false;
                    }
                }
            }
        }

        private float GetPlayerZDistance()
        {
            if (StadiumRaceController.Instance != null && StadiumRaceController.Instance.runnerRoot != null)
            {
                return StadiumRaceController.Instance.runnerRoot.position.z;
            }
            return 0f;
        }

        // Draw virtual AR helper lines on track surface during rendering phase (Post-render / Gizmos)
        private void OnRenderObject()
        {
            if (!_raceActive) return;

            // Project World Record (Red) and Personal Best (Blue) lines dynamically
            GL.PushMatrix();
            flashMaterialSetup();

            // Render WR Line
            float wrZ = _worldRecordDistance;
            DrawARTrackLine(wrZ, worldRecordLineColor);

            // Render Player position projection line
            float playerZ = GetPlayerZDistance();
            DrawARTrackLine(playerZ, playerBestLineColor * 0.7f);

            GL.PopMatrix();
        }

        private static Material _glMat;
        private static void flashMaterialSetup()
        {
            if (_glMat == null)
            {
                Shader sh = Shader.Find("Hidden/Internal-Colored");
                _glMat = new Material(sh);
            }
            _glMat.SetPass(0);
        }

        private void DrawARTrackLine(float zCoord, Color color)
        {
            // IAAF standard 8-lane track lateral dimensions (-4.88m to 4.88m)
            GL.Begin(GL.LINES);
            GL.Color(color);
            // Draw horizontal projected bar across lanes
            GL.Vertex3(-4.9f, 0.015f, zCoord);
            GL.Vertex3(4.9f, 0.015f, zCoord);
            GL.End();
        }

        private void OnGUI()
        {
            if (!_raceActive) return;

            // TV Broadcast style overlays
            DrawTvScoreboardLeaderboard();
            DrawWindAndTvIndicator();

            // If photo-finish camera is active, render Picture-in-Picture window
            if (slitScanCamera && slitScanCamera.enabled && photoFinishTexture != null)
            {
                DrawPhotoFinishPiP();
            }
        }

        private void DrawTvScoreboardLeaderboard()
        {
            // Paris 2024 / Olympics stylized dark overlay banner
            Rect overlayRect = paris2024Style 
                ? new Rect(30, 30, 280, 180) 
                : new Rect(20, 20, 260, 160);

            Texture2D bg = new Texture2D(1, 1);
            bg.SetPixel(0, 0, new Color(0.04f, 0.06f, 0.12f, 0.85f * pipWindowOpacity));
            bg.Apply();

            GUIStyle style = new GUIStyle();
            style.normal.background = bg;

            GUI.Box(overlayRect, GUIContent.none, style);

            // Scoreboard content
            GUIStyle textStyle = new GUIStyle();
            textStyle.normal.textColor = Color.white;
            textStyle.fontStyle = FontStyle.Bold;
            textStyle.fontSize = 13;

            GUI.Label(new Rect(45, 40, 240, 25), channelLogo.ToUpper(), textStyle);

            GUIStyle laneStyle = new GUIStyle();
            laneStyle.normal.textColor = new Color(0.9f, 0.9f, 0.95f);
            laneStyle.fontSize = 11;

            // Draw real-time split leaderboard
            GUI.Label(new Rect(45, 75, 240, 20), "1. Runner 4 (YOU)  -  " + _raceTimer.ToString("F2") + "s", laneStyle);
            GUI.Label(new Rect(45, 95, 240, 20), "2. Rival 5 (GER)    +  0.12s", laneStyle);
            GUI.Label(new Rect(45, 115, 240, 20), "3. Rival 3 (USA)    +  0.24s", laneStyle);
            GUI.Label(new Rect(45, 135, 240, 20), "4. Rival 6 (JAM)    +  0.31s", laneStyle);
        }

        private void DrawWindAndTvIndicator()
        {
            // Draw Dynamic Wind Indicator in the top-right corner
            Rect windRect = new Rect(Screen.width - 240, 30, 210, 60);

            Texture2D bg = new Texture2D(1, 1);
            bg.SetPixel(0, 0, new Color(0.05f, 0.05f, 0.08f, 0.78f));
            bg.Apply();

            GUIStyle style = new GUIStyle();
            style.normal.background = bg;
            GUI.Box(windRect, GUIContent.none, style);

            GUIStyle windTextStyle = new GUIStyle();
            windTextStyle.normal.textColor = Color.white;
            windTextStyle.fontSize = 11;
            windTextStyle.fontStyle = FontStyle.Bold;

            string windText = "WIND: " + (_windDirectionTail ? "+" : "-") + _windSpeed.ToString("F1") + " m/s";
            GUI.Label(new Rect(Screen.width - 225, 40, 180, 20), windText, windTextStyle);

            GUIStyle liveIndicatorStyle = new GUIStyle();
            liveIndicatorStyle.normal.textColor = new Color(1f, 0.15f, 0.15f); // Red LIVE tag
            liveIndicatorStyle.fontStyle = FontStyle.Bold;
            liveIndicatorStyle.fontSize = 10;
            GUI.Label(new Rect(Screen.width - 225, 62, 180, 20), "● DIRECT LIVE BROADCAST", liveIndicatorStyle);
        }

        private void DrawPhotoFinishPiP()
        {
            // Lower-right Picture-in-Picture window for photo-finish
            Rect pipRect = new Rect(Screen.width - 320, Screen.height - 200, 290, 170);

            Texture2D bg = new Texture2D(1, 1);
            bg.SetPixel(0, 0, new Color(0f, 0f, 0f, 0.95f));
            bg.Apply();

            GUIStyle style = new GUIStyle();
            style.normal.background = bg;
            GUI.Box(pipRect, GUIContent.none, style);

            // Draw high-speed camera texture inside the PiP box
            GUI.DrawTexture(new Rect(Screen.width - 310, Screen.height - 190, 270, 130), photoFinishTexture);

            GUIStyle titleStyle = new GUIStyle();
            titleStyle.normal.textColor = new Color(1f, 0.82f, 0f); // gold photo finish title
            titleStyle.fontStyle = FontStyle.Bold;
            titleStyle.fontSize = 10;
            GUI.Label(new Rect(Screen.width - 310, Screen.height - 52, 270, 20), "PICTURE-IN-PICTURE PHOTO-FINISH REPLAY", titleStyle);
        }
    }
}
