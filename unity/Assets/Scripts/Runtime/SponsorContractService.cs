using UnityEngine;
using RunCyra;

public static class SponsorContractService
{
    /// <summary>
    /// Upgrades the player's sponsor contract if they now qualify for a better deal.
    /// Never downgrades an existing contract (sponsor relationships are sticky).
    /// Call after any fan-count or prestige change.
    /// </summary>
    public static void EnsureBestAvailableContract(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        var newContractId = ResolveContractId(state);
        if (string.IsNullOrEmpty(newContractId))
        {
            // No contract qualifies — keep whatever the player already has
            return;
        }

        // Only upgrade, never downgrade
        int currentLevel = state.sponsorLevel;
        int newLevel = newContractId switch
        {
            "sponsor_world_deal"    => 3,
            "sponsor_national_deal" => 2,
            "sponsor_local_deal"    => 1,
            _                       => 0,
        };

        if (newLevel > currentLevel)
        {
            state.currentContractId = newContractId;
            state.sponsorLevel      = newLevel;

            // Set contract duration so WeeklyProgressionService credits the weekly coins.
            // Auto-upgrade: start a fresh contract with the standard duration.
            int weeks = newContractId switch
            {
                "sponsor_world_deal"    => 16,
                "sponsor_national_deal" => 12,
                "sponsor_local_deal"    => 8,
                _                       => 8,
            };
            // Only set weeks if not already in a valid contract (don't shorten existing deals).
            int existingWeeks = 0;
            foreach (var e in state.inventory)
                if (e.itemId == "contract_weeks_remaining") { existingWeeks = e.quantity; break; }

            if (existingWeeks <= 0)
            {
                bool found = false;
                foreach (var e in state.inventory)
                    if (e.itemId == "contract_weeks_remaining") { e.quantity = weeks; found = true; break; }
                if (!found)
                    state.inventory.Add(new WorldInventoryEntry { itemId = "contract_weeks_remaining", quantity = weeks });

                GameLog.Log($"[SponsorContractService] Auto-upgraded to {newContractId} — {weeks} weeks");
            }
        }
    }

    public static string ResolveContractId(WorldGameState state)
    {
        if (state == null)
        {
            return string.Empty;
        }

        if (state.fans >= 1500 && state.prestige >= 12)
        {
            return "sponsor_world_deal";
        }
        if (state.fans >= 500 && state.prestige >= 6)
        {
            return "sponsor_national_deal";
        }
        if (state.prestige >= 3)
        {
            return "sponsor_local_deal";
        }

        return string.Empty;
    }
}
