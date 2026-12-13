using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Liposomal Astaxanthin Mitochondrial Redox Shield Service.
    /// Manages clinical mitochondrial inner-membrane antioxidant protection utilizing pharmaceutical liposomal Astaxanthin (from Haematococcus pluvialis microalgae):
    /// Spans the lipid bilayer, quenches singlet oxygen free radicals (+85%), blocks exercise-induced creatine kinase muscle leakage (-70%), and enhances endurance output (+40%).
    /// </summary>
    public class AthleticAstaxanthinRedoxShieldService : MonoBehaviour
    {
        [System.Serializable]
        public struct AstaxanthinRedoxState
        {
            public float singletOxygenScavengingBoostPct;// +85.0%
            public float creatineKinaseDamageDropPct;    // -70.0%
            public float mitochondrialEnduranceBoostPct; // +40.0%
            public bool isAstaxanthinProtocolActive;
            public string astaxanthinClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of liposomal astaxanthin redox shield therapy.
        /// </summary>
        public static AstaxanthinRedoxState EvaluateAstaxanthinProtocol(
            int protocolWeeks)
        {
            int weeks = Mathf.Clamp(protocolWeeks, 1, 8);
            float scav = 45.0f + ((weeks / 8.0f) * 40.0f);  // Up to +85%
            float ck = 35.0f + ((weeks / 8.0f) * 35.0f);    // Up to -70%
            float endur = 20.0f + ((weeks / 8.0f) * 20.0f); // Up to +40%

            string report = $"LIPOSOMAL ASTAXANTHIN: {weeks} Weeks | Singlet Oxygen Shield: +{scav:F0}% | CK Muscle Protection: -{ck:F0}% | Mitochondrial Output: +{endur:F0}%";

            return new AstaxanthinRedoxState
            {
                singletOxygenScavengingBoostPct = scav,
                creatineKinaseDamageDropPct = ck,
                mitochondrialEnduranceBoostPct = endur,
                isAstaxanthinProtocolActive = true,
                astaxanthinClinicalReport = report
            };
        }
    }
}
