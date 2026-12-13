using UnityEngine;

[RequireComponent(typeof(RuntimeEquipmentSystem))]
public class AthleteBodyCustomizer : MonoBehaviour
{
    [Header("Svaly a somatotyp (0 až 100 %)")]
    [Range(0f, 100f)] public float muscularity = 0f;
    [Range(0f, 100f)] public float leanRunner = 0f;
    [Range(0f, 100f)] public float broadShoulders = 0f;

    [Header("Výška a proporce kostry")]
    [Tooltip("1.0 = 185 cm, 0.9 = ~166 cm, 1.12 = ~207 cm")]
    [Range(0.85f, 1.18f)] public float heightMultiplier = 1.0f;

    [Tooltip("Dodatečné prodloužení/zkrácení paží (např. pro plavce nebo basketbalisty)")]
    [Range(0.90f, 1.15f)] public float armSpanMultiplier = 1.0f;

    [Header("Volitelné reference na kosti paží (UpperArm.L a UpperArm.R)")]
    public Transform leftUpperArm;
    public Transform rightUpperArm;

    private RuntimeEquipmentSystem _equipmentSystem;
    private Vector3 _initialRootScale;

    private void Awake()
    {
        _equipmentSystem = GetComponent<RuntimeEquipmentSystem>();
        _initialRootScale = transform.localScale;
    }

    private void Update()
    {
        ApplyBodyMorphsToAllMeshes();
    }

    private void LateUpdate()
    {
        // 1. Celková výška atleta
        transform.localScale = _initialRootScale * heightMultiplier;

        // 2. Úprava rozpětí paží po vyhodnocení Mecanim animace
        Vector3 armScale = new Vector3(armSpanMultiplier, armSpanMultiplier, armSpanMultiplier);
        if (leftUpperArm != null) leftUpperArm.localScale = armScale;
        if (rightUpperArm != null) rightUpperArm.localScale = armScale;
    }

    /// <summary>
    /// Synchronizuje morfovací BlendShapes na těle (Body_Base) i na všem oblečení, které má atlet právě na sobě.
    /// </summary>
    public void ApplyBodyMorphsToAllMeshes()
    {
        if (_equipmentSystem == null)
            _equipmentSystem = GetComponent<RuntimeEquipmentSystem>();

        if (_equipmentSystem == null) return;

        foreach (SkinnedMeshRenderer smr in _equipmentSystem.GetAllActiveRenderers())
        {
            if (smr == null || smr.sharedMesh == null) continue;

            SetBlendShapeByName(smr, "Morph_Muscular", muscularity);
            SetBlendShapeByName(smr, "Morph_LeanRunner", leanRunner);
            SetBlendShapeByName(smr, "Morph_BroadShoulders", broadShoulders);
        }
    }

    private void SetBlendShapeByName(SkinnedMeshRenderer smr, string shapeName, float weight)
    {
        int index = smr.sharedMesh.GetBlendShapeIndex(shapeName);
        if (index != -1)
        {
            smr.SetBlendShapeWeight(index, weight);
        }
    }

    // Metody pro snadné napojení přímo na Unity UI Slider (OnValueChanged)
    public void SetMuscularity(float value)    { muscularity = value; ApplyBodyMorphsToAllMeshes(); }
    public void SetLeanRunner(float value)     { leanRunner = value; ApplyBodyMorphsToAllMeshes(); }
    public void SetBroadShoulders(float value) { broadShoulders = value; ApplyBodyMorphsToAllMeshes(); }
    public void SetHeight(float value)         { heightMultiplier = value; }
}
