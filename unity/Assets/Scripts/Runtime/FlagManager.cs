using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// Predefined discipline and Olympic flag types.
/// </summary>
public enum StadiumFlagType
{
    OlympicBlue = 0,
    OlympicYellow = 1,
    OlympicBlack = 2,
    OlympicGreen = 3,
    OlympicRed = 4,
    GoldChampion = 5,
    Sprint100m = 6,
    Hurdles = 7,
    FieldJumps = 8
}

/// <summary>
/// Color and banner specifications for stadium flags.
/// </summary>
[Serializable]
public struct StadiumFlagSpec
{
    public StadiumFlagType flagType;
    public string displayName;
    public Color primaryColor;
    public Color secondaryColor;
}

/// <summary>
/// Flag Manager for the Olympic Stadium.
/// Generates and animates discipline and Olympic flags fluttering along the stadium rim.
/// Uses procedural cloth/vertex wave deformation modulated by wind speed and direction.
/// Integrates with WeatherController and AdaptiveQualityScaler.
/// </summary>
public sealed class FlagManager : MonoBehaviour
{
    public static FlagManager Instance { get; private set; }

    [Header("Flag Layout")]
    [SerializeField] private int _poleCount = 16;
    [SerializeField] private float _rimRadius = 90.0f;
    [SerializeField] private float _rimHeight = 26.0f;
    [SerializeField] private Vector3 _stadiumCenter = new Vector3(0f, 0f, 50f);

    [Header("Wave Tuning")]
    [SerializeField] private float _baseFlutterSpeed = 4.0f;
    [SerializeField] private float _baseFlutterAmplitude = 0.15f;
    [SerializeField] private float _updateInterval = 0.033f; // 30Hz default for stable 60 FPS

    public int PoleCount => _poleCount;
    public float CurrentWindSpeed { get; set; } = 1.5f;
    public Vector3 CurrentWindDirection { get; set; } = Vector3.forward;

    private readonly List<GameObject> _spawnedPoles = new List<GameObject>();
    private readonly List<MeshFilter> _flagMeshFilters = new List<MeshFilter>();
    private readonly List<Vector3[]> _originalClothVertices = new List<Vector3[]>();
    private readonly List<Vector3[]> _displacedClothVertices = new List<Vector3[]>();

    private float _nextUpdateTime = 0f;
    private bool _initialized = false;

    // ── Auto-Installation ──────────────────────────────────────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("FlagManager");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<FlagManager>();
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
        BuildFlagPoles();
    }

    private void Start()
    {
        if (AdaptiveQualityScaler.Instance != null)
        {
            AdaptiveQualityScaler.Instance.OnTierChanged += HandleQualityTierChanged;
            UpdateIntervalForTier(AdaptiveQualityScaler.Instance.CurrentTier);
        }
    }

    private void HandleQualityTierChanged(QualityTier tier)
    {
        UpdateIntervalForTier(tier);
    }

    private void UpdateIntervalForTier(QualityTier tier)
    {
        switch (tier)
        {
            case QualityTier.BatterySaver:
                SetUpdateInterval(0.066f);
                break;
            case QualityTier.Balanced:
                SetUpdateInterval(0.033f);
                break;
            case QualityTier.Ultra:
            default:
                SetUpdateInterval(0.016f);
                break;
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

    // ── Pure Static Flag Specs & Wave Deformation ─────────────────────────────

    /// <summary>
    /// Returns authentic color palette and styling for the flag type.
    /// </summary>
    public static StadiumFlagSpec GetFlagSpec(StadiumFlagType type)
    {
        switch (type)
        {
            case StadiumFlagType.OlympicBlue:
                return new StadiumFlagSpec
                {
                    flagType = StadiumFlagType.OlympicBlue,
                    displayName = "Olympic Blue",
                    primaryColor = new Color(0.00f, 0.51f, 0.78f),
                    secondaryColor = Color.white
                };

            case StadiumFlagType.OlympicYellow:
                return new StadiumFlagSpec
                {
                    flagType = StadiumFlagType.OlympicYellow,
                    displayName = "Olympic Yellow",
                    primaryColor = new Color(0.96f, 0.71f, 0.12f),
                    secondaryColor = new Color(0.12f, 0.12f, 0.12f)
                };

            case StadiumFlagType.OlympicBlack:
                return new StadiumFlagSpec
                {
                    flagType = StadiumFlagType.OlympicBlack,
                    displayName = "Olympic Slate",
                    primaryColor = new Color(0.14f, 0.16f, 0.20f),
                    secondaryColor = new Color(0.85f, 0.85f, 0.85f)
                };

            case StadiumFlagType.OlympicGreen:
                return new StadiumFlagSpec
                {
                    flagType = StadiumFlagType.OlympicGreen,
                    displayName = "Olympic Green",
                    primaryColor = new Color(0.00f, 0.62f, 0.28f),
                    secondaryColor = Color.white
                };

            case StadiumFlagType.OlympicRed:
                return new StadiumFlagSpec
                {
                    flagType = StadiumFlagType.OlympicRed,
                    displayName = "Olympic Red",
                    primaryColor = new Color(0.88f, 0.14f, 0.20f),
                    secondaryColor = Color.white
                };

            case StadiumFlagType.GoldChampion:
                return new StadiumFlagSpec
                {
                    flagType = StadiumFlagType.GoldChampion,
                    displayName = "Champion Gold",
                    primaryColor = new Color(1.00f, 0.84f, 0.00f),
                    secondaryColor = new Color(0.20f, 0.15f, 0.05f)
                };

            case StadiumFlagType.Sprint100m:
                return new StadiumFlagSpec
                {
                    flagType = StadiumFlagType.Sprint100m,
                    displayName = "100m Sprint",
                    primaryColor = new Color(0.95f, 0.35f, 0.10f),
                    secondaryColor = Color.white
                };

            case StadiumFlagType.Hurdles:
                return new StadiumFlagSpec
                {
                    flagType = StadiumFlagType.Hurdles,
                    displayName = "Hurdles Division",
                    primaryColor = new Color(0.60f, 0.20f, 0.85f),
                    secondaryColor = Color.white
                };

            case StadiumFlagType.FieldJumps:
            default:
                return new StadiumFlagSpec
                {
                    flagType = StadiumFlagType.FieldJumps,
                    displayName = "Field Jumps",
                    primaryColor = new Color(0.10f, 0.70f, 0.75f),
                    secondaryColor = Color.white
                };
        }
    }

    /// <summary>
    /// Pure calculation of dynamic flag cloth wave deformation.
    /// At the flagpole (u = 0), displacement is zero.
    /// Toward the fly edge (u = 1), amplitude grows quadratically with traveling sine/cosine harmonics.
    /// </summary>
    public static Vector3 CalculateWaveDisplacement(
        Vector3 baseVertex,
        float uCoord01,
        float vCoord01,
        float time,
        float windSpeedMps,
        float baseSpeed = 4.0f,
        float baseAmp = 0.15f)
    {
        float speed = Mathf.Max(0.2f, Mathf.Abs(windSpeedMps));
        float omega = baseSpeed + (speed * 2.2f);
        float k1 = 5.0f;
        float k2 = 9.0f;

        // Quadratic amplitude envelope pinned at u=0
        float amp = (uCoord01 * uCoord01) * (baseAmp + (Mathf.Min(speed, 6.0f) * 0.035f));

        // Primary traveling transverse wave
        float wave1 = Mathf.Sin((k1 * uCoord01) - (omega * time));

        // High-frequency harmonic flutter
        float flutter = Mathf.Cos((k2 * uCoord01) + (vCoord01 * 3.5f) - (omega * 1.6f * time)) * 0.35f;

        float zOffset = (wave1 + flutter) * amp;

        // Slight vertical flap
        float yOffset = Mathf.Sin((uCoord01 * 4.0f) - (omega * time * 0.8f)) * amp * 0.25f;

        return new Vector3(baseVertex.x, baseVertex.y + yOffset, baseVertex.z + zOffset);
    }

    /// <summary>
    /// Calculates flagpole coordinate around the stadium rim.
    /// </summary>
    public static Vector3 CalculatePolePosition(int index, int totalPoles, float radius, float height, Vector3 center)
    {
        if (totalPoles <= 0) totalPoles = 1;
        float angle = (index / (float)totalPoles) * Mathf.PI * 2f;
        float x = Mathf.Sin(angle) * radius;
        float z = Mathf.Cos(angle) * (radius * 1.35f);
        return center + new Vector3(x, height, z);
    }

    // ── Mesh Generation & Pole Construction ───────────────────────────────────

    public void SetUpdateInterval(float interval)
    {
        _updateInterval = Mathf.Clamp(interval, 0.016f, 0.1f);
    }

    private void BuildFlagPoles()
    {
        ClearExistingPoles();

        for (int i = 0; i < _poleCount; i++)
        {
            Vector3 pos = CalculatePolePosition(i, _poleCount, _rimRadius, _rimHeight, _stadiumCenter);
            StadiumFlagType flagType = (StadiumFlagType)(i % 9);
            StadiumFlagSpec spec = GetFlagSpec(flagType);

            var poleRoot = new GameObject($"StadiumFlagPole_{i:D2}_{spec.displayName}");
            poleRoot.transform.SetParent(transform, false);
            poleRoot.transform.position = pos;

            // Face inward toward track
            Vector3 dir = (_stadiumCenter - pos);
            dir.y = 0f;
            if (dir.sqrMagnitude > 0.01f) poleRoot.transform.rotation = Quaternion.LookRotation(dir.normalized, Vector3.up);

            // 1. Pole Mast (Slim metallic cylinder)
            var mast = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            mast.name = "Mast";
            mast.transform.SetParent(poleRoot.transform, false);
            mast.transform.localPosition = new Vector3(0f, 3.5f, 0f);
            mast.transform.localScale = new Vector3(0.12f, 3.5f, 0.12f);
            ApplyMastMaterial(mast.GetComponent<Renderer>());
            var mCol = mast.GetComponent<Collider>();
            if (mCol != null) Destroy(mCol);

            // 2. Cloth Banner Mesh
            var clothGo = new GameObject("ClothBanner");
            clothGo.transform.SetParent(poleRoot.transform, false);
            clothGo.transform.localPosition = new Vector3(0f, 5.2f, 0f);

            var mf = clothGo.AddComponent<MeshFilter>();
            var mr = clothGo.AddComponent<MeshRenderer>();

            Mesh clothMesh = CreateSubdividedClothMesh(2.8f, 1.6f, 8, 4);
            clothMesh.MarkDynamic();
            mf.sharedMesh = clothMesh;

            ApplyClothMaterial(mr, spec.primaryColor);

            _spawnedPoles.Add(poleRoot);
            _flagMeshFilters.Add(mf);
            _originalClothVertices.Add(clothMesh.vertices);
            _displacedClothVertices.Add(new Vector3[clothMesh.vertices.Length]);
        }

        _initialized = true;
    }

    private void ClearExistingPoles()
    {
        for (int i = 0; i < _spawnedPoles.Count; i++)
        {
            if (_spawnedPoles[i] != null) Destroy(_spawnedPoles[i]);
        }
        _spawnedPoles.Clear();
        _flagMeshFilters.Clear();
        _originalClothVertices.Clear();
        _displacedClothVertices.Clear();
    }

    private static Mesh CreateSubdividedClothMesh(float width, float height, int resX, int resY)
    {
        var mesh = new Mesh { name = "ProceduralFlagCloth" };
        var verts = new List<Vector3>();
        var uvs = new List<Vector2>();
        var tris = new List<int>();

        for (int y = 0; y <= resY; y++)
        {
            float v = y / (float)resY;
            for (int x = 0; x <= resX; x++)
            {
                float u = x / (float)resX;
                verts.Add(new Vector3(u * width, -v * height, 0f));
                uvs.Add(new Vector2(u, v));
            }
        }

        for (int y = 0; y < resY; y++)
        {
            for (int x = 0; x < resX; x++)
            {
                int i0 = (y * (resX + 1)) + x;
                int i1 = i0 + 1;
                int i2 = i0 + (resX + 1);
                int i3 = i2 + 1;

                tris.Add(i0); tris.Add(i2); tris.Add(i1);
                tris.Add(i1); tris.Add(i2); tris.Add(i3);

                // Double-sided triangles for flag visibility from all angles
                tris.Add(i0); tris.Add(i1); tris.Add(i2);
                tris.Add(i1); tris.Add(i3); tris.Add(i2);
            }
        }

        mesh.SetVertices(verts);
        mesh.SetUVs(0, uvs);
        mesh.SetTriangles(tris, 0);
        mesh.RecalculateNormals();
        mesh.RecalculateBounds();
        return mesh;
    }

    private static void ApplyMastMaterial(Renderer r)
    {
        if (r == null) return;
        Shader s = Shader.Find("Universal Render Pipeline/Lit");
        if (s == null) s = Shader.Find("Standard");
        var mat = (s != null) ? new Material(s) : new Material(Shader.Find("Sprites/Default"));
        if (mat.HasProperty("_Color")) mat.SetColor("_Color", new Color(0.82f, 0.85f, 0.90f));
        if (mat.HasProperty("_BaseColor")) mat.SetColor("_BaseColor", new Color(0.82f, 0.85f, 0.90f));
        if (mat.HasProperty("_Metallic")) mat.SetFloat("_Metallic", 0.95f);
        if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", 0.80f);
        r.sharedMaterial = mat;
    }

    private static void ApplyClothMaterial(Renderer r, Color color)
    {
        if (r == null) return;
        Shader s = Shader.Find("Universal Render Pipeline/Lit");
        if (s == null) s = Shader.Find("Standard");
        var mat = (s != null) ? new Material(s) : new Material(Shader.Find("Sprites/Default"));
        if (mat.HasProperty("_Color")) mat.SetColor("_Color", color);
        if (mat.HasProperty("_BaseColor")) mat.SetColor("_BaseColor", color);
        if (mat.HasProperty("_Metallic")) mat.SetFloat("_Metallic", 0.15f);
        if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", 0.40f);
        r.sharedMaterial = mat;
    }

    private void Update()
    {
        if (!_initialized) return;

        if (WeatherController.Instance != null)
        {
            CurrentWindSpeed = WeatherController.Instance.CurrentWindSpeedMps;
        }

        if (Time.time < _nextUpdateTime) return;
        _nextUpdateTime = Time.time + _updateInterval;

        float time = Time.time;

        for (int i = 0; i < _flagMeshFilters.Count; i++)
        {
            var mf = _flagMeshFilters[i];
            if (mf == null || mf.sharedMesh == null) continue;

            var orig = _originalClothVertices[i];
            var disp = _displacedClothVertices[i];

            for (int v = 0; v < orig.Length; v++)
            {
                // uCoord based on x dimension (0 at mast, 1 at right tip)
                float u = orig[v].x / 2.8f;
                float vertV = -orig[v].y / 1.6f;

                disp[v] = CalculateWaveDisplacement(orig[v], u, vertV, time + (i * 0.4f), CurrentWindSpeed, _baseFlutterSpeed, _baseFlutterAmplitude);
            }

            mf.sharedMesh.vertices = disp;
            mf.sharedMesh.RecalculateNormals();
        }
    }
}
