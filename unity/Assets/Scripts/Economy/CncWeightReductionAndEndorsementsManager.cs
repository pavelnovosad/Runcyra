using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class WorldRecordLegendaryShoeExhibit
    {
        public string legendName;
        public string disciplineRecord;
        public string markAchieved;
        public string shoeModel;
        public Color hologramColor;
    }

    [Serializable]
    public class SponsorContractClause
    {
        public string clauseTitle;
        public string conditionDescription;
        public int bonusPayoutCoins;
        public bool isClauseFulfilled;
    }

    /// <summary>
    /// Master CNC Carbon Plate Weight Reduction, Dynamic Sponsor Contract Clauses,
    /// and World Record Hologram Podium Showcase Engine.
    /// </summary>
    public class CncWeightReductionAndEndorsementsManager : MonoBehaviour
    {
        public static CncWeightReductionAndEndorsementsManager Instance { get; private set; }

        [Header("CNC Carbon Weight Milling")]
        public float currentShoeWeightGrams = 138.0f;
        public bool isCncMilledUltralight = false;
        public int cncMillingCostCoins = 14000;

        [Header("Performance Incentive Clauses")]
        public List<SponsorContractClause> contractClauses = new List<SponsorContractClause>();

        [Header("World Record Hologram Exhibits")]
        public List<WorldRecordLegendaryShoeExhibit> wrExhibits = new List<WorldRecordLegendaryShoeExhibit>();

        private void Awake()
        {
            if (Instance == null) Instance = this;
            InitializeContractClauses();
            InitializeWorldRecordExhibits();
        }

        public void InitializeContractClauses()
        {
            contractClauses.Clear();
            contractClauses.Add(new SponsorContractClause {
                clauseTitle = "⚡ Sub-9.80s Speed Bonus",
                conditionDescription = "Zaběhni 100m pod 9.80s v oficiálním mítinku Diamantové ligy.",
                bonusPayoutCoins = 35000,
                isClauseFulfilled = false
            });
            contractClauses.Add(new SponsorContractClause {
                clauseTitle = "👑 Olympic Gold Medal Clause",
                conditionDescription = "Získej zlatou medaili ve finále Olympijských her.",
                bonusPayoutCoins = 100000,
                isClauseFulfilled = false
            });
            contractClauses.Add(new SponsorContractClause {
                clauseTitle = "🌎 World Record Demolition",
                conditionDescription = "Překonej světový rekord 9.58s na 100 metrů.",
                bonusPayoutCoins = 250000,
                isClauseFulfilled = false
            });
        }

        public void InitializeWorldRecordExhibits()
        {
            wrExhibits.Clear();
            wrExhibits.Add(new WorldRecordLegendaryShoeExhibit {
                legendName = "Usain Bolt (JAM)", disciplineRecord = "100m Sprint", markAchieved = "9.58s (Berlin 2009)",
                shoeModel = "Puma Theseus Pro Gold", hologramColor = new Color(1.0f, 0.85f, 0.1f)
            });
            wrExhibits.Add(new WorldRecordLegendaryShoeExhibit {
                legendName = "Mondo Duplantis (SWE)", disciplineRecord = "Pole Vault", markAchieved = "6.25m (Paris 2024)",
                shoeModel = "Puma evoSPEED Pole Vault Elite", hologramColor = new Color(0.2f, 0.9f, 1.0f)
            });
            wrExhibits.Add(new WorldRecordLegendaryShoeExhibit {
                legendName = "Jan Železný (CZE)", disciplineRecord = "Javelin Throw", markAchieved = "98.48m (Jena 1996)",
                shoeModel = "Adidas Javelin Carbon Pro", hologramColor = new Color(0.9f, 0.2f, 0.2f)
            });
        }

        public bool ApplyCncCarbonWeightMilling()
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || shop.playerCoins < cncMillingCostCoins || isCncMilledUltralight) return false;

            shop.playerCoins -= cncMillingCostCoins;
            isCncMilledUltralight = true;
            currentShoeWeightGrams = 108.0f; // -30g reduction

            Debug.Log("[CncMilling] ⚙️ CNC frézování dokončeno! Hmotnost tretry snížena na 108g (-30g setrvačnosti v letové fázi)!");
            return true;
        }

        public void CheckAndClaimContractClause(string clauseTitle, float raceTimeSeconds, bool isOlympicFinal)
        {
            var clause = contractClauses.Find(x => x.clauseTitle == clauseTitle);
            if (clause == null || clause.isClauseFulfilled) return;

            bool conditionMet = false;
            if (clauseTitle.Contains("9.80s") && raceTimeSeconds < 9.80f) conditionMet = true;
            else if (clauseTitle.Contains("Olympic") && isOlympicFinal && raceTimeSeconds < 9.85f) conditionMet = true;
            else if (clauseTitle.Contains("Record") && raceTimeSeconds < 9.58f) conditionMet = true;

            if (conditionMet)
            {
                clause.isClauseFulfilled = true;
                if (ProEquipmentShopManager.Instance != null)
                {
                    ProEquipmentShopManager.Instance.playerCoins += clause.bonusPayoutCoins;
                }
                Debug.Log($"[ContractClause] 💰 Splněna sponzorská klauzule '{clause.clauseTitle}'! Vyplaceno +{clause.bonusPayoutCoins:N0} mincí!");
            }
        }
    }
}
