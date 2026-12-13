using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class ArchSlingDynamics
    {
        public float tibPostTendonTensionN = 1450.0f; // Dynamic medial arch tensile sling
        public float sustentaculumButtressingTorqueNm = 54.0f; // Anti-pronation torque
        public float navicularDropSuppressionMm = 1.05f; // Rigid arch suspension
        public float forwardForceTransmissionGainPercent = 13.4f; // Solid mechanical ground lock
    }

    /// <summary>
    /// Master Tibialis Posterior Medial Arch Dynamic Sling & Navicular Drop Prevention Engine.
    /// Simulates primary dynamic medial arch support by m. tibialis posterior tendon sling,
    /// buttressing the sustentaculum tali and preventing pes planus medial foot collapse under 6.8kN.
    /// </summary>
    public class TibialisPosteriorArchSlingEngine : MonoBehaviour
    {
        public static TibialisPosteriorArchSlingEngine Instance { get; private set; }

        [Header("Tibialis Posterior Telemetry")]
        public ArchSlingDynamics activeSling = new ArchSlingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ArchSlingDynamics CalculateArchSling(float tibPostActivation01, float groundReactionForceN)
        {
            activeSling.tibPostTendonTensionN = Mathf.Lerp(450.0f, 1680.0f, tibPostActivation01);
            activeSling.sustentaculumButtressingTorqueNm = Mathf.Lerp(18.0f, 62.0f, tibPostActivation01);

            // Navicular drop suspension:
            float impactRatio = Mathf.Clamp01(groundReactionForceN / 6800.0f);
            activeSling.navicularDropSuppressionMm = Mathf.Lerp(5.2f * impactRatio, 0.95f * impactRatio, tibPostActivation01);
            activeSling.forwardForceTransmissionGainPercent = Mathf.Lerp(3.5f, 15.2f, tibPostActivation01);

            Debug.Log($"[Tibialis Posterior Sling] 🦶 ZADNÍ HOLENNÍ SVAL (M. TIBIALIS POSTERIOR & ZÁVĚS KLENBY): Tah šlachy: {activeSling.tibPostTendonTensionN:F0} N | Vzpěrný moment klenby: {activeSling.sustentaculumButtressingTorqueNm:F1} Nm | Pokles člunkové kosti: {activeSling.navicularDropSuppressionMm:F2} mm (Zisk přenosu odrazu: +{activeSling.forwardForceTransmissionGainPercent:F1}%)!");
            return activeSling;
        }
    }
}
