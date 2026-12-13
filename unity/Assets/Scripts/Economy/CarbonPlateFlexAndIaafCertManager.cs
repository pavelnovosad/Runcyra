using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class CarbonFlexTestReport
    {
        public string shoeName = "Nike Air Zoom Maxfly 2";
        public float bendingStiffnessNm2 = 52.4f; // Longitudinal bending stiffness
        public float soleStackHeightMm = 19.4f; // IAAF Rule TR5.2 maximum is 20.0mm
        public float energyReturnRatioPercent = 92.8f;
        public bool isIaafOlympicCertified = true;
        public string certificationBadgeCode = "WA-CERT-2026-OLYMPIC-LEGAL";
    }

    /// <summary>
    /// Master Carbon Plate Flex-Testing, IAAF 20mm Stack Height Certification,
    /// and Diamond League Prize Multiplier Token Engine.
    /// </summary>
    public class CarbonPlateFlexAndIaafCertManager : MonoBehaviour
    {
        public static CarbonPlateFlexAndIaafCertManager Instance { get; private set; }

        [Header("Hydraulic 3-Point Bending Rig")]
        public CarbonFlexTestReport latestFlexReport = new CarbonFlexTestReport();
        public bool isHydraulicTestActive = false;

        [Header("Prize Money Multipliers")]
        public float activePrizeMultiplier = 1.0f; // e.g. 2.0x for Diamond multiplier
        public int worldRecordBountyTokens = 3; // Extra bonus coins on breaking World Record

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CarbonFlexTestReport RunHydraulicBendingTest(string shoeId, float baseStiffness, float stackHeight)
        {
            isHydraulicTestActive = true;

            latestFlexReport.shoeName = shoeId;
            latestFlexReport.bendingStiffnessNm2 = baseStiffness;
            latestFlexReport.soleStackHeightMm = stackHeight;
            latestFlexReport.energyReturnRatioPercent = Mathf.Clamp(75f + (baseStiffness * 0.35f), 80f, 96f);

            // IAAF Rule TR5.2 check
            latestFlexReport.isIaafOlympicCertified = stackHeight <= 20.0f;
            latestFlexReport.certificationBadgeCode = latestFlexReport.isIaafOlympicCertified ? "WA-CERT-2026-OLYMPIC-LEGAL" : "DISQUALIFIED_EXCEEDS_20MM";

            Debug.Log($"[FlexTester] 🔬 Test tuhosti dokončen pro '{shoeId}'! Tuhost: {latestFlexReport.bendingStiffnessNm2:F1} N·m² | Stack: {latestFlexReport.soleStackHeightMm:F1}mm | Certifikace: {latestFlexReport.certificationBadgeCode}");
            return latestFlexReport;
        }

        public bool ActivateDiamondPrizeMultiplier(int costGems)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || shop.playerGems < costGems) return false;

            shop.playerGems -= costGems;
            activePrizeMultiplier = 2.0f;

            Debug.Log($"[PrizeMultiplier] 💎 2.0x Multiplikátor odměn v Diamantové lize aktivován!");
            return true;
        }
    }
}
