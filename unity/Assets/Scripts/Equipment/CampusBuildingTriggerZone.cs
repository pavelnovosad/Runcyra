using UnityEngine;

[RequireComponent(typeof(Collider))]
public class CampusBuildingTriggerZone : MonoBehaviour
{
    public enum BuildingType { AthleticShop, SportsLaboratory }

    [Header("Typ budovy v areálu")]
    public BuildingType buildingType = BuildingType.AthleticShop;

    [Header("Reference na centrální 2D UI Manager")]
    public ShopAndLabUIManager shopAndLabManager;

    [Header("Nastavení spouštěče")]
    public string athleteTag = "Player";
    public bool closeUIOnExit = true;

    private void Awake()
    {
        Collider col = GetComponent<Collider>();
        if (col != null) col.isTrigger = true;

        if (shopAndLabManager == null)
            shopAndLabManager = FindAnyObjectByType<ShopAndLabUIManager>();
    }

    private void OnTriggerEnter(Collider other)
    {
        if (!IsAthlete(other)) return;
        if (shopAndLabManager == null) return;

        if (buildingType == BuildingType.AthleticShop)
        {
            shopAndLabManager.OpenShopUI(true);
        }
        else if (buildingType == BuildingType.SportsLaboratory)
        {
            shopAndLabManager.OpenLaboratoryUI(true);
        }
    }

    private void OnTriggerExit(Collider other)
    {
        if (!closeUIOnExit || !IsAthlete(other)) return;
        if (shopAndLabManager == null) return;

        if (buildingType == BuildingType.AthleticShop)
        {
            shopAndLabManager.OpenShopUI(false);
        }
        else if (buildingType == BuildingType.SportsLaboratory)
        {
            shopAndLabManager.OpenLaboratoryUI(false);
        }
    }

    public void TriggerManually(bool enter)
    {
        if (shopAndLabManager == null) return;
        if (enter)
        {
            if (buildingType == BuildingType.AthleticShop) shopAndLabManager.OpenShopUI(true);
            else shopAndLabManager.OpenLaboratoryUI(true);
        }
        else
        {
            if (buildingType == BuildingType.AthleticShop) shopAndLabManager.OpenShopUI(false);
            else shopAndLabManager.OpenLaboratoryUI(false);
        }
    }

    private bool IsAthlete(Collider other)
    {
        if (other == null) return false;
        if (!string.IsNullOrEmpty(athleteTag) && other.CompareTag(athleteTag)) return true;
        return other.GetComponentInParent<AthleteBiomechanicsController>() != null ||
               other.GetComponentInParent<CharacterEquipmentManager>() != null;
    }
}
