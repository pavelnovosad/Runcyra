using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;
using RunCyra.Stadium;

/// <summary>
/// LOD tiers for GPU instanced stadium spectators.
/// </summary>
public enum CrowdLODTier
{
    Low = 0,     // 2,000 instances (battery saver / mobile low-end)
    Medium = 1,  // 5,000 instances (balanced / standard 60 FPS)
    High = 2     // 10,000 instances (ultra / desktop photorealism)
}

/// <summary>
/// Spectator animation states in the stadium bowl.
/// </summary>
public enum SpectatorAnimState
{
    Idle = 0,
    Clap = 1,
    Wave = 2,
    StandUpFinish = 3
}

/// <summary>
/// GPU-instanced animated crowd manager for the RunCyra Olympic Stadium.
/// Renders 2,000 to 10,000+ animated spectators using Graphics.DrawMeshInstanced.
/// Supports procedural animation states (idle swaying, clapping, Mexican wave, finish line jump).
/// Integrates with AdaptiveQualityScaler to maintain stable 60 FPS.
/// </summary>
public sealed class CrowdManager : MonoBehaviour
{
    public static CrowdManager Instance { get; private set; }

    public const int LowInstanceCount = 2000;
    public const int MediumInstanceCount = 5000;
    public const int HighInstanceCount = 10000;
    private const int MaxBatchSize = 1000; // Unity DrawMeshInstanced limit is 1023

    [Header("Bowl Dimensions")]
    [SerializeField] private float _innerRadius = 52.0f;
    [SerializeField] private float _outerRadius = 88.0f;
    [SerializeField] private float _bowlHeight = 18.0f;
    [SerializeField] private Vector3 _stadiumCenter = new Vector3(0f, 0f, 50f); // Center of 400m track oval

    [Header("Current State")]
    [SerializeField] private CrowdLODTier _currentLOD = CrowdLODTier.Medium;
    [SerializeField] private SpectatorAnimState _globalAnimState = SpectatorAnimState.Idle;
    [SerializeField] private bool _isRainShelterActive = false;
    [SerializeField] private float _shelterRowThreshold = 0.45f;

    public CrowdLODTier CurrentLOD => _currentLOD;
    public SpectatorAnimState CurrentAnimState => _globalAnimState;
    public bool IsRainShelterActive => _isRainShelterActive;
    public float ShelterRowThreshold => _shelterRowThreshold;
    public int ActiveSpectatorCount { get; private set; } = MediumInstanceCount;
    public float WaveAngleDeg { get; private set; } = 0f;
    public bool IsWaveActive { get; private set; } = false;

    // ── Instance Data ──────────────────────────────────────────────────────────
    public struct SpectatorData
    {
        public Vector3 basePosition;
        public Quaternion baseRotation;
        public float sectorAngleDeg;
        public float rowDistance01;
        public float animPhase;
        public float animSpeed;
        public float shirtColorIndex; // 0=Home Blue, 1=Away Red, 2=Gold, 3=White
    }

    private SpectatorData[] _spectators;
    private List<Matrix4x4[]> _batchMatrices = new List<Matrix4x4[]>();
    private List<MaterialPropertyBlock> _batchPropertyBlocks = new List<MaterialPropertyBlock>();

    private Mesh _spectatorMesh;
    private Material _spectatorMaterial;
    private bool _initialized = false;
    private float _finishLineExcitementTimer = 0f;

    // ── Auto-Installation ──────────────────────────────────────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("CrowdManager");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<CrowdManager>();
    }

    public static void EnsureInstalled()
    {
        if (Instance == null)
        {
            AutoInstall();
        }
    }

    private void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(gameObject);
            return;
        }

        Instance = this;
        DontDestroyOnLoad(gameObject);
        InitializeMeshAndMaterial();
        SetLOD(_currentLOD);
    }

    private void Start()
    {
        if (AdaptiveQualityScaler.Instance != null)
        {
            AdaptiveQualityScaler.Instance.OnTierChanged += HandleQualityTierChanged;
            SyncWithQualityTier(AdaptiveQualityScaler.Instance.CurrentTier);
        }
    }

    private void OnDestroy()
    {
        if (AdaptiveQualityScaler.Instance != null)
        {
            AdaptiveQualityScaler.Instance.OnTierChanged -= HandleQualityTierChanged;
        }

        if (Instance == this)
        {
            Instance = null;
        }
    }

    // ── Static Calculation Methods for Tests & Procedural Geometry ────────────

    /// <summary>
    /// Returns the target spectator instance count for the given LOD tier.
    /// Guarantees at least 2,000 instances even on Low tier.
    /// </summary>
    public static int CalculateInstanceCount(CrowdLODTier lod)
    {
        switch (lod)
        {
            case CrowdLODTier.Low: return LowInstanceCount;
            case CrowdLODTier.High: return HighInstanceCount;
            case CrowdLODTier.Medium:
            default: return MediumInstanceCount;
        }
    }

    /// <summary>
    /// Calculates pure unscaled seat position in the stadium bowl.
    /// </summary>
    public static Vector3 CalculateSeatPosition(int index, int totalSeats, float innerR, float outerR, float height, Vector3 center)
    {
        if (totalSeats <= 0) totalSeats = 1;
        float t = index / (float)totalSeats;

        // Angle around the bowl (0..2*pi)
        float angle = t * Mathf.PI * 2f;

        // Radial row tier (stepped slope)
        int rowCount = 24;
        int row = (index % rowCount);
        float rowFactor = row / (float)(rowCount - 1);

        float radius = Mathf.Lerp(innerR, outerR, rowFactor);
        float y = Mathf.Pow(rowFactor, 1.25f) * height;

        // Elliptical stadium bowl stretch (elongated along track straight Z)
        float x = Mathf.Sin(angle) * radius;
        float z = Mathf.Cos(angle) * (radius * 1.35f);

        return center + new Vector3(x, y, z);
    }

    /// <summary>
    /// Calculates sheltered position for a spectator seat during rain.
    /// Lower rows (rowFactor < shelterThreshold) are exposed to rain and shift back/up
    /// under the grandstand canopy roof (rowFactor >= shelterThreshold).
    /// </summary>
    public static Vector3 CalculateShelteredSeatPosition(
        Vector3 basePos,
        int seatIndex,
        int totalSeats,
        bool isRaining,
        float shelterThreshold,
        float innerR,
        float outerR,
        float height,
        Vector3 center)
    {
        if (!isRaining) return basePos;

        int rowCount = 24;
        int row = (seatIndex % rowCount);
        float rowFactor = row / (float)(rowCount - 1);

        if (rowFactor >= shelterThreshold)
        {
            // Already sheltered under the canopy roof
            return basePos;
        }

        // Shift spectator upward and backward into the upper sheltered rows under the roof
        float shelteredRowFactor = Mathf.Lerp(shelterThreshold, 1.0f, (float)(seatIndex % 10) / 10f);
        float shelteredRadius = Mathf.Lerp(innerR, outerR, shelteredRowFactor);
        float shelteredY = Mathf.Pow(shelteredRowFactor, 1.25f) * height;

        float angle = (seatIndex / (float)totalSeats) * Mathf.PI * 2f;
        float x = Mathf.Sin(angle) * shelteredRadius;
        float z = Mathf.Cos(angle) * (shelteredRadius * 1.35f);

        return center + new Vector3(x, shelteredY, z);
    }

    /// <summary>
    /// Calculates modulated spectator transform matrix considering animation state.
    /// </summary>
    public static Matrix4x4 CalculateSpectatorMatrix(
        Vector3 basePos,
        Quaternion baseRot,
        SpectatorAnimState state,
        float time,
        float animPhase,
        float waveAngleDeg,
        float spectatorAngleDeg)
    {
        Vector3 posOffset = Vector3.zero;
        Vector3 scaleMod = Vector3.one;

        switch (state)
        {
            case SpectatorAnimState.Clap:
                // Rapid vertical bounce and slight torso sway
                float clapY = Mathf.Abs(Mathf.Sin((time * 6.0f) + animPhase)) * 0.12f;
                posOffset.y += clapY;
                scaleMod.y = 1.0f + (clapY * 1.2f);
                break;

            case SpectatorAnimState.Wave:
                // Mexican wave: spectators leap when wave angle is near spectator angle
                float angleDiff = Mathf.DeltaAngle(spectatorAngleDeg, waveAngleDeg);
                float waveProximity = Mathf.Clamp01(1.0f - (Mathf.Abs(angleDiff) / 25.0f));
                if (waveProximity > 0f)
                {
                    float waveBoost = Mathf.SmoothStep(0f, 1f, waveProximity);
                    posOffset.y += waveBoost * 0.55f;
                    scaleMod.y = 1.0f + (waveBoost * 0.35f);
                }
                break;

            case SpectatorAnimState.StandUpFinish:
                // Whole stadium leaps to feet and jumps for photo finish
                float jumpPhase = Mathf.Abs(Mathf.Sin((time * 4.5f) + animPhase));
                posOffset.y += 0.35f + (jumpPhase * 0.18f);
                scaleMod.y = 1.25f;
                scaleMod.x = 1.10f;
                scaleMod.z = 1.10f;
                break;

            case SpectatorAnimState.Idle:
            default:
                // Gentle breathing and natural slight shift
                posOffset.y += Mathf.Sin((time * 1.5f) + animPhase) * 0.03f;
                break;
        }

        Vector3 finalPos = basePos + posOffset;
        Vector3 finalScale = Vector3.Scale(new Vector3(0.55f, 1.45f, 0.40f), scaleMod);

        return Matrix4x4.TRS(finalPos, baseRot, finalScale);
    }

    // ── Initialization & LOD Management ───────────────────────────────────────

    public void SetLOD(CrowdLODTier lod)
    {
        _currentLOD = lod;
        ActiveSpectatorCount = CalculateInstanceCount(lod);
        GenerateSpectatorData(ActiveSpectatorCount);
    }

    private void SyncWithQualityTier(QualityTier tier)
    {
        switch (tier)
        {
            case QualityTier.BatterySaver:
                SetLOD(CrowdLODTier.Low);
                break;
            case QualityTier.Balanced:
                SetLOD(CrowdLODTier.Medium);
                break;
            case QualityTier.Ultra:
            default:
                SetLOD(CrowdLODTier.High);
                break;
        }
    }

    private void HandleQualityTierChanged(QualityTier newTier)
    {
        SyncWithQualityTier(newTier);
    }

    private void InitializeMeshAndMaterial()
    {
        if (_spectatorMesh == null)
        {
            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            _spectatorMesh = cube.GetComponent<MeshFilter>().sharedMesh;
            Destroy(cube);
        }

        if (_spectatorMaterial == null)
        {
            Shader s = Shader.Find("Universal Render Pipeline/Lit");
            if (s == null) s = Shader.Find("Standard");
            if (s == null) s = Shader.Find("Sprites/Default");

            _spectatorMaterial = new Material(s);
            _spectatorMaterial.enableInstancing = true;
            if (_spectatorMaterial.HasProperty("_Color")) _spectatorMaterial.SetColor("_Color", new Color(0.18f, 0.28f, 0.45f));
            if (_spectatorMaterial.HasProperty("_BaseColor")) _spectatorMaterial.SetColor("_BaseColor", new Color(0.18f, 0.28f, 0.45f));
        }
    }

    private void GenerateSpectatorData(int count)
    {
        _spectators = new SpectatorData[count];
        _batchMatrices.Clear();
        _batchPropertyBlocks.Clear();

        int batchCount = Mathf.CeilToInt(count / (float)MaxBatchSize);
        for (int b = 0; b < batchCount; b++)
        {
            int currentBatchLen = Mathf.Min(MaxBatchSize, count - (b * MaxBatchSize));
            _batchMatrices.Add(new Matrix4x4[currentBatchLen]);
            _batchPropertyBlocks.Add(new MaterialPropertyBlock());
        }

        for (int i = 0; i < count; i++)
        {
            Vector3 pos = CalculateSeatPosition(i, count, _innerRadius, _outerRadius, _bowlHeight, _stadiumCenter);

            // Face inward toward track center
            Vector3 lookDir = (_stadiumCenter - pos);
            lookDir.y = 0f;
            if (lookDir.sqrMagnitude < 0.001f) lookDir = Vector3.forward;
            Quaternion rot = Quaternion.LookRotation(lookDir.normalized, Vector3.up);

            float sectorAngle = Mathf.Atan2(pos.x - _stadiumCenter.x, (pos.z - _stadiumCenter.z) / 1.35f) * Mathf.Rad2Deg;
            if (sectorAngle < 0f) sectorAngle += 360f;

            _spectators[i] = new SpectatorData
            {
                basePosition = pos,
                baseRotation = rot,
                sectorAngleDeg = sectorAngle,
                rowDistance01 = (pos.y / _bowlHeight),
                animPhase = (i * 0.37f) % (Mathf.PI * 2f),
                animSpeed = 1.0f + (((i % 7) - 3) * 0.08f),
                shirtColorIndex = (i % 4)
            };
        }

        _initialized = true;
    }

    // ── Animation Triggers & Updates ──────────────────────────────────────────

    /// <summary>
    /// Starts a synchronized Mexican wave revolving around the stadium bowl.
    /// </summary>
    public void TriggerWave(float speedDegPerSec = 75.0f)
    {
        IsWaveActive = true;
        _globalAnimState = SpectatorAnimState.Wave;
    }

    /// <summary>
    /// Sets cheering & clapping animation across all crowd sections.
    /// </summary>
    public void TriggerClapping()
    {
        _globalAnimState = SpectatorAnimState.Clap;
        IsWaveActive = false;
    }

    /// <summary>
    /// Triggers unanimous stand-up and jumping excitement upon finish line crossing.
    /// </summary>
    public void TriggerFinishLineExcitement(float durationSec = 6.0f)
    {
        _globalAnimState = SpectatorAnimState.StandUpFinish;
        _finishLineExcitementTimer = durationSec;
        IsWaveActive = false;
    }

    /// <summary>
    /// Returns spectator animation to standard idle sway.
    /// </summary>
    public void ResetToIdle()
    {
        _globalAnimState = SpectatorAnimState.Idle;
        IsWaveActive = false;
    }

    /// <summary>
    /// Triggers or clears spectator movement under the stadium grandstand roof during rain.
    /// Lower unsheltered spectators seek shelter under the upper grandstand roof.
    /// </summary>
    public void SetRainShelter(bool isRaining, float shelterThreshold = 0.45f)
    {
        _isRainShelterActive = isRaining;
        _shelterRowThreshold = shelterThreshold;

        if (_spectators == null || ActiveSpectatorCount <= 0) return;

        for (int i = 0; i < _spectators.Length; i++)
        {
            Vector3 rawPos = CalculateSeatPosition(i, ActiveSpectatorCount, _innerRadius, _outerRadius, _bowlHeight, _stadiumCenter);
            Vector3 finalPos = CalculateShelteredSeatPosition(
                rawPos,
                i,
                ActiveSpectatorCount,
                _isRainShelterActive,
                _shelterRowThreshold,
                _innerRadius,
                _outerRadius,
                _bowlHeight,
                _stadiumCenter);

            _spectators[i].basePosition = finalPos;

            // Reorient toward track center
            Vector3 lookDir = (_stadiumCenter - finalPos);
            lookDir.y = 0f;
            if (lookDir.sqrMagnitude < 0.001f) lookDir = Vector3.forward;
            _spectators[i].baseRotation = Quaternion.LookRotation(lookDir.normalized, Vector3.up);
        }
    }

    private void Update()
    {
        if (!_initialized || _spectators == null || _spectatorMesh == null || _spectatorMaterial == null) return;

        float time = Time.time;

        // Auto-countdown finish excitement
        if (_finishLineExcitementTimer > 0f)
        {
            _finishLineExcitementTimer -= Time.deltaTime;
            if (_finishLineExcitementTimer <= 0f)
            {
                _globalAnimState = SpectatorAnimState.Idle;
            }
        }

        // Advance Mexican wave
        if (IsWaveActive)
        {
            WaveAngleDeg = (WaveAngleDeg + (Time.deltaTime * 75.0f)) % 360.0f;
        }

        // Update matrices and submit GPU draw calls in batches
        int spectatorIndex = 0;
        for (int b = 0; b < _batchMatrices.Count; b++)
        {
            var matrices = _batchMatrices[b];
            for (int j = 0; j < matrices.Length; j++)
            {
                var s = _spectators[spectatorIndex++];
                matrices[j] = CalculateSpectatorMatrix(
                    s.basePosition,
                    s.baseRotation,
                    _globalAnimState,
                    time * s.animSpeed,
                    s.animPhase,
                    WaveAngleDeg,
                    s.sectorAngleDeg);
            }

            // Draw instanced batch
            Graphics.DrawMeshInstanced(
                _spectatorMesh,
                0,
                _spectatorMaterial,
                matrices,
                matrices.Length,
                _batchPropertyBlocks[b]);
        }
    }
}
