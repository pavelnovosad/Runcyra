using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA 3D Athlete Legacy Monument & Plaza Statue Builder.
    /// Allows Hall-of-Fame athletes with 5+ major titles to erect permanent 3D bronze/marble statues
    /// in the stadium plaza with inscribed career milestones, awarding +15% permanent club prestige.
    /// </summary>
    public class AthleteLegacyStatueCustomizerService : MonoBehaviour
    {
        public enum StatueMaterialType
        {
            PolishedBronze,
            WhiteCarraraMarble,
            AnodizedObsidian,
            GoldenTitanium
        }

        public enum VictoryPoseType
        {
            LightningBoltPose,
            BatonRaiseOverhead,
            OlympicMedalBite,
            TracksideFlagLapRun
        }

        [System.Serializable]
        public struct StatueMonumentConfig
        {
            public string athleteName;
            public StatueMaterialType materialType;
            public VictoryPoseType poseType;
            public string goldPlaqueInscription;
            public float monumentPrestigeBonusPct;// +15%
            public float fanAttractionMultiplier; // 1.20x
            public Color materialBaseColor;
            public float materialSmoothness;
            public string monumentSummary;
        }

        /// <summary>
        /// Pure static builder creating permanent stadium statue monument configuration.
        /// </summary>
        public static StatueMonumentConfig BuildMonument(
            string athleteName,
            StatueMaterialType material,
            VictoryPoseType pose,
            int goldMedalsWon,
            int worldRecordsBroken,
            string signatureRecordText)
        {
            Color baseCol;
            float smooth;

            switch (material)
            {
                case StatueMaterialType.GoldenTitanium:
                    baseCol = new Color(1.0f, 0.82f, 0.25f, 1.0f);
                    smooth = 0.92f;
                    break;

                case StatueMaterialType.WhiteCarraraMarble:
                    baseCol = new Color(0.92f, 0.90f, 0.88f, 1.0f);
                    smooth = 0.65f;
                    break;

                case StatueMaterialType.AnodizedObsidian:
                    baseCol = new Color(0.08f, 0.08f, 0.10f, 1.0f);
                    smooth = 0.88f;
                    break;

                case StatueMaterialType.PolishedBronze:
                default:
                    baseCol = new Color(0.65f, 0.42f, 0.22f, 1.0f);
                    smooth = 0.78f;
                    break;
            }

            string plaque = $"IN HONOR OF {athleteName.ToUpperInvariant()}\n" +
                            $"🥇 {goldMedalsWon} CHAMPIONSHIP GOLDS • ⚡ {worldRecordsBroken} WORLD RECORDS\n" +
                            $"LEGENDARY MARK: {signatureRecordText}";

            return new StatueMonumentConfig
            {
                athleteName = athleteName ?? "Legend",
                materialType = material,
                poseType = pose,
                goldPlaqueInscription = plaque,
                monumentPrestigeBonusPct = 15.0f,
                fanAttractionMultiplier = 1.20f,
                materialBaseColor = baseCol,
                materialSmoothness = smooth,
                monumentSummary = $"Plaza Monument: {athleteName} [{material} / {pose}] | +15% Club Prestige"
            };
        }
    }
}
