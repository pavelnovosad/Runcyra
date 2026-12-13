using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PoleVaultRatingDynamics
    {
        public float poleLengthMeters = 5.10f; // Competition pole length
        public float athleteWeightRatingLbs = 210.0f; // Weight rating
        public float centerSpanDeflectionFlexNumberMm = 14.2f; // 50lb dead-weight flex number
        public float carbonSailpieceEnergyReturnPercent = 94.5f; // Unbending catapult elasticity
        public float pushOffHeightBonusCm = 18.0f; // Additional height over crossbar
        public bool isWorldAthleticsCertified = true; // Certified pole
    }

    /// <summary>
    /// Master Pole Vault Flex Rating & Weight Calibration Engine.
    /// Simulates center-span 50 lb dead-weight deflection testing (14.2 mm flex rating),
    /// carbon sailpiece stiffness calibration (210 lbs rating), and push-off height potential boost (+18 cm).
    /// </summary>
    public class CampusStorePoleVaultRatingEngine : MonoBehaviour
    {
        public static CampusStorePoleVaultRatingEngine Instance { get; private set; }

        [Header("Pole Vault Rating Telemetry")]
        public PoleVaultRatingDynamics activePole = new PoleVaultRatingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PoleVaultRatingDynamics CalibratePoleFlex(string athleteName, float poleLength, float athleteWeightLbs)
        {
            activePole.poleLengthMeters = poleLength;
            activePole.athleteWeightRatingLbs = athleteWeightLbs;
            activePole.centerSpanDeflectionFlexNumberMm = 14.2f;
            activePole.carbonSailpieceEnergyReturnPercent = 94.5f;
            activePole.pushOffHeightBonusCm = 18.0f;
            activePole.isWorldAthleticsCertified = true;

            Debug.Log($"[Campus Pro-Shop Pole Vault Rack] 🎋 KALIBRACE PRŮHYBU SKOKANSKÉ TYČE: Atlet: {athleteName} | Délka tyče: {activePole.poleLengthMeters:F2} m | Hmotnostní certifikace: {activePole.athleteWeightRatingLbs:F0} lbs | Číslo průhybu (Flex): {activePole.centerSpanDeflectionFlexNumberMm:F1} mm | Nárůst výšky nad laťkou: +{activePole.pushOffHeightBonusCm:F0} cm (Certifikace IAAF: PLATNÁ 🟢)!");
            return activePole;
        }
    }
}
