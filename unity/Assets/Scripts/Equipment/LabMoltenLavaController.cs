using UnityEngine;

[RequireComponent(typeof(Renderer))]
public class LabMoltenLavaController : MonoBehaviour
{
    [Header("Rychlost proudu viskózní lávy a krusty")]
    public Vector2 magmaFlowSpeedUV = new Vector2(0.0f, -0.045f);
    public Vector2 crustDriftSpeedUV = new Vector2(0.008f, -0.018f);

    [Header("Termální záření (Blackbody 1100 °C HDR Emission)")]
    [ColorUsage(true, true)]
    public Color coreMagmaEmissionColor = new Color(4.5f, 1.25f, 0.12f, 1f);
    public float pulseFrequency = 1.6f;

    [Header("Sálavé světlo na stěny laboratoře a žhavé jiskry")]
    public Light[] lavaGlowPointLights;
    public ParticleSystem risingEmbersAndHeatSmoke;

    [Header("Termální vliv na atleta v blízkosti lávy")]
    public TrackAndFieldAthleteFX nearbyAthleteFX;
    public float heatRadiationRadiusMeters = 12f;

    private Material _lavaMat;
    private Vector2 _uvMagma;
    private Vector2 _uvCrust;

    public Vector2 UVMagma => _uvMagma;
    public Vector2 UVCrust => _uvCrust;
    public Material LavaMaterial => _lavaMat;

    private static readonly int BaseMapStId = Shader.PropertyToID("_BaseMap_ST");
    private static readonly int MainTexStId = Shader.PropertyToID("_MainTex_ST");
    private static readonly int DetailMapStId = Shader.PropertyToID("_DetailAlbedoMap_ST");
    private static readonly int EmissionColorId = Shader.PropertyToID("_EmissionColor");

    private void Awake()
    {
        Renderer r = GetComponent<Renderer>();
        if (r != null)
        {
            _lavaMat = r.material;
            if (_lavaMat != null)
                _lavaMat.EnableKeyword("_EMISSION");
        }
    }

    private void Update()
    {
        UpdateMoltenFlowAndThermalGlow();
        ApplyRadiantHeatToNearbyAthlete();
    }

    public void UpdateMoltenFlowAndThermalGlow()
    {
        if (_lavaMat == null)
        {
            Renderer r = GetComponent<Renderer>();
            if (r != null)
            {
                _lavaMat = r.material;
                if (_lavaMat != null) _lavaMat.EnableKeyword("_EMISSION");
            }
        }
        if (_lavaMat == null) return;

        _uvMagma += magmaFlowSpeedUV * Time.deltaTime;
        _uvCrust += crustDriftSpeedUV * Time.deltaTime;

        _lavaMat.SetVector(BaseMapStId, new Vector4(2f, 6f, _uvMagma.x, _uvMagma.y));
        _lavaMat.SetVector(MainTexStId, new Vector4(2f, 6f, _uvMagma.x, _uvMagma.y));
        _lavaMat.SetVector(DetailMapStId, new Vector4(3f, 8f, _uvCrust.x, _uvCrust.y));

        // Pulzování žáru lávy pomocí Perlinova šumu
        float heatNoise = Mathf.PerlinNoise(Time.time * pulseFrequency, 0.42f);
        float intensityMult = Mathf.Lerp(0.82f, 1.35f, heatNoise);

        _lavaMat.SetColor(EmissionColorId, coreMagmaEmissionColor * intensityMult);

        if (lavaGlowPointLights != null)
        {
            foreach (Light l in lavaGlowPointLights)
            {
                if (l != null)
                    l.intensity = Mathf.Lerp(2.8f, 4.6f, heatNoise);
            }
        }
    }

    public void ApplyRadiantHeatToNearbyAthlete()
    {
        if (nearbyAthleteFX == null) return;

        float dist = Vector3.Distance(transform.position, nearbyAthleteFX.transform.position);
        if (dist < heatRadiationRadiusMeters)
        {
            // Sálavé horko z lávy rychle zvyšuje pocení a lesk kůže atleta!
            float heatFactor = 1f - (dist / heatRadiationRadiusMeters);
            nearbyAthleteFX.sweatLevel = Mathf.Clamp01(nearbyAthleteFX.sweatLevel + heatFactor * 0.08f * Time.deltaTime);
        }
    }
}
