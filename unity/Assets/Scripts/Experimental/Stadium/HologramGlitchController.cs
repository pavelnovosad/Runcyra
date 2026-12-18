using System;
using UnityEngine;

namespace FuturisticStadium.Gameplay
{
    /// <summary>
    /// Animates holographic glitch disruptions, scanline roll, audio reactivity,
    /// and AR broadcast telemetry overlays for the central suspended 3D Jumbotron
    /// (SPEC-HOLO-AR-M2-003).
    /// </summary>
    public class HologramGlitchController : MonoBehaviour
    {
        public enum HologramState
        {
            Stable,
            Glitching,
            TelemetryTransition,
            AlertMode
        }

        [Serializable]
        public struct AthleteTelemetryData
        {
            public string athleteName;
            public string countryCode;
            public float velocityMps;
            public int cadenceSpm;
            public int heartRateBpm;
            public float splitDeltaSeconds;
            public float windSpeedMps;
        }

        [Header("Target Hologram Material")]
        public Material hologramMaterial;
        public Renderer[] hologramRenderers;

        [Header("Glitch Timing & Probability")]
        [Tooltip("Minimum idle time between spontaneous glitches (seconds)")]
        public float minGlitchInterval = 2.0f;

        [Tooltip("Maximum idle time between spontaneous glitches (seconds)")]
        public float maxGlitchInterval = 8.0f;

        [Tooltip("Duration of glitch disruption envelope (seconds)")]
        public float glitchDuration = 0.15f;

        [Tooltip("Maximum vertex displacement during peak glitch")]
        [Range(0.0f, 0.5f)]
        public float peakDisplacement = 0.12f;

        [Tooltip("Chromatic aberration RGB split during glitch")]
        [Range(0.0f, 0.05f)]
        public float peakChromaticAberration = 0.015f;

        [Header("Scanline Modulation")]
        public float baseScanlineDensity = 150.0f;
        public float baseScanlineSpeed = 4.0f;

        [Header("Audio Reactivity")]
        public bool enableAudioReactivity = true;
        public float audioReactiveScale = 1.0f;
        public AudioSource stadiumAudioSource;

        [Header("Telemetry Overlay Data Profiles")]
        public AthleteTelemetryData[] telemetryProfiles = new AthleteTelemetryData[]
        {
            new AthleteTelemetryData { athleteName = "NOAH LYLES", countryCode = "USA", velocityMps = 11.85f, cadenceSpm = 278, heartRateBpm = 186, splitDeltaSeconds = -0.04f, windSpeedMps = +0.8f },
            new AthleteTelemetryData { athleteName = "KISHANE THOMPSON", countryCode = "JAM", velocityMps = 11.82f, cadenceSpm = 272, heartRateBpm = 184, splitDeltaSeconds = -0.02f, windSpeedMps = +0.8f },
            new AthleteTelemetryData { athleteName = "WAYDE VAN NIEKERK", countryCode = "RSA", velocityMps = 9.35f, cadenceSpm = 245, heartRateBpm = 192, splitDeltaSeconds = -0.12f, windSpeedMps = +0.2f },
            new AthleteTelemetryData { athleteName = "FEMKE BOL", countryCode = "NED", velocityMps = 8.85f, cadenceSpm = 238, heartRateBpm = 188, splitDeltaSeconds = -0.08f, windSpeedMps = -0.3f }
        };

        public float telemetryCycleInterval = 6.0f;

        // Runtime State
        private HologramState _currentState = HologramState.Stable;
        private float _glitchTimer = 0.0f;
        private float _nextGlitchTime = 3.0f;
        private float _glitchElapsed = 0.0f;
        private float _telemetryTimer = 0.0f;
        private int _currentTelemetryIndex = 0;
        private float _currentBeatPulse = 0.0f;

        private float[] _audioSpectrum = new float[64];
        private MaterialPropertyBlock _propBlock;

        // Shader Property IDs
        private static readonly int GlitchIntensity = Shader.PropertyToID("_GlitchIntensity");
        private static readonly int ChromaticAberration = Shader.PropertyToID("_ChromaticAberration");
        private static readonly int ScanlineDensity = Shader.PropertyToID("_ScanlineDensity");
        private static readonly int ScanlineSpeed = Shader.PropertyToID("_ScanlineSpeed");
        private static readonly int AudioBeatPulse = Shader.PropertyToID("_AudioBeatPulse");
        private static readonly int AudioReactiveScale = Shader.PropertyToID("_AudioReactiveScale");

        public HologramState CurrentState => _currentState;
        public AthleteTelemetryData ActiveTelemetry => (telemetryProfiles != null && telemetryProfiles.Length > 0)
            ? telemetryProfiles[_currentTelemetryIndex]
            : default;

        private void Awake()
        {
            _propBlock = new MaterialPropertyBlock();
        }

        private void Start()
        {
            ResetGlitchTimer();
            ApplyInitialUniforms();
        }

        private void Update()
        {
            float dt = Time.deltaTime;
            UpdateGlitchStateMachine(dt);
            UpdateAudioReactivity(dt);
            UpdateTelemetryCycle(dt);
            ApplyMaterialProperties();
        }

        public void ApplyInitialUniforms()
        {
            if (hologramMaterial != null)
            {
                hologramMaterial.SetFloat(GlitchIntensity, 0.0f);
                hologramMaterial.SetFloat(ChromaticAberration, 0.0f);
                hologramMaterial.SetFloat(ScanlineDensity, baseScanlineDensity);
                hologramMaterial.SetFloat(ScanlineSpeed, baseScanlineSpeed);
                hologramMaterial.SetFloat(AudioReactiveScale, audioReactiveScale);
                hologramMaterial.SetFloat(AudioBeatPulse, 0.0f);
            }
        }

        public void UpdateGlitchStateMachine(float dt)
        {
            switch (_currentState)
            {
                case HologramState.Stable:
                    _glitchTimer += dt;
                    if (_glitchTimer >= _nextGlitchTime)
                    {
                        TriggerGlitch();
                    }
                    break;

                case HologramState.Glitching:
                case HologramState.TelemetryTransition:
                    _glitchElapsed += dt;
                    float progress = _glitchElapsed / glitchDuration;

                    if (progress >= 1.0f)
                    {
                        _currentState = HologramState.Stable;
                        ResetGlitchTimer();
                    }
                    break;

                case HologramState.AlertMode:
                    // Continuous oscillation during emergency alert
                    break;
            }
        }

        public void TriggerGlitch()
        {
            _currentState = HologramState.Glitching;
            _glitchElapsed = 0.0f;
        }

        public void UpdateAudioReactivity(float dt)
        {
            if (!enableAudioReactivity)
            {
                _currentBeatPulse = Mathf.MoveTowards(_currentBeatPulse, 0.0f, dt * 5.0f);
                return;
            }

            if (stadiumAudioSource != null && stadiumAudioSource.isPlaying)
            {
                stadiumAudioSource.GetSpectrumData(_audioSpectrum, 0, FFTWindow.BlackmanHarris);
                // Sample bass band (0 - 4 bins: ~0 - 150 Hz)
                float bassEnergy = 0.0f;
                for (int i = 0; i < 4; i++) bassEnergy += _audioSpectrum[i];
                _currentBeatPulse = Mathf.Clamp01(bassEnergy * 15.0f);
            }
            else
            {
                // Procedural synthetic heartbeat / bass pulse
                float synthBeat = Mathf.Pow(Mathf.Sin(Time.time * 2.5f * Mathf.PI), 8.0f);
                _currentBeatPulse = synthBeat * 0.75f;
            }
        }

        public void UpdateTelemetryCycle(float dt)
        {
            if (telemetryProfiles == null || telemetryProfiles.Length <= 1) return;

            _telemetryTimer += dt;
            if (_telemetryTimer >= telemetryCycleInterval)
            {
                _telemetryTimer = 0.0f;
                _currentTelemetryIndex = (_currentTelemetryIndex + 1) % telemetryProfiles.Length;
                _currentState = HologramState.TelemetryTransition;
                _glitchElapsed = 0.0f;
            }
        }

        public void ApplyMaterialProperties()
        {
            if (_propBlock == null)
            {
                _propBlock = new MaterialPropertyBlock();
            }

            float currentGlitch = 0.0f;
            float currentChroma = 0.0f;

            if (_currentState == HologramState.Glitching || _currentState == HologramState.TelemetryTransition)
            {
                float t = _glitchElapsed / glitchDuration;
                float envelope = Mathf.Sin(t * Mathf.PI);
                currentGlitch = envelope * peakDisplacement;
                currentChroma = envelope * peakChromaticAberration;
            }
            else if (_currentState == HologramState.AlertMode)
            {
                currentGlitch = Mathf.PingPong(Time.time * 10.0f, peakDisplacement * 0.8f);
                currentChroma = peakChromaticAberration * 0.75f;
            }

            if (hologramMaterial != null)
            {
                hologramMaterial.SetFloat(GlitchIntensity, currentGlitch);
                hologramMaterial.SetFloat(ChromaticAberration, currentChroma);
                hologramMaterial.SetFloat(AudioBeatPulse, _currentBeatPulse);
                hologramMaterial.SetFloat(AudioReactiveScale, audioReactiveScale);
            }

            if (hologramRenderers != null && hologramRenderers.Length > 0)
            {
                for (int i = 0; i < hologramRenderers.Length; i++)
                {
                    if (hologramRenderers[i] == null) continue;
                    hologramRenderers[i].GetPropertyBlock(_propBlock);
                    _propBlock.SetFloat(GlitchIntensity, currentGlitch);
                    _propBlock.SetFloat(ChromaticAberration, currentChroma);
                    _propBlock.SetFloat(AudioBeatPulse, _currentBeatPulse);
                    hologramRenderers[i].SetPropertyBlock(_propBlock);
                }
            }
        }

        public void ResetGlitchTimer()
        {
            _glitchTimer = 0.0f;
            _nextGlitchTime = UnityEngine.Random.Range(minGlitchInterval, maxGlitchInterval);
        }

        public void SetAlertMode(bool active)
        {
            _currentState = active ? HologramState.AlertMode : HologramState.Stable;
            if (!active) ResetGlitchTimer();
        }
    }
}

namespace RunCyra.Stadium
{
    public class HologramGlitchController : FuturisticStadium.Gameplay.HologramGlitchController
    {
    }
}
