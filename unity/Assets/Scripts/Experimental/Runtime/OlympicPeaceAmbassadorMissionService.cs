using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Olympic Peace Ambassador & UN Goodwill Mission Service.
    /// Manages the supreme global humanitarian honors bestowed upon multi-time Olympic champions:
    /// United Nations Sports Envoy diplomacy, Olympic flame lighting ceremony, and +60% Universal Moral Prestige aura.
    /// </summary>
    public class OlympicPeaceAmbassadorMissionService : MonoBehaviour
    {
        [System.Serializable]
        public struct PeaceAmbassadorProfile
        {
            public string ambassadorTitle;       // "UN Global Envoy for Peace & Youth Athletics"
            public int diplomaticMissionsCompleted;// e.g. 8 missions
            public bool isOlympicTorchbearerHonored;// True
            public float universalMoralPrestigePct;// +60.0%
            public string diplomaticMissionLog;
        }

        /// <summary>
        /// Pure static calculation of UN peace ambassadorship and global moral prestige.
        /// </summary>
        public static PeaceAmbassadorProfile EvaluateAmbassadorship(
            int completedMissions,
            int olympicGoldMedalsCount)
        {
            bool torchbearer = olympicGoldMedalsCount >= 3;
            float prestige = Mathf.Clamp(completedMissions * 7.5f + (torchbearer ? 20.0f : 0.0f), 0.0f, 60.0f);

            string log = torchbearer
                ? $"UN PEACE ENVOY: {completedMissions} Diplomatic Missions Completed | OLYMPIC TORCHBEARER CEREMONY HONORED (+{prestige:F0}% Universal Moral Prestige)"
                : $"UN DIPLOMATIC MISSIONS: {completedMissions} missions completed (+{prestige:F0}% Moral Prestige).";

            return new PeaceAmbassadorProfile
            {
                ambassadorTitle = "UN Global Goodwill Envoy for Peace & Youth Athletics",
                diplomaticMissionsCompleted = completedMissions,
                isOlympicTorchbearerHonored = torchbearer,
                universalMoralPrestigePct = prestige,
                diplomaticMissionLog = log
            };
        }
    }
}
