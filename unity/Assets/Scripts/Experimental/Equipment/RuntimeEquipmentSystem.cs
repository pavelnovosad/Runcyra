using System.Collections.Generic;
using UnityEngine;

public class RuntimeEquipmentSystem : MonoBehaviour
{
    [Header("Základní reference na hráči")]
    public SkinnedMeshRenderer baseBodyRenderer;
    public Transform rootBone;

    [Header("Výchozí oblečení při spuštění")]
    public List<EquipmentItemSO> startingEquipment = new List<EquipmentItemSO>();

    private Dictionary<string, Transform> _playerBoneMap = new Dictionary<string, Transform>();
    private Dictionary<EquipmentSlot, SkinnedMeshRenderer> _equippedRenderers = new Dictionary<EquipmentSlot, SkinnedMeshRenderer>();
    private Dictionary<EquipmentSlot, EquipmentItemSO> _equippedItems = new Dictionary<EquipmentSlot, EquipmentItemSO>();
    
    // Mapa názvů BlendShapes na jejich indexy v Body_Base pro rychlé přepínání
    private Dictionary<string, int> _bodyBlendShapeMap = new Dictionary<string, int>();

    private void Awake()
    {
        InitializeBoneMap();
        InitializeBlendShapeMap();

        foreach (var item in startingEquipment)
        {
            if (item != null)
                EquipItem(item);
        }
    }

    public void InitializeBoneMap()
    {
        _playerBoneMap.Clear();
        if (rootBone == null && baseBodyRenderer != null)
            rootBone = baseBodyRenderer.rootBone;

        if (rootBone == null) return;

        foreach (Transform bone in rootBone.GetComponentsInChildren<Transform>(true))
        {
            if (!_playerBoneMap.ContainsKey(bone.name))
                _playerBoneMap.Add(bone.name, bone);
        }
    }

    public void InitializeBlendShapeMap()
    {
        _bodyBlendShapeMap.Clear();
        if (baseBodyRenderer == null || baseBodyRenderer.sharedMesh == null)
            return;

        Mesh bodyMesh = baseBodyRenderer.sharedMesh;
        for (int i = 0; i < bodyMesh.blendShapeCount; i++)
        {
            string shapeName = bodyMesh.GetBlendShapeName(i);
            _bodyBlendShapeMap[shapeName] = i;
        }
    }

    public void EquipItem(EquipmentItemSO item)
    {
        if (item == null || item.itemPrefab == null)
            return;

        if (_playerBoneMap.Count == 0)
            InitializeBoneMap();

        if (_bodyBlendShapeMap.Count == 0)
            InitializeBlendShapeMap();

        UnequipSlot(item.slot, updateBlendShapes: false);

        SkinnedMeshRenderer sourceRenderer = item.itemPrefab.GetComponentInChildren<SkinnedMeshRenderer>(true);
        if (sourceRenderer == null)
            return;

        GameObject newGarmentObj = new GameObject($"Equipped_{item.slot}_{item.itemName}");
        newGarmentObj.transform.SetParent(transform, false);

        SkinnedMeshRenderer targetRenderer = newGarmentObj.AddComponent<SkinnedMeshRenderer>();

        Transform[] sourceBones = sourceRenderer.bones;
        Transform[] remappedBones = new Transform[sourceBones.Length];
        for (int i = 0; i < sourceBones.Length; i++)
        {
            string boneName = sourceBones[i] != null ? sourceBones[i].name : string.Empty;
            if (!string.IsNullOrEmpty(boneName) && _playerBoneMap.TryGetValue(boneName, out Transform targetBone))
                remappedBones[i] = targetBone;
        }

        targetRenderer.sharedMesh = sourceRenderer.sharedMesh;
        targetRenderer.bones = remappedBones;
        targetRenderer.rootBone = (sourceRenderer.rootBone != null && _playerBoneMap.TryGetValue(sourceRenderer.rootBone.name, out Transform mappedRoot))
            ? mappedRoot
            : rootBone;

        targetRenderer.sharedMaterials = (item.overrideMaterials != null && item.overrideMaterials.Length > 0)
            ? item.overrideMaterials
            : sourceRenderer.sharedMaterials;

        targetRenderer.localBounds = baseBodyRenderer != null ? baseBodyRenderer.localBounds : sourceRenderer.localBounds;

        _equippedRenderers[item.slot] = targetRenderer;
        _equippedItems[item.slot] = item;

        RecalculateBodyShrinkBlendShapes();

        // Synchronizace morfovacích svalových BlendShapes na nově oblečený kus
        GetComponent<AthleteBodyCustomizer>()?.ApplyBodyMorphsToAllMeshes();
    }

    public void UnequipSlot(EquipmentSlot slot, bool updateBlendShapes = true)
    {
        if (_equippedRenderers.TryGetValue(slot, out SkinnedMeshRenderer existingRenderer))
        {
            if (existingRenderer != null)
            {
                if (Application.isPlaying)
                    Destroy(existingRenderer.gameObject);
                else
                    DestroyImmediate(existingRenderer.gameObject);
            }
            _equippedRenderers.Remove(slot);
        }

        _equippedItems.Remove(slot);

        if (updateBlendShapes)
            RecalculateBodyShrinkBlendShapes();
    }

    /// <summary>
    /// Projede všechno aktuálně oblečené vybavení a nastaví přesné hodnoty Shrink BlendShapes na těle.
    /// </summary>
    public void RecalculateBodyShrinkBlendShapes()
    {
        if (baseBodyRenderer == null)
            return;

        // 1. Nejprve vyresetuj všechny Shrink BlendShapes na 0
        foreach (var kvp in _bodyBlendShapeMap)
        {
            baseBodyRenderer.SetBlendShapeWeight(kvp.Value, 0f);
        }

        // 2. Aplikuj nejvyšší požadovanou hodnotu ze všech aktuálně oblečených kusů
        Dictionary<int, float> activeWeights = new Dictionary<int, float>();

        foreach (var item in _equippedItems.Values)
        {
            if (item == null || item.bodyShrinkRules == null)
                continue;

            foreach (var rule in item.bodyShrinkRules)
            {
                if (_bodyBlendShapeMap.TryGetValue(rule.blendShapeName, out int shapeIndex))
                {
                    if (activeWeights.TryGetValue(shapeIndex, out float currentMax))
                        activeWeights[shapeIndex] = Mathf.Max(currentMax, rule.weight);
                    else
                        activeWeights[shapeIndex] = rule.weight;
                }
            }
        }

        foreach (var kvp in activeWeights)
        {
            baseBodyRenderer.SetBlendShapeWeight(kvp.Key, kvp.Value);
        }
    }

    /// <summary>
    /// Vrátí všechny aktivní renderery atleta (tělo i všechny aktuálně oblečené kusy výbavy).
    /// </summary>
    public IEnumerable<SkinnedMeshRenderer> GetAllActiveRenderers()
    {
        if (baseBodyRenderer != null)
            yield return baseBodyRenderer;

        foreach (var kvp in _equippedRenderers)
        {
            if (kvp.Value != null)
                yield return kvp.Value;
        }
    }

    public SkinnedMeshRenderer GetEquippedRenderer(EquipmentSlot slot)
    {
        _equippedRenderers.TryGetValue(slot, out var r);
        return r;
    }

    public EquipmentItemSO GetEquippedItem(EquipmentSlot slot)
    {
        _equippedItems.TryGetValue(slot, out var item);
        return item;
    }

    public bool HasEquipped(EquipmentSlot slot)
    {
        return _equippedRenderers.ContainsKey(slot) && _equippedRenderers[slot] != null;
    }
}
