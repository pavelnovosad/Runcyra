using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Diplomatic Passport & Olympic Cultural Attaché Service.
    /// Simulates official diplomatic status conferred by national governments to legendary Olympic champions:
    /// Diplomatic Passport with expedited VIP terminal transit, customs immunity for experimental prototype spikes,
    /// and permanent +50% Global State Respect.
    /// </summary>
    public class DiplomaticPassportAthleticsAttachService : MonoBehaviour
    {
        [System.Serializable]
        public struct DiplomaticStatusProfile
        {
            public string issuingNation;         // e.g. "Republic of Cyra / Olympic Ministry"
            public bool isDiplomaticPassportActive;// True
            public bool hasCustomsInspectionImmunity;// True (Zero baggage inspection delay)
            public float globalStateRespectBoostPct;// +50.0%
            public string diplomaticStatusDecree;
        }

        /// <summary>
        /// Pure static evaluation of diplomatic attaché eligibility and border privileges.
        /// </summary>
        public static DiplomaticStatusProfile EvaluateDiplomaticStatus(
            string nation,
            int olympicGoldMedalsCount)
        {
            bool eligible = olympicGoldMedalsCount >= 3;
            float respect = eligible ? 50.0f : 15.0f;

            string decree = eligible
                ? $"DIPLOMATIC ATTACHÉ ACCREDITED: {nation} Foreign Ministry has issued Diplomatic Passport #CYRA-001 (VIP Fast-Track & Prototype Customs Immunity Active)."
                : "CONSULAR COURTESY: Standard expedited athlete travel pass.";

            return new DiplomaticStatusProfile
            {
                issuingNation = nation,
                isDiplomaticPassportActive = eligible,
                hasCustomsInspectionImmunity = eligible,
                globalStateRespectBoostPct = respect,
                diplomaticStatusDecree = decree
            };
        }
    }
}
