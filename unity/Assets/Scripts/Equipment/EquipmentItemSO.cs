using System.Collections.Generic;
using UnityEngine;

public enum EquipmentSlot
{
    Hair,
    Top,
    Bottom,
    Shoes,
    Accessory
}

[System.Serializable]
public struct BodyShrinkRule
{
    [Tooltip("Přesný název Shape Key z Blenderu (např. Shrink_Torso, Shrink_Feet)")]
    public string blendShapeName;

    [Range(0f, 100f)]
    [Tooltip("Síla stažení kůže pod oblečením (0 = žádné, 100 = plné stažení)")]
    public float weight;
}

[CreateAssetMenu(fileName = "NewEquipmentItem", menuName = "Athlete/Equipment Item")]
public class EquipmentItemSO : ScriptableObject
{
    public string itemName;
    public EquipmentSlot slot;
    
    [Tooltip("Přetáhni sem FBX model nebo Prefab daného kusu oblečení (obsahující SkinnedMeshRenderer)")]
    public GameObject itemPrefab;
    
    [Tooltip("Volitelné: vlastní materiály (např. různé barevné dresy na stejném 3D modelu)")]
    public Material[] overrideMaterials;

    [Header("Ochrana proti prolínání kůže (BlendShapes na Body_Base)")]
    public List<BodyShrinkRule> bodyShrinkRules = new List<BodyShrinkRule>();
}
