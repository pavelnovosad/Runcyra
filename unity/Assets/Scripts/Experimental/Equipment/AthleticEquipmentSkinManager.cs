using System.Collections.Generic;
using UnityEngine;

public class AthleticEquipmentSkinManager : MonoBehaviour
{
    public enum SkinRarity
    {
        Standard_Club,      // Klubový tréninkový vzhled (hliník / dřevo)
        Pro_CarbonStealth,  // Matný karbon s titanovou špičkou
        National_Tricolor,  // Národní barvy reprezentace
        Diamond_League_Neon,// Elektricky svítící neonové drážky pro večerní mítinky
        Olympic_Gold_Legend // 24k zlato a chrom (za světový rekord / 9000 bodů v desetiboji)
    }

    [System.Serializable]
    public class EquipmentSkinPreset
    {
        public string skinId;
        public string displayName;
        public SkinRarity rarity;

        [Header("Hlavní tělo (Dřík oštěpu, Tělo disku, Svršek tretry, Tyč)")]
        public Color primaryColor = Color.white;
        [Range(0f, 1f)] public float primaryMetallic = 0.2f;
        [Range(0f, 1f)] public float primarySmoothness = 0.65f;
        public Texture2D patternAlbedoTexture; // Např. textura karbonové vazby nebo plamenů

        [Header("Kovové části (Hrot oštěpu, Obroučka disku, Hřeby treter, Koule)")]
        public Color metalTrimColor = new Color(0.85f, 0.87f, 0.90f);
        [Range(0f, 1f)] public float metalTrimMetallic = 0.95f;
        [Range(0f, 1f)] public float metalTrimSmoothness = 0.88f;

        [Header("Úchop / Doplňky (Provázek oštěpu, Pedály bloků, Tkaničky)")]
        public Color gripAccentColor = new Color(0.90f, 0.12f, 0.12f);

        [Header("Volitelné podsvícení (pro večerní mítinky pod reflektory)")]
        [ColorUsage(true, true)] public Color emissionColor = Color.black;
    }

    [Header("Databáze odemykatelných skinů vybavení")]
    public List<EquipmentSkinPreset> availableSkins = new List<EquipmentSkinPreset>()
    {
        new EquipmentSkinPreset
        {
            skinId = "CARBON_STEALTH",
            displayName = "Aero Carbon Stealth",
            rarity = SkinRarity.Pro_CarbonStealth,
            primaryColor = new Color(0.10f, 0.10f, 0.12f),
            primaryMetallic = 0.45f,
            primarySmoothness = 0.78f,
            metalTrimColor = new Color(0.75f, 0.78f, 0.82f),
            gripAccentColor = new Color(0.95f, 0.20f, 0.10f)
        },
        new EquipmentSkinPreset
        {
            skinId = "OLYMPIC_GOLD_WR",
            displayName = "World Record 24K Gold",
            rarity = SkinRarity.Olympic_Gold_Legend,
            primaryColor = new Color(0.98f, 0.78f, 0.16f),
            primaryMetallic = 0.98f,
            primarySmoothness = 0.92f,
            metalTrimColor = new Color(0.99f, 0.95f, 0.80f),
            gripAccentColor = new Color(0.12f, 0.12f, 0.15f)
        },
        new EquipmentSkinPreset
        {
            skinId = "DIAMOND_NEON",
            displayName = "Zurich Night Neon",
            rarity = SkinRarity.Diamond_League_Neon,
            primaryColor = new Color(0.05f, 0.12f, 0.25f),
            primaryMetallic = 0.60f,
            primarySmoothness = 0.85f,
            metalTrimColor = new Color(0.05f, 0.95f, 0.85f),
            gripAccentColor = new Color(0.05f, 0.95f, 0.85f),
            emissionColor = new Color(0.0f, 0.45f, 0.40f)
        }
    };

    private MaterialPropertyBlock _propBlock;

    private static readonly int BaseColorId = Shader.PropertyToID("_BaseColor");
    private static readonly int ColorId = Shader.PropertyToID("_Color");
    private static readonly int MetallicId = Shader.PropertyToID("_Metallic");
    private static readonly int SmoothnessId = Shader.PropertyToID("_Smoothness");
    private static readonly int GlossinessId = Shader.PropertyToID("_Glossiness");
    private static readonly int EmissionColorId = Shader.PropertyToID("_EmissionColor");
    private static readonly int MainTexId = Shader.PropertyToID("_MainTex");
    private static readonly int BaseMapId = Shader.PropertyToID("_BaseMap");

    private void Awake()
    {
        _propBlock = new MaterialPropertyBlock();
    }

    /// <summary>
    /// Aplikuje vybraný skin na jakékoliv atletické vybavení (Oštěp, Disk, Kouli, Kladivo, Tyč, Tretry nebo Startovní bloky).
    /// Automaticky rozpozná více materiálových slotů (Slot 0 = Hlavní tělo, Slot 1 = Kov/Hrot/Hřeby, Slot 2 = Úchop/Pedály).
    /// </summary>
    public void ApplySkinToEquipment(Renderer targetRenderer, string skinId)
    {
        if (targetRenderer == null) return;

        EquipmentSkinPreset skin = availableSkins.Find(s => s.skinId == skinId);
        if (skin == null) return;

        int subMeshCount = targetRenderer.sharedMaterials != null && targetRenderer.sharedMaterials.Length > 0 ? targetRenderer.sharedMaterials.Length : 1;
        if (_propBlock == null) _propBlock = new MaterialPropertyBlock();

        for (int slotIndex = 0; slotIndex < subMeshCount; slotIndex++)
        {
            targetRenderer.GetPropertyBlock(_propBlock, slotIndex);

            if (slotIndex == 0)
            {
                // Slot 0: Hlavní tělo náčiní / svršek treter / kolejnice bloků
                SetBlockPBR(skin.primaryColor, skin.primaryMetallic, skin.primarySmoothness, skin.emissionColor, skin.patternAlbedoTexture);
            }
            else if (slotIndex == 1)
            {
                // Slot 1: Ocelová špička oštěpu / kovový ráfek disku / 7mm hřeby treter
                SetBlockPBR(skin.metalTrimColor, skin.metalTrimMetallic, skin.metalTrimSmoothness, Color.black, null);
            }
            else
            {
                // Slot 2: Provázkový úchop oštěpu / rukojeť kladiva / opěrky bloků
                SetBlockPBR(skin.gripAccentColor, 0.05f, 0.30f, skin.emissionColor, null);
            }

            targetRenderer.SetPropertyBlock(_propBlock, slotIndex);
        }
    }

    private void SetBlockPBR(Color col, float metallic, float smoothness, Color emission, Texture2D tex)
    {
        if (_propBlock == null) _propBlock = new MaterialPropertyBlock();
        _propBlock.SetColor(BaseColorId, col);
        _propBlock.SetColor(ColorId, col);
        _propBlock.SetFloat(MetallicId, metallic);
        _propBlock.SetFloat(SmoothnessId, smoothness);
        _propBlock.SetFloat(GlossinessId, smoothness);
        _propBlock.SetColor(EmissionColorId, emission);

        if (tex != null)
        {
            _propBlock.SetTexture(MainTexId, tex);
            _propBlock.SetTexture(BaseMapId, tex);
        }
    }
}
