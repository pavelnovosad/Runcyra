using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Liposomal Glutathione (GSH) & MitoQ Mitochondrial Shield Service.
    /// Manages clinical intracellular antioxidant protection combining pharmaceutical liposomal reduced L-Glutathione (GSH) and mitochondria-targeted ubiquinone (MitoQ):
    /// Elevates cellular master antioxidant pools (+85% GSH), eliminates lipid peroxidation byproducts (-75% MDA), and stabilizes mitochondrial membrane potential (+40%).
    /// </summary>
    public class AthleticLiposomalGlutathioneMitoShieldService : MonoBehaviour
    {
        [System.Serializable]
        public struct GlutathioneMitoState
        {
            public float intracellularGshPoolBoostPct;// +85.0%
            public float lipidPeroxidationDropPct;    // -75.0%
            public float mitochondrialPotentialBoostPct;// +40.0%
            public bool isGlutathioneShieldActive;
            public string glutathioneClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of liposomal glutathione and MitoQ therapy.
        /// </summary>
        public static GlutathioneMitoState EvaluateGlutathioneProtocol(
            int protocolWeeks)
        {
            int weeks = Mathf.Clamp(protocolWeeks, 1, 8);
            float gsh = 45.0f + ((weeks / 8.0f) * 40.0f);   // Up to +85%
            float lipid = 40.0f + ((weeks / 8.0f) * 35.0f); // Up to -75%
            float mito = 20.0f + ((weeks / 8.0f) * 20.0f);  // Up to +40%

            string report = $"LIPOSOMAL GLUTATHIONE & MITOQ: {weeks} Weeks | GSH Pool: +{gsh:F0}% | Lipid Peroxidation: -{lipid:F0}% | Mito Potential: +{mito:F0}%";

            return new GlutathioneMitoState
            {
                intracellularGshPoolBoostPct = gsh,
                lipidPeroxidationDropPct = lipid,
                mitochondrialPotentialBoostPct = mito,
                isGlutathioneShieldActive = true,
                glutathioneClinicalReport = report
            };
        }
    }
}
