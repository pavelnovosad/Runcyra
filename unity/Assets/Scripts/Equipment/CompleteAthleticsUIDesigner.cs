using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using UnityEngine.EventSystems;

[RequireComponent(typeof(ShopAndLabUIManager))]
public class CompleteAthleticsUIDesigner : MonoBehaviour
{
    [Header("Propojení s herními systémy")]
    public ShopAndLabUIManager shopAndLab;
    public AthleteBodyCustomizer bodyCustomizer;
    public AthleteSkinAndJerseyCustomizer skinCustomizer;
    public AthleteBiomechanicsController locomotion;
    public StadiumWeatherAndTournamentRules weatherAndClock;

    [Header("Klávesové zkratky pro otevírání 2D UI v parku / u budov")]
    public KeyCode toggleShopKey = KeyCode.B;       // Klávesa B otevře 2D Obchod
    public KeyCode toggleLabKey = KeyCode.L;        // Klávesa L otevře 2D Laboratoř
    public KeyCode toggleLockerRoomKey = KeyCode.C; // Klávesa C otevře Editor postavy

    // Automaticky vygenerované hlavní panely
    private Canvas _mainCanvas;
    private GameObject _shopPanel;
    private GameObject _labPanel;
    private GameObject _lockerPanel;
    private GameObject _raceHudPanel;

    // Dynamicky aktualizované UI prvky v horní liště
    private Text _moneyHeaderText;
    private Text _rpHeaderText;
    private Text _formHeaderText;
    private Text _feedbackToastText;

    // Kontejnery pro karty Obchodu a Laboratoře
    private Transform _shopCardsContainer;
    private Transform _labSkillsContainer;
    private ShopAndLabUIManager.ShopItemCategory _currentCategoryFilter = ShopAndLabUIManager.ShopItemCategory.SpikesShoes;
    private bool _filterAllCategories = true;

    // Závodní TV HUD prvky
    private Text _hudSpeedText;
    private Text _hudWindAndClockText;
    private Image _hudRhythmFillBar;
    private Image _hudAtpBar;
    private Image _hudLactateBar;

    public Canvas MainCanvas => _mainCanvas;
    public GameObject ShopPanel => _shopPanel;
    public GameObject LabPanel => _labPanel;
    public GameObject LockerPanel => _lockerPanel;
    public GameObject RaceHudPanel => _raceHudPanel;

    public Text MoneyHeaderText => _moneyHeaderText;
    public Text RpHeaderText => _rpHeaderText;
    public Text FormHeaderText => _formHeaderText;
    public Text FeedbackToastText => _feedbackToastText;

    public Text HudSpeedText => _hudSpeedText;
    public Text HudWindAndClockText => _hudWindAndClockText;
    public Image HudRhythmFillBar => _hudRhythmFillBar;
    public Image HudAtpBar => _hudAtpBar;
    public Image HudLactateBar => _hudLactateBar;

    public Transform ShopCardsContainer => _shopCardsContainer;
    public Transform LabSkillsContainer => _labSkillsContainer;

    // Barevná paleta (World Athletics Broadcast Dark & Gold + Sci-Fi Lab Cyan/Magma)
    private static readonly Color ColBgDark        = new Color(0.06f, 0.08f, 0.11f, 0.96f);
    private static readonly Color ColPanelCard     = new Color(0.11f, 0.14f, 0.20f, 0.98f);
    private static readonly Color ColGoldAccent    = new Color(0.96f, 0.77f, 0.10f, 1.00f);
    private static readonly Color ColCyanLab       = new Color(0.00f, 0.85f, 0.96f, 1.00f);
    private static readonly Color ColLavaOrange    = new Color(0.98f, 0.32f, 0.08f, 1.00f);
    private static readonly Color ColEmeraldBuy    = new Color(0.12f, 0.72f, 0.36f, 1.00f);
    private static readonly Color ColTextSoftGrey  = new Color(0.72f, 0.76f, 0.82f, 1.00f);

    private Font _defaultFont;

    private void Awake()
    {
        if (shopAndLab == null)
            shopAndLab = GetComponent<ShopAndLabUIManager>();

        ResolveDefaultFont();
    }

    private void ResolveDefaultFont()
    {
        if (_defaultFont != null) return;
        _defaultFont = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
        if (_defaultFont == null)
            _defaultFont = Resources.GetBuiltinResource<Font>("Arial.ttf");
        if (_defaultFont == null)
        {
            try
            {
                _defaultFont = Font.CreateDynamicFontFromOSFont("Arial", 16);
            }
            catch
            {
                _defaultFont = null;
            }
        }
    }

    private void Start()
    {
        BuildComplete2DUIHierarchy();
        ShowActiveScreen("HUD"); // Výchozí zobrazení na stadionu/v parku je čistý HUD
    }

    private void Update()
    {
        if (_shopPanel == null) return;

        if (Input.GetKeyDown(toggleShopKey))
            ShowActiveScreen(_shopPanel.activeSelf ? "HUD" : "SHOP");
        else if (Input.GetKeyDown(toggleLabKey))
            ShowActiveScreen(_labPanel.activeSelf ? "HUD" : "LAB");
        else if (Input.GetKeyDown(toggleLockerRoomKey))
            ShowActiveScreen(_lockerPanel.activeSelf ? "HUD" : "LOCKER");

        UpdateTopHeaderAndLiveRaceHUD();
    }

    /// <summary>
    /// Přepne mezi Obchodem, Laboratoří, Šatnou a Závodním HUDem.
    /// </summary>
    public void ShowActiveScreen(string screenCode)
    {
        if (_shopPanel == null) return;

        _shopPanel.SetActive(screenCode == "SHOP");
        _labPanel.SetActive(screenCode == "LAB");
        _lockerPanel.SetActive(screenCode == "LOCKER");
        _raceHudPanel.SetActive(screenCode == "HUD");

        if (screenCode == "SHOP") PopulateShopCards();
        if (screenCode == "LAB")  PopulateLabSkillCards();
    }

    // ==========================================================================
    // 1. AUTOMATICKÁ STAVBA CELÉHO 2D UI Z KÓDU (Canvas, TopBar, Shop, Lab, HUD)
    // ==========================================================================
    [ContextMenu("Build Complete 2D UI Now")]
    public void BuildComplete2DUIHierarchy()
    {
        ResolveDefaultFont();

        // Zajištění EventSystemu pro klikání na 2D tlačítka a posuvníky
        if (FindAnyObjectByType<EventSystem>() == null)
        {
            new GameObject("EventSystem", typeof(EventSystem), typeof(StandaloneInputModule));
        }

        // Vytvoření hlavního 1920x1080 Canvasu
        GameObject canvasObj = new GameObject("Athletics_Master_2D_UI_Canvas");
        canvasObj.transform.SetParent(transform, false);
        _mainCanvas = canvasObj.AddComponent<Canvas>();
        _mainCanvas.renderMode = RenderMode.ScreenSpaceOverlay;
        _mainCanvas.sortingOrder = 100;

        CanvasScaler scaler = canvasObj.AddComponent<CanvasScaler>();
        scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
        scaler.referenceResolution = new Vector2(1920f, 1080f);
        scaler.matchWidthOrHeight = 0.5f;

        canvasObj.AddComponent<GraphicRaycaster>();

        BuildTopNavigationBar(canvasObj.transform);
        BuildShopScreen(canvasObj.transform);
        BuildLaboratoryScreen(canvasObj.transform);
        BuildLockerRoomScreen(canvasObj.transform);
        BuildLiveBroadcastRaceHUD(canvasObj.transform);

        PopulateShopCards();
        PopulateLabSkillCards();
    }

    // ==========================================================================
    // 2. HORNÍ NAVIGAČNÍ LIŠTA (Měny $, RP, Forma % a Přepínače Obchod / Lab / Šatna)
    // ==========================================================================
    private void BuildTopNavigationBar(Transform parent)
    {
        GameObject topBar = CreatePanel("Top_Navigation_Bar", parent, new Color(0.04f, 0.05f, 0.08f, 0.98f));
        RectTransform rt = topBar.GetComponent<RectTransform>();
        rt.anchorMin = new Vector2(0f, 0.91f);
        rt.anchorMax = new Vector2(1f, 1.00f);
        rt.offsetMin = Vector2.zero;
        rt.offsetMax = Vector2.zero;

        // Zlatá spodní linka pod horní lištou
        GameObject goldLine = CreatePanel("Gold_Accent_Line", topBar.transform, ColGoldAccent);
        RectTransform rtLine = goldLine.GetComponent<RectTransform>();
        rtLine.anchorMin = new Vector2(0f, 0f);
        rtLine.anchorMax = new Vector2(1f, 0.04f);
        rtLine.offsetMin = Vector2.zero;
        rtLine.offsetMax = Vector2.zero;

        HorizontalLayoutGroup hlg = topBar.AddComponent<HorizontalLayoutGroup>();
        hlg.padding = new RectOffset(30, 30, 10, 14);
        hlg.spacing = 22f;
        hlg.childAlignment = TextAnchor.MiddleLeft;
        hlg.childForceExpandWidth = false;

        // Logo hry
        Text titleTxt = CreateText(topBar.transform, "WORLD ATHLETICS PRO", 24, ColGoldAccent, FontStyle.Bold);
        titleTxt.GetComponent<LayoutElement>().preferredWidth = 310f;

        // Ukazatel peněz ($)
        _moneyHeaderText = CreateBadgeCounter(topBar.transform, "$2,500", new Color(0.10f, 0.35f, 0.20f), ColEmeraldBuy, 175f);
        // Ukazatel výzkumných bodů (RP)
        _rpHeaderText = CreateBadgeCounter(topBar.transform, "300 RP", new Color(0.06f, 0.25f, 0.38f), ColCyanLab, 165f);
        // Ukazatel aktuální sportovní formy a únavy
        _formHeaderText = CreateBadgeCounter(topBar.transform, "FORMA: +15 (Vyladěná)", new Color(0.28f, 0.22f, 0.06f), ColGoldAccent, 260f);

        // Navigační tlačítka
        CreateStyledButton(topBar.transform, "OBCHOD VYBAVENÍ [B]", new Color(0.18f, 0.24f, 0.35f), ColGoldAccent, 215f, 52f, () => ShowActiveScreen("SHOP"));
        CreateStyledButton(topBar.transform, "LABORATOŘ & SKILLY [L]", new Color(0.08f, 0.28f, 0.36f), ColCyanLab, 235f, 52f, () => ShowActiveScreen("LAB"));
        CreateStyledButton(topBar.transform, "ŠATNA & POSTAVA [C]", new Color(0.22f, 0.18f, 0.32f), Color.white, 215f, 52f, () => ShowActiveScreen("LOCKER"));
        CreateStyledButton(topBar.transform, "ZPĚT NA STADION / PARK", ColEmeraldBuy, Color.white, 235f, 52f, () => ShowActiveScreen("HUD"));
    }

    // ==========================================================================
    // 3. OBRAZOVKA 2D ATLETICKÉHO OBCHODU (Kategorie + Mřížka Karet Vybavení)
    // ==========================================================================
    private void BuildShopScreen(Transform parent)
    {
        _shopPanel = CreatePanel("Screen_2D_Shop", parent, ColBgDark);
        RectTransform rt = _shopPanel.GetComponent<RectTransform>();
        rt.anchorMin = new Vector2(0.03f, 0.05f);
        rt.anchorMax = new Vector2(0.97f, 0.89f);
        rt.offsetMin = Vector2.zero;
        rt.offsetMax = Vector2.zero;

        // Levý sloupec s filtry kategorií
        GameObject sidebar = CreatePanel("Shop_Categories_Sidebar", _shopPanel.transform, new Color(0.08f, 0.10f, 0.15f, 1f));
        RectTransform rtSide = sidebar.GetComponent<RectTransform>();
        rtSide.anchorMin = new Vector2(0.01f, 0.03f);
        rtSide.anchorMax = new Vector2(0.21f, 0.97f);
        rtSide.offsetMin = Vector2.zero;
        rtSide.offsetMax = Vector2.zero;

        VerticalLayoutGroup vlg = sidebar.AddComponent<VerticalLayoutGroup>();
        vlg.padding = new RectOffset(16, 16, 20, 20);
        vlg.spacing = 14f;
        vlg.childForceExpandHeight = false;

        CreateText(sidebar.transform, "KATEGORIE OBCHODU", 20, ColGoldAccent, FontStyle.Bold);

        CreateStyledButton(sidebar.transform, "VŠECHNO VYBAVENÍ", ColPanelCard, Color.white, 300f, 52f, () => { _filterAllCategories = true; PopulateShopCards(); });
        CreateStyledButton(sidebar.transform, "TRETRY S HŘEBY (SPIKES)", ColPanelCard, Color.white, 300f, 52f, () => SetShopCategoryFilter(ShopAndLabUIManager.ShopItemCategory.SpikesShoes));
        CreateStyledButton(sidebar.transform, "AERO KOMBINÉZY & DRESY", ColPanelCard, Color.white, 300f, 52f, () => SetShopCategoryFilter(ShopAndLabUIManager.ShopItemCategory.AeroSuitAndApparel));
        CreateStyledButton(sidebar.transform, "OŠTĚPY, DISKY & KOULE", ColPanelCard, Color.white, 300f, 52f, () => SetShopCategoryFilter(ShopAndLabUIManager.ShopItemCategory.ThrowingImplement));
        CreateStyledButton(sidebar.transform, "KARBONOVÉ TYČE (5.20m)", ColPanelCard, Color.white, 300f, 52f, () => SetShopCategoryFilter(ShopAndLabUIManager.ShopItemCategory.VaultingPole));
        CreateStyledButton(sidebar.transform, "BRÝLE, MAGNÉZIUM & SKINY", ColPanelCard, Color.white, 300f, 52f, () => SetShopCategoryFilter(ShopAndLabUIManager.ShopItemCategory.AccessoryAndChalk));

        // Informační lišta dole v postranním panelu
        _feedbackToastText = CreateText(sidebar.transform, "Vyber vybavení pro okamžité zvýšení výkonu na dráze i v sektoru.", 15, ColCyanLab, FontStyle.Italic);

        // Pravá oblast s mřížkou karet vybavení
        GameObject gridArea = CreatePanel("Shop_Items_Grid_Container", _shopPanel.transform, new Color(0.05f, 0.07f, 0.10f, 0.6f));
        RectTransform rtGrid = gridArea.GetComponent<RectTransform>();
        rtGrid.anchorMin = new Vector2(0.225f, 0.03f);
        rtGrid.anchorMax = new Vector2(0.99f, 0.97f);
        rtGrid.offsetMin = Vector2.zero;
        rtGrid.offsetMax = Vector2.zero;

        GridLayoutGroup glg = gridArea.AddComponent<GridLayoutGroup>();
        glg.padding = new RectOffset(24, 24, 24, 24);
        glg.cellSize = new Vector2(415f, 255f);
        glg.spacing = new Vector2(22f, 22f);
        _shopCardsContainer = gridArea.transform;
    }

    private void SetShopCategoryFilter(ShopAndLabUIManager.ShopItemCategory cat)
    {
        _filterAllCategories = false;
        _currentCategoryFilter = cat;
        PopulateShopCards();
    }

    /// <summary>
    /// Vykreslí 2D karty všech položek v Obchodě včetně barevného proužku rarity, bonusů a tlačítka Koupit/Nasadit.
    /// </summary>
    public void PopulateShopCards()
    {
        if (_shopCardsContainer == null || shopAndLab == null) return;

        foreach (Transform child in _shopCardsContainer)
            Destroy(child.gameObject);

        EnsureRichShopAndLabCatalog();

        foreach (var item in shopAndLab.shopItems)
        {
            if (!_filterAllCategories && item.category != _currentCategoryFilter)
                continue;

            GameObject card = CreatePanel($"Card_{item.itemId}", _shopCardsContainer, ColPanelCard);
            VerticalLayoutGroup vlg = card.AddComponent<VerticalLayoutGroup>();
            vlg.padding = new RectOffset(16, 16, 12, 14);
            vlg.spacing = 8f;
            vlg.childForceExpandHeight = false;

            // Barevný horní proužek podle ceny / rarity
            Color rarityCol = item.priceMoney >= 10000 ? ColGoldAccent : (item.priceMoney >= 4000 ? ColCyanLab : ColEmeraldBuy);
            GameObject rarityBar = CreatePanel("RarityHeader", card.transform, rarityCol);
            rarityBar.AddComponent<LayoutElement>().preferredHeight = 6f;

            // Název položky
            CreateText(card.transform, item.title.ToUpperInvariant(), 18, Color.white, FontStyle.Bold);

            // Popis položky
            Text desc = CreateText(card.transform, item.description, 14, ColTextSoftGrey, FontStyle.Normal);
            desc.GetComponent<LayoutElement>().preferredHeight = 52f;

            // Výpis přesných fyzikálních bonusů
            string statsLine = "";
            if (item.strideLengthBonusMeters > 0) statsLine += $"+{item.strideLengthBonusMeters * 100f:F0} cm Délka kroku   ";
            if (item.strideFrequencyBonusHz > 0)  statsLine += $"+{item.strideFrequencyBonusHz:F2} Hz Kadence   ";
            if (item.poleEnergyEfficiencyBonus > 0) statsLine += $"+{item.poleEnergyEfficiencyBonus * 100f:F0} % Katapult tyče   ";
            if (item.javelinLiftBonusMultiplier > 1f) statsLine += $"+{(item.javelinLiftBonusMultiplier - 1f) * 100f:F0} % Vztlak oštěpu/disku";

            CreateText(card.transform, statsLine, 14, ColGoldAccent, FontStyle.Bold);

            // Tlačítko KOUPIT / NASADIT / NASAZENO
            string btnLabel = item.isEquipped
                ? "NASAZENO NA ATLETOVI ✓"
                : (item.isPurchased ? "NASADIT VYBAVENÍ" : $"KOUPIT ZA ${item.priceMoney:N0}");

            Color btnCol = item.isEquipped
                ? new Color(0.20f, 0.25f, 0.32f)
                : (item.isPurchased ? ColCyanLab : ColEmeraldBuy);

            string capturedId = item.itemId;
            CreateStyledButton(card.transform, btnLabel, btnCol, Color.white, 380f, 44f, () =>
            {
                shopAndLab.BuyOrEquipShopItem(capturedId);
                if (_feedbackToastText != null && shopAndLab.statusFeedbackText != null)
                    _feedbackToastText.text = shopAndLab.statusFeedbackText.text;
                PopulateShopCards();
            });
        }
    }

    // ==========================================================================
    // 4. OBRAZOVKA 2D SPORTOVNÍ LABORATOŘE (Skilly Lv. 1..5 + Kryokomora -140 °C)
    // ==========================================================================
    private void BuildLaboratoryScreen(Transform parent)
    {
        _labPanel = CreatePanel("Screen_2D_Sports_Laboratory", parent, new Color(0.04f, 0.07f, 0.11f, 0.97f));
        RectTransform rt = _labPanel.GetComponent<RectTransform>();
        rt.anchorMin = new Vector2(0.03f, 0.05f);
        rt.anchorMax = new Vector2(0.97f, 0.89f);
        rt.offsetMin = Vector2.zero;
        rt.offsetMax = Vector2.zero;

        // Horní banner laboratoře (s odkazem na geotermální energii lávy a bouřkové výboje venku)
        GameObject header = CreatePanel("Lab_Header_Banner", _labPanel.transform, new Color(0.07f, 0.14f, 0.22f, 1f));
        RectTransform rtH = header.GetComponent<RectTransform>();
        rtH.anchorMin = new Vector2(0.02f, 0.86f);
        rtH.anchorMax = new Vector2(0.98f, 0.97f);
        rtH.offsetMin = Vector2.zero;
        rtH.offsetMax = Vector2.zero;

        HorizontalLayoutGroup hlgH = header.AddComponent<HorizontalLayoutGroup>();
        hlgH.padding = new RectOffset(25, 25, 10, 10);
        hlgH.spacing = 30f;
        hlgH.childAlignment = TextAnchor.MiddleLeft;

        CreateText(header.transform, "BIOMECHANICKÁ & FYZIOLOGICKÁ LABORATOŘ (GEOTERMÁLNÍ & KRYO CENTRUM)", 22, ColCyanLab, FontStyle.Bold);

        // Tlačítko okamžité Kryokomory (-140 °C) přímo v hlavičce laboratoře!
        CreateStyledButton(header.transform, "SPUSTIT KRYOKOMORU -140 °C ($500 – 0 % Únava & Léčba svalů)", ColLavaOrange, Color.white, 560f, 54f, () =>
        {
            shopAndLab.UseLabCryoChamberAndPhysio();
            PopulateLabSkillCards();
        });

        // Mřížka vědeckých skillů
        GameObject skillsGrid = CreatePanel("Lab_Skills_Grid", _labPanel.transform, new Color(0.03f, 0.05f, 0.08f, 0.6f));
        RectTransform rtG = skillsGrid.GetComponent<RectTransform>();
        rtG.anchorMin = new Vector2(0.02f, 0.03f);
        rtG.anchorMax = new Vector2(0.98f, 0.84f);
        rtG.offsetMin = Vector2.zero;
        rtG.offsetMax = Vector2.zero;

        GridLayoutGroup glg = skillsGrid.AddComponent<GridLayoutGroup>();
        glg.padding = new RectOffset(24, 24, 24, 24);
        glg.cellSize = new Vector2(545f, 235f);
        glg.spacing = new Vector2(25f, 25f);
        _labSkillsContainer = skillsGrid.transform;
    }

    /// <summary>
    /// Vykreslí 2D karty vědeckých skillů v Laboratoři s 5 segmentovými diodami úrovně [■][■][■][□][□].
    /// </summary>
    public void PopulateLabSkillCards()
    {
        if (_labSkillsContainer == null || shopAndLab == null) return;

        foreach (Transform child in _labSkillsContainer)
            Destroy(child.gameObject);

        EnsureRichShopAndLabCatalog();

        for (int i = 0; i < shopAndLab.labSkills.Count; i++)
        {
            var skill = shopAndLab.labSkills[i];
            GameObject card = CreatePanel($"SkillCard_{skill.skillType}", _labSkillsContainer, new Color(0.09f, 0.14f, 0.21f, 0.98f));

            VerticalLayoutGroup vlg = card.AddComponent<VerticalLayoutGroup>();
            vlg.padding = new RectOffset(18, 18, 14, 14);
            vlg.spacing = 10f;
            vlg.childForceExpandHeight = false;

            // Název skillu + textový indikátor úrovně
            CreateText(card.transform, $"{skill.skillName.ToUpperInvariant()}   [ LEVEL {skill.currentLevel} / {skill.maxLevel} ]", 18, ColCyanLab, FontStyle.Bold);

            // Vizuální lišta 5 segmentových diod úrovně
            GameObject pipRow = CreatePanel("Level_Pips_Row", card.transform, Color.clear);
            pipRow.AddComponent<LayoutElement>().preferredHeight = 16f;
            HorizontalLayoutGroup pipHlg = pipRow.AddComponent<HorizontalLayoutGroup>();
            pipHlg.spacing = 8f;
            for (int p = 0; p < skill.maxLevel; p++)
            {
                Color pipCol = (p < skill.currentLevel) ? ColCyanLab : new Color(0.20f, 0.25f, 0.32f);
                CreatePanel($"Pip_{p}", pipRow.transform, pipCol);
            }

            // Vědecký popis účinku
            Text desc = CreateText(card.transform, skill.scientificDescription, 14, ColTextSoftGrey, FontStyle.Normal);
            desc.GetComponent<LayoutElement>().preferredHeight = 48f;

            // Tlačítko pro výzkum další úrovně
            bool isMaxed = skill.currentLevel >= skill.maxLevel;
            string btnTxt = isMaxed
                ? "MAXIMÁLNÍ VĚDECKÁ ÚROVEŇ DOSAŽENA ✓"
                : $"VYZKOUMAT LEVEL {skill.currentLevel + 1}   ({skill.GetCurrentUpgradeCost()} RP)";

            Color btnCol = isMaxed ? new Color(0.18f, 0.24f, 0.30f) : ColCyanLab;
            int capturedEnumIdx = (int)skill.skillType;

            CreateStyledButton(card.transform, btnTxt, btnCol, Color.black, 500f, 44f, () =>
            {
                shopAndLab.UpgradeLabSkill(capturedEnumIdx);
                PopulateLabSkillCards();
            });
        }
    }

    // ==========================================================================
    // 5. OBRAZOVKA 2D ŠATNY & EDITORU ATLETA (Svaly, Výška, Pleť, Národní dres)
    // ==========================================================================
    private void BuildLockerRoomScreen(Transform parent)
    {
        // Boční průhledný panel vlevo, aby napravo byl vidět živý 3D atlet na obrazovce!
        _lockerPanel = CreatePanel("Screen_2D_LockerRoom_Customizer", parent, ColBgDark);
        RectTransform rt = _lockerPanel.GetComponent<RectTransform>();
        rt.anchorMin = new Vector2(0.03f, 0.06f);
        rt.anchorMax = new Vector2(0.42f, 0.89f);
        rt.offsetMin = Vector2.zero;
        rt.offsetMax = Vector2.zero;

        VerticalLayoutGroup vlg = _lockerPanel.AddComponent<VerticalLayoutGroup>();
        vlg.padding = new RectOffset(24, 24, 24, 24);
        vlg.spacing = 14f;
        vlg.childForceExpandHeight = false;

        CreateText(_lockerPanel.transform, "EDITOR SOMATOTYPU, PLETI A REPREZENTACE", 20, ColGoldAccent, FontStyle.Bold);

        // Posuvníky pro somatotyp a proporce
        CreateLabeledSlider(_lockerPanel.transform, "Objem svalů (Sprinter / Vrhač):", 0f, 100f, 50f, val => { if (bodyCustomizer != null) bodyCustomizer.SetMuscularity(val); });
        CreateLabeledSlider(_lockerPanel.transform, "Vyrýsování a štíhlost (Maratonec):", 0f, 100f, 20f, val => { if (bodyCustomizer != null) bodyCustomizer.SetLeanRunner(val); });
        CreateLabeledSlider(_lockerPanel.transform, "Šířka ramen (V-Taper):", 0f, 100f, 40f, val => { if (bodyCustomizer != null) bodyCustomizer.SetBroadShoulders(val); });
        CreateLabeledSlider(_lockerPanel.transform, "Výška postavy (165 cm – 208 cm):", 0.88f, 1.14f, 1.00f, val => { if (bodyCustomizer != null) bodyCustomizer.SetHeight(val); });

        // Přepínače národních dresů a odstínu pleti
        CreateText(_lockerPanel.transform, "NÁRODNÍ DRES & ODSTÍN PLETI (FITZPATRICK I–VI)", 16, ColCyanLab, FontStyle.Bold);

        GameObject kitRow = CreatePanel("National_Kits_Row", _lockerPanel.transform, Color.clear);
        kitRow.AddComponent<LayoutElement>().preferredHeight = 48f;
        HorizontalLayoutGroup hlgK = kitRow.AddComponent<HorizontalLayoutGroup>();
        hlgK.spacing = 10f;

        string[] countries = { "CZE (Česko)", "JAM (Jamajka)", "USA", "KEN (Keňa)" };
        for (int c = 0; c < countries.Length; c++)
        {
            int kitIdx = c;
            CreateStyledButton(kitRow.transform, countries[c], ColPanelCard, ColGoldAccent, 155f, 44f, () =>
            {
                if (skinCustomizer != null)
                    skinCustomizer.ApplyAthleteIdentity(kitIdx, 0, kitIdx, "ATHLETE", 9026);
            });
        }
    }

    // ==========================================================================
    // 6. ZÁVODNÍ TELEVIZNÍ HUD (Rytmický osciloskop, Tachometr, ATP/Laktát, Vítr)
    // ==========================================================================
    private void BuildLiveBroadcastRaceHUD(Transform parent)
    {
        _raceHudPanel = CreatePanel("Screen_Live_Broadcast_HUD", parent, Color.clear);
        RectTransform rt = _raceHudPanel.GetComponent<RectTransform>();
        rt.anchorMin = Vector2.zero;
        rt.anchorMax = Vector2.one;
        rt.offsetMin = Vector2.zero;
        rt.offsetMax = Vector2.zero;

        // Spodní TV telemetrický panel (Rychlost, Kadence, Rytmus kroku, ATP-CP a Laktát)
        GameObject bottomHud = CreatePanel("Bottom_Telemetry_HUD", _raceHudPanel.transform, new Color(0.05f, 0.07f, 0.11f, 0.90f));
        RectTransform rtB = bottomHud.GetComponent<RectTransform>();
        rtB.anchorMin = new Vector2(0.25f, 0.02f);
        rtB.anchorMax = new Vector2(0.75f, 0.15f);
        rtB.offsetMin = Vector2.zero;
        rtB.offsetMax = Vector2.zero;

        VerticalLayoutGroup vlgB = bottomHud.AddComponent<VerticalLayoutGroup>();
        vlgB.padding = new RectOffset(20, 20, 10, 10);
        vlgB.spacing = 6f;

        _hudSpeedText = CreateText(bottomHud.transform, "RYCHLOST: 0.0 km/h (0.00 m/s)   |   KADENCE: 0.00 Hz", 20, ColGoldAccent, FontStyle.Bold);
        _hudSpeedText.alignment = TextAnchor.MiddleCenter;

        // Pruh přesnosti rytmu kroků (Sweet-Spot)
        _hudRhythmFillBar = CreateProgressBar(bottomHud.transform, "RYTMUS KROKŮ (A / D):", ColCyanLab);
        // Pruh výbušné energie ATP-CP
        _hudAtpBar = CreateProgressBar(bottomHud.transform, "VÝBUŠNOST (ATP-CP):", ColGoldAccent);
        // Pruh zakyselení svalů (Laktát)
        _hudLactateBar = CreateProgressBar(bottomHud.transform, "ZAKYSELENÍ (LAKTÁT):", ColLavaOrange);

        // Pravý horní TV box: Větroměr a 60s Limit pokusu
        GameObject windBox = CreatePanel("TopRight_Wind_And_Clock_TVBox", _raceHudPanel.transform, new Color(0.05f, 0.07f, 0.11f, 0.90f));
        RectTransform rtW = windBox.GetComponent<RectTransform>();
        rtW.anchorMin = new Vector2(0.78f, 0.80f);
        rtW.anchorMax = new Vector2(0.98f, 0.89f);
        rtW.offsetMin = Vector2.zero;
        rtW.offsetMax = Vector2.zero;

        _hudWindAndClockText = CreateText(windBox.transform, "VÍTR: +1.2 m/s (OK)\nLIMIT POKUSU: 60 s", 18, Color.white, FontStyle.Bold);
        _hudWindAndClockText.alignment = TextAnchor.MiddleCenter;
    }

    public void UpdateTopHeaderAndLiveRaceHUD()
    {
        if (shopAndLab != null)
        {
            if (_moneyHeaderText != null) _moneyHeaderText.text = $"${shopAndLab.playerMoney:N0}";
            if (_rpHeaderText != null)    _rpHeaderText.text = $"{shopAndLab.playerResearchPoints} RP";
        }

        if (shopAndLab != null && shopAndLab.careerAndFatigue != null && _formHeaderText != null)
        {
            float form = shopAndLab.careerAndFatigue.currentSportingForm;
            float fat = shopAndLab.careerAndFatigue.acuteFatigue;
            _formHeaderText.text = $"FORMA: {form:+0;-0;0}  (Únava {fat:F0} %)";
        }

        if (locomotion != null && _raceHudPanel != null && _raceHudPanel.activeSelf)
        {
            float kmh = locomotion.currentSpeedMetersPerSec * 3.6f;
            if (_hudSpeedText != null)
                _hudSpeedText.text = $"RYCHLOST: {kmh:F1} km/h ({locomotion.currentSpeedMetersPerSec:F2} m/s)   |   KADENCE: {locomotion.currentStrideFrequencyHz:F2} Hz   |   DRÁHA: {locomotion.distanceRunMeters:F1} m";

            if (_hudRhythmFillBar != null) _hudRhythmFillBar.fillAmount = locomotion.rhythmAccuracy;
            if (_hudAtpBar != null)        _hudAtpBar.fillAmount = locomotion.atpCpReserve;
            if (_hudLactateBar != null)    _hudLactateBar.fillAmount = locomotion.lactateLevel;
        }

        if (weatherAndClock != null && _hudWindAndClockText != null)
        {
            float w = weatherAndClock.currentWindVector.z;
            string legal = (w <= 2.0f) ? "OK" : "w (>2.0)";
            _hudWindAndClockText.text = $"VÍTR: {w:+0.0;-0.0;0.0} m/s ({legal})   |   LIMIT: {Mathf.CeilToInt(weatherAndClock.remainingAttemptTimeSec):00} s";
        }
    }

    // ==========================================================================
    // 7. KOMPLETNÍ DATABÁZE POLOŽEK DO OBCHODU A SKILLŮ DO LABORATOŘE
    // ==========================================================================
    private void EnsureRichShopAndLabCatalog()
    {
        if (shopAndLab == null) return;

        if (shopAndLab.shopItems.Count < 4)
        {
            shopAndLab.InitializeDefaultCatalogIfEmpty();
        }

        if (shopAndLab.labSkills.Count < 4)
        {
            shopAndLab.InitializeDefaultCatalogIfEmpty();
        }
    }

    // ==========================================================================
    // POMOCNÉ METODY PRO PROCEDURÁLNÍ TVORBU UI PRVKŮ
    // ==========================================================================
    private GameObject CreatePanel(string name, Transform parent, Color bgColor)
    {
        GameObject go = new GameObject(name, typeof(RectTransform), typeof(Image));
        go.transform.SetParent(parent, false);
        go.GetComponent<Image>().color = bgColor;
        return go;
    }

    private Text CreateText(Transform parent, string content, int fontSize, Color color, FontStyle style)
    {
        GameObject go = new GameObject("UI_Text", typeof(RectTransform), typeof(Text), typeof(LayoutElement));
        go.transform.SetParent(parent, false);
        Text t = go.GetComponent<Text>();
        if (_defaultFont != null) t.font = _defaultFont;
        t.text = content;
        t.fontSize = fontSize;
        t.color = color;
        t.fontStyle = style;
        t.alignment = TextAnchor.MiddleLeft;
        go.GetComponent<LayoutElement>().preferredHeight = fontSize + 10f;
        return t;
    }

    private Text CreateBadgeCounter(Transform parent, string initialText, Color bgCol, Color textCol, float width)
    {
        GameObject badge = CreatePanel("Currency_Badge", parent, bgCol);
        LayoutElement le = badge.AddComponent<LayoutElement>();
        le.preferredWidth = width;
        le.preferredHeight = 48f;

        Text t = CreateText(badge.transform, initialText, 18, textCol, FontStyle.Bold);
        t.alignment = TextAnchor.MiddleCenter;
        RectTransform rt = t.GetComponent<RectTransform>();
        rt.anchorMin = Vector2.zero;
        rt.anchorMax = Vector2.one;
        rt.offsetMin = Vector2.zero;
        rt.offsetMax = Vector2.zero;
        return t;
    }

    private Button CreateStyledButton(Transform parent, string label, Color bgCol, Color txtCol, float width, float height, UnityEngine.Events.UnityAction onClickAction)
    {
        GameObject btnObj = CreatePanel($"Btn_{label}", parent, bgCol);
        LayoutElement le = btnObj.AddComponent<LayoutElement>();
        le.preferredWidth = width;
        le.preferredHeight = height;

        Button btn = btnObj.AddComponent<Button>();
        btn.onClick.AddListener(onClickAction);

        Text t = CreateText(btnObj.transform, label, 15, txtCol, FontStyle.Bold);
        t.alignment = TextAnchor.MiddleCenter;
        RectTransform rt = t.GetComponent<RectTransform>();
        rt.anchorMin = Vector2.zero;
        rt.anchorMax = Vector2.one;
        rt.offsetMin = Vector2.zero;
        rt.offsetMax = Vector2.zero;
        return btn;
    }

    private void CreateLabeledSlider(Transform parent, string label, float min, float max, float defaultVal, UnityEngine.Events.UnityAction<float> onValueChanged)
    {
        CreateText(parent, label, 15, Color.white, FontStyle.Normal);

        GameObject sliderBg = CreatePanel($"Slider_{label}", parent, new Color(0.18f, 0.22f, 0.28f));
        sliderBg.AddComponent<LayoutElement>().preferredHeight = 24f;

        GameObject fill = CreatePanel("Fill", sliderBg.transform, ColGoldAccent);
        RectTransform rtFill = fill.GetComponent<RectTransform>();
        rtFill.anchorMin = Vector2.zero;
        rtFill.anchorMax = Vector2.one;
        rtFill.offsetMin = Vector2.zero;
        rtFill.offsetMax = Vector2.zero;

        Slider sl = sliderBg.AddComponent<Slider>();
        sl.fillRect = rtFill;
        sl.minValue = min;
        sl.maxValue = max;
        sl.value = defaultVal;
        sl.onValueChanged.AddListener(onValueChanged);
    }

    private Image CreateProgressBar(Transform parent, string label, Color barColor)
    {
        GameObject row = CreatePanel($"Row_{label}", parent, Color.clear);
        row.AddComponent<LayoutElement>().preferredHeight = 22f;
        HorizontalLayoutGroup hlg = row.AddComponent<HorizontalLayoutGroup>();
        hlg.spacing = 12f;

        Text lbl = CreateText(row.transform, label, 14, ColTextSoftGrey, FontStyle.Bold);
        lbl.GetComponent<LayoutElement>().preferredWidth = 210f;

        GameObject barBg = CreatePanel("Bar_BG", row.transform, new Color(0.16f, 0.19f, 0.24f));
        LayoutElement le = barBg.AddComponent<LayoutElement>();
        le.flexibleWidth = 1f;
        le.preferredHeight = 18f;

        GameObject barFill = CreatePanel("Bar_Fill", barBg.transform, barColor);
        RectTransform rt = barFill.GetComponent<RectTransform>();
        rt.anchorMin = Vector2.zero;
        rt.anchorMax = Vector2.one;
        rt.offsetMin = Vector2.zero;
        rt.offsetMax = Vector2.zero;

        Image img = barFill.GetComponent<Image>();
        img.type = Image.Type.Filled;
        img.fillMethod = Image.FillMethod.Horizontal;
        img.fillAmount = 0.8f;
        return img;
    }
}
