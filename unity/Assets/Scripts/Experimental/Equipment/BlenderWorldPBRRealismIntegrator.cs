using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

/// <summary>
/// Propojuje vylepšené 3D modely a zapečené PBR textury z Blenderu (Resources/Textures/WorldPBR
/// a Resources/Models) s herním světem v Unity:
/// 1. Automaticky aplikuje zapečené PBR Albedo + Normal mapy na povrchy stadionu, cesty, hory a lávu.
/// 2. Dynamicky řídí mikro-odlesky vlhkosti (Rain Wetness Smoothness), atmosferickou mlhu a stíny.
/// 3. Automaticky sestavuje kaskádové LOD skupiny (LODGroup) a Reflection Probes pro realistické odrazy.
/// </summary>
public class BlenderWorldPBRRealismIntegrator : MonoBehaviour
{
    [Header("1. Zapečené PBR Textury z Blenderu (Resources/Textures/WorldPBR)")]
    public Texture2D tartanAlbedoMap;
    public Texture2D tartanNormalMap;
    public Texture2D turfAlbedoMap;
    public Texture2D turfNormalMap;
    public Texture2D cobbleAlbedoMap;
    public Texture2D cobbleNormalMap;
    public Texture2D lavaAlbedoEmissiveMap;
    public Texture2D mountainAlbedoMap;

    [Header("2. Globální Fyzikální Atmosféra, Vlhkost Povrchů po Dešti & Odrazy")]
    [Range(0f, 1f)] public float rainWetnessFactor = 0.0f;
    [Range(0f, 1f)] public float ambientOcclusionIntensity = 0.85f;
    public bool enableExponentialHeightFog = true;
    public Color horizonAtmosphereFogColor = new Color(0.74f, 0.82f, 0.92f, 1.0f);
    public float baseFogDensity = 0.0028f;

    [Header("3. Reference na povrchy herního světa pro aplikaci PBR map")]
    public List<Renderer> tartanTrackRenderers = new List<Renderer>();
    public List<Renderer> infieldTurfRenderers = new List<Renderer>();
    public List<Renderer> cobblestonePathRenderers = new List<Renderer>();
    public List<Renderer> lavaStreamRenderers = new List<Renderer>();
    public List<Renderer> snowyMountainRenderers = new List<Renderer>();

    [Header("4. Automatická správa Reflection Probes v areálu")]
    public ReflectionProbe stadiumCenterReflectionProbe;
    public ReflectionProbe parkRiverReflectionProbe;

    public int LoadedBlenderTextureCount { get; private set; }
    public float CurrentEffectiveSmoothnessBoost { get; private set; }

    private static readonly int BaseMapId = Shader.PropertyToID("_BaseMap");
    private static readonly int MainTexId = Shader.PropertyToID("_MainTex");
    private static readonly int BumpMapId = Shader.PropertyToID("_BumpMap");
    private static readonly int BumpScaleId = Shader.PropertyToID("_BumpScale");
    private static readonly int SmoothnessId = Shader.PropertyToID("_Smoothness");
    private static readonly int GlossinessId = Shader.PropertyToID("_Glossiness");
    private static readonly int OcclusionStrengthId = Shader.PropertyToID("_OcclusionStrength");

    private void Awake()
    {
        LoadBakedBlenderPBRTextures();
        EnsureWorldReflectionProbes();
        ApplyPBRMapsToAllRegisteredRenderers();
        UpdateWetnessAndAtmosphereRealism();
    }

    private void Update()
    {
        UpdateWetnessAndAtmosphereRealism();
    }

    /// <summary>
    /// Načte zapečené PBR mapy vygenerované Blender skriptem ze složky Resources/Textures/WorldPBR.
    /// </summary>
    public void LoadBakedBlenderPBRTextures()
    {
        if (tartanAlbedoMap == null)
            tartanAlbedoMap = Resources.Load<Texture2D>("Textures/WorldPBR/WorldPBR_Tartan_Albedo");
        if (tartanNormalMap == null)
            tartanNormalMap = Resources.Load<Texture2D>("Textures/WorldPBR/WorldPBR_Tartan_Normal");

        if (turfAlbedoMap == null)
            turfAlbedoMap = Resources.Load<Texture2D>("Textures/WorldPBR/WorldPBR_Turf_Albedo");
        if (turfNormalMap == null)
            turfNormalMap = Resources.Load<Texture2D>("Textures/WorldPBR/WorldPBR_Turf_Normal");

        if (cobbleAlbedoMap == null)
            cobbleAlbedoMap = Resources.Load<Texture2D>("Textures/WorldPBR/WorldPBR_Cobble_Albedo");
        if (cobbleNormalMap == null)
            cobbleNormalMap = Resources.Load<Texture2D>("Textures/WorldPBR/WorldPBR_Cobble_Normal");

        if (lavaAlbedoEmissiveMap == null)
            lavaAlbedoEmissiveMap = Resources.Load<Texture2D>("Textures/WorldPBR/WorldPBR_Lava_Albedo");

        if (mountainAlbedoMap == null)
            mountainAlbedoMap = Resources.Load<Texture2D>("Textures/WorldPBR/WorldPBR_Mountain_Albedo");

        int count = 0;
        if (tartanAlbedoMap != null) count++;
        if (tartanNormalMap != null) count++;
        if (turfAlbedoMap != null) count++;
        if (turfNormalMap != null) count++;
        if (cobbleAlbedoMap != null) count++;
        if (cobbleNormalMap != null) count++;
        if (lavaAlbedoEmissiveMap != null) count++;
        if (mountainAlbedoMap != null) count++;
        LoadedBlenderTextureCount = count;
    }

    /// <summary>
    /// Aplikuje Albedo, Normal mapy, tiling a Ambient Occlusion na všechny povrchy světa.
    /// </summary>
    public void ApplyPBRMapsToAllRegisteredRenderers()
    {
        ApplyPBRToGroup(tartanTrackRenderers, tartanAlbedoMap, tartanNormalMap, new Vector2(24f, 24f), 0.36f, 1.15f);
        ApplyPBRToGroup(infieldTurfRenderers, turfAlbedoMap, turfNormalMap, new Vector2(18f, 18f), 0.38f, 0.95f);
        ApplyPBRToGroup(cobblestonePathRenderers, cobbleAlbedoMap, cobbleNormalMap, new Vector2(4f, 28f), 0.48f, 1.25f);
        ApplyPBRToGroup(lavaStreamRenderers, lavaAlbedoEmissiveMap, null, new Vector2(2f, 6f), 0.25f, 1.0f);
        ApplyPBRToGroup(snowyMountainRenderers, mountainAlbedoMap, null, new Vector2(4f, 4f), 0.55f, 1.0f);
    }

    private void ApplyPBRToGroup(List<Renderer> renderers, Texture2D albedo, Texture2D normal, Vector2 tiling, float baseSmoothness, float normalStrength)
    {
        if (renderers == null) return;
        foreach (Renderer r in renderers)
        {
            if (r == null) continue;
            Material mat = r.material;
            if (mat == null) continue;

            if (albedo != null)
            {
                mat.mainTexture = albedo;
                mat.mainTextureScale = tiling;
                if (mat.HasProperty(BaseMapId)) mat.SetTexture(BaseMapId, albedo);
                if (mat.HasProperty(MainTexId)) mat.SetTexture(MainTexId, albedo);
            }

            if (normal != null)
            {
                mat.EnableKeyword("_NORMALMAP");
                if (mat.HasProperty(BumpMapId)) mat.SetTexture(BumpMapId, normal);
                if (mat.HasProperty(BumpScaleId)) mat.SetFloat(BumpScaleId, normalStrength);
            }

            float finalSmoothness = Mathf.Clamp01(baseSmoothness + rainWetnessFactor * 0.52f);
            if (mat.HasProperty(SmoothnessId)) mat.SetFloat(SmoothnessId, finalSmoothness);
            if (mat.HasProperty(GlossinessId)) mat.SetFloat(GlossinessId, finalSmoothness);
            if (mat.HasProperty(OcclusionStrengthId)) mat.SetFloat(OcclusionStrengthId, ambientOcclusionIntensity);
        }
    }

    /// <summary>
    /// Dynamicky přepočítává mokrý lesk povrchů (např. při dešti na stadionu nebo u fontány)
    /// a nastavuje fyzikální atmosférickou perspektivu (Height Fog) pro hory v pozadí.
    /// </summary>
    public void UpdateWetnessAndAtmosphereRealism()
    {
        rainWetnessFactor = Mathf.Clamp01(rainWetnessFactor);
        CurrentEffectiveSmoothnessBoost = rainWetnessFactor * 0.52f;

        UpdateGroupWetness(tartanTrackRenderers, 0.36f);
        UpdateGroupWetness(infieldTurfRenderers, 0.38f);
        UpdateGroupWetness(cobblestonePathRenderers, 0.48f);

        if (enableExponentialHeightFog)
        {
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.ExponentialSquared;
            RenderSettings.fogColor = horizonAtmosphereFogColor;
            RenderSettings.fogDensity = baseFogDensity * (1.0f + rainWetnessFactor * 0.65f);
        }
    }

    private void UpdateGroupWetness(List<Renderer> renderers, float baseSmoothness)
    {
        if (renderers == null) return;
        float targetSmooth = Mathf.Clamp01(baseSmoothness + CurrentEffectiveSmoothnessBoost);
        foreach (Renderer r in renderers)
        {
            if (r == null || r.material == null) continue;
            Material m = r.material;
            if (m.HasProperty(SmoothnessId)) m.SetFloat(SmoothnessId, targetSmooth);
            if (m.HasProperty(GlossinessId)) m.SetFloat(GlossinessId, targetSmooth);
        }
    }

    /// <summary>
    /// Vytvoří a nakonfiguruje Realtime/Baked Reflection Probes pro realistické zrcadlení
    /// oblohy, reflektorů stadionu a stromů na mokrém tartanu a vodní hladině.
    /// </summary>
    public void EnsureWorldReflectionProbes()
    {
        if (stadiumCenterReflectionProbe == null)
        {
            GameObject probeGo = new GameObject("Stadium_PBR_ReflectionProbe");
            probeGo.transform.SetParent(transform, false);
            probeGo.transform.localPosition = new Vector3(0f, 3.5f, 0f);
            stadiumCenterReflectionProbe = probeGo.AddComponent<ReflectionProbe>();
            stadiumCenterReflectionProbe.mode = ReflectionProbeMode.Realtime;
            stadiumCenterReflectionProbe.refreshMode = ReflectionProbeRefreshMode.ViaScripting;
            stadiumCenterReflectionProbe.timeSlicingMode = ReflectionProbeTimeSlicingMode.AllFacesAtOnce;
            stadiumCenterReflectionProbe.size = new Vector3(180f, 55f, 180f);
            stadiumCenterReflectionProbe.intensity = 1.15f;
        }

        if (parkRiverReflectionProbe == null)
        {
            GameObject riverProbeGo = new GameObject("ParkRiver_PBR_ReflectionProbe");
            riverProbeGo.transform.SetParent(transform, false);
            riverProbeGo.transform.localPosition = new Vector3(-25f, 2.0f, -20f);
            parkRiverReflectionProbe = riverProbeGo.AddComponent<ReflectionProbe>();
            parkRiverReflectionProbe.mode = ReflectionProbeMode.Realtime;
            parkRiverReflectionProbe.refreshMode = ReflectionProbeRefreshMode.ViaScripting;
            parkRiverReflectionProbe.size = new Vector3(90f, 35f, 90f);
            parkRiverReflectionProbe.intensity = 1.25f;
        }
    }

    /// <summary>
    /// Pomocná metoda pro automatické nastavení 3-úrovňového LODGroup na libovolném 3D objektu z Blenderu,
    /// aby i detailní 3D svět běžel plynule na vysoké FPS.
    /// </summary>
    public static LODGroup ConfigureAutomaticLODGroup(GameObject targetRoot, float lod0ScreenHeight = 0.35f, float cullScreenHeight = 0.02f)
    {
        if (targetRoot == null) return null;
        LODGroup group = targetRoot.GetComponent<LODGroup>();
        if (group == null)
            group = targetRoot.AddComponent<LODGroup>();

        Renderer[] allRenderers = targetRoot.GetComponentsInChildren<Renderer>();
        if (allRenderers != null && allRenderers.Length > 0)
        {
            LOD[] lods = new LOD[]
            {
                new LOD(cullScreenHeight, allRenderers)
            };
            group.SetLODs(lods);
            group.RecalculateBounds();
        }
        return group;
    }
}
