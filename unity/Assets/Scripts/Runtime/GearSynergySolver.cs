using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Checks the player's equipped inventory items for synergy sets
    /// and solves dynamic modifiers for drag, muscle recoil, and injury resistance.
    /// </summary>
    public class GearSynergySolver : MonoBehaviour
    {
        public static GearSynergySolver Instance { get; private set; }

        [Header("Synergy Status")]
        public bool hasAeroSynergy = false;
        public bool hasBioPulseSynergy = false;

        [Header("Physics Modifiers")]
        public float airDragMultiplier = 1.0f;
        public float staminaDrainMultiplier = 1.0f;
        public float injuryRiskMultiplier = 1.0f;
        public float muscleElasticityFactor = 1.0f;

        private void Awake()
        {
            if (Instance == null)
            {
                Instance = this;
            }
            else
            {
                Destroy(gameObject);
            }
        }

        /// <summary>
        /// Scans active inventory to find equipped items and recalculates set synergies.
        /// Called at race load or when inventory updates.
        /// </summary>
        public void EvaluateSynergies(WorldGameState state)
        {
            if (state == null || state.inventory == null)
            {
                ResetModifiers();
                return;
            }

            // Extract all equipped item IDs
            var equipped = new HashSet<string>();
            const string prefix = "item_equipped_";
            foreach (var entry in state.inventory)
            {
                if (entry != null && entry.itemId.StartsWith(prefix) && entry.quantity > 0)
                {
                    string id = entry.itemId.Substring(prefix.Length).ToLowerInvariant();
                    equipped.Add(id);
                }
            }

            // 1. Aero Elite Set check: spikes_03/04 + blocks_02/03 + kit_02/03
            bool hasAeroSpikes = equipped.Contains("spikes_03") || equipped.Contains("spikes_04");
            bool hasAeroBlocks = equipped.Contains("blocks_02") || equipped.Contains("blocks_03");
            bool hasAeroKit    = equipped.Contains("kit_02") || equipped.Contains("kit_03");

            hasAeroSynergy = hasAeroSpikes && hasAeroBlocks && hasAeroKit;

            // 2. BioPulse Tech Set check: comp_03 + wear_03 + nutr_03
            bool hasBioCompression = equipped.Contains("comp_03");
            bool hasBioWearable   = equipped.Contains("wear_03");
            bool hasBioNutrition  = equipped.Contains("nutr_03");

            hasBioPulseSynergy = hasBioCompression && hasBioWearable && hasBioNutrition;

            // Apply calculated multipliers
            ResetModifiers();

            if (hasAeroSynergy)
            {
                airDragMultiplier = 0.96f; // -4% air resistance (Air Glide)
                GameLog.Log("[GearSynergySolver] Aero Elite Set active! Air Glide bonus applied (-4% drag).");
            }

            if (hasBioPulseSynergy)
            {
                staminaDrainMultiplier = 0.95f; // -5% stamina consumption
                injuryRiskMultiplier = 0.70f;   // -30% muscle injury risk
                muscleElasticityFactor = 1.10f; // +10% fast tendon rebound
                GameLog.Log("[GearSynergySolver] BioPulse Tech Set active! Tendon Recoil applied.");
            }
        }

        private void ResetModifiers()
        {
            airDragMultiplier = 1.0f;
            staminaDrainMultiplier = 1.0f;
            injuryRiskMultiplier = 1.0f;
            muscleElasticityFactor = 1.0f;
        }

        /// <summary>Helper to check if a specific item is equipped.</summary>
        public static bool IsItemEquipped(WorldGameState state, string itemId)
        {
            if (state == null || state.inventory == null) return false;
            string key = "item_equipped_" + itemId;
            foreach (var entry in state.inventory)
            {
                if (entry.itemId == key && entry.quantity > 0)
                {
                    return true;
                }
            }
            return false;
        }
    }
}
