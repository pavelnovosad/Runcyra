using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FatPadShockAbsorption
    {
        public float fatPadCompressionMm = 6.2f; // Initial heel strike deformation
        public float dynamicElasticModulusMpa = 3.2f; // Non-linear strain stiffening (0.4MPa -> 3.8MPa)
        public float impactEnergyDissipatedPercent = 65.4f; // Micro-chamber hydrostatic damping
        public float tibialShockwaveReductionPercent = 58.0f; // Tibial stress shield
    }

    /// <summary>
    /// Master Calcaneal Heel Fat Pad Hydrostatic Viscoelastic Cushioning Engine.
    /// Simulates closed-cell adipose tissue shock wave attenuation, non-linear strain stiffening,
    /// and hydrostatic damping protecting the human skeletal framework from ground impact peaks.
    /// </summary>
    public class CalcanealFatPadViscoelasticEngine : MonoBehaviour
    {
        public static CalcanealFatPadViscoelasticEngine Instance { get; private set; }

        [Header("Calcaneal Fat Pad Telemetry")]
        public FatPadShockAbsorption activeFatPad = new FatPadShockAbsorption();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FatPadShockAbsorption CalculateHeelStrikeDamping(float impactForceN, float fatPadHydration01)
        {
            float impactRatio = Mathf.Clamp01(impactForceN / 4000.0f);

            // Non-linear exponential stiffening: E = E0 * exp(alpha * strain)
            activeFatPad.dynamicElasticModulusMpa = Mathf.Lerp(0.45f, 3.85f, impactRatio * impactRatio);
            activeFatPad.fatPadCompressionMm = Mathf.Lerp(2.5f, 8.8f, impactRatio);

            // Hydrostatic damping in micro-chambers
            activeFatPad.impactEnergyDissipatedPercent = Mathf.Lerp(52.0f, 72.0f, fatPadHydration01);
            activeFatPad.tibialShockwaveReductionPercent = activeFatPad.impactEnergyDissipatedPercent * 0.88f;

            Debug.Log($"[Fat Pad Damping] 🦶 TUKOVÝ POLŠTÁŘ PATY: Stlačení: {activeFatPad.fatPadCompressionMm:F1} mm | Dynamický modul: {activeFatPad.dynamicElasticModulusMpa:F2} MPa | Pohlcení nárazu: {activeFatPad.impactEnergyDissipatedPercent:F1}% (Tlumení rázové vlny holeně: -{activeFatPad.tibialShockwaveReductionPercent:F1}%)!");
            return activeFatPad;
        }
    }
}
