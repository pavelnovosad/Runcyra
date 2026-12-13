using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;
using RunCyra.Career;
using RunCyra.Stadium;
using TMPro;

/// <summary>
/// Rarity tiers for stadium showcase trophies.
/// </summary>
public enum TrophyRarityTier
{
    Bronze = 0,   // Participation & early milestones (warm bronze, satin sheen)
    Silver = 1,   // Intermediate achievements & podiums (silver chrome, high gloss)
    Gold = 2,     // Major championships & wins (24K gold, brilliant specular luster)
    Diamond = 3   // Legendary records & sub-10 milestones (cyan crystalline glow & diamond facets)
}

/// <summary>
/// Visual and photometric styling for each rarity tier.
/// </summary>
[Serializable]
public struct TrophyVisualSpec
{
    public TrophyRarityTier tier;
    public string displayName;
    public Color primaryColor;
    public Color accentColor;
    public Color emissionColor;
    public float metallic;
    public float smoothness;
    public float scaleMultiplier;
    public float spinSpeedRpm;
    public float lightIntensity;
}

/// <summary>
/// Data for a single trophy in the showcase room.
/// </summary>
[Serializable]
public class TrophyEntry
{
    public string achievementId;
    public string title;
    public string description;
    public TrophyRarityTier tier;
    public string unlockedDateUtc;
    public bool isNewUnlock;
    public int pedestalSlotIndex;

    public TrophyEntry() { }

    public TrophyEntry(string id, string title, string desc, TrophyRarityTier tier, int slot = 0)
    {
        this.achievementId = id;
        this.title = title;
        this.description = desc;
        this.tier = tier;
        this.unlockedDateUtc = DateTime.UtcNow.ToString("o");
        this.isNewUnlock = true;
        this.pedestalSlotIndex = slot;
    }
}

/// <summary>
/// Serializable state of the 3D trophy showcase room for PlayerPrefs persistence.
/// </summary>
[Serializable]
public class TrophyRoomSaveData
{
    public int version = 1;
    public string lastVisitedUtc;
    public List<TrophyEntry> trophies = new List<TrophyEntry>();
}

/// <summary>
/// 3D Trophy Showcase Room Manager for RunCyra Olympic Stadium.
/// 
/// Features:
/// 1. Virtual 3D trophy room: circular amphitheater layout with pedestals and vitrines.
/// 2. Rarity tiering (Bronze / Silver / Gold / Diamond) with distinct PBR materials and illumination.
/// 3. Procedural trophy models (including Diamond apex trophy).
/// 4. Integration with Achievement system (auto-sync, new unlock notifications).
/// 5. Unlock cinematic: camera fly-to towards vitrine + celebration confetti burst + pedestal rise.
/// 6. PlayerPrefs JSON persistence.
/// 7. Seamless transition between stadium and trophy showcase room.
/// </summary>
public sealed class TrophyRoomManager : MonoBehaviour
{
    public static TrophyRoomManager Instance { get; private set; }

    public const string PlayerPrefsKey = "runcyra_trophy_room_state_v1";
    public const int DefaultPedestalSlots = 16;
    public const float DefaultRoomRadius = 7.5f;

    // ── Room State ─────────────────────────────────────────────────────────────
    [Header("Room Coordinates & Layout")]
    [SerializeField] private Vector3 _roomCenter = new Vector3(0f, 60f, 0f); // Placed above track in dedicated pavilion
    [SerializeField] private float _roomRadius = DefaultRoomRadius;
    [SerializeField] private int _totalSlots = DefaultPedestalSlots;

    public bool IsRoomActive { get; private set; } = false;
    public int TotalTrophiesCount => _trophyMap.Count;
    public Vector3 RoomCenter => _roomCenter;
    public float RoomRadius => _roomRadius;
    public int TotalSlots => _totalSlots;

    // ── Data Collections ───────────────────────────────────────────────────────
    private readonly Dictionary<string, TrophyEntry> _trophyMap = new Dictionary<string, TrophyEntry>(StringComparer.OrdinalIgnoreCase);
    private readonly List<TrophyEntry> _trophiesList = new List<TrophyEntry>();
    private readonly List<GameObject> _spawnedPedestals = new List<GameObject>();
    private readonly List<GameObject> _spawnedTrophies = new List<GameObject>();

    // ── Hierarchy & VFX Roots ──────────────────────────────────────────────────
    private GameObject _roomRoot;
    private GameObject _pedestalsRoot;
    private Light _roomAmbientPointLight;
    private Camera _trophyCamera;
    private Camera _previousStadiumCamera;
    private Vector3 _savedCameraPos;
    private Quaternion _savedCameraRot;

    // ── Events ─────────────────────────────────────────────────────────────────
    public event Action<TrophyEntry> OnTrophyUnlocked;
    public event Action<bool> OnTrophyRoomToggled;
    public event Action<string> OnUnlockCinematicStarted;
    public event Action<string> OnUnlockCinematicCompleted;

    // ── Auto-installation ──────────────────────────────────────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("TrophyRoomManager");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<TrophyRoomManager>();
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
        LoadFromPlayerPrefs();
    }

    private void OnDestroy()
    {
        if (Instance == this)
        {
            Instance = null;
        }
    }

    // ── Rarity Tier Resolution & Visual Specs ──────────────────────────────────

    /// <summary>
    /// Resolves the rarity tier from achievement ID and raw rarity tag.
    /// </summary>
    public static TrophyRarityTier ResolveRarityTier(string achievementId, string rawRarity = null)
    {
        if (!string.IsNullOrEmpty(rawRarity))
        {
            string r = rawRarity.Trim().ToLowerInvariant();
            if (r == "diamond" || r == "legendary") return TrophyRarityTier.Diamond;
            if (r == "gold" || r == "epic") return TrophyRarityTier.Gold;
            if (r == "silver" || r == "rare") return TrophyRarityTier.Silver;
            if (r == "bronze" || r == "common") return TrophyRarityTier.Bronze;
        }

        if (string.IsNullOrEmpty(achievementId)) return TrophyRarityTier.Bronze;
        string id = achievementId.ToLowerInvariant();

        // Diamond milestones
        if (id.Contains("world_record") || id.Contains("sub_10") || id.Contains("sub_44") ||
            id.Contains("sub_1050") || id.Contains("sub_4760") || id.Contains("diamond") ||
            id.Contains("lj_8m") || id.Contains("tj_18m") || id.Contains("field_world_record"))
        {
            return TrophyRarityTier.Diamond;
        }

        // Gold milestones
        if (id.Contains("win") || id.Contains("gold") || id.Contains("epic") ||
            id.Contains("fans_10000") || id.Contains("sub_110") || id.Contains("sub_220") ||
            id.Contains("lj_7m") || id.Contains("tj_15m") || id.Contains("headwind_pb"))
        {
            return TrophyRarityTier.Gold;
        }

        // Silver milestones
        if (id.Contains("podium") || id.Contains("reaction") || id.Contains("rhythm") ||
            id.Contains("three_prs") || id.Contains("fans_1000") || id.Contains("rare") ||
            id.Contains("lj_6m") || id.Contains("tj_12m") || id.Contains("streak"))
        {
            return TrophyRarityTier.Silver;
        }

        return TrophyRarityTier.Bronze;
    }

    /// <summary>
    /// Returns visual parameters and material attributes for the specified tier.
    /// </summary>
    public static TrophyVisualSpec GetRarityVisualSpec(TrophyRarityTier tier)
    {
        switch (tier)
        {
            case TrophyRarityTier.Diamond:
                return new TrophyVisualSpec
                {
                    tier = TrophyRarityTier.Diamond,
                    displayName = "Diamond Legendary",
                    primaryColor = new Color(0.70f, 0.92f, 1.00f),
                    accentColor = new Color(0.30f, 0.78f, 1.00f),
                    emissionColor = new Color(0.20f, 0.55f, 0.85f),
                    metallic = 0.35f,
                    smoothness = 0.98f,
                    scaleMultiplier = 1.35f,
                    spinSpeedRpm = 4.5f,
                    lightIntensity = 3.2f
                };

            case TrophyRarityTier.Gold:
                return new TrophyVisualSpec
                {
                    tier = TrophyRarityTier.Gold,
                    displayName = "Gold Elite",
                    primaryColor = new Color(1.00f, 0.84f, 0.12f),
                    accentColor = new Color(0.85f, 0.65f, 0.05f),
                    emissionColor = new Color(0.40f, 0.32f, 0.05f),
                    metallic = 0.96f,
                    smoothness = 0.92f,
                    scaleMultiplier = 1.20f,
                    spinSpeedRpm = 3.0f,
                    lightIntensity = 2.6f
                };

            case TrophyRarityTier.Silver:
                return new TrophyVisualSpec
                {
                    tier = TrophyRarityTier.Silver,
                    displayName = "Silver Prestige",
                    primaryColor = new Color(0.88f, 0.90f, 0.95f),
                    accentColor = new Color(0.72f, 0.75f, 0.80f),
                    emissionColor = new Color(0.22f, 0.25f, 0.30f),
                    metallic = 0.90f,
                    smoothness = 0.82f,
                    scaleMultiplier = 1.05f,
                    spinSpeedRpm = 2.0f,
                    lightIntensity = 2.0f
                };

            case TrophyRarityTier.Bronze:
            default:
                return new TrophyVisualSpec
                {
                    tier = TrophyRarityTier.Bronze,
                    displayName = "Bronze Standard",
                    primaryColor = new Color(0.80f, 0.50f, 0.20f),
                    accentColor = new Color(0.60f, 0.35f, 0.12f),
                    emissionColor = new Color(0.18f, 0.10f, 0.04f),
                    metallic = 0.72f,
                    smoothness = 0.55f,
                    scaleMultiplier = 0.95f,
                    spinSpeedRpm = 1.2f,
                    lightIntensity = 1.5f
                };
        }
    }

    // ── Layout Geometry Calculation ────────────────────────────────────────────

    /// <summary>
    /// Calculates pedestal position along the amphitheater circular perimeter.
    /// </summary>
    public static Vector3 CalculatePedestalPosition(int slotIndex, int totalSlots = DefaultPedestalSlots, float radius = DefaultRoomRadius, Vector3 centerOffset = default)
    {
        if (totalSlots <= 0) totalSlots = 1;
        float angle = (slotIndex / (float)totalSlots) * Mathf.PI * 2f;
        return centerOffset + new Vector3(Mathf.Sin(angle) * radius, 0f, Mathf.Cos(angle) * radius);
    }

    /// <summary>
    /// Calculates pedestal orientation pointing inward toward the center podium.
    /// </summary>
    public static Quaternion CalculatePedestalRotation(int slotIndex, int totalSlots = DefaultPedestalSlots, Vector3 centerOffset = default)
    {
        Vector3 pos = CalculatePedestalPosition(slotIndex, totalSlots, DefaultRoomRadius, centerOffset);
        Vector3 dirToCenter = (centerOffset - pos).normalized;
        if (dirToCenter.sqrMagnitude < 0.001f) dirToCenter = Vector3.forward;
        return Quaternion.LookRotation(dirToCenter, Vector3.up);
    }

    /// <summary>
    /// Calculates ideal camera entrance perspective looking over the circular trophy showcase.
    /// </summary>
    public static (Vector3 position, Quaternion rotation) CalculateRoomEntranceCameraPose(Vector3 centerOffset = default, float radius = DefaultRoomRadius)
    {
        Vector3 pos = centerOffset + new Vector3(0f, 3.4f, -radius * 1.35f);
        Vector3 lookTarget = centerOffset + Vector3.up * 1.0f;
        Quaternion rot = Quaternion.LookRotation((lookTarget - pos).normalized, Vector3.up);
        return (pos, rot);
    }

    /// <summary>
    /// Calculates close-up cinematic inspection camera pose focusing on a specific vitrine.
    /// </summary>
    public static (Vector3 position, Quaternion rotation) CalculateVitrineFocusCameraPose(int slotIndex, int totalSlots = DefaultPedestalSlots, float radius = DefaultRoomRadius, Vector3 centerOffset = default)
    {
        Vector3 pedestalPos = CalculatePedestalPosition(slotIndex, totalSlots, radius, centerOffset);
        Vector3 outDir = (pedestalPos - centerOffset).normalized;
        if (outDir.sqrMagnitude < 0.001f) outDir = Vector3.back;

        // Camera positioned between center and pedestal, looking slightly downward at trophy crown
        Vector3 camPos = pedestalPos - outDir * 2.2f + Vector3.up * 1.1f;
        Vector3 trophyCenter = pedestalPos + Vector3.up * 0.95f;
        Quaternion rot = Quaternion.LookRotation((trophyCenter - camPos).normalized, Vector3.up);
        return (camPos, rot);
    }

    // ── Trophy Registration & State Sync ───────────────────────────────────────

    /// <summary>
    /// Registers or updates an unlocked achievement in the trophy room.
    /// Returns true if this is a newly registered trophy.
    /// </summary>
    public bool RegisterUnlock(string achievementId, string title, string description, string rawRarity = null)
    {
        if (string.IsNullOrEmpty(achievementId)) return false;

        TrophyRarityTier tier = ResolveRarityTier(achievementId, rawRarity);
        bool isNew = false;

        if (!_trophyMap.TryGetValue(achievementId, out TrophyEntry entry))
        {
            int slot = _trophiesList.Count % _totalSlots;
            entry = new TrophyEntry(achievementId, title, description, tier, slot);
            _trophyMap[achievementId] = entry;
            _trophiesList.Add(entry);
            isNew = true;
        }
        else
        {
            entry.title = title;
            entry.description = description;
            entry.tier = tier;
        }

        SaveToPlayerPrefs();
        if (isNew)
        {
            OnTrophyUnlocked?.Invoke(entry);
        }

        return isNew;
    }

    /// <summary>
    /// Synchronizes trophy showcase from game state achievements.
    /// </summary>
    public int SyncFromState(WorldGameState state)
    {
        if (state == null || state.achievements == null) return 0;

        int added = 0;
        foreach (var ach in state.achievements)
        {
            if (string.IsNullOrEmpty(ach.achievementId)) continue;
            if (!_trophyMap.ContainsKey(ach.achievementId))
            {
                if (RegisterUnlock(ach.achievementId, ach.label ?? ach.achievementId, "Unlocked achievement", null))
                {
                    added++;
                }
            }
        }

        return added;
    }

    /// <summary>
    /// Retrieves a trophy entry by achievement ID.
    /// </summary>
    public TrophyEntry GetTrophy(string achievementId)
    {
        if (string.IsNullOrEmpty(achievementId)) return null;
        _trophyMap.TryGetValue(achievementId, out TrophyEntry entry);
        return entry;
    }

    /// <summary>
    /// Returns read-only snapshot list of all unlocked trophies.
    /// </summary>
    public IReadOnlyList<TrophyEntry> GetAllTrophies() => _trophiesList;

    // ── Persistence ────────────────────────────────────────────────────────────

    /// <summary>
    /// Saves trophy room state to PlayerPrefs JSON.
    /// </summary>
    public void SaveToPlayerPrefs()
    {
        try
        {
            var data = new TrophyRoomSaveData
            {
                version = 1,
                lastVisitedUtc = DateTime.UtcNow.ToString("o"),
                trophies = new List<TrophyEntry>(_trophiesList)
            };

            string json = JsonUtility.ToJson(data, false);
            PlayerPrefs.SetString(PlayerPrefsKey, json);
            PlayerPrefs.Save();
        }
        catch (Exception ex)
        {
            Debug.LogError($"[TrophyRoomManager] Save failed: {ex.Message}");
        }
    }

    /// <summary>
    /// Loads trophy room state from PlayerPrefs JSON.
    /// </summary>
    public bool LoadFromPlayerPrefs()
    {
        if (!PlayerPrefs.HasKey(PlayerPrefsKey)) return false;

        try
        {
            string json = PlayerPrefs.GetString(PlayerPrefsKey, string.Empty);
            if (string.IsNullOrEmpty(json)) return false;

            var data = JsonUtility.FromJson<TrophyRoomSaveData>(json);
            if (data == null || data.trophies == null) return false;

            _trophyMap.Clear();
            _trophiesList.Clear();

            foreach (var t in data.trophies)
            {
                if (t != null && !string.IsNullOrEmpty(t.achievementId))
                {
                    _trophyMap[t.achievementId] = t;
                    _trophiesList.Add(t);
                }
            }

            return true;
        }
        catch (Exception ex)
        {
            Debug.LogError($"[TrophyRoomManager] Load failed: {ex.Message}");
            return false;
        }
    }

    /// <summary>
    /// Resets all trophy room state (useful for tests and debug resets).
    /// </summary>
    public void ClearState()
    {
        _trophyMap.Clear();
        _trophiesList.Clear();
        PlayerPrefs.DeleteKey(PlayerPrefsKey);
        PlayerPrefs.Save();
        DestroyRoomGeometry();
    }

    // ── 3D Scene Room Generation & Visuals ─────────────────────────────────────

    /// <summary>
    /// Constructs or refreshes the 3D showcase pavilion geometry in the scene.
    /// </summary>
    public void BuildRoomGeometry()
    {
        if (_roomRoot != null) DestroyRoomGeometry();

        _roomRoot = new GameObject("TrophyShowcaseRoom_Root");
        _roomRoot.transform.position = _roomCenter;

        // 1. Pavilion Floor Disc (Sleek dark marble / obsidian)
        var floor = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        floor.name = "ShowcaseFloor_Pavilion";
        floor.transform.SetParent(_roomRoot.transform, false);
        floor.transform.localPosition = new Vector3(0f, -0.1f, 0f);
        floor.transform.localScale = new Vector3(_roomRadius * 2.6f, 0.2f, _roomRadius * 2.6f);
        ApplyMaterial(floor.GetComponent<Renderer>(), new Color(0.06f, 0.08f, 0.12f), 0.6f, 0.75f);
        var floorCol = floor.GetComponent<Collider>();
        if (floorCol != null) Destroy(floorCol);

        // 2. Central Olympic Flame / Pedestal feature
        var centerFeature = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        centerFeature.name = "CentralPodium";
        centerFeature.transform.SetParent(_roomRoot.transform, false);
        centerFeature.transform.localPosition = new Vector3(0f, 0.35f, 0f);
        centerFeature.transform.localScale = new Vector3(2.4f, 0.7f, 2.4f);
        ApplyMaterial(centerFeature.GetComponent<Renderer>(), new Color(0.12f, 0.15f, 0.20f), 0.85f, 0.65f);
        var centerCol = centerFeature.GetComponent<Collider>();
        if (centerCol != null) Destroy(centerCol);

        // 3. Central Ambient Chandelier / Accent Light
        var lightGo = new GameObject("ShowcaseAmbientLight");
        lightGo.transform.SetParent(_roomRoot.transform, false);
        lightGo.transform.localPosition = new Vector3(0f, 5.0f, 0f);
        _roomAmbientPointLight = lightGo.AddComponent<Light>();
        _roomAmbientPointLight.type = LightType.Point;
        _roomAmbientPointLight.color = new Color(0.85f, 0.92f, 1.0f);
        _roomAmbientPointLight.range = _roomRadius * 3f;
        _roomAmbientPointLight.intensity = 2.2f;

        // 4. Pedestals Root
        _pedestalsRoot = new GameObject("PedestalsRoot");
        _pedestalsRoot.transform.SetParent(_roomRoot.transform, false);
        _spawnedPedestals.Clear();
        _spawnedTrophies.Clear();

        // 5. Populate Pedestals & Vitrines
        for (int i = 0; i < _totalSlots; i++)
        {
            Vector3 localPos = CalculatePedestalPosition(i, _totalSlots, _roomRadius, Vector3.zero);
            Quaternion localRot = CalculatePedestalRotation(i, _totalSlots, Vector3.zero);

            var pedGo = new GameObject($"Pedestal_Slot_{i:D2}");
            pedGo.transform.SetParent(_pedestalsRoot.transform, false);
            pedGo.transform.localPosition = localPos;
            pedGo.transform.localRotation = localRot;

            BuildPedestalAndVitrine(pedGo.transform, i);
            _spawnedPedestals.Add(pedGo);
        }

        _roomRoot.SetActive(IsRoomActive);
    }

    private void BuildPedestalAndVitrine(Transform parent, int slotIndex)
    {
        // 1. Pedestal Base Column (Dark metallic marble)
        var col = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        col.name = "PedestalColumn";
        col.transform.SetParent(parent, false);
        col.transform.localPosition = new Vector3(0f, 0.45f, 0f);
        col.transform.localScale = new Vector3(0.70f, 0.90f, 0.70f);
        ApplyMaterial(col.GetComponent<Renderer>(), new Color(0.10f, 0.12f, 0.16f), 0.75f, 0.60f);
        var colCol = col.GetComponent<Collider>();
        if (colCol != null) Destroy(colCol);

        // 2. Vitrine Glass Bell / Enclosure
        var glass = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        glass.name = "VitrineGlass";
        glass.transform.SetParent(parent, false);
        glass.transform.localPosition = new Vector3(0f, 1.35f, 0f);
        glass.transform.localScale = new Vector3(0.65f, 0.90f, 0.65f);
        ApplyMaterial(glass.GetComponent<Renderer>(), new Color(0.75f, 0.90f, 1.0f, 0.25f), 0.1f, 0.95f);
        var glassCol = glass.GetComponent<Collider>();
        if (glassCol != null) Destroy(glassCol);

        // 3. Vitrine Down-Spotlight
        var spotGo = new GameObject("VitrineSpotlight");
        spotGo.transform.SetParent(parent, false);
        spotGo.transform.localPosition = new Vector3(0f, 2.4f, 0f);
        spotGo.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
        var spot = spotGo.AddComponent<Light>();
        spot.type = LightType.Spot;
        spot.range = 3.5f;
        spot.spotAngle = 48f;
        spot.intensity = 1.2f;

        // Check if there is a trophy assigned to this slot
        TrophyEntry entry = null;
        if (slotIndex < _trophiesList.Count)
        {
            entry = _trophiesList[slotIndex];
        }

        if (entry != null)
        {
            TrophyVisualSpec spec = GetRarityVisualSpec(entry.tier);
            spot.color = spec.primaryColor;
            spot.intensity = spec.lightIntensity;

            // Spawn 3D trophy model
            var trophyGo = CreateTrophy3DModel(parent, entry, spec);
            _spawnedTrophies.Add(trophyGo);
        }
        else
        {
            // Empty / locked pedestal - soft neutral glow
            spot.color = new Color(0.3f, 0.4f, 0.5f);
            spot.intensity = 0.4f;

            // Holographic placeholder ring
            var holo = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            holo.name = "LockedPlaceholder";
            holo.transform.SetParent(parent, false);
            holo.transform.localPosition = new Vector3(0f, 0.98f, 0f);
            holo.transform.localScale = new Vector3(0.35f, 0.04f, 0.35f);
            ApplyMaterial(holo.GetComponent<Renderer>(), new Color(0.2f, 0.3f, 0.4f, 0.4f), 0.2f, 0.8f, new Color(0.05f, 0.1f, 0.15f));
            var hCol = holo.GetComponent<Collider>();
            if (hCol != null) Destroy(hCol);
            _spawnedTrophies.Add(holo);
        }
    }

    private GameObject CreateTrophy3DModel(Transform parent, TrophyEntry entry, TrophyVisualSpec spec)
    {
        var trophyRoot = new GameObject($"Trophy_{entry.tier}_{entry.achievementId}");
        trophyRoot.transform.SetParent(parent, false);
        trophyRoot.transform.localPosition = new Vector3(0f, 0.92f, 0f);
        trophyRoot.transform.localScale = Vector3.one * spec.scaleMultiplier;

        if (entry.tier == TrophyRarityTier.Diamond)
        {
            // Use faceted diamond trophy
            var mf = trophyRoot.AddComponent<MeshFilter>();
            var mr = trophyRoot.AddComponent<MeshRenderer>();
            mf.sharedMesh = ProceduralApparatusMeshFactory.CreateDiamondTrophyMesh();
            ApplyMaterial(mr, spec.primaryColor, spec.metallic, spec.smoothness, spec.emissionColor);
        }
        else
        {
            // Sculpted Olympic Cup
            var basePlinth = GameObject.CreatePrimitive(PrimitiveType.Cube);
            basePlinth.name = "Plinth";
            basePlinth.transform.SetParent(trophyRoot.transform, false);
            basePlinth.transform.localPosition = new Vector3(0f, 0.05f, 0f);
            basePlinth.transform.localScale = new Vector3(0.24f, 0.10f, 0.24f);
            ApplyMaterial(basePlinth.GetComponent<Renderer>(), new Color(0.12f, 0.12f, 0.15f), 0.8f, 0.5f);
            var pCol = basePlinth.GetComponent<Collider>();
            if (pCol != null) Destroy(pCol);

            var stem = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            stem.name = "Stem";
            stem.transform.SetParent(trophyRoot.transform, false);
            stem.transform.localPosition = new Vector3(0f, 0.22f, 0f);
            stem.transform.localScale = new Vector3(0.06f, 0.24f, 0.06f);
            ApplyMaterial(stem.GetComponent<Renderer>(), spec.primaryColor, spec.metallic, spec.smoothness, spec.emissionColor);
            var sCol = stem.GetComponent<Collider>();
            if (sCol != null) Destroy(sCol);

            var chalice = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            chalice.name = "Chalice";
            chalice.transform.SetParent(trophyRoot.transform, false);
            chalice.transform.localPosition = new Vector3(0f, 0.44f, 0f);
            chalice.transform.localScale = new Vector3(0.26f, 0.20f, 0.26f);
            ApplyMaterial(chalice.GetComponent<Renderer>(), spec.primaryColor, spec.metallic, spec.smoothness, spec.emissionColor);
            var cCol = chalice.GetComponent<Collider>();
            if (cCol != null) Destroy(cCol);
        }

        // Add subtle rotation animation
        var rotator = trophyRoot.AddComponent<TrophyRotator>();
        rotator.rpm = spec.spinSpeedRpm;

        return trophyRoot;
    }

    private static void ApplyMaterial(Renderer r, Color baseColor, float metallic, float smoothness, Color? emission = null)
    {
        if (r == null) return;
        Shader s = Shader.Find("Universal Render Pipeline/Lit");
        if (s == null) s = Shader.Find("Standard");
        var mat = (s != null) ? new Material(s) : new Material(Shader.Find("Sprites/Default"));

        if (mat.HasProperty("_BaseColor")) mat.SetColor("_BaseColor", baseColor);
        else if (mat.HasProperty("_Color")) mat.SetColor("_Color", baseColor);

        if (mat.HasProperty("_Metallic")) mat.SetFloat("_Metallic", metallic);
        if (mat.HasProperty("_Smoothness")) mat.SetFloat("_Smoothness", smoothness);

        if (emission.HasValue && emission.Value != Color.black)
        {
            if (mat.HasProperty("_EmissionColor"))
            {
                mat.EnableKeyword("_EMISSION");
                mat.SetColor("_EmissionColor", emission.Value);
            }
        }

        r.sharedMaterial = mat;
    }

    private void DestroyRoomGeometry()
    {
        if (_roomRoot != null)
        {
            Destroy(_roomRoot);
            _roomRoot = null;
        }
        _spawnedPedestals.Clear();
        _spawnedTrophies.Clear();
    }

    // ── Transition: Stadium ↔ Trophy Room ──────────────────────────────────────

    /// <summary>
    /// Enters the 3D Trophy Showcase Room with smooth transition.
    /// </summary>
    public void EnterTrophyRoom(Camera mainCamera = null)
    {
        if (IsRoomActive) return;

        BuildRoomGeometry();
        IsRoomActive = true;
        if (_roomRoot != null) _roomRoot.SetActive(true);

        // Position camera
        if (mainCamera == null) mainCamera = Camera.main;
        _previousStadiumCamera = mainCamera;

        if (_previousStadiumCamera != null)
        {
            _savedCameraPos = _previousStadiumCamera.transform.position;
            _savedCameraRot = _previousStadiumCamera.transform.rotation;

            var (camPos, camRot) = CalculateRoomEntranceCameraPose(_roomCenter, _roomRadius);
            _previousStadiumCamera.transform.position = camPos;
            _previousStadiumCamera.transform.rotation = camRot;
        }

        OnTrophyRoomToggled?.Invoke(true);
    }

    /// <summary>
    /// Exits the trophy room and restores the stadium view.
    /// </summary>
    public void ExitTrophyRoom()
    {
        if (!IsRoomActive) return;

        IsRoomActive = false;
        if (_roomRoot != null) _roomRoot.SetActive(false);

        if (_previousStadiumCamera != null)
        {
            _previousStadiumCamera.transform.position = _savedCameraPos;
            _previousStadiumCamera.transform.rotation = _savedCameraRot;
        }

        OnTrophyRoomToggled?.Invoke(false);
    }

    /// <summary>
    /// Toggles between trophy showcase room and active race view.
    /// </summary>
    public void ToggleTrophyRoom(Camera mainCamera = null)
    {
        if (IsRoomActive) ExitTrophyRoom();
        else EnterTrophyRoom(mainCamera);
    }

    // ── Unlock Cinematic & Confetti ────────────────────────────────────────────

    /// <summary>
    /// Plays celebratory fly-to cinematic towards the trophy vitrine with confetti.
    /// </summary>
    public void PlayUnlockCinematic(string achievementId, Action onComplete = null)
    {
        if (string.IsNullOrEmpty(achievementId))
        {
            onComplete?.Invoke();
            return;
        }

        if (!_trophyMap.TryGetValue(achievementId, out TrophyEntry entry))
        {
            onComplete?.Invoke();
            return;
        }

        StartCoroutine(UnlockCinematicCoroutine(entry, onComplete));
    }

    private IEnumerator UnlockCinematicCoroutine(TrophyEntry entry, Action onComplete)
    {
        OnUnlockCinematicStarted?.Invoke(entry.achievementId);

        if (!IsRoomActive)
        {
            EnterTrophyRoom();
        }

        int slot = entry.pedestalSlotIndex;
        Vector3 pedestalWorldPos = CalculatePedestalPosition(slot, _totalSlots, _roomRadius, _roomCenter);
        var (targetCamPos, targetCamRot) = CalculateVitrineFocusCameraPose(slot, _totalSlots, _roomRadius, _roomCenter);

        Camera cam = _previousStadiumCamera ?? Camera.main;
        if (cam != null)
        {
            Vector3 startPos = cam.transform.position;
            Quaternion startRot = cam.transform.rotation;
            float duration = 1.4f;
            float elapsed = 0f;

            while (elapsed < duration)
            {
                elapsed += Time.unscaledDeltaTime;
                float t = Mathf.SmoothStep(0f, 1f, elapsed / duration);
                cam.transform.position = Vector3.Lerp(startPos, targetCamPos, t);
                cam.transform.rotation = Quaternion.Slerp(startRot, targetCamRot, t);
                yield return null;
            }

            cam.transform.position = targetCamPos;
            cam.transform.rotation = targetCamRot;
        }

        // Trigger celebratory confetti around pedestal
        CrowdReactionManager.Instance?.TriggerVictoryConfetti(pedestalWorldPos, 160);

        // Vitrine pedestal rise / scale effect if trophy spawned
        if (slot >= 0 && slot < _spawnedTrophies.Count)
        {
            var tGo = _spawnedTrophies[slot];
            if (tGo != null)
            {
                Vector3 originalScale = tGo.transform.localScale;
                tGo.transform.localScale = Vector3.zero;
                float riseDuration = 0.8f;
                float riseElapsed = 0f;

                while (riseElapsed < riseDuration)
                {
                    riseElapsed += Time.unscaledDeltaTime;
                    float st = riseElapsed / riseDuration;
                    // Elastic overshoot easing
                    float overshoot = Mathf.Sin(st * Mathf.PI * 0.5f) + 0.15f * Mathf.Sin(st * Mathf.PI * 2f);
                    tGo.transform.localScale = originalScale * Mathf.Clamp01(overshoot);
                    yield return null;
                }

                tGo.transform.localScale = originalScale;
            }
        }

        entry.isNewUnlock = false;
        SaveToPlayerPrefs();

        yield return new WaitForSecondsRealtime(1.2f);

        OnUnlockCinematicCompleted?.Invoke(entry.achievementId);
        onComplete?.Invoke();
    }
}

/// <summary>
/// Lightweight component to rotate showcase trophies slowly in their vitrines.
/// </summary>
public sealed class TrophyRotator : MonoBehaviour
{
    public float rpm = 2.0f;

    private void Update()
    {
        float degPerSec = rpm * 6.0f;
        transform.Rotate(Vector3.up, degPerSec * Time.deltaTime, Space.Self);
    }
}
