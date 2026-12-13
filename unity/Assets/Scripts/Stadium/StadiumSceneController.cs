using System;
using UnityEngine;

/// <summary>
/// Master controller for the ultra-futuristic World Athletics certified stadium scene.
/// Drives runner mechanics, WaveLight 2.0 laser pacing lines, holographic AR telemetry,
/// and cinematic photorealistic rendering settings.
/// </summary>
public class StadiumSceneController : MonoBehaviour
    {
        [Serializable]
        public class RaceStartConfig
        {
            public string athleteName = "Cyra Alpha";
            public string eventName = "100m Sprint Final";
            public string strategy = "Aggressive Front Runner";
            public float countdownSeconds = 3f;
            public float targetPaceMetersPerSec = 10.2f;
            public string stadiumLightingMode = "GoldenHour"; // GoldenHour, Daylight, CyberNight
        }

        [Header("Athlete & Runner Rig")]
        public Animator runnerAnimator;
        public Transform runnerRoot;
        public float sprintSpeed = 10.2f;

        [Header("Futuristic Track & WaveLight 2.0 Laser System")]
        public Material trackMaterial;
        public float laserBeamWidth = 3.5f;
        public float cometTailLength = 12.0f;
        [ColorUsage(true, true)]
        public Color solarpunkCyanLaser = new Color(0.0f, 0.94f, 1.0f, 1.0f);
        [ColorUsage(true, true)]
        public Color worldRecordGoldLaser = new Color(1.0f, 0.82f, 0.12f, 1.0f);

        [Header("Holographic 3D AR Jumbotron & Broadcast HUD")]
        public Material holographicJumbotronMaterial;
        public Material holographicHudMaterial;
        public float jumbotronScanlineSpeed = 4.5f;

        private FlutterUnityBridge _bridge;
        private bool _running;
        private float _elapsed;
        private float _currentPacerPositionS;

        // Shader Property IDs for zero-garbage performance
        private static readonly int PacerPositionS = Shader.PropertyToID("_PacerPositionS");
        private static readonly int PacerBeamWidth = Shader.PropertyToID("_PacerBeamWidth");
        private static readonly int CometTailLength = Shader.PropertyToID("_CometTailLength");
        private static readonly int GlowColor = Shader.PropertyToID("_GlowColor");
        private static readonly int GlitchIntensity = Shader.PropertyToID("_GlitchIntensity");

        private void Awake()
        {
            _bridge = FindAnyObjectByType<FlutterUnityBridge>();
            InitializeFuturisticMaterials();
        }

        private void Start()
        {
            ConfigurePhotorealism("GoldenHour");
            SendState("stadium_ready");
        }

        private void InitializeFuturisticMaterials()
        {
            if (trackMaterial != null)
            {
                trackMaterial.SetFloat(PacerBeamWidth, laserBeamWidth);
                trackMaterial.SetFloat(CometTailLength, cometTailLength);
                trackMaterial.SetColor(GlowColor, solarpunkCyanLaser);
                trackMaterial.SetFloat(PacerPositionS, 0.0f);
            }

            if (holographicJumbotronMaterial != null)
            {
                holographicJumbotronMaterial.SetFloat(GlitchIntensity, 0.0f);
            }
        }

        public void ConfigurePhotorealism(string mode)
        {
            var renderer = PhotorealisticRenderer.Instance;
            if (renderer != null)
            {
                renderer.qualityPreset = 2; // High AAA photorealism
                renderer.bloomThreshold = 1.15f;
                if (mode == "GoldenHour")
                {
                    renderer.SetTimeOfDay(17.5f); // 5:30 PM golden hour
                    renderer.bloomIntensity = 0.45f;
                    renderer.postExposure = 0.10f;
                    Shader.SetGlobalFloat("_MainLightLux", 85_000f);
                    Shader.SetGlobalFloat("_AmbientLux", 18_000f);
                    Shader.SetGlobalFloat("_TimeOfDayAlpha", 0.5f);
                }
                else if (mode == "CyberNight")
                {
                    renderer.SetTimeOfDay(21.0f); // 9:00 PM illuminated night
                    renderer.bloomIntensity = 0.65f;
                    renderer.postExposure = 0.20f;
                    Shader.SetGlobalFloat("_MainLightLux", 2_500f);
                    Shader.SetGlobalFloat("_AmbientLux", 800f);
                    Shader.SetGlobalFloat("_TimeOfDayAlpha", 1.0f);
                }
                else
                {
                    renderer.SetTimeOfDay(12.0f); // Noon daylight
                    renderer.bloomIntensity = 0.45f;
                    renderer.postExposure = 0.05f;
                    Shader.SetGlobalFloat("_MainLightLux", 100_000f);
                    Shader.SetGlobalFloat("_AmbientLux", 25_000f);
                    Shader.SetGlobalFloat("_TimeOfDayAlpha", 0.0f);
                }
            }
            else
            {
                if (mode == "GoldenHour")
                {
                    Shader.SetGlobalFloat("_MainLightLux", 85_000f);
                    Shader.SetGlobalFloat("_AmbientLux", 18_000f);
                    Shader.SetGlobalFloat("_TimeOfDayAlpha", 0.5f);
                }
                else if (mode == "CyberNight")
                {
                    Shader.SetGlobalFloat("_MainLightLux", 2_500f);
                    Shader.SetGlobalFloat("_AmbientLux", 800f);
                    Shader.SetGlobalFloat("_TimeOfDayAlpha", 1.0f);
                }
                else
                {
                    Shader.SetGlobalFloat("_MainLightLux", 100_000f);
                    Shader.SetGlobalFloat("_AmbientLux", 25_000f);
                    Shader.SetGlobalFloat("_TimeOfDayAlpha", 0.0f);
                }
            }
        }

        public void StartRace(string jsonConfig)
        {
            _running = true;
            _elapsed = 0f;
            _currentPacerPositionS = 0f;

            if (trackMaterial != null)
            {
                trackMaterial.SetColor(GlowColor, worldRecordGoldLaser);
            }

            MobilePerformanceGovernor.SetHighActivityMode(true);
            SendState("race_started");
        }

        private void Update()
        {
            if (!_running || runnerRoot == null)
            {
                return;
            }

            _elapsed += Time.deltaTime;

            // Move runner along track
            runnerRoot.position += Vector3.forward * (sprintSpeed * Time.deltaTime);

            // Synchronize WaveLight 2.0 Laser Pacer
            _currentPacerPositionS = (_currentPacerPositionS + sprintSpeed * Time.deltaTime) % 400.0f;
            if (trackMaterial != null)
            {
                trackMaterial.SetFloat(PacerPositionS, _currentPacerPositionS);
            }

            // Dynamic holographic glitch pulse near finish line
            if (_elapsed > 8.5f && _elapsed < 9.5f && holographicJumbotronMaterial != null)
            {
                float glitch = Mathf.Sin((_elapsed - 8.5f) * Mathf.PI * 4f) * 0.08f;
                holographicJumbotronMaterial.SetFloat(GlitchIntensity, Mathf.Max(0f, glitch));
            }

            // Race completion at 100m mark (~9.8s at elite sprint speed)
            if (_elapsed >= 10.5f)
            {
                _running = false;
                if (holographicJumbotronMaterial != null)
                {
                    holographicJumbotronMaterial.SetFloat(GlitchIntensity, 0.0f);
                }
                MobilePerformanceGovernor.SetHighActivityMode(false);
                SendState("race_finished");
            }
        }

        private void SendState(string type)
        {
            if (_bridge != null)
            {
                _bridge.SendToFlutterRaw($"{{\"type\":\"{type}\"}}");
            }
        }
    }

