using UnityEngine;
using TMPro;

public class AthleteSkinAndJerseyCustomizer : MonoBehaviour
{
    [System.Serializable]
    public struct NationalKitPreset
    {
        public string countryCode;    // např. "CZE", "JAM", "USA", "KEN"
        public Color primaryColor;    // Hlavní barva dresu
        public Color secondaryColor;  // Barva šortek / pruhů
        public Color shoeAccentColor; // Barva treter
    }

    [Header("Reference na Renderery")]
    public SkinnedMeshRenderer bodyRenderer;
    public SkinnedMeshRenderer topRenderer;
    public SkinnedMeshRenderer bottomRenderer;
    public SkinnedMeshRenderer shoesRenderer;

    [Header("Startovní číslo na hrudi (World Space TextMeshPro nad Accessory_Bib_Front)")]
    public TMP_Text bibAthleteNameText;   // např. "ŠEBRLE"
    public TMP_Text bibNumberAndCountry;  // např. "CZE  9026"

    [Header("6 realistických fototypů pleti (Fitzpatrick I - VI)")]
    public Color[] skinTonePalette = new Color[]
    {
        new Color(0.96f, 0.82f, 0.75f), // I: Velmi světlá severská/keltská pleť
        new Color(0.91f, 0.73f, 0.62f), // II: Světlá evropská pleť
        new Color(0.82f, 0.61f, 0.47f), // III: Středozemní / lehce opálená pleť
        new Color(0.68f, 0.47f, 0.34f), // IV: Olivová / latinskoamerická pleť
        new Color(0.46f, 0.30f, 0.20f), // V: Tmavě hnědá pleť
        new Color(0.24f, 0.15f, 0.11f)  // VI: Velmi tmavá africká/karibská pleť (vyšší přirozený lesk)
    };

    [Header("Předvolby národních dresů")]
    public NationalKitPreset[] nationalKits = new NationalKitPreset[]
    {
        new NationalKitPreset { countryCode = "CZE", primaryColor = new Color(0.82f, 0.08f, 0.12f), secondaryColor = new Color(0.07f, 0.18f, 0.48f), shoeAccentColor = Color.white },
        new NationalKitPreset { countryCode = "JAM", primaryColor = new Color(0.98f, 0.82f, 0.05f), secondaryColor = new Color(0.05f, 0.45f, 0.18f), shoeAccentColor = new Color(0.98f, 0.82f, 0.05f) },
        new NationalKitPreset { countryCode = "USA", primaryColor = new Color(0.08f, 0.15f, 0.42f), secondaryColor = new Color(0.80f, 0.10f, 0.14f), shoeAccentColor = Color.red },
        new NationalKitPreset { countryCode = "KEN", primaryColor = new Color(0.78f, 0.06f, 0.08f), secondaryColor = new Color(0.05f, 0.38f, 0.14f), shoeAccentColor = Color.green }
    };

    [Header("Tetování (volitelná průhledná textura)")]
    public Texture2D[] tattooOverlays;

    private MaterialPropertyBlock _propBlock;
    private static readonly int BaseColorId = Shader.PropertyToID("_BaseColor");
    private static readonly int ColorId = Shader.PropertyToID("_Color");
    private static readonly int DetailMapId = Shader.PropertyToID("_DetailAlbedoMap");

    private void Awake()
    {
        _propBlock = new MaterialPropertyBlock();
    }

    /// <summary>
    /// Nastaví kompletní identitu atleta (odstín pleti, tetování, národní dres a startovní číslo).
    /// </summary>
    public void ApplyAthleteIdentity(int skinToneIndex, int tattooIndex, int nationalKitIndex, string surname, int bibNumber)
    {
        if (_propBlock == null) _propBlock = new MaterialPropertyBlock();

        // 1. Odstín pleti a tetování
        if (bodyRenderer != null && skinTonePalette != null && skinTonePalette.Length > 0)
        {
            Color skinCol = skinTonePalette[Mathf.Clamp(skinToneIndex, 0, skinTonePalette.Length - 1)];
            bodyRenderer.GetPropertyBlock(_propBlock);
            _propBlock.SetColor(BaseColorId, skinCol);
            _propBlock.SetColor(ColorId, skinCol);

            if (tattooOverlays != null && tattooIndex >= 0 && tattooIndex < tattooOverlays.Length && tattooOverlays[tattooIndex] != null)
            {
                _propBlock.SetTexture(DetailMapId, tattooOverlays[tattooIndex]);
            }
            bodyRenderer.SetPropertyBlock(_propBlock);
        }

        // 2. Národní dres, šortky a tretry
        if (nationalKits != null && nationalKits.Length > 0)
        {
            NationalKitPreset kit = nationalKits[Mathf.Clamp(nationalKitIndex, 0, nationalKits.Length - 1)];
            ApplyRendererColor(topRenderer, kit.primaryColor);
            ApplyRendererColor(bottomRenderer, kit.secondaryColor);
            ApplyRendererColor(shoesRenderer, kit.shoeAccentColor);

            if (bibNumberAndCountry != null)
                bibNumberAndCountry.text = $"{kit.countryCode}   {bibNumber}";
        }

        // 3. Jméno na startovním čísle
        if (bibAthleteNameText != null && !string.IsNullOrEmpty(surname))
        {
            bibAthleteNameText.text = surname.ToUpperInvariant();
        }
    }

    private void ApplyRendererColor(SkinnedMeshRenderer smr, Color col)
    {
        if (smr == null) return;
        if (_propBlock == null) _propBlock = new MaterialPropertyBlock();
        smr.GetPropertyBlock(_propBlock);
        _propBlock.SetColor(BaseColorId, col);
        _propBlock.SetColor(ColorId, col);
        smr.SetPropertyBlock(_propBlock);
    }
}
