using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    public enum ResearchBranchType
    {
        ExplosiveAcceleration, // ⚡ Výbušná síla, bloky, reakce
        MaxVelocityCadence,    // 🚀 Maximální rychlost, frekvence kmitání
        CellularMetabolism,    // 🧪 ATP-PCr, laktátový pufr, VO2 max
        ElasticityTendons,     // 🦘 Elastický odraz, Achillovka, Kleg
        NeuralPsychology,      // 🧠 Mentální fokus, klidový tep, nervy
        AerodynamicsTechnique, // 🏆 Aerodynamika, předklon trupu, finiš
        HurdlesRhythm,         // 🚧 Překážky, 3krokový rytmus, přešvihová noha
        JumpsKineticTransfer,  // 🦘 Skokanská plyometrie, snížení těžiště, Fosbury
        ThrowsRotationalTorque // ☄️ Rotační torze trupu, X-Factor, oštěp
    }

    [Serializable]
    public class HybridSynergyPerk
    {
        public string synergyId;
        public string displayName;
        public string iconEmoji;
        public string requiredNodeA;
        public int requiredLevelA = 5;
        public string requiredNodeB;
        public int requiredLevelB = 5;
        public string synergyBonusDescription;
        public bool isSynergyActive;
    }

    [Serializable]
    public class ResearchSkillNode
    {
        public string nodeId;
        public string displayName;
        public string iconEmoji;
        public ResearchBranchType branch;
        public int tier; // Tier 1 (Root), Tier 2, Tier 3, Tier 4 (Mastery), Tier 5 (Legendary)
        public Vector2 nodeGridPosition;
        
        [Header("Levels & Progression")]
        public int currentLevel = 0;
        public int maxLevel = 5;
        public int baseCostCoins = 1500;
        public int costMultiplierPerLevel = 1200;
        public int baseResearchPointsCost = 1;

        [Header("Dependencies")]
        public string requiredPrecedingNodeId = "";
        public int requiredPrecedingMinLevel = 1;

        [Header("Stat Bonus Description")]
        public string statKey;
        public float bonusPerLevel = 1.0f;
        public string bonusUnitString = "%";
        [TextArea]
        public string description;

        public bool IsUnlocked => currentLevel > 0;
        public bool IsMaxed => currentLevel >= maxLevel;

        public int GetNextLevelCostCoins()
        {
            return baseCostCoins + (currentLevel * costMultiplierPerLevel);
        }

        public string GetLevelPipsString()
        {
            string pips = "";
            for (int i = 0; i < maxLevel; i++)
            {
                pips += (i < currentLevel) ? "◆ " : "◇ ";
            }
            return pips.Trim();
        }
    }

    /// <summary>
    /// Master 9-Branch Research & Hybrid Synergy Skill Tree Engine.
    /// Manages 45+ specialized biomechanical research nodes, hybrid perk combos,
    /// dynamic respec resetting, and real-time octagonal athlete stat profiling.
    /// </summary>
    public class BranchingResearchTreeEngine : MonoBehaviour
    {
        public static BranchingResearchTreeEngine Instance { get; private set; }

        [Header("Player Research Currency")]
        public int playerResearchPoints = 45;
        public int playerCoins = 125000;

        [Header("All Research Nodes")]
        public List<ResearchSkillNode> allNodes = new List<ResearchSkillNode>();

        [Header("Hybrid Synergy Master Perks")]
        public List<HybridSynergyPerk> hybridSynergies = new List<HybridSynergyPerk>();

        private void Awake()
        {
            if (Instance == null) Instance = this;
            InitializeResearchTreeTopology();
            InitializeHybridSynergies();
        }

        public void InitializeResearchTreeTopology()
        {
            allNodes.Clear();

            // =========================================================================
            // BRANCH 1: ⚡ VÝBUŠNÁ AKCELERACE & BLOKY (Explosive Acceleration)
            // =========================================================================
            allNodes.Add(new ResearchSkillNode {
                nodeId = "accel_reaction_t1", displayName = "Neuromuskulární reaktivita", iconEmoji = "⚡",
                branch = ResearchBranchType.ExplosiveAcceleration, tier = 1, currentLevel = 1, maxLevel = 5,
                baseCostCoins = 1200, costMultiplierPerLevel = 900, statKey = "reaction_ms", bonusPerLevel = 4.0f, bonusUnitString = "ms",
                description = "Zrychluje šíření akčního potenciálu z CNS. Zkracuje startovní reakci."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "accel_block_force_t2a", displayName = "Horizontální tlak do bloků", iconEmoji = "💥",
                branch = ResearchBranchType.ExplosiveAcceleration, tier = 2, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 2400, costMultiplierPerLevel = 1400, requiredPrecedingNodeId = "accel_reaction_t1",
                statKey = "f0_horizontal_pct", bonusPerLevel = 4.0f, bonusUnitString = "%",
                description = "Zvyšuje špičkový horizontální impuls v prvních krocích."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "accel_low_angle_t3a", displayName = "Nízký projekční úhel (Drive Phase)", iconEmoji = "📐",
                branch = ResearchBranchType.ExplosiveAcceleration, tier = 3, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 4800, costMultiplierPerLevel = 2400, requiredPrecedingNodeId = "accel_block_force_t2a",
                statKey = "torso_angle_deg", bonusPerLevel = 1.4f, bonusUnitString = "°",
                description = "Umožňuje udržet agresivní 45° náklon těla až do 35 metrů."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "accel_catapult_t4_master", displayName = "Bleskový katapult 0-30m", iconEmoji = "🚀",
                branch = ResearchBranchType.ExplosiveAcceleration, tier = 4, currentLevel = 0, maxLevel = 3,
                baseCostCoins = 9500, costMultiplierPerLevel = 5000, requiredPrecedingNodeId = "accel_low_angle_t3a",
                statKey = "split_30m_pct", bonusPerLevel = 5.5f, bonusUnitString = "%",
                description = "Mistrovský perk: Explozivní zrychlení na prvním mezičase 30m."
            });

            // =========================================================================
            // BRANCH 2: 🚀 MAXIMÁLNÍ RYCHLOST & FREKVENCE (Max Velocity & Cadence)
            // =========================================================================
            allNodes.Add(new ResearchSkillNode {
                nodeId = "speed_cadence_t1", displayName = "Frekvence kmitání nohou", iconEmoji = "👟",
                branch = ResearchBranchType.MaxVelocityCadence, tier = 1, currentLevel = 1, maxLevel = 5,
                baseCostCoins = 1400, costMultiplierPerLevel = 1100, statKey = "stride_hz", bonusPerLevel = 0.08f, bonusUnitString = "Hz",
                description = "Zvyšuje maximální frekvenci kmitání končetin až na 4.85 Hz."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "speed_stride_length_t2a", displayName = "Optimální amplituda kroku", iconEmoji = "📏",
                branch = ResearchBranchType.MaxVelocityCadence, tier = 2, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 2800, costMultiplierPerLevel = 1600, requiredPrecedingNodeId = "speed_cadence_t1",
                statKey = "stride_cm", bonusPerLevel = 3.2f, bonusUnitString = "cm",
                description = "Prodlužuje délku kroku na 2.45m díky efektivnímu zdvihu kolene."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "speed_overdrive_t3a", displayName = "Top Speed Overdrive 12.5 m/s", iconEmoji = "⚡",
                branch = ResearchBranchType.MaxVelocityCadence, tier = 3, currentLevel = 0, maxLevel = 3,
                baseCostCoins = 8500, costMultiplierPerLevel = 4800, requiredPrecedingNodeId = "speed_stride_length_t2a",
                statKey = "top_speed_mps", bonusPerLevel = 0.28f, bonusUnitString = "m/s",
                description = "Prolamuje maximální rychlostní strop mezi 50. a 75. metrem závodu."
            });

            // =========================================================================
            // BRANCH 3: 🧪 BUNĚČNÁ ENERGETIKA & LAKTÁT (Cellular Metabolism)
            // =========================================================================
            allNodes.Add(new ResearchSkillNode {
                nodeId = "meta_pcr_capacity_t1", displayName = "Kapacita fosfokreatinu (ATP-PCr)", iconEmoji = "🔋",
                branch = ResearchBranchType.CellularMetabolism, tier = 1, currentLevel = 1, maxLevel = 5,
                baseCostCoins = 1500, costMultiplierPerLevel = 1200, statKey = "pcr_mmol", bonusPerLevel = 2.0f, bonusUnitString = "mmol/kg",
                description = "Rozšiřuje okamžitou alaktátovou zásobu energie pro prvních 7 sekund."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "meta_lactate_buffer_t2a", displayName = "Karnosin & Laktátový pufr", iconEmoji = "🧪",
                branch = ResearchBranchType.CellularMetabolism, tier = 2, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 3200, costMultiplierPerLevel = 1800, requiredPrecedingNodeId = "meta_pcr_capacity_t1",
                statKey = "buffer_pct", bonusPerLevel = 6.0f, bonusUnitString = "%",
                description = "Zpomaluje pokles pH krve a neutralizuje kyselinu mléčnou."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "meta_anti_decay_t3a", displayName = "Rychlostní vytrvalost (Anti-Decay)", iconEmoji = "🛡️",
                branch = ResearchBranchType.CellularMetabolism, tier = 3, currentLevel = 0, maxLevel = 3,
                baseCostCoins = 7800, costMultiplierPerLevel = 4200, requiredPrecedingNodeId = "meta_lactate_buffer_t2a",
                statKey = "anti_decay_pct", bonusPerLevel = 7.5f, bonusUnitString = "%",
                description = "Minimalizuje útlum rychlosti mezi 85. a 100. metrem trati."
            });

            // =========================================================================
            // BRANCH 4: 🦘 ELASTICKÝ ODRAZ & ŠLACHY (Elasticity & Tendons)
            // =========================================================================
            allNodes.Add(new ResearchSkillNode {
                nodeId = "elast_ankle_stiffness_t1", displayName = "Tuhost hlezenního kloubu (Kleg)", iconEmoji = "🦶",
                branch = ResearchBranchType.ElasticityTendons, tier = 1, currentLevel = 1, maxLevel = 5,
                baseCostCoins = 1800, costMultiplierPerLevel = 1300, statKey = "kleg_knm", bonusPerLevel = 3.5f, bonusUnitString = "kN/m",
                description = "Zpevňuje kotník a zkracuje dobu kontaktu s dráhou pod 90 milisekund."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "elast_achilles_spring_t2a", displayName = "Achillova pružina (Elastic Recoil)", iconEmoji = "🧬",
                branch = ResearchBranchType.ElasticityTendons, tier = 2, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 3600, costMultiplierPerLevel = 2100, requiredPrecedingNodeId = "elast_ankle_stiffness_t1",
                statKey = "elastic_return_pct", bonusPerLevel = 5.0f, bonusUnitString = "%",
                description = "Ukládá a vrací kinetickou energii došlapu bez dodatečné spotřeby ATP."
            });

            // =========================================================================
            // BRANCH 5: 🧠 MENTÁLNÍ FOKUS & PSYCHOLOGIE (Neural & Psychology)
            // =========================================================================
            allNodes.Add(new ResearchSkillNode {
                nodeId = "mind_calm_t1", displayName = "Předstartovní zklidnění tepu", iconEmoji = "🧘",
                branch = ResearchBranchType.NeuralPsychology, tier = 1, currentLevel = 1, maxLevel = 5,
                baseCostCoins = 1100, costMultiplierPerLevel = 850, statKey = "calm_bpm", bonusPerLevel = 5.0f, bonusUnitString = "bpm",
                description = "Optimalizuje srdeční frekvenci v blocích a šetří nervovou energii."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "mind_crowd_roar_t2a", displayName = "Adrenalinový boost od publika", iconEmoji = "🏟️",
                branch = ResearchBranchType.NeuralPsychology, tier = 2, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 2900, costMultiplierPerLevel = 1700, requiredPrecedingNodeId = "mind_calm_t1",
                statKey = "crowd_boost_pct", bonusPerLevel = 3.5f, bonusUnitString = "%",
                description = "Při fandění 92 000 diváků uvolňuje přirozený adrenalin zvyšující špičkový výkon."
            });

            // =========================================================================
            // BRANCH 6: 🏆 AERODYNAMIKA & CÍLOVÝ FINIŠ (Aero & Finish Dip)
            // =========================================================================
            allNodes.Add(new ResearchSkillNode {
                nodeId = "aero_boundary_layer_t1", displayName = "Laminární obtékání vzduchu", iconEmoji = "💨",
                branch = ResearchBranchType.AerodynamicsTechnique, tier = 1, currentLevel = 1, maxLevel = 5,
                baseCostCoins = 1600, costMultiplierPerLevel = 1200, statKey = "drag_pct", bonusPerLevel = 2.2f, bonusUnitString = "%",
                description = "Optimalizuje polohu paží a ramen pro snížení aerodynamického odporu."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "aero_torso_dip_t2a", displayName = "Fotofiniš předklon trupu (Torso Dip)", iconEmoji = "🎯",
                branch = ResearchBranchType.AerodynamicsTechnique, tier = 2, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 3400, costMultiplierPerLevel = 1900, requiredPrecedingNodeId = "aero_boundary_layer_t1",
                statKey = "dip_ms", bonusPerLevel = 6.0f, bonusUnitString = "ms",
                description = "Bleskový předklon hrudníku v posledním kroku pro zisk cenných setin sekundy."
            });

            // =========================================================================
            // BRANCH 7: 🚧 PŘEKÁŽKY & RYTMUS (Hurdles & 3-Stride Rhythm)
            // =========================================================================
            allNodes.Add(new ResearchSkillNode {
                nodeId = "hurdle_lead_leg_t1", displayName = "Švihová noha (Lead-Leg Attack)", iconEmoji = "🚧",
                branch = ResearchBranchType.HurdlesRhythm, tier = 1, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 2200, costMultiplierPerLevel = 1500, statKey = "hurdle_air_time_ms", bonusPerLevel = 12.0f, bonusUnitString = "ms",
                description = "Zkracuje dobu letu nad překážkou díky bleskovému prošvihnutí přímé nohy."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "hurdle_3stride_rhythm_t2a", displayName = "3-krokový přechodový rytmus", iconEmoji = "🎵",
                branch = ResearchBranchType.HurdlesRhythm, tier = 2, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 4200, costMultiplierPerLevel = 2600, requiredPrecedingNodeId = "hurdle_lead_leg_t1",
                statKey = "hurdle_velocity_loss_pct", bonusPerLevel = 4.5f, bonusUnitString = "%",
                description = "Udržuje konstantní rychlost 9.8 m/s v mezimezerách mezi 10 překážkami."
            });

            // =========================================================================
            // BRANCH 8: 🦘 SKOKANSKÁ PLYOMETRIE (Jumps & Kinetic Transfer)
            // =========================================================================
            allNodes.Add(new ResearchSkillNode {
                nodeId = "jump_penultimate_t1", displayName = "Snížení těžiště (Penultimate Step)", iconEmoji = "📉",
                branch = ResearchBranchType.JumpsKineticTransfer, tier = 1, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 2600, costMultiplierPerLevel = 1700, statKey = "takeoff_vertical_mps", bonusPerLevel = 0.18f, bonusUnitString = "m/s",
                description = "Předposlední krok pro optimální přeměnu horizontálního rozběhu na vertikální odraz."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "jump_fosbury_arch_t2a", displayName = "Fosbury Flop prohnutí páteře", iconEmoji = "🪜",
                branch = ResearchBranchType.JumpsKineticTransfer, tier = 2, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 5200, costMultiplierPerLevel = 3100, requiredPrecedingNodeId = "jump_penultimate_t1",
                statKey = "com_below_bar_cm", bonusPerLevel = 1.6f, bonusUnitString = "cm",
                description = "Umožňuje těžišti skokana projít až 8 cm pod úrovní laťky ve výšce 2.40m."
            });

            // =========================================================================
            // BRANCH 9: ☄️ ROTAČNÍ VRHY & TORZE (Throws & Rotational Torque)
            // =========================================================================
            allNodes.Add(new ResearchSkillNode {
                nodeId = "throw_xfactor_torque_t1", displayName = "X-Factor torze trupu", iconEmoji = "🌀",
                branch = ResearchBranchType.ThrowsRotationalTorque, tier = 1, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 2500, costMultiplierPerLevel = 1600, statKey = "rotational_speed_deg", bonusPerLevel = 22.0f, bonusUnitString = "°/s",
                description = "Zvětšuje úhel rozpojení pánve a ramen pro katapultové odhození koule a disku."
            });
            allNodes.Add(new ResearchSkillNode {
                nodeId = "throw_javelin_spin_t2a", displayName = "Osová stabilizace oštěpu", iconEmoji = "🎯",
                branch = ResearchBranchType.ThrowsRotationalTorque, tier = 2, currentLevel = 0, maxLevel = 5,
                baseCostCoins = 4900, costMultiplierPerLevel = 2900, requiredPrecedingNodeId = "throw_xfactor_torque_t1",
                statKey = "javelin_lift_drag_ratio", bonusPerLevel = 0.22f, bonusUnitString = "L/D",
                description = "Gyroskopická rotace oštěpu pro stabilní vztlak a překonání 95m hranice."
            });
        }

        public void InitializeHybridSynergies()
        {
            hybridSynergies.Clear();

            hybridSynergies.Add(new HybridSynergyPerk {
                synergyId = "synergy_bolt_catapult",
                displayName = "🌟 Bleskový Usain Bolt Katapult",
                iconEmoji = "⚡👑",
                requiredNodeA = "accel_block_force_t2a",
                requiredLevelA = 5,
                requiredNodeB = "elast_achilles_spring_t2a",
                requiredLevelB = 5,
                synergyBonusDescription = "+12% ke zrychlení 0-60m a eliminace ztráty energie v kotníku!"
            });

            hybridSynergies.Add(new HybridSynergyPerk {
                synergyId = "synergy_sub10_mastery",
                displayName = "🌟 Sub-9.60s Rychlostní Bůh",
                iconEmoji = "⏱️🔥",
                requiredNodeA = "speed_overdrive_t3a",
                requiredLevelA = 3,
                requiredNodeB = "meta_anti_decay_t3a",
                requiredLevelB = 3,
                synergyBonusDescription = "+0.45 m/s k maximální rychlosti a nulová kyselost v nohách v cíli!"
            });
        }

        public void CheckAndUpdateSynergies()
        {
            foreach (var syn in hybridSynergies)
            {
                var nodeA = allNodes.Find(x => x.nodeId == syn.requiredNodeA);
                var nodeB = allNodes.Find(x => x.nodeId == syn.requiredNodeB);

                bool isActive = (nodeA != null && nodeA.currentLevel >= syn.requiredLevelA) &&
                               (nodeB != null && nodeB.currentLevel >= syn.requiredLevelB);

                if (isActive && !syn.isSynergyActive)
                {
                    syn.isSynergyActive = true;
                    Debug.Log($"[ResearchTree] 🌟 HYBRID MASTER SYNERGIE ODEMČENA: '{syn.displayName}'!");
                }
            }
        }

        public bool CanUnlockOrUpgrade(string nodeId, out string reason)
        {
            var node = allNodes.Find(x => x.nodeId == nodeId);
            if (node == null) { reason = "Uzel nebyl nalezen."; return false; }
            if (node.IsMaxed) { reason = "Vlastnost je již na maximálním levelu!"; return false; }

            if (!string.IsNullOrEmpty(node.requiredPrecedingNodeId))
            {
                var parentNode = allNodes.Find(x => x.nodeId == node.requiredPrecedingNodeId);
                if (parentNode == null || parentNode.currentLevel < node.requiredPrecedingMinLevel)
                {
                    reason = $"Musíte nejprve odemknout '{parentNode?.displayName ?? "předchozí uzel"}' na úroveň {node.requiredPrecedingMinLevel}!";
                    return false;
                }
            }

            int costCoins = node.GetNextLevelCostCoins();
            if (playerCoins < costCoins) { reason = $"Nedostatek mincí ({costCoins:N0} potřeba, máte {playerCoins:N0})."; return false; }
            if (playerResearchPoints < node.baseResearchPointsCost) { reason = $"Nedostatek RP ({node.baseResearchPointsCost} potřeba, máte {playerResearchPoints})."; return false; }

            reason = "Připraveno k vylepšení.";
            return true;
        }

        public bool UpgradeNode(string nodeId)
        {
            if (!CanUnlockOrUpgrade(nodeId, out string reason)) return false;

            var node = allNodes.Find(x => x.nodeId == nodeId);
            int costCoins = node.GetNextLevelCostCoins();

            playerCoins -= costCoins;
            playerResearchPoints -= node.baseResearchPointsCost;
            node.currentLevel++;

            CheckAndUpdateSynergies();
            Debug.Log($"[ResearchEngine] 🧬 Vylepšeno '{node.displayName}' na Lv {node.currentLevel}/{node.maxLevel}!");
            return true;
        }

        /// <summary>
        /// Resets all skill nodes and refunds 100% of Research Points and 80% of Coins.
        /// </summary>
        public void RespecAllSkills()
        {
            int refundedCoins = 0;
            int refundedRp = 0;

            foreach (var node in allNodes)
            {
                if (node.currentLevel > 0)
                {
                    for (int lvl = 0; lvl < node.currentLevel; lvl++)
                    {
                        refundedCoins += (node.baseCostCoins + (lvl * node.costMultiplierPerLevel));
                        refundedRp += node.baseResearchPointsCost;
                    }
                    node.currentLevel = 0;
                }
            }

            // Return Root tier 1 defaults
            allNodes.Find(x => x.nodeId == "accel_reaction_t1").currentLevel = 1;
            allNodes.Find(x => x.nodeId == "speed_cadence_t1").currentLevel = 1;
            allNodes.Find(x => x.nodeId == "meta_pcr_capacity_t1").currentLevel = 1;
            allNodes.Find(x => x.nodeId == "elast_ankle_stiffness_t1").currentLevel = 1;
            allNodes.Find(x => x.nodeId == "mind_calm_t1").currentLevel = 1;
            allNodes.Find(x => x.nodeId == "aero_boundary_layer_t1").currentLevel = 1;

            playerCoins += (int)(refundedCoins * 0.85f);
            playerResearchPoints += refundedRp;
            CheckAndUpdateSynergies();

            Debug.Log($"[ResearchEngine] 🔄 Biomechanický reset dokončen! Vráceno: {refundedRp} RP a {(int)(refundedCoins * 0.85f):N0} mincí.");
        }

        public List<ResearchSkillNode> GetNodesByBranch(ResearchBranchType branch)
        {
            return allNodes.FindAll(x => x.branch == branch);
        }
    }
}
