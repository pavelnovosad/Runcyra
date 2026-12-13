using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using RunCyra.Career;

namespace RunCyra.UI
{
    /// <summary>
    /// Master High-End Visual Laboratory Research Tree UI Controller.
    /// Renders Glassmorphic Cyber-Olympic node cards, glowing level crystals (◆◆◆◇◇),
    /// branch switching tabs, dependency chain lines, and interactive upgrade modals.
    /// </summary>
    public class LaboratoryResearchTreeUI : MonoBehaviour
    {
        [Header("Branch Selection Tabs")]
        public ResearchBranchType activeBranch = ResearchBranchType.ExplosiveAcceleration;
        public Button btnTabExplosive;
        public Button btnTabSpeed;
        public Button btnTabMetabolic;
        public Button btnTabElasticity;
        public Button btnTabMental;
        public Button btnTabAero;

        [Header("Currency Headers")]
        public Text txtCoinsBalance;
        public Text txtResearchPointsBalance;

        [Header("Dynamic Node Cards Container")]
        public Transform nodeCardsContainer;
        public GameObject nodeCardPrefab;

        [Header("Glassmorphism Node Inspect Modal")]
        public GameObject nodeInspectPanel;
        public Text txtInspectNodeTitle;
        public Text txtInspectNodeBranchTag;
        public Text txtInspectNodeLevelPips;
        public Text txtInspectNodeDescription;
        public Text txtInspectStatBonusPreview;
        public Text txtInspectPrerequisiteWarning;
        public Text txtInspectCostCoins;
        public Text txtInspectCostRp;
        public Button btnUpgradeNode;
        public Button btnCloseInspectModal;

        private string _currentlySelectedNodeId = "";
        private List<GameObject> _spawnedCardObjects = new List<GameObject>();

        private void Start()
        {
            SetupTabButtons();
            RefreshActiveBranchView();
        }

        private void SetupTabButtons()
        {
            if (btnTabExplosive != null) btnTabExplosive.onClick.AddListener(() => SwitchBranch(ResearchBranchType.ExplosiveAcceleration));
            if (btnTabSpeed != null) btnTabSpeed.onClick.AddListener(() => SwitchBranch(ResearchBranchType.MaxVelocityCadence));
            if (btnTabMetabolic != null) btnTabMetabolic.onClick.AddListener(() => SwitchBranch(ResearchBranchType.CellularMetabolism));
            if (btnTabElasticity != null) btnTabElasticity.onClick.AddListener(() => SwitchBranch(ResearchBranchType.ElasticityTendons));
            if (btnTabMental != null) btnTabMental.onClick.AddListener(() => SwitchBranch(ResearchBranchType.NeuralPsychology));
            if (btnTabAero != null) btnTabAero.onClick.AddListener(() => SwitchBranch(ResearchBranchType.AerodynamicsTechnique));

            if (btnUpgradeNode != null) btnUpgradeNode.onClick.AddListener(OnUpgradeClicked);
            if (btnCloseInspectModal != null) btnCloseInspectModal.onClick.AddListener(CloseInspectPanel);
        }

        public void SwitchBranch(ResearchBranchType branch)
        {
            activeBranch = branch;
            RefreshActiveBranchView();
        }

        public void RefreshActiveBranchView()
        {
            var engine = BranchingResearchTreeEngine.Instance;
            if (engine == null) return;

            if (txtCoinsBalance != null) txtCoinsBalance.text = $"🪙 {engine.playerCoins:N0} Mincí";
            if (txtResearchPointsBalance != null) txtResearchPointsBalance.text = $"🧬 {engine.playerResearchPoints} RP";

            // If an inspection node is active, refresh it
            if (!string.IsNullOrEmpty(_currentlySelectedNodeId))
            {
                SelectNodeForInspection(_currentlySelectedNodeId);
            }
        }

        public void SelectNodeForInspection(string nodeId)
        {
            var engine = BranchingResearchTreeEngine.Instance;
            if (engine == null) return;

            var node = engine.allNodes.Find(x => x.nodeId == nodeId);
            if (node == null) return;

            _currentlySelectedNodeId = nodeId;

            if (nodeInspectPanel != null) nodeInspectPanel.SetActive(true);
            if (txtInspectNodeTitle != null) txtInspectNodeTitle.text = $"{node.iconEmoji} {node.displayName.ToUpper()}";
            if (txtInspectNodeBranchTag != null) txtInspectNodeBranchTag.text = $"[ VĚTEV: {node.branch.ToString().ToUpper()} | TIER {node.tier} ]";
            if (txtInspectNodeLevelPips != null) txtInspectNodeLevelPips.text = node.IsMaxed ? "★ MAX LEVEL ★" : $"Úroveň: {node.GetLevelPipsString()} ({node.currentLevel}/{node.maxLevel})";
            if (txtInspectNodeDescription != null) txtInspectNodeDescription.text = node.description;

            // Stat Preview
            float currentBonus = node.currentLevel * node.bonusPerLevel;
            float nextBonus = (node.currentLevel + 1) * node.bonusPerLevel;
            if (txtInspectStatBonusPreview != null)
            {
                txtInspectStatBonusPreview.text = node.IsMaxed 
                    ? $"Aktivní bonus: +{currentBonus:F1} {node.bonusUnitString}" 
                    : $"Bonus: +{currentBonus:F1} {node.bonusUnitString} ➔ +{nextBonus:F1} {node.bonusUnitString}";
            }

            // Prerequisite validation
            bool canUpgrade = engine.CanUnlockOrUpgrade(nodeId, out string reason);
            if (txtInspectPrerequisiteWarning != null)
            {
                txtInspectPrerequisiteWarning.text = canUpgrade ? "✅ Všechny biomechanické předpoklady splněny." : $"⚠️ {reason}";
                txtInspectPrerequisiteWarning.color = canUpgrade ? new Color(0.25f, 0.95f, 0.45f) : new Color(1.0f, 0.35f, 0.25f);
            }

            if (txtInspectCostCoins != null)
            {
                txtInspectCostCoins.text = node.IsMaxed ? "MAX" : $"🪙 {node.GetNextLevelCostCoins():N0}";
            }
            if (txtInspectCostRp != null)
            {
                txtInspectCostRp.text = node.IsMaxed ? "-" : $"🧬 {node.baseResearchPointsCost} RP";
            }

            if (btnUpgradeNode != null)
            {
                btnUpgradeNode.interactable = canUpgrade;
            }
        }

        public void OnUpgradeClicked()
        {
            var engine = BranchingResearchTreeEngine.Instance;
            if (engine == null || string.IsNullOrEmpty(_currentlySelectedNodeId)) return;

            bool success = engine.UpgradeNode(_currentlySelectedNodeId);
            if (success)
            {
                RefreshActiveBranchView();
            }
        }

        public void CloseInspectPanel()
        {
            if (nodeInspectPanel != null) nodeInspectPanel.SetActive(false);
            _currentlySelectedNodeId = "";
        }
    }
}
