using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Photobiomodulation Multi-Wavelength Laser Clinic Service.
    /// Manages the team's medical Class IV infrared cold laser therapy facility (810nm & 980nm dual wavelengths):
    /// Deep tendon collagen remodeling, +35% accelerated tendon/ligament repair, and -45% chronic tendinopathy inflammation.
    /// </summary>
    public class AthleticPhotobiomodulationLaserClinicService : MonoBehaviour
    {
        [System.Serializable]
        public struct LaserClinicState
        {
            public string laserClinicName;       // "Cyra Photobiomodulation & Tendon Institute"
            public float primaryLaserWavelengthNm;// 810.0 nm
            public float secondaryLaserWavelengthNm;// 980.0 nm
            public float tendonRecoveryAccelerationPct;// +35.0%
            public float tendinopathyInflammationReductionPct;// -45.0%
            public string laserClinicReport;
        }

        /// <summary>
        /// Pure static calculation of photobiomodulation laser therapy effectiveness.
        /// </summary>
        public static LaserClinicState EvaluateLaserTherapy(
            int clinicTier)
        {
            int tier = Mathf.Clamp(clinicTier, 1, 5);
            float recovery = 15.0f + (tier * 4.0f); // Up to +35%
            float inflammation = 20.0f + (tier * 5.0f); // Up to -45%

            string report = $"LASER CLINIC [Tier {tier}]: 810nm/980nm Dual-Wavelength | Tendon Repair: +{recovery:F0}% | Tendinopathy Reduction: -{inflammation:F0}%";

            return new LaserClinicState
            {
                laserClinicName = "Cyra Photobiomodulation & Tendon Regeneration Clinic",
                primaryLaserWavelengthNm = 810.0f,
                secondaryLaserWavelengthNm = 980.0f,
                tendonRecoveryAccelerationPct = recovery,
                tendinopathyInflammationReductionPct = inflammation,
                laserClinicReport = report
            };
        }
    }
}
