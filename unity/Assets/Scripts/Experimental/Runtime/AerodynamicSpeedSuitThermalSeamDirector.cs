using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Aerodynamic Speed-Suit Sonic-Welded Vortex Tripwire Director.
    /// Simulates custom Olympic sprint skinsuits: Sonic-welded zero-drag seams, textured micro-dimple
    /// boundary-layer vortex tripwires on deltoids and quads (-4.5% aero drag), 28°C phase-change cooling, and hydrophobic sheen.
    /// </summary>
    public class AerodynamicSpeedSuitThermalSeamDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SpeedSuitState
        {
            public float aerodynamicDragReductionPct;// -4.5%
            public float thermoregulationCoolingBoostPct;// +35.0%
            public float hydrophobicRepellency01;    // 0.95
            public bool isVortexTripwireActive;
            public string speedSuitTechnicalReport;
        }

        /// <summary>
        /// Pure static calculation of aerodynamic speed suit optimization.
        /// </summary>
        public static SpeedSuitState EvaluateSpeedSuit(
            int suitUpgradeLevel)
        {
            int level = Mathf.Clamp(suitUpgradeLevel, 1, 5);
            float drag = 2.0f + ((level / 5.0f) * 2.5f);     // Up to -4.5%
            float cooling = 15.0f + ((level / 5.0f) * 20.0f);// Up to +35%

            string report = $"AERODYNAMIC SPEED-SUIT (Level {level} Sonic-Welded): Aero Drag: -{drag:F1}% | Thermoregulation: +{cooling:F0}% | Hydrophobic: 95% [VORTEX BOUNDARY LAYER ACTIVE]";

            return new SpeedSuitState
            {
                aerodynamicDragReductionPct = drag,
                thermoregulationCoolingBoostPct = cooling,
                hydrophobicRepellency01 = 0.95f,
                isVortexTripwireActive = true,
                speedSuitTechnicalReport = report
            };
        }
    }
}
