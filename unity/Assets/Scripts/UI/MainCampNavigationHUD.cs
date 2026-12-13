using System;
using UnityEngine;
using UnityEngine.UI;
using RunCyra.Economy;
using RunCyra.Career;

namespace RunCyra.UI
{
    public enum ActiveScreenMode
    {
        CampusOverview,
        BuildingSelected,
        StadiumDisciplinesSelect,
        LaboratoryModal,
        ShopModal
    }

    /// <summary>
    /// Master Main Camp Navigation HUD & Campus World Interaction Controller.
    /// Manages the bottom bar (Stadium left, Laboratory and Shop right),
    /// building highlight popups, and transition into the 3D stadium discipline selector.
    /// </summary>
    public class MainCampNavigationHUD : MonoBehaviour
    {
        public static MainCampNavigationHUD Instance { get; private set; }

        [Header("Active State")]
        public ActiveScreenMode currentScreen = ActiveScreenMode.CampusOverview;
        public string selectedBuildingName = "";

        [Header("Bottom Navigation Bar Root")]
        public GameObject bottomNavigationCanvas;
        public Button btnStadiumBottomLeft;
        public Button btnLaboratoryBottomRight;
        public Button btnShopBottomRight;

        [Header("Building Selection Popup")]
        public GameObject buildingSelectionPopupPanel;
        public Text txtSelectedBuildingTitle;
        public Text txtSelectedBuildingDescription;
        public Button btnEnterSelectedBuilding;

        [Header("Modals & Windows")]
        public GameObject laboratoryModalPanel;
        public GameObject shopModalPanel;
        public Button btnCloseModal;

        [Header("References")]
        public ProEquipmentShopManager shopManager;
        public OlympicCareerManager careerManager;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            SetupUIBindings();
        }

        private void Start()
        {
            ShowCampusOverview();
        }

        private void SetupUIBindings()
        {
            if (btnStadiumBottomLeft != null)
                btnStadiumBottomLeft.onClick.AddListener(OnStadiumButtonClicked);

            if (btnLaboratoryBottomRight != null)
                btnLaboratoryBottomRight.onClick.AddListener(OnLaboratoryButtonClicked);

            if (btnShopBottomRight != null)
                btnShopBottomRight.onClick.AddListener(OnShopButtonClicked);

            if (btnEnterSelectedBuilding != null)
                btnEnterSelectedBuilding.onClick.AddListener(OnEnterSelectedBuildingClicked);

            if (btnCloseModal != null)
                btnCloseModal.onClick.AddListener(CloseAllModals);
        }

        public void ShowCampusOverview()
        {
            currentScreen = ActiveScreenMode.CampusOverview;
            if (buildingSelectionPopupPanel != null) buildingSelectionPopupPanel.SetActive(false);
            if (laboratoryModalPanel != null) laboratoryModalPanel.SetActive(false);
            if (shopModalPanel != null) shopModalPanel.SetActive(false);
        }

        public void OnBuildingClickedIn3DWorld(string buildingId, string displayName, string description)
        {
            selectedBuildingName = buildingId;
            currentScreen = ActiveScreenMode.BuildingSelected;

            if (buildingSelectionPopupPanel != null)
            {
                buildingSelectionPopupPanel.SetActive(true);
                if (txtSelectedBuildingTitle != null) txtSelectedBuildingTitle.text = displayName.ToUpper();
                if (txtSelectedBuildingDescription != null) txtSelectedBuildingDescription.text = description;
            }

            Debug.Log($"[CampHUD] 🏛️ Selected 3D building: {displayName}");
        }

        public void OnStadiumButtonClicked()
        {
            Debug.Log("[CampHUD] 🏟️ Entering Stadium 3D Discipline Selection Mode!");
            currentScreen = ActiveScreenMode.StadiumDisciplinesSelect;
            if (buildingSelectionPopupPanel != null) buildingSelectionPopupPanel.SetActive(false);

            var waypointDirector = FindAnyObjectByType<Stadium.StadiumDisciplineWaypointDirector>();
            if (waypointDirector != null)
            {
                waypointDirector.ShowAllDisciplineWaypoints(true);
            }
        }

        public void OnLaboratoryButtonClicked()
        {
            Debug.Log("[CampHUD] 🔬 Opening Biomechanics Laboratory!");
            currentScreen = ActiveScreenMode.LaboratoryModal;
            if (laboratoryModalPanel != null) laboratoryModalPanel.SetActive(true);
            if (buildingSelectionPopupPanel != null) buildingSelectionPopupPanel.SetActive(false);
        }

        public void OnShopButtonClicked()
        {
            Debug.Log("[CampHUD] 🛒 Opening Pro Equipment Shop!");
            currentScreen = ActiveScreenMode.ShopModal;
            if (shopModalPanel != null) shopModalPanel.SetActive(true);
            if (buildingSelectionPopupPanel != null) buildingSelectionPopupPanel.SetActive(false);
        }

        public void OnEnterSelectedBuildingClicked()
        {
            if (string.IsNullOrEmpty(selectedBuildingName)) return;

            string id = selectedBuildingName.ToLower();
            if (id.Contains("stadium"))
            {
                OnStadiumButtonClicked();
            }
            else if (id.Contains("lab") || id.Contains("biom"))
            {
                OnLaboratoryButtonClicked();
            }
            else if (id.Contains("shop") || id.Contains("store"))
            {
                OnShopButtonClicked();
            }
        }

        public void CloseAllModals()
        {
            ShowCampusOverview();
        }
    }
}
