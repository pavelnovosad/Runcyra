using System.Collections.Generic;
using UnityEngine;

[RequireComponent(typeof(Renderer))]
public class OlympicParkFlowingWater : MonoBehaviour
{
    [Header("Rychlost a směr proudu řeky v parku")]
    public Vector2 primaryFlowVelocityUV = new Vector2(0f, -0.18f);
    public Vector2 secondaryRippleVelocityUV = new Vector2(0.04f, -0.11f);
    public Vector3 worldStreamDirection = Vector3.forward;
    public float streamSpeedMetersPerSec = 1.4f;

    [Header("Optické vlastnosti vody (Odlesky a hloubka)")]
    [Range(0.80f, 0.99f)] public float waterSmoothness = 0.96f;
    [Range(0.1f, 2.0f)] public float normalWaveStrength = 0.65f;

    [Header("Objekty plovoucí na hladině (spadané listí, bójky)")]
    public List<Transform> floatingObjects = new List<Transform>();

    private Renderer _waterRenderer;
    private Material _waterMaterialInstance;
    private Vector2 _uvOffset1;
    private Vector2 _uvOffset2;

    public Vector2 UVOffset1 => _uvOffset1;
    public Vector2 UVOffset2 => _uvOffset2;

    private static readonly int BaseMapStId = Shader.PropertyToID("_BaseMap_ST");
    private static readonly int MainTexStId = Shader.PropertyToID("_MainTex_ST");
    private static readonly int DetailMapStId = Shader.PropertyToID("_DetailAlbedoMap_ST");
    private static readonly int BumpScaleId = Shader.PropertyToID("_BumpScale");
    private static readonly int SmoothnessId = Shader.PropertyToID("_Smoothness");

    private void Awake()
    {
        _waterRenderer = GetComponent<Renderer>();
        if (_waterRenderer != null)
            _waterMaterialInstance = _waterRenderer.material;
    }

    private void Update()
    {
        AnimateWaterSurfaceScroll();
        SimulateFloatingBuoyancyAndDrift();
    }

    public void AnimateWaterSurfaceScroll()
    {
        if (_waterMaterialInstance == null)
        {
            if (_waterRenderer == null) _waterRenderer = GetComponent<Renderer>();
            if (_waterRenderer != null) _waterMaterialInstance = _waterRenderer.material;
        }
        if (_waterMaterialInstance == null) return;

        _uvOffset1 += primaryFlowVelocityUV * Time.deltaTime;
        _uvOffset2 += secondaryRippleVelocityUV * Time.deltaTime;

        // Posun primární a sekundární mapy vln (vytváří neustále se měnící strukturu tekoucí vody)
        Vector4 st1 = new Vector4(4f, 12f, _uvOffset1.x, _uvOffset1.y);
        Vector4 st2 = new Vector4(8f, 20f, _uvOffset2.x, _uvOffset2.y);

        _waterMaterialInstance.SetVector(BaseMapStId, st1);
        _waterMaterialInstance.SetVector(MainTexStId, st1);
        _waterMaterialInstance.SetVector(DetailMapStId, st2);
        _waterMaterialInstance.SetFloat(BumpScaleId, normalWaveStrength);
        _waterMaterialInstance.SetFloat(SmoothnessId, waterSmoothness);
    }

    /// <summary>
    /// Pohupuje objekty na hladině a unáší je ve směru proudu řeky.
    /// </summary>
    public void SimulateFloatingBuoyancyAndDrift()
    {
        float time = Time.time;
        float waterSurfaceY = transform.position.y;

        foreach (Transform floater in floatingObjects)
        {
            if (floater == null) continue;

            Vector3 pos = floater.position;
            // Jemné pohupování na vlnkách + posun po proudu
            float bobbing = Mathf.Sin(time * 2.8f + pos.x * 1.5f + pos.z * 1.2f) * 0.025f;
            pos += worldStreamDirection.normalized * (streamSpeedMetersPerSec * Time.deltaTime);
            pos.y = waterSurfaceY + bobbing;

            floater.position = pos;
        }
    }
}
