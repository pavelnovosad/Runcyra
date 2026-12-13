// AUTOMATICKY GENEROVÁNO z blender_athlete/export_catalog.py — needitovat ručně.
using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career.Runtime
{
    [Serializable]
    public sealed class WardrobeLoadoutPayload
    {
        public string presetId;
        public float skinToneOverride = -1f;
        public string[] itemIds;
    }

    [Serializable]
    public sealed class ExertionStatePayload
    {
        public float heartRateBpm = 68f;
        public float sweatIntensity = 0f;
        public string[] blendShapeKeys;
        public float[] blendShapeWeights;
    }

    [Serializable]
    public sealed class TrackWeatherStatePayload
    {
        public float wetness = 0f;
        public float temperatureCelsius = 21f;
        public float headwindMps = 0f;
        public float airDensityKgM3 = 1.225f;
        public int seasonIndex = 1;
    }

    [Serializable]
    public sealed class BroadcastReplayPayload
    {
        public string preset;
        public float slowMotionScale = 0.35f;
        public string cameraRig;
    }

    [Serializable]
    public sealed class JudgeSignalPayload
    {
        public string discipline;
        public bool isValidAttempt;
        public float measuredMarkMeters;
        public float windMetersPerSecond;
    }

    /// <summary>
    /// Přijímá příkazy z Flutter UnityBridge na GameObjectu "RunnerManager":
    /// UpdateWardrobeLoadout, PlayAthleteAnimation a UpdateExertionState.
    /// </summary>
    public sealed class RunnerWardrobeAndExertionController : MonoBehaviour
    {
        [Header("Core Rig & Renderers")]
        [SerializeField] private SkinnedMeshRenderer bodyRenderer;
        [SerializeField] private Animator animator;
        [SerializeField] private Renderer[] equipmentRenderers = Array.Empty<Renderer>();

        private readonly Dictionary<string, int> _blendShapeIndex = new Dictionary<string, int>(StringComparer.Ordinal);
        private MaterialPropertyBlock _skinProps;
        private float _targetHeartRateBpm = 68f;
        private float _targetSweatIntensity = 0f;

        private static readonly int SweatGlossId = Shader.PropertyToID("_SweatGloss");
        private static readonly int VascularBumpId = Shader.PropertyToID("_VascularTendonBump");
        private static readonly int RoughnessScaleId = Shader.PropertyToID("_RoughnessScale");

        private void Awake()
        {
            _skinProps = new MaterialPropertyBlock();
            if (bodyRenderer != null && bodyRenderer.sharedMesh != null)
            {
                var mesh = bodyRenderer.sharedMesh;
                for (int i = 0; i < mesh.blendShapeCount; i++)
                {
                    _blendShapeIndex[mesh.GetBlendShapeName(i)] = i;
                }
            }
        }

        private void Update()
        {
            if (bodyRenderer == null) return;
            if (_blendShapeIndex.TryGetValue("Breath_Heavy", out int breathIdx))
            {
                float cadenceHz = Mathf.Clamp((_targetHeartRateBpm - 50f) / 70f, 0.35f, 2.4f);
                float breathWeight = (0.5f + 0.5f * Mathf.Sin(Time.time * cadenceHz * Mathf.PI * 2f)) *
                                     Mathf.Clamp01((_targetHeartRateBpm - 65f) / 115f) * 100f;
                bodyRenderer.SetBlendShapeWeight(breathIdx, breathWeight);
            }
        }

        public void UpdateWardrobeLoadout(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<WardrobeLoadoutPayload>(jsonPayload);
            if (payload == null) return;

            var activeMeshes = new HashSet<string>(StringComparer.Ordinal);
            if (payload.itemIds != null)
            {
                foreach (var itemId in payload.itemIds)
                {
                    if (!string.IsNullOrEmpty(itemId)) activeMeshes.Add(itemId);
                }
            }

            foreach (var rend in equipmentRenderers)
            {
                if (rend == null) continue;
                bool visible = activeMeshes.Count == 0 || activeMeshes.Contains(rend.gameObject.name);
                rend.enabled = visible;
            }
        }

        public void PlayAthleteAnimation(string jsonOrClipName)
        {
            if (animator == null || string.IsNullOrEmpty(jsonOrClipName)) return;
            string clip = jsonOrClipName.Trim();
            if (clip.StartsWith("{"))
            {
                int idx = clip.IndexOf("\"clipName\"", StringComparison.Ordinal);
                if (idx >= 0)
                {
                    int q1 = clip.IndexOf('"', idx + 11);
                    int q2 = q1 >= 0 ? clip.IndexOf('"', q1 + 1) : -1;
                    if (q1 >= 0 && q2 > q1) clip = clip.Substring(q1 + 1, q2 - q1 - 1);
                }
            }
            if (!string.IsNullOrEmpty(clip)) animator.CrossFadeInFixedTime(clip, 0.12f);
        }

        public void UpdateExertionState(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<ExertionStatePayload>(jsonPayload);
            if (payload == null) return;

            _targetHeartRateBpm = Mathf.Clamp(payload.heartRateBpm, 45f, 220f);
            _targetSweatIntensity = Mathf.Clamp01(payload.sweatIntensity);

            if (bodyRenderer != null)
            {
                bodyRenderer.GetPropertyBlock(_skinProps);
                _skinProps.SetFloat(SweatGlossId, _targetSweatIntensity);
                _skinProps.SetFloat(VascularBumpId, Mathf.Clamp01((_targetHeartRateBpm - 95f) / 95f));
                _skinProps.SetFloat(RoughnessScaleId, Mathf.Lerp(1.0f, 0.58f, _targetSweatIntensity));
                bodyRenderer.SetPropertyBlock(_skinProps);

                if (payload.blendShapeKeys != null && payload.blendShapeWeights != null)
                {
                    int n = Mathf.Min(payload.blendShapeKeys.Length, payload.blendShapeWeights.Length);
                    for (int i = 0; i < n; i++)
                    {
                        if (_blendShapeIndex.TryGetValue(payload.blendShapeKeys[i], out int idx))
                        {
                            bodyRenderer.SetBlendShapeWeight(idx, Mathf.Clamp01(payload.blendShapeWeights[i]) * 100f);
                        }
                    }
                }
            }
        }
    }

    /// <summary>
    /// Přijímá příkazy na GameObjectu "WorldEnvironmentManager":
    /// SetLightingPreset a SetTrackAndWeatherState.
    /// </summary>
    public sealed class WorldEnvironmentDirector : MonoBehaviour
    {
        [SerializeField] private Light sunLight;
        [SerializeField] private Light[] stadiumFloodlights = Array.Empty<Light>();
        [SerializeField] private Renderer trackSurfaceRenderer;

        private MaterialPropertyBlock _trackProps;
        private static readonly int WetnessId = Shader.PropertyToID("_Wetness");
        private static readonly int PuddleSmoothnessId = Shader.PropertyToID("_Smoothness");

        private void Awake()
        {
            _trackProps = new MaterialPropertyBlock();
        }

        public void SetLightingPreset(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            bool isNight = jsonPayload.Contains("night");
            bool isGolden = jsonPayload.Contains("golden_hour");

            if (sunLight != null)
            {
                sunLight.enabled = !isNight;
                sunLight.intensity = isNight ? 0f : (isGolden ? 1.25f : 1.65f);
                sunLight.color = isGolden ? new Color(1f, 0.78f, 0.56f) : new Color(1f, 0.965f, 0.92f);
            }

            float floodIntensity = isNight ? 4.5f : (isGolden ? 2.4f : 0.8f);
            foreach (var lgt in stadiumFloodlights)
            {
                if (lgt != null) lgt.intensity = floodIntensity;
            }
        }

        public void SetTrackAndWeatherState(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<TrackWeatherStatePayload>(jsonPayload);
            if (payload == null) return;

            float wet = Mathf.Clamp01(payload.wetness);
            if (trackSurfaceRenderer != null)
            {
                trackSurfaceRenderer.GetPropertyBlock(_trackProps);
                _trackProps.SetFloat(WetnessId, wet);
                _trackProps.SetFloat(PuddleSmoothnessId, Mathf.Lerp(0.32f, 0.88f, wet));
                trackSurfaceRenderer.SetPropertyBlock(_trackProps);
            }

            Physics.gravity = new Vector3(0f, -9.81f, 0f);
            RenderSettings.fogDensity = Mathf.Lerp(0.00045f, 0.0022f, wet);
        }
    }

    /// <summary>
    /// Přijímá příkazy pro "CameraDirector.SetCameraAnchor" a "BroadcastDirector.TriggerBroadcastReplay".
    /// </summary>
    public sealed class StadiumBroadcastAndCameraDirector : MonoBehaviour
    {
        [SerializeField] private UnityEngine.Camera[] stadiumCameras = Array.Empty<UnityEngine.Camera>();

        public void SetCameraAnchor(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            foreach (var cam in stadiumCameras)
            {
                if (cam == null) continue;
                cam.enabled = jsonPayload.Contains(cam.name);
            }
        }

        public void TriggerBroadcastReplay(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<BroadcastReplayPayload>(jsonPayload);
            if (payload == null) return;

            Time.timeScale = Mathf.Clamp(payload.slowMotionScale, 0.1f, 1.0f);
            if (!string.IsNullOrEmpty(payload.cameraRig)) SetCameraAnchor(payload.cameraRig);
        }
    }

    /// <summary>
    /// Přijímá příkazy na GameObjectu "FieldEventDirector": SetJudgeSignal.
    /// </summary>
    public sealed class FieldEventOfficiatingDirector : MonoBehaviour
    {
        [SerializeField] private GameObject whiteVerdictFlag;
        [SerializeField] private GameObject redVerdictFlag;
        [SerializeField] private Animator rcRetrieverAnimator;

        public void SetJudgeSignal(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<JudgeSignalPayload>(jsonPayload);
            if (payload == null) return;

            if (whiteVerdictFlag != null) whiteVerdictFlag.SetActive(payload.isValidAttempt);
            if (redVerdictFlag != null) redVerdictFlag.SetActive(!payload.isValidAttempt);
            if (rcRetrieverAnimator != null && payload.isValidAttempt &&
                (payload.discipline == "javelin" || payload.discipline == "discus" || payload.discipline == "hammer" || payload.discipline == "shot_put"))
            {
                rcRetrieverAnimator.SetTrigger("DispatchRetriever");
            }
        }
    }

    [Serializable]
    public sealed class BiomechanicsAudioPayload
    {
        public float cadenceSpm = 195f;
        public float strideLengthMeters = 2.15f;
        public string surfaceType = "mondo_dry";
        public bool enableFootIk = true;
    }

    /// <summary>
    /// Přijímá příkazy na GameObjectu "AthleteBiomechanicsDirector": ConfigureBiomechanicsAndAudio.
    /// Řídí procedurální Foot-IK raycasting nohou k povrchu dráhy a krokovou akustiku.
    /// </summary>
    public sealed class AthleteFootIKAndAudioController : MonoBehaviour
    {
        [SerializeField] private Animator animator;
        [SerializeField] private AudioSource spikeFootstepAudio;
        [SerializeField] private LayerMask trackGroundMask = ~0;
        [SerializeField] private float footSoleOffset = 0.045f;

        private bool _footIkEnabled = true;
        private float _cadenceSpm = 195f;
        private float _strideLengthMeters = 2.15f;
        private string _surfaceType = "mondo_dry";

        public void ConfigureBiomechanicsAndAudio(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<BiomechanicsAudioPayload>(jsonPayload);
            if (payload == null) return;

            _footIkEnabled = payload.enableFootIk;
            _cadenceSpm = Mathf.Clamp(payload.cadenceSpm, 60f, 320f);
            _strideLengthMeters = Mathf.Clamp(payload.strideLengthMeters, 0.4f, 3.2f);
            _surfaceType = string.IsNullOrEmpty(payload.surfaceType) ? "mondo_dry" : payload.surfaceType;

            if (spikeFootstepAudio != null)
            {
                spikeFootstepAudio.pitch = Mathf.Lerp(0.88f, 1.24f, (_cadenceSpm - 140f) / 140f);
                spikeFootstepAudio.volume = _surfaceType == "mondo_wet" ? 0.85f : 0.72f;
            }
        }

        private void OnAnimatorIK(int layerIndex)
        {
            if (animator == null || !_footIkEnabled) return;
            SnapFootToGround(AvatarIKGoal.LeftFoot);
            SnapFootToGround(AvatarIKGoal.RightFoot);
        }

        private void SnapFootToGround(AvatarIKGoal goal)
        {
            Vector3 footPos = animator.GetIKPosition(goal);
            if (Physics.Raycast(footPos + Vector3.up * 0.45f, Vector3.down, out RaycastHit hit, 1.1f, trackGroundMask))
            {
                Vector3 targetPos = hit.point + hit.normal * footSoleOffset;
                Quaternion targetRot = Quaternion.FromToRotation(Vector3.up, hit.normal) * animator.GetIKRotation(goal);
                animator.SetIKPositionWeight(goal, 1.0f);
                animator.SetIKRotationWeight(goal, 0.85f);
                animator.SetIKPosition(goal, targetPos);
                animator.SetIKRotation(goal, targetRot);
            }
        }
    }

    [Serializable]
    public sealed class SplitTelemetryPayload
    {
        public float raceTimeSeconds = 0f;
        public float targetPaceMps = 9.5f;
        public float worldRecordDeltaSeconds = 0f;
        public bool wavelightActive = true;
        public string wavelightHexColor = "#00F0FF";
    }

    [Serializable]
    public sealed class PhotoFinishCapturePayload
    {
        public int laneWinner = 4;
        public float winningTimeSeconds = 9.79f;
        public float thousandthsGap = 0.002f;
    }

    /// <summary>
    /// Přijímá příkazy na GameObjectu "PhotoFinishDirector":
    /// UpdateSplitTelemetry a TriggerPhotoFinishCapture.
    /// Řídí LED vlnu Wavelight podél vnitřního obrubníku dráhy a 1000fps cílovou fotobuňku.
    /// </summary>
    public sealed class RaceTimingAndPhotoFinishDirector : MonoBehaviour
    {
        [SerializeField] private Renderer wavelightRailRenderer;
        [SerializeField] private Transform wavelightRabbitTransform;
        [SerializeField] private Light photoFinishFlashLight;
        [SerializeField] private AudioSource photoFinishShutterAudio;
        [SerializeField] private float trackBendRadius = 36.50f;
        [SerializeField] private float straightHalfLength = 42.195f;

        private MaterialPropertyBlock _wavelightProps;
        private float _currentWavelightDistance = 0f;
        private static readonly int EmissionColorId = Shader.PropertyToID("_EmissionColor");

        private void Awake()
        {
            _wavelightProps = new MaterialPropertyBlock();
        }

        public void UpdateSplitTelemetry(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<SplitTelemetryPayload>(jsonPayload);
            if (payload == null) return;

            _currentWavelightDistance = Mathf.Max(0f, payload.raceTimeSeconds * Mathf.Max(0.5f, payload.targetPaceMps));
            if (wavelightRabbitTransform != null)
            {
                wavelightRabbitTransform.gameObject.SetActive(payload.wavelightActive);
                wavelightRabbitTransform.localPosition = SampleOvalPoint(_currentWavelightDistance % 400f);
            }
            if (wavelightRailRenderer != null)
            {
                if (_wavelightProps == null) _wavelightProps = new MaterialPropertyBlock();
                Color paceColor = payload.worldRecordDeltaSeconds <= 0f
                    ? new Color(0.10f, 1.00f, 0.52f)
                    : new Color(0.00f, 0.88f, 1.00f);
                if (!string.IsNullOrEmpty(payload.wavelightHexColor) &&
                    ColorUtility.TryParseHtmlString(payload.wavelightHexColor, out Color parsed))
                {
                    paceColor = parsed;
                }
                wavelightRailRenderer.GetPropertyBlock(_wavelightProps);
                _wavelightProps.SetColor(EmissionColorId, paceColor * (payload.wavelightActive ? 4.5f : 0.2f));
                wavelightRailRenderer.SetPropertyBlock(_wavelightProps);
            }
        }

        public void TriggerPhotoFinishCapture(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<PhotoFinishCapturePayload>(jsonPayload);
            if (payload == null) return;

            if (photoFinishFlashLight != null) photoFinishFlashLight.intensity = 12f;
            if (photoFinishShutterAudio != null) photoFinishShutterAudio.Play();
            Debug.Log($"[PhotoFinishDirector] Lane {payload.laneWinner} finished in {payload.winningTimeSeconds:F3}s (gap {payload.thousandthsGap:F3}s)");
        }

        private Vector3 SampleOvalPoint(float distMeters)
        {
            float halfLap = straightHalfLength * 2f + Mathf.PI * trackBendRadius;
            if (distMeters < straightHalfLength * 2f)
            {
                return new Vector3(-straightHalfLength + distMeters, 0.08f, -trackBendRadius);
            }
            float rem = distMeters - straightHalfLength * 2f;
            float bendLen = Mathf.PI * trackBendRadius;
            if (rem < bendLen)
            {
                float a = -Mathf.PI * 0.5f + Mathf.PI * (rem / bendLen);
                return new Vector3(straightHalfLength + Mathf.Cos(a) * trackBendRadius, 0.08f, Mathf.Sin(a) * trackBendRadius);
            }
            float back = rem - bendLen;
            if (back < straightHalfLength * 2f)
            {
                return new Vector3(straightHalfLength - back, 0.08f, trackBendRadius);
            }
            float westRem = back - straightHalfLength * 2f;
            float aw = Mathf.PI * 0.5f + Mathf.PI * (westRem / bendLen);
            return new Vector3(-straightHalfLength + Mathf.Cos(aw) * trackBendRadius, 0.08f, Mathf.Sin(aw) * trackBendRadius);
        }
    }

    [Serializable]
    public sealed class CareerRaceOutcomePayload
    {
        public string eventName;
        public int placement = 1;
        public string performance;
        public float metricValue = 0f;
        public float windMps = 0f;
        public float reactionTimeSeconds = 0.145f;
        public int prestigeDelta = 0;
        public int fansDelta = 0;
    }

    /// <summary>
    /// Přijímá příkazy z Flutter RaceSimulatorScreen na GameObjectu "CareerSessionDirector":
    /// SyncCareerRaceOutcome — zapisuje výsledek simulovaného závodu, vítr a reakční čas do kariéry v Unity.
    /// </summary>
    public sealed class CareerRaceSessionBridge : MonoBehaviour
    {
        [SerializeField] private TextMesh scoreboardSummaryText;

        public string LastSyncedEvent { get; private set; }
        public int LastPlacement { get; private set; }
        public float LastMetricValue { get; private set; }
        public float LastWindMps { get; private set; }

        public void SyncCareerRaceOutcome(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<CareerRaceOutcomePayload>(jsonPayload);
            if (payload == null) return;

            LastSyncedEvent = payload.eventName;
            LastPlacement = payload.placement;
            LastMetricValue = payload.metricValue;
            LastWindMps = payload.windMps;

            if (scoreboardSummaryText != null)
            {
                scoreboardSummaryText.text = $"{payload.eventName}  #{payload.placement}  {payload.performance}";
            }
            Debug.Log($"[CareerSessionDirector] {payload.eventName} #{payload.placement} -> {payload.performance} (wind {payload.windMps:F1} m/s, RT {payload.reactionTimeSeconds:F3}s)");
        }
    }

    [Serializable]
    public sealed class LiveBiometricsPayload
    {
        public float bloodLactateMmol = 1.4f;
        public float vo2MlKgMin = 62.0f;
        public float coreTempCelsius = 37.2f;
        public float strideCadenceSpm = 195.0f;
        public float strideLengthMeters = 2.18f;
        public bool isLactateThreshold = false;
    }

    /// <summary>
    /// Přijímá příkazy na GameObjectu "BiometricsDirector": UpdateLiveBiometrics.
    /// Řídí fyziologickou telemetrii laktátu, VO2, tělesné teploty a prahového zatížení.
    /// </summary>
    public sealed class LactateAndBiometricsHudDirector : MonoBehaviour
    {
        [SerializeField] private TextMesh biometricsHudText;

        public float LastBloodLactateMmol { get; private set; }
        public float LastVo2MlKgMin { get; private set; }
        public float LastCoreTempCelsius { get; private set; }
        public bool IsAtLactateThreshold { get; private set; }

        public void UpdateLiveBiometrics(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<LiveBiometricsPayload>(jsonPayload);
            if (payload == null) return;

            LastBloodLactateMmol = Mathf.Clamp(payload.bloodLactateMmol, 0.8f, 25.0f);
            LastVo2MlKgMin = Mathf.Clamp(payload.vo2MlKgMin, 20.0f, 95.0f);
            LastCoreTempCelsius = Mathf.Clamp(payload.coreTempCelsius, 36.0f, 41.5f);
            IsAtLactateThreshold = payload.isLactateThreshold;

            if (biometricsHudText != null)
            {
                biometricsHudText.text = $"LAC {LastBloodLactateMmol:F1} mmol | VO2 {LastVo2MlKgMin:F0} | {LastCoreTempCelsius:F1}C";
            }
        }
    }

    [Serializable]
    public sealed class StartBlockSensorPayload
    {
        public int lane = 4;
        public float frontPedalDeg = 42.0f;
        public float rearPedalDeg = 52.0f;
        public bool armed = true;
    }

    [Serializable]
    public sealed class ElectronicGunPayload
    {
        public bool isFalseStart = false;
        public float reactionTimeSeconds = 0.145f;
        public int offendingLane = 0;
    }

    /// <summary>
    /// Přijímá příkazy na GameObjectu "StartSystemDirector":
    /// ConfigureStartBlockSensors a TriggerElectronicGunAndRecall.
    /// Řídí startovní bloky SIS, elektronickou pistoli a případný akustický recall při RT &lt; 0.100 s.
    /// </summary>
    public sealed class StartBlockFalseStartAndAudioDirector : MonoBehaviour
    {
        [SerializeField] private Light starterFlashBeacon;
        [SerializeField] private AudioSource starterGunAudio;
        [SerializeField] private AudioSource falseStartRecallHornAudio;

        public int ArmedLane { get; private set; }
        public float LastReactionTimeSeconds { get; private set; }
        public bool LastWasFalseStart { get; private set; }

        public void ConfigureStartBlockSensors(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<StartBlockSensorPayload>(jsonPayload);
            if (payload == null) return;

            ArmedLane = Mathf.Clamp(payload.lane, 1, 9);
            Debug.Log($"[StartSystemDirector] Lane {ArmedLane} pedals {payload.frontPedalDeg:F0}/{payload.rearPedalDeg:F0} deg armed={payload.armed}");
        }

        public void TriggerElectronicGunAndRecall(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<ElectronicGunPayload>(jsonPayload);
            if (payload == null) return;

            LastReactionTimeSeconds = payload.reactionTimeSeconds;
            LastWasFalseStart = payload.isFalseStart;
            if (starterFlashBeacon != null) starterFlashBeacon.intensity = payload.isFalseStart ? 18.0f : 12.0f;
            if (starterGunAudio != null) starterGunAudio.Play();
            if (payload.isFalseStart && falseStartRecallHornAudio != null) falseStartRecallHornAudio.Play();
        }
    }

    /// <summary>
    /// 10. Runtime kontroler pro akustiku tribuny, pokřiky diváků a zvonění do posledního kola.
    /// Volitelné přes: SendMessage("CrowdAudioDirector", "UpdateCrowdExcitementAndChants", jsonPayload)
    /// </summary>
    public sealed class CrowdAcousticAndAtmosphereDirector : MonoBehaviour
    {
        [Serializable]
        public sealed class CrowdAcousticPayload
        {
            public float excitement01;
            public bool bellLapActive;
            public string stadiumSection;
        }

        [SerializeField] private AudioSource crowdRoarAudio;
        [SerializeField] private AudioSource bellLapAudio;

        public float CurrentExcitement01 { get; private set; }
        public bool BellLapRinging { get; private set; }
        public string ActiveStadiumSection { get; private set; } = "HomeStraight";

        public void UpdateCrowdExcitementAndChants(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<CrowdAcousticPayload>(jsonPayload);
            if (payload == null) return;

            CurrentExcitement01 = Mathf.Clamp01(payload.excitement01);
            BellLapRinging = payload.bellLapActive;
            if (!string.IsNullOrEmpty(payload.stadiumSection)) ActiveStadiumSection = payload.stadiumSection;
            if (crowdRoarAudio != null) crowdRoarAudio.volume = Mathf.Lerp(0.18f, 1.0f, CurrentExcitement01);
            if (payload.bellLapActive && bellLapAudio != null) bellLapAudio.Play();
        }
    }

    /// <summary>
    /// 11. Runtime kontroler pro sky-drony televizního přenosu a vítěznou střešní laserovou show.
    /// Volitelné přes: SendMessage("SkyShowDirector", "UpdateAerialBroadcastAndLasers", jsonPayload)
    /// </summary>
    public sealed class StadiumDroneAndLaserShowDirector : MonoBehaviour
    {
        [Serializable]
        public sealed class SkyShowPayload
        {
            public float droneTrackingSpeed;
            public float victoryLaserIntensity;
            public string activeShowMode;
        }

        [SerializeField] private Light[] victoryLaserBeams;

        public float CurrentDroneTrackingSpeed { get; private set; }
        public float CurrentVictoryLaserIntensity { get; private set; }
        public string ActiveShowMode { get; private set; } = "RaceFollow";

        public void UpdateAerialBroadcastAndLasers(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<SkyShowPayload>(jsonPayload);
            if (payload == null) return;

            CurrentDroneTrackingSpeed = Mathf.Max(0.0f, payload.droneTrackingSpeed);
            CurrentVictoryLaserIntensity = Mathf.Clamp01(payload.victoryLaserIntensity);
            if (!string.IsNullOrEmpty(payload.activeShowMode)) ActiveShowMode = payload.activeShowMode;
            if (victoryLaserBeams != null)
            {
                foreach (var beam in victoryLaserBeams)
                {
                    if (beam != null) beam.intensity = CurrentVictoryLaserIntensity * 8.0f;
                }
            }
        }
    }

    /// <summary>
    /// 12. Runtime kontroler pro telemetrii štafetových předávek a odrazových parametrů technických disciplín.
    /// Volitelné přes: SendMessage("FieldTelemetryDirector", "UpdateRelayAndFieldTelemetry", jsonPayload)
    /// </summary>
    public sealed class RelayAndFieldTelemetryDirector : MonoBehaviour
    {
        [Serializable]
        public sealed class RelayAndFieldTelemetryPayload
        {
            public float reactionWindowMs;
            public float takeoffAngleDeg;
            public float releaseVelocityMps;
            public string disciplinePhase;
        }

        public float LastReactionWindowMs { get; private set; }
        public float LastTakeoffAngleDeg { get; private set; }
        public float LastReleaseVelocityMps { get; private set; }
        public string ActiveDisciplinePhase { get; private set; } = "Approach";

        public void UpdateRelayAndFieldTelemetry(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<RelayAndFieldTelemetryPayload>(jsonPayload);
            if (payload == null) return;

            LastReactionWindowMs = Mathf.Max(0.0f, payload.reactionWindowMs);
            LastTakeoffAngleDeg = Mathf.Clamp(payload.takeoffAngleDeg, 0.0f, 89.0f);
            LastReleaseVelocityMps = Mathf.Max(0.0f, payload.releaseVelocityMps);
            if (!string.IsNullOrEmpty(payload.disciplinePhase)) ActiveDisciplinePhase = payload.disciplinePhase;
        }
    }

    /// <summary>
    /// 13. Runtime kontroler pro obří výsledkovou tabuli a obvodovou LED stuhu stadionu.
    /// Volitelné přes: SendMessage("ScoreboardDirector", "UpdateGiantScoreboardAndLedRibbon", jsonPayload)
    /// </summary>
    public sealed class StadiumScoreboardAndRibbonDirector : MonoBehaviour
    {
        [Serializable]
        public sealed class ScoreboardRibbonPayload
        {
            public string leaderName;
            public string eventCode;
            public string liveClockText;
            public float splitSpeedKmh;
            public string ribbonMode;
        }

        [SerializeField] private TextMesh giantScoreboardText;

        public string ActiveLeaderName { get; private set; } = string.Empty;
        public string ActiveEventCode { get; private set; } = "100m";
        public string ActiveClockText { get; private set; } = "0.00";
        public float CurrentSplitSpeedKmh { get; private set; }
        public string ActiveRibbonMode { get; private set; } = "LiveRace";

        public void UpdateGiantScoreboardAndLedRibbon(string jsonPayload)
        {
            if (string.IsNullOrEmpty(jsonPayload)) return;
            var payload = JsonUtility.FromJson<ScoreboardRibbonPayload>(jsonPayload);
            if (payload == null) return;

            if (!string.IsNullOrEmpty(payload.leaderName)) ActiveLeaderName = payload.leaderName;
            if (!string.IsNullOrEmpty(payload.eventCode)) ActiveEventCode = payload.eventCode;
            if (!string.IsNullOrEmpty(payload.liveClockText)) ActiveClockText = payload.liveClockText;
            CurrentSplitSpeedKmh = Mathf.Max(0.0f, payload.splitSpeedKmh);
            if (!string.IsNullOrEmpty(payload.ribbonMode)) ActiveRibbonMode = payload.ribbonMode;

            if (giantScoreboardText != null)
            {
                giantScoreboardText.text = $"{ActiveEventCode} | {ActiveLeaderName} | {ActiveClockText} ({CurrentSplitSpeedKmh:F1} km/h)";
            }
        }
    }
}
