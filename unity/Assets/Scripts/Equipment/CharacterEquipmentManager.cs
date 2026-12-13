using System.Collections.Generic;
using UnityEngine;

public class CharacterEquipmentManager : MonoBehaviour
{
    [System.Serializable]
    public class EquipmentCategory
    {
        public EquipmentSlot slot;
        public List<SkinnedMeshRenderer> variants = new List<SkinnedMeshRenderer>();
        [HideInInspector] public int currentIndex = 0;
    }

    [Header("Modulární kategorie (přetáhni SkinnedMeshRenderery z hierarchie)")]
    public List<EquipmentCategory> equipmentCategories = new List<EquipmentCategory>();

    private Dictionary<EquipmentSlot, EquipmentCategory> _categoryMap;

    private void Awake()
    {
        if (equipmentCategories == null || equipmentCategories.Count == 0)
        {
            AutoPopulateFromChildren();
        }

        _categoryMap = new Dictionary<EquipmentSlot, EquipmentCategory>();
        foreach (var cat in equipmentCategories)
        {
            _categoryMap[cat.slot] = cat;
            EquipVariant(cat.slot, 0);
        }
    }

    /// <summary>
    /// Automaticky vyhledá SkinnedMeshRenderery v hierarchii podle konvencí názvů (Hair_, Top_, Bottom_, Shoes_).
    /// </summary>
    [ContextMenu("Auto-populate Categories from Children")]
    public void AutoPopulateFromChildren()
    {
        var renderers = GetComponentsInChildren<SkinnedMeshRenderer>(true);
        var map = new Dictionary<EquipmentSlot, EquipmentCategory>();

        foreach (EquipmentSlot slot in System.Enum.GetValues(typeof(EquipmentSlot)))
        {
            map[slot] = new EquipmentCategory { slot = slot };
        }

        foreach (var smr in renderers)
        {
            string n = smr.gameObject.name;
            if (n.StartsWith("Hair_", System.StringComparison.OrdinalIgnoreCase))
                map[EquipmentSlot.Hair].variants.Add(smr);
            else if (n.StartsWith("Top_", System.StringComparison.OrdinalIgnoreCase))
                map[EquipmentSlot.Top].variants.Add(smr);
            else if (n.StartsWith("Bottom_", System.StringComparison.OrdinalIgnoreCase))
                map[EquipmentSlot.Bottom].variants.Add(smr);
            else if (n.StartsWith("Shoes_", System.StringComparison.OrdinalIgnoreCase))
                map[EquipmentSlot.Shoes].variants.Add(smr);
        }

        equipmentCategories.Clear();
        foreach (var kvp in map)
        {
            if (kvp.Value.variants.Count > 0)
            {
                equipmentCategories.Add(kvp.Value);
            }
        }
    }

    /// <summary>
    /// Aktivuje konkrétní kus oblečení/vlasů/bot v daném slotu a ostatní skryje.
    /// </summary>
    public void EquipVariant(EquipmentSlot slot, int variantIndex)
    {
        if (_categoryMap == null)
        {
            _categoryMap = new Dictionary<EquipmentSlot, EquipmentCategory>();
            foreach (var cat in equipmentCategories)
            {
                _categoryMap[cat.slot] = cat;
            }
        }

        if (!_categoryMap.TryGetValue(slot, out var category) || category.variants.Count == 0)
            return;

        category.currentIndex = Mathf.Clamp(variantIndex, 0, category.variants.Count - 1);

        for (int i = 0; i < category.variants.Count; i++)
        {
            if (category.variants[i] != null)
            {
                category.variants[i].gameObject.SetActive(i == category.currentIndex);
            }
        }
    }

    /// <summary>
    /// Přepne na další variantu v daném slotu (ideální pro tlačítka v UI šatně).
    /// </summary>
    public void CycleNext(EquipmentSlot slot)
    {
        if (_categoryMap == null)
        {
            _categoryMap = new Dictionary<EquipmentSlot, EquipmentCategory>();
            foreach (var cat in equipmentCategories)
            {
                _categoryMap[cat.slot] = cat;
            }
        }

        if (!_categoryMap.TryGetValue(slot, out var category) || category.variants.Count == 0)
            return;

        int nextIndex = (category.currentIndex + 1) % category.variants.Count;
        EquipVariant(slot, nextIndex);
    }

    // Rychlé metody pro napojení na Unity UI Button OnClick()
    public void NextHair()   => CycleNext(EquipmentSlot.Hair);
    public void NextTop()    => CycleNext(EquipmentSlot.Top);
    public void NextBottom() => CycleNext(EquipmentSlot.Bottom);
    public void NextShoes()  => CycleNext(EquipmentSlot.Shoes);
}
