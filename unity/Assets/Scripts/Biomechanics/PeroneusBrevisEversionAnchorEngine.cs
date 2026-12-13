using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PeroneusBrevisDynamics
    {
        public float peroneusBrevisTendonTensionN = 890.0f; // 5th metatarsal base eversion tension
        public float dynamicEversionTorqueNm = 34.5f; // Anti-inversion defense torque
        public float ankleInversionSprainDefensePercent = 91.5f; // Ligament protection
        public float lateralGroundReactionEfficiencyPercent = 12.6f; // Rapid curve acceleration
    }

    /// <summary>
    /// Master Peroneus Brevis Styloid Anchor & Lateral Inversion Sprain Defense Engine.
    /// Simulates dynamic eversion tethering by m. peroneus brevis inserting into the 5th metatarsal base,
    /// generating rapid protective eversion torque against sudden inversion shocks on uneven ground.
    /// </summary>
    public class PeroneusBrevisEversionAnchorEngine : MonoBehaviour
    {
        public static PeroneusBrevisEversionAnchorEngine Instance { get; private set; }

        [Header("Peroneus Brevis Telemetry")]
        public PeroneusBrevisDynamics activeAnchor = new PeroneusBrevisDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PeroneusBrevisDynamics CalculateEversionAnchor(float peroneusBrevisActivation01, float inversionRiskMomentNm)
        {
            activeAnchor.peroneusBrevisTendonTensionN = Mathf.Lerp(280.0f, 1020.0f, peroneusBrevisActivation01);
            activeAnchor.dynamicEversionTorqueNm = Mathf.Lerp(12.0f, 42.0f, peroneusBrevisActivation01);

            // Fast protective eversion reflex arc:
            activeAnchor.ankleInversionSprainDefensePercent = Mathf.Lerp(45.0f, 96.0f, peroneusBrevisActivation01);
            activeAnchor.lateralGroundReactionEfficiencyPercent = Mathf.Lerp(3.0f, 14.8f, peroneusBrevisActivation01);

            Debug.Log($"[Peroneus Brevis Anchor] 🦶 KRÁTKÝ LÝTKOVÝ SVAL (M. PERONEUS BREVIS): Tah šlachy na 5. metatarz: {activeAnchor.peroneusBrevisTendonTensionN:F0} N | Everzní moment: {activeAnchor.dynamicEversionTorqueNm:F1} Nm | Ochrana před výronem kotníku: {activeAnchor.ankleInversionSprainDefensePercent:F1}% (Zisk laterálního odrazu: +{activeAnchor.lateralGroundReactionEfficiencyPercent:F1}%)!");
            return activeAnchor;
        }
    }
}
