using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Hall of Fame 3D Trophy Room & Museum Showcase System.
    /// Tracks championship medals, Diamond League Trophies, framed record BIBs,
    /// custom prototype spike stands, and calculates Museum Prestige Aura multipliers.
    /// </summary>
    public class HallOfFameMuseumService : MonoBehaviour
    {
        [System.Serializable]
        public struct MuseumExhibitItem
        {
            public string exhibitId;
            public string title;
            public string eventCategory;        // e.g. "100m Final", "Olympic Games", "Diamond League"
            public string dateAchievedIso;
            public string markRecordText;       // e.g. "9.68s (+1.4 m/s)"
            public int prestigeValue;
            public string modelPrefabId;        // e.g. "Prefab_GoldMedal", "Prefab_DiamondTrophy"
        }

        [System.Serializable]
        public struct MuseumPrestigeSummary
        {
            public int totalExhibits;
            public int goldMedalsCount;
            public int diamondTrophiesCount;
            public int totalPrestigePoints;
            public float fanGrowthMultiplier;   // 1.05x to 1.45x
            public float sponsorRevenueBonusPct;// +10% to +50%
            public string museumTierName;       // "Local Club Trophy Shelf", "National Hall of Fame", "Global Legend Sanctuary"
        }

        /// <summary>
        /// Pure static calculation of museum prestige rating from trophy inventory.
        /// </summary>
        public static MuseumPrestigeSummary CalculateMuseumRating(
            int goldMedals,
            int silverMedals,
            int bronzeMedals,
            int diamondTrophies,
            int worldRecordsBroken)
        {
            int total = goldMedals + silverMedals + bronzeMedals + diamondTrophies + worldRecordsBroken;
            int pts = (goldMedals * 50) + (silverMedals * 25) + (bronzeMedals * 10) + (diamondTrophies * 100) + (worldRecordsBroken * 250);

            float fanMult = 1.0f + Mathf.Clamp(pts * 0.0004f, 0f, 0.45f);
            float sponsorBonus = Mathf.Clamp(pts * 0.05f, 0f, 50f);

            string tier;
            if (pts >= 1000)     tier = "Global Legend Sanctuary (Pinnacle)";
            else if (pts >= 450) tier = "World Champion Gallery";
            else if (pts >= 150) tier = "National Hall of Fame";
            else if (pts >= 40)  tier = "Elite Club Trophy Showcase";
            else                 tier = "Rookie Memorabilia Shelf";

            return new MuseumPrestigeSummary
            {
                totalExhibits = total,
                goldMedalsCount = goldMedals,
                diamondTrophiesCount = diamondTrophies,
                totalPrestigePoints = pts,
                fanGrowthMultiplier = fanMult,
                sponsorRevenueBonusPct = sponsorBonus,
                museumTierName = tier
            };
        }
    }
}
