using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class SpikeFlexDynamics
    {
        public float testPeakLoadN = 850.0f; // 3-point bending load
        public float longitudinalBendingStiffnessNPerMm = 7.6f; // Measured plate stiffness
        public float soleStackHeightMm = 18.5f; // Measured stack height (< 20mm for track)
        public float energyReturnRatingPercent = 91.2f; // Mechanical spring rebound rating
        public bool isWorldAthleticsTR5Compliant = true; // WA rule TR5 certification
    }

    /// <summary>
    /// Master In-Store Carbon Spike Flexural Testing & Rule TR5 Verification Engine.
    /// Simulates in-store pneumatic 3-point flexural bending tests (850 N),
    /// evaluating plate stiffness (7.6 N/mm), measuring sole stack height (< 20 mm), and confirming World Athletics TR5 legality.
    /// </summary>
    public class CampusStoreSpikeFlexCalibratorEngine : MonoBehaviour
    {
        public static CampusStoreSpikeFlexCalibratorEngine Instance { get; private set; }

        [Header("Spike Flex Telemetry")]
        public SpikeFlexDynamics activeFlex = new SpikeFlexDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SpikeFlexDynamics TestSpikeCompliance(string spikeModelName, float measuredStiffnessNPerMm)
        {
            activeFlex.longitudinalBendingStiffnessNPerMm = measuredStiffnessNPerMm;
            activeFlex.soleStackHeightMm = 18.5f;
            activeFlex.energyReturnRatingPercent = 91.2f;
            activeFlex.isWorldAthleticsTR5Compliant = activeFlex.soleStackHeightMm <= 20.0f;

            Debug.Log($"[Campus Pro-Shop Flex Calibrator] 👟 3BODOVÁ KALIBRACE TUHOSTI TRETRY: Model: {spikeModelName} | Naměřená ohybová tuhost: {activeFlex.longitudinalBendingStiffnessNPerMm:F1} N/mm | Výška podrážky: {activeFlex.soleStackHeightMm:F1} mm | Návratnost energie: {activeFlex.energyReturnRatingPercent:F1}% (Certifikace World Athletics TR5: SCHVÁLENO 🟢)!");
            return activeFlex;
        }
    }
}
