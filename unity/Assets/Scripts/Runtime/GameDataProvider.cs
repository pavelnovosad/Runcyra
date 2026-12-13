using UnityEngine;

public static class GameDataProvider
{
    private const string CatalogResourcePath = "RunCyraGameDataCatalog";

    private static GameDataCatalog _catalog;

    public static GameDataCatalog Catalog
    {
        get
        {
            if (_catalog == null)
            {
                _catalog = Resources.Load<GameDataCatalog>(CatalogResourcePath);
                if (_catalog == null)
                    Debug.LogWarning($"[GameDataProvider] Catalog asset not found at Resources/{CatalogResourcePath}. Create a GameDataCatalog ScriptableObject there.");
            }

            return _catalog;
        }
    }

    public static DisciplineData FindDiscipline(string eventName)
    {
        return Catalog != null ? Catalog.FindDiscipline(eventName) : null;
    }

    public static WeatherData FindWeather(string weatherId)
    {
        return Catalog != null ? Catalog.FindWeather(weatherId) : null;
    }

    public static OpponentProfileData[] Opponents => Catalog != null ? Catalog.opponents : null;

    public static MeetData FindMeet(string meetId)
    {
        return Catalog != null ? Catalog.FindMeet(meetId) : null;
    }

    public static CareerPhaseData FindCareerPhase(string phaseId)
    {
        return Catalog != null ? Catalog.FindCareerPhase(phaseId) : null;
    }

    public static StadiumTierData FindStadiumTier(string tierId)
    {
        return Catalog != null ? Catalog.FindStadiumTier(tierId) : null;
    }

    public static RewardTableData FindRewardTable(string rewardTableIdOrTier)
    {
        return Catalog != null ? Catalog.FindRewardTable(rewardTableIdOrTier) : null;
    }

    public static RewardTableData DefaultRewardTable()
    {
        return Catalog != null ? Catalog.DefaultRewardTable() : null;
    }

    public static float ComputeEquipmentTimeBonus(WorldGameState state)
    {
        if (state?.inventory == null || Catalog == null)
        {
            return 0f;
        }

        var bonus = 0f;
        for (var i = 0; i < state.inventory.Count; i++)
        {
            var entry = state.inventory[i];
            if (entry == null || entry.quantity <= 0)
            {
                continue;
            }

            var equipment = Catalog.FindEquipment(entry.itemId);
            if (equipment != null && !equipment.cosmeticOnly)
            {
                bonus += equipment.timeBonusSeconds * Mathf.Max(1, entry.quantity);
            }
        }

        return Mathf.Clamp(bonus, -0.35f, 0.12f);
    }

    /// <summary>
    /// Sum of all equipped items' distanceBonusMetres for Long Jump / Triple Jump.
    /// Clamped to a realistic range so a fully-geared athlete gains at most +0.18 m.
    /// </summary>
    public static float ComputeEquipmentDistanceBonus(WorldGameState state)
    {
        if (state?.inventory == null || Catalog == null) return 0f;

        var bonus = 0f;
        for (var i = 0; i < state.inventory.Count; i++)
        {
            var entry = state.inventory[i];
            if (entry == null || entry.quantity <= 0) continue;

            var equipment = Catalog.FindEquipment(entry.itemId);
            if (equipment != null && !equipment.cosmeticOnly)
                bonus += equipment.distanceBonusMetres * Mathf.Max(1, entry.quantity);
        }

        return Mathf.Clamp(bonus, 0f, 0.18f);
    }

    public static Color FindKitColor(string itemId, Color fallback)
    {
        var equipment = Catalog != null ? Catalog.FindEquipment(itemId) : null;
        return equipment != null ? equipment.kitColor : fallback;
    }
}
