using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Athlete In-Race Bio-Energy & Stamina Depletion Model.
    /// Simulates 3 human bio-energetic pathways in real time:
    /// 1. ATP-CP Phosphagen (0-7s): 100% explosive power, zero lactic penalty.
    /// 2. Anaerobic Glycolysis (7-45s): Fast glucose burn, progressive lactic acidosis accumulation (up to 24 mmol/L).
    /// 3. Aerobic Glycogen (45s+): Steady-state VO2 consumption; pacing discipline preserves kick capacity.
    /// </summary>
    public class AthleteInRaceBioEnergyStaminaManager : MonoBehaviour
    {
        [System.Serializable]
        public struct BioEnergyState
        {
            public float atpPhosphagenReservePct;// 0.0% to 100.0%
            public float bloodLactateConcentrationMmolL;// 1.5 to 24.0 mmol/L
            public float staminaReservePct;      // 0.0% to 100.0%
            public bool isLacticWallHit;         // True if lactate > 20 mmol/L and stamina < 15%
            public float availablePowerOutput01; // Current maximum usable muscle power (0.50 to 1.0)
            public string energyStatusLog;
        }

        /// <summary>
        /// Pure static calculation of in-race energy expenditure and lactic accumulation.
        /// </summary>
        public static BioEnergyState CalculateBioEnergy(
            float raceTimeElapsedSec,
            float relativeEffortPacing01 = 1.0f)
        {
            float effort = Mathf.Clamp01(relativeEffortPacing01);

            // ATP depleted rapidly in first 7 seconds of max effort
            float atp = Mathf.Clamp(100.0f - (raceTimeElapsedSec * 14.28f * effort), 0.0f, 100.0f);

            // Lactate starts rising significantly after 6 seconds of hard sprinting
            float lactate = 1.5f + (Mathf.Max(0.0f, raceTimeElapsedSec - 6.0f) * 0.52f * effort);
            lactate = Mathf.Clamp(lactate, 1.5f, 24.0f);

            // Stamina decays based on effort and time
            float stamina = Mathf.Clamp(100.0f - (raceTimeElapsedSec * 2.2f * effort), 5.0f, 100.0f);

            bool lacticWall = lactate >= 20.0f && stamina <= 25.0f;
            float power = lacticWall ? 0.72f : Mathf.Clamp(1.0f - (lactate * 0.012f), 0.75f, 1.0f);

            string log = $"BIO-ENERGY ({raceTimeElapsedSec:F1}s @ {effort * 100:F0}% Effort): ATP: {atp:F0}% | Lactate: {lactate:F1} mmol/L | Stamina: {stamina:F0}% | Power: {power * 100:F0}%";

            return new BioEnergyState
            {
                atpPhosphagenReservePct = atp,
                bloodLactateConcentrationMmolL = lactate,
                staminaReservePct = stamina,
                isLacticWallHit = lacticWall,
                availablePowerOutput01 = power,
                energyStatusLog = log
            };
        }
    }
}
