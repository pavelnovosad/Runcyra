using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Far-Infrared Sauna Heat Shock Protein (HSP70) Chamber Service.
    /// Manages the team's medical full-spectrum far-infrared sauna facility (75°C):
    /// Cellular Heat Shock Protein (HSP70/HSP90) activation, +28% muscle protein synthesis signaling, and +35% cardiovascular blood plasma expansion.
    /// </summary>
    public class AthleticInfraredSaunaHeatShockService : MonoBehaviour
    {
        [System.Serializable]
        public struct InfraredSaunaState
        {
            public float saunaTemperatureCelsius;// 75.0°C
            public float heatShockProteinHsp70BoostPct;// +28.0%
            public float bloodPlasmaExpansionPct;// +35.0%
            public bool isHspTherapyCompleted;
            public string infraredSaunaReport;
        }

        /// <summary>
        /// Pure static calculation of far-infrared sauna thermal shock and HSP synthesis.
        /// </summary>
        public static InfraredSaunaState EvaluateSaunaSession(
            int sessionMinutes)
        {
            int mins = Mathf.Clamp(sessionMinutes, 15, 45);
            float hsp = 12.0f + ((mins / 45.0f) * 16.0f); // Up to +28%
            float plasma = 15.0f + ((mins / 45.0f) * 20.0f); // Up to +35%

            string report = $"FAR-INFRARED SAUNA (75°C): {mins} Mins Session | HSP70 Synthesis: +{hsp:F0}% | Plasma Volume: +{plasma:F0}%";

            return new InfraredSaunaState
            {
                saunaTemperatureCelsius = 75.0f,
                heatShockProteinHsp70BoostPct = hsp,
                bloodPlasmaExpansionPct = plasma,
                isHspTherapyCompleted = true,
                infraredSaunaReport = report
            };
        }
    }
}
