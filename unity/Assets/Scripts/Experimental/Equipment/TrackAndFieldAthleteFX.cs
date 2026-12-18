using System.Collections.Generic;
using UnityEngine;

[RequireComponent(typeof(RuntimeEquipmentSystem))]
public class TrackAndFieldAthleteFX : MonoBehaviour
{
    public enum AthleticDiscipline
    {
        SprintOrJump_NoProp,
        Relay_Baton,
        Javelin_Throw,
        ShotPut_Throw,
        Discus_Throw,
        PoleVault
    }

    [Header("Fyziologie a povrchové efekty (0 = čerstvý, 1 = maximum)")]
    [Range(0f, 1f)] public float sweatLevel = 0f;     // Lesk kůže + ztmavení propoceného dresu
    [Range(0f, 1f)] public float fatigueLevel = 0f;   // Rychlost a hloubka oddechování (Breath_Heavy)
    [Range(0f, 1f)] public float effortLevel = 0f;    // Zatnutí svalů při odhodu nebo odrazu (Flex_Effort)
    [Range(0f, 1f)] public float sandDirtLevel = 0f;  // Písek po dopadu do doskočiště (skok daleký)
    [Range(0f, 1f)] public float chalkHandsLevel = 0f;// Bílé magnézium na dlaních (koule, oštěp, tyč)

    [Header("Úchytné body v dlaních (z Blenderu)")]
    public Transform rightHandPropSocket; // Prop_Hand.R
    public Transform leftHandPropSocket;  // Prop_Hand.L

    [Header("Prefaby sportovního náčiní")]
    public GameObject relayBatonPrefab;
    public GameObject javelinPrefab;
    public GameObject shotPutPrefab;
    public GameObject discusPrefab;
    public GameObject vaultingPolePrefab;

    [Header("Nastavení vzhledu potu a písku")]
    public Color drySkinTint = Color.white;
    public Color sandyTint = new Color(0.86f, 0.78f, 0.62f, 1f);
    public Color sweatyJerseyTint = new Color(0.65f, 0.65f, 0.68f, 1f);

    private RuntimeEquipmentSystem _equipmentSystem;
    private MaterialPropertyBlock _skinPropBlock;
    private MaterialPropertyBlock _garmentPropBlock;
    private GameObject _currentSpawnedProp;
    private float _breathTimer;

    // Shader property IDs (podporuje Built-in Standard i URP Lit shader)
    private static readonly int SmoothnessId = Shader.PropertyToID("_Smoothness");
    private static readonly int GlossinessId = Shader.PropertyToID("_Glossiness");
    private static readonly int BaseColorId = Shader.PropertyToID("_BaseColor");
    private static readonly int MainColorId = Shader.PropertyToID("_Color");

    private void Awake()
    {
        _equipmentSystem = GetComponent<RuntimeEquipmentSystem>();
        _skinPropBlock = new MaterialPropertyBlock();
        _garmentPropBlock = new MaterialPropertyBlock();
    }

    private void Update()
    {
        UpdateBreathingAndMuscleFlex();
        UpdateSweatAndSandShaders();
    }

    /// <summary>
    /// Řídí frekvenci dýchání podle únavy po sprintu a zatnutí svalů při odrazu/odhodu.
    /// </summary>
    public void UpdateBreathingAndMuscleFlex()
    {
        if (_equipmentSystem == null)
            _equipmentSystem = GetComponent<RuntimeEquipmentSystem>();
        if (_equipmentSystem == null) return;

        // Frekvence dechu roste s únavou (od klidových 0.3 Hz až po 2.2 Hz po sprintu na 400 m)
        float breathFrequency = Mathf.Lerp(0.35f, 2.2f, fatigueLevel);
        _breathTimer += Time.deltaTime * breathFrequency * Mathf.PI * 2f;

        // Hloubka nádechu (0 až 100 pro BlendShape)
        float breathWeight = ((Mathf.Sin(_breathTimer) + 1f) * 0.5f) * Mathf.Lerp(15f, 100f, fatigueLevel);
        float flexWeight = effortLevel * 100f;

        foreach (SkinnedMeshRenderer smr in _equipmentSystem.GetAllActiveRenderers())
        {
            if (smr == null || smr.sharedMesh == null) continue;

            int breathIdx = smr.sharedMesh.GetBlendShapeIndex("Breath_Heavy");
            if (breathIdx != -1) smr.SetBlendShapeWeight(breathIdx, breathWeight);

            int flexIdx = smr.sharedMesh.GetBlendShapeIndex("Flex_Effort");
            if (flexIdx != -1) smr.SetBlendShapeWeight(flexIdx, flexWeight);
        }
    }

    /// <summary>
    /// Plynule mění lesk zpocené kůže, ztmavení propoceného dresu a nános písku přes MaterialPropertyBlock.
    /// </summary>
    public void UpdateSweatAndSandShaders()
    {
        if (_equipmentSystem == null)
            _equipmentSystem = GetComponent<RuntimeEquipmentSystem>();
        if (_equipmentSystem == null) return;

        if (_skinPropBlock == null) _skinPropBlock = new MaterialPropertyBlock();
        if (_garmentPropBlock == null) _garmentPropBlock = new MaterialPropertyBlock();

        SkinnedMeshRenderer bodySmr = _equipmentSystem.baseBodyRenderer;
        if (bodySmr != null)
        {
            bodySmr.GetPropertyBlock(_skinPropBlock);

            // Suchá kůže má Smoothness ~0.38, plně zpocená kůže po závodě ~0.88 (lesklé odlesky stadionu),
            // zatímco písek z doskočiště povrch naopak zmatní (~0.20)
            float targetSkinSmoothness = Mathf.Lerp(0.38f, 0.88f, sweatLevel);
            targetSkinSmoothness = Mathf.Lerp(targetSkinSmoothness, 0.20f, sandDirtLevel);

            Color skinColor = Color.Lerp(drySkinTint, sandyTint, sandDirtLevel * 0.45f);

            _skinPropBlock.SetFloat(SmoothnessId, targetSkinSmoothness);
            _skinPropBlock.SetFloat(GlossinessId, targetSkinSmoothness);
            _skinPropBlock.SetColor(BaseColorId, skinColor);
            _skinPropBlock.SetColor(MainColorId, skinColor);

            bodySmr.SetPropertyBlock(_skinPropBlock);
        }

        // Oblečení (dres a šortky při propocení mírně ztmavnou a při dopadu do písku chytí pískový nádech)
        foreach (SkinnedMeshRenderer smr in _equipmentSystem.GetAllActiveRenderers())
        {
            if (smr == null || smr == bodySmr) continue;

            smr.GetPropertyBlock(_garmentPropBlock);
            Color fabricTint = Color.Lerp(Color.white, sweatyJerseyTint, sweatLevel * 0.6f);
            fabricTint = Color.Lerp(fabricTint, sandyTint, sandDirtLevel * 0.55f);

            _garmentPropBlock.SetColor(BaseColorId, fabricTint);
            _garmentPropBlock.SetColor(MainColorId, fabricTint);
            smr.SetPropertyBlock(_garmentPropBlock);
        }
    }

    /// <summary>
    /// Připraví atleta na konkrétní disciplínu (vloží do ruky oštěp, kouli, disk, tyč nebo kolík a nanese magnézium).
    /// </summary>
    public void SetupDiscipline(AthleticDiscipline discipline)
    {
        if (_currentSpawnedProp != null)
            Destroy(_currentSpawnedProp);

        GameObject prefabToSpawn = null;
        switch (discipline)
        {
            case AthleticDiscipline.Relay_Baton:
                prefabToSpawn = relayBatonPrefab;
                chalkHandsLevel = 0f;
                break;
            case AthleticDiscipline.Javelin_Throw:
                prefabToSpawn = javelinPrefab;
                chalkHandsLevel = 1f;
                break;
            case AthleticDiscipline.ShotPut_Throw:
                prefabToSpawn = shotPutPrefab;
                chalkHandsLevel = 1f;
                break;
            case AthleticDiscipline.Discus_Throw:
                prefabToSpawn = discusPrefab;
                chalkHandsLevel = 1f;
                break;
            case AthleticDiscipline.PoleVault:
                prefabToSpawn = vaultingPolePrefab;
                chalkHandsLevel = 1f;
                break;
            default:
                chalkHandsLevel = 0f;
                break;
        }

        if (prefabToSpawn != null && rightHandPropSocket != null)
        {
            _currentSpawnedProp = Instantiate(prefabToSpawn, rightHandPropSocket);
            _currentSpawnedProp.transform.localPosition = Vector3.zero;
            _currentSpawnedProp.transform.localRotation = Quaternion.identity;
        }
    }

    /// <summary>
    /// Zavolej v okamžiku vypuštění oštěpu/koule/disku z ruky (Animation Event v momentu odhodu).
    /// Odpojí náčiní z ruky a zapne mu fyziku (Rigidbody), aby letělo po balistické křivce!
    /// </summary>
    public void ReleaseThrownProp(Vector3 releaseVelocity)
    {
        if (_currentSpawnedProp == null) return;

        _currentSpawnedProp.transform.SetParent(null, true);
        if (_currentSpawnedProp.TryGetComponent<Rigidbody>(out Rigidbody rb))
        {
            rb.isKinematic = false;
            rb.linearVelocity = releaseVelocity;
        }
        _currentSpawnedProp = null;
        effortLevel = 0f; // Uvolnění zatnutých svalů po odhodu
    }

    /// <summary>
    /// Zavolej při dopadu do pískového doskočiště (skok daleký / trojskok).
    /// </summary>
    public void OnSandPitLanding(float impactIntensity = 0.85f)
    {
        sandDirtLevel = Mathf.Clamp01(sandDirtLevel + impactIntensity);
    }

    /// <summary>
    /// Očistí atleta před dalším závodem v desetiboji.
    /// </summary>
    public void ResetCleanState()
    {
        sweatLevel = 0f;
        fatigueLevel = 0f;
        effortLevel = 0f;
        sandDirtLevel = 0f;
    }

    public GameObject CurrentSpawnedProp => _currentSpawnedProp;
}
