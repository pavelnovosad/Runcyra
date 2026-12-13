using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Liposomal Urolithin A Mitophagy & Mitochondrial Power Service.
    /// Manages clinical mitochondrial quality-control protocols utilizing pure liposomal Urolithin A (from ellagitannin bioconversion):
    /// Activates Pink1/Parkin-mediated selective mitophagy to clear fragmented mitochondria (+85%), stimulates mitochondrial biogenesis (+45%), and improves power endurance.
    /// </summary>
    public class AthleticUrolithinAMitophagyService : MonoBehaviour
    {
        [System.Serializable]
        public struct UrolithinAMitophagyState
        {
            public float mitophagyClearanceBoostPct;  // +85.0%
            public float mitochondrialBiogenesisBoostPct;// +45.0%
            public float muscularPowerEnduranceBoostPct;// +40.0%
            public bool isUrolithinAProtocolActive;
            public string urolithinAClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of liposomal Urolithin A mitophagy therapy.
        /// </summary>
        public static UrolithinAMitophagyState EvaluateUrolithinAProtocol(
            int protocolWeeks)
        {
            int weeks = Mathf.Clamp(protocolWeeks, 1, 8);
            float mito = 45.0f + ((weeks / 8.0f) * 40.0f);   // Up to +85%
            float bio = 20.0f + ((weeks / 8.0f) * 25.0f);    // Up to +45%
            float power = 20.0f + ((weeks / 8.0f) * 20.0f);  // Up to +40%

            string report = $"UROLITHIN A MITOPHAGY: {weeks} Weeks | Mitophagy Clearance: +{mito:F0}% | Biogenesis: +{bio:F0}% | Power Output: +{power:F0}%";

            return new UrolithinAMitophagyState
            {
                mitophagyClearanceBoostPct = mito,
                mitochondrialBiogenesisBoostPct = bio,
                muscularPowerEnduranceBoostPct = power,
                isUrolithinAProtocolActive = true,
                urolithinAClinicalReport = report
            };
        }
    }
}
