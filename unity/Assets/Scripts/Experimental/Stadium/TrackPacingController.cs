using System;
using UnityEngine;

namespace FuturisticStadium.Gameplay
{
    /// <summary>
    /// Real-time WaveLight 2.0 Laser Pacer and Live Timing Controller for track athletes.
    /// Feeds dynamic pacing velocity, lap distance, split checkpoints, and alert modes
    /// into the LuminescentTrackLine URP HLSL shader materials (SPEC-HOLO-AR-M2-003).
    /// </summary>
    public class TrackPacingController : MonoBehaviour
    {
        public enum PacingMode
        {
            WorldRecordGhost,    // Cyan (488nm) 3.5m Gaussian light wave + 12m comet trail
            TargetSplitMarker,   // Emerald (520nm) discrete pacing bar
            RelayExchangeWindow, // Gold (589nm) solid 30m zone box
            FalseStartAlert,     // Crimson (638nm) rapid flashing pulse
            VictoryLapWave       // Dynamic chromatic spectrum wave
        }

        [Header("Target Materials & Renderer")]
        [Tooltip("Material running Universal Render Pipeline/Custom/LuminescentTrackLine or RunCyra/LuminescentTrackLine")]
        public Material trackMaterial;
        public Renderer[] trackRenderers;

        [Header("Pacing Dynamics")]
        [Tooltip("Target runner pace in meters per second (e.g. 10.438 m/s for 100m WR, 9.296 m/s for 400m WR)")]
        [Range(0.1f, 15.0f)]
        public float targetSpeedMetersPerSec = 9.296f; // 400m World Record (43.03s)

        [Tooltip("Lap circumference in meters (World Athletics Standard 400.001m)")]
        public float lapDistanceMeters = 400.0f;

        [Header("Beam Dimensions & Optical Settings")]
        [Tooltip("Gaussian laser beam standard deviation width (meters)")]
        public float beamWidthMeters = 3.5f;

        [Tooltip("Comet tail particle decay trail length (meters)")]
        public float cometTailLengthMeters = 12.0f;

        [Tooltip("Base ambient track line intensity")]
        [Range(0.0f, 10.0f)]
        public float baseAmbientIntensity = 1.5f;

        [Header("Pacing Mode & HDR Color Presets")]
        public PacingMode currentMode = PacingMode.WorldRecordGhost;

        [ColorUsage(true, true)]
        public Color worldRecordCyan = new Color(0.0f, 0.941f, 1.0f, 1.0f); // #00F0FF

        [ColorUsage(true, true)]
        public Color targetSplitEmerald = new Color(0.0f, 1.0f, 0.533f, 1.0f); // #00FF88

        [ColorUsage(true, true)]
        public Color relayExchangeGold = new Color(1.0f, 0.843f, 0.0f, 1.0f); // #FFD700

        [ColorUsage(true, true)]
        public Color alertCrimson = new Color(1.0f, 0.102f, 0.102f, 1.0f); // #FF1A1A

        [Header("Split Time Flash Feedback")]
        public float splitFlashDecayRate = 4.0f;
        private float _currentSplitFlashIntensity = 0.0f;
        private readonly float[] _splitCheckpoints = new float[] { 100.0f, 200.0f, 300.0f, 400.0f };
        private int _lastCrossedCheckpoint = -1;

        // Current runtime track position
        private float _currentLapDistance = 0.0f;
        private MaterialPropertyBlock _propBlock;

        // Shader Property IDs
        private static readonly int PacerPositionS = Shader.PropertyToID("_PacerPositionS");
        private static readonly int PacerBeamWidth = Shader.PropertyToID("_PacerBeamWidth");
        private static readonly int CometTailLength = Shader.PropertyToID("_CometTailLength");
        private static readonly int GlowColor = Shader.PropertyToID("_GlowColor");
        private static readonly int BaseIntensity = Shader.PropertyToID("_BaseIntensity");
        private static readonly int SplitFlashIntensity = Shader.PropertyToID("_SplitFlashIntensity");
        private static readonly int SplitFlashColor = Shader.PropertyToID("_SplitFlashColor");
        private static readonly int TrackCircumference = Shader.PropertyToID("_TrackCircumference");

        public float CurrentLapDistance => _currentLapDistance;
        public float CurrentLapProgress => _currentLapDistance / lapDistanceMeters;

        private void Awake()
        {
            _propBlock = new MaterialPropertyBlock();
        }

        private void Start()
        {
            ApplyModePreset(currentMode);
            UpdateMaterialUniforms();
        }

        private void Update()
        {
            AdvancePacerPosition(Time.deltaTime);
            UpdateSplitFlash(Time.deltaTime);
            UpdateMaterialUniforms();
        }

        /// <summary>
        /// Advances the runner's continuous distance along the 400m oval.
        /// </summary>
        public void AdvancePacerPosition(float deltaTime)
        {
            float prevDist = _currentLapDistance;
            _currentLapDistance = (_currentLapDistance + targetSpeedMetersPerSec * deltaTime) % lapDistanceMeters;

            // Detect split checkpoint crossings
            for (int i = 0; i < _splitCheckpoints.Length; i++)
            {
                float cp = _splitCheckpoints[i];
                if ((prevDist < cp && _currentLapDistance >= cp) || (prevDist > 390f && _currentLapDistance < 10f && i == 3))
                {
                    if (_lastCrossedCheckpoint != i)
                    {
                        TriggerSplitFlash(i);
                        _lastCrossedCheckpoint = i;
                    }
                }
            }
        }

        /// <summary>
        /// Triggers split-time flash animation upon crossing 100m, 200m, 300m, or 400m finish line.
        /// </summary>
        public void TriggerSplitFlash(int checkpointIndex)
        {
            _currentSplitFlashIntensity = 3.5f;
        }

        private void UpdateSplitFlash(float deltaTime)
        {
            if (_currentSplitFlashIntensity > 0.0f)
            {
                _currentSplitFlashIntensity = Mathf.Max(0.0f, _currentSplitFlashIntensity - splitFlashDecayRate * deltaTime);
            }
        }

        /// <summary>
        /// Applies optical parameters and color palettes based on current operational pacing mode.
        /// </summary>
        public void ApplyModePreset(PacingMode mode)
        {
            currentMode = mode;
            switch (mode)
            {
                case PacingMode.WorldRecordGhost:
                    SetGlowColor(worldRecordCyan);
                    beamWidthMeters = 3.5f;
                    cometTailLengthMeters = 12.0f;
                    break;
                case PacingMode.TargetSplitMarker:
                    SetGlowColor(targetSplitEmerald);
                    beamWidthMeters = 1.22f;
                    cometTailLengthMeters = 2.0f;
                    break;
                case PacingMode.RelayExchangeWindow:
                    SetGlowColor(relayExchangeGold);
                    beamWidthMeters = 15.0f;
                    cometTailLengthMeters = 30.0f;
                    break;
                case PacingMode.FalseStartAlert:
                    SetGlowColor(alertCrimson);
                    beamWidthMeters = 50.0f;
                    cometTailLengthMeters = 0.0f;
                    break;
                case PacingMode.VictoryLapWave:
                    SetGlowColor(Color.HSVToRGB((Time.time * 0.2f) % 1.0f, 0.85f, 1.0f));
                    beamWidthMeters = 8.0f;
                    cometTailLengthMeters = 25.0f;
                    break;
            }
        }

        public void UpdateMaterialUniforms()
        {
            if (_propBlock == null)
            {
                _propBlock = new MaterialPropertyBlock();
            }

            Color activeColor = GetActiveColor();

            if (trackMaterial != null)
            {
                trackMaterial.SetFloat(PacerPositionS, _currentLapDistance);
                trackMaterial.SetFloat(PacerBeamWidth, beamWidthMeters);
                trackMaterial.SetFloat(CometTailLength, cometTailLengthMeters);
                trackMaterial.SetFloat(BaseIntensity, baseAmbientIntensity);
                trackMaterial.SetColor(GlowColor, activeColor);
                trackMaterial.SetFloat(SplitFlashIntensity, _currentSplitFlashIntensity);
                trackMaterial.SetColor(SplitFlashColor, relayExchangeGold);
                trackMaterial.SetFloat(TrackCircumference, lapDistanceMeters);
            }

            if (trackRenderers != null && trackRenderers.Length > 0)
            {
                for (int i = 0; i < trackRenderers.Length; i++)
                {
                    if (trackRenderers[i] == null) continue;
                    trackRenderers[i].GetPropertyBlock(_propBlock);
                    _propBlock.SetFloat(PacerPositionS, _currentLapDistance);
                    _propBlock.SetFloat(PacerBeamWidth, beamWidthMeters);
                    _propBlock.SetFloat(CometTailLength, cometTailLengthMeters);
                    _propBlock.SetFloat(BaseIntensity, baseAmbientIntensity);
                    _propBlock.SetColor(GlowColor, activeColor);
                    _propBlock.SetFloat(SplitFlashIntensity, _currentSplitFlashIntensity);
                    _propBlock.SetColor(SplitFlashColor, relayExchangeGold);
                    trackRenderers[i].SetPropertyBlock(_propBlock);
                }
            }
        }

        public Color GetActiveColor()
        {
            switch (currentMode)
            {
                case PacingMode.WorldRecordGhost: return worldRecordCyan;
                case PacingMode.TargetSplitMarker: return targetSplitEmerald;
                case PacingMode.RelayExchangeWindow: return relayExchangeGold;
                case PacingMode.FalseStartAlert: return alertCrimson;
                case PacingMode.VictoryLapWave: return Color.HSVToRGB((Time.time * 0.25f) % 1.0f, 0.9f, 1.0f);
                default: return worldRecordCyan;
            }
        }

        public void SetTargetPace(float speedMetersPerSec)
        {
            targetSpeedMetersPerSec = Mathf.Clamp(speedMetersPerSec, 0.1f, 15.0f);
        }

        public void SetPaceByTargetTime(float targetLapSeconds)
        {
            if (targetLapSeconds > 0.0f)
            {
                targetSpeedMetersPerSec = lapDistanceMeters / targetLapSeconds;
            }
        }

        public void SetGlowColor(Color color)
        {
            if (currentMode == PacingMode.WorldRecordGhost) worldRecordCyan = color;
            else if (currentMode == PacingMode.TargetSplitMarker) targetSplitEmerald = color;
        }

        public void ResetLap()
        {
            _currentLapDistance = 0.0f;
            _lastCrossedCheckpoint = -1;
            _currentSplitFlashIntensity = 0.0f;
        }
    }
}

namespace RunCyra.Stadium
{
    public class TrackPacingController : FuturisticStadium.Gameplay.TrackPacingController
    {
    }
}
