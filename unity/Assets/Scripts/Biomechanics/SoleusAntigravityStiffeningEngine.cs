using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class SoleusStiffeningDynamics
    {
        public float soleusTonicTensionN = 3850.0f; // Continuous postural support
        public float ankleQuasiStiffnessKNm = 620.0f; // High-compliance anti-gravitational spring
        public float tibialAnteriorShankLeanDeg = 12.5f; // Ankle shank angle constraint
        public float stanceMetabolicEfficiencyGainPercent = 16.8f; // Slow-twitch oxidative endurance
    }

    /// <summary>
    /// Master Soleus Postural Antigravity & High-Compliance Ankle Stiffening Engine.
    /// Simulates slow-twitch oxidative m. soleus tonic contraction providing steady-state ankle
    /// quasi-stiffness, restraining anterior tibial translation and maximizing stance phase energy return.
    /// </summary>
    public class SoleusAntigravityStiffeningEngine : MonoBehaviour
    {
        public static SoleusAntigravityStiffeningEngine Instance { get; private set; }

        [Header("Soleus Telemetry")]
        public SoleusStiffeningDynamics activeStiffening = new SoleusStiffeningDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SoleusStiffeningDynamics CalculateSoleusStiffening(float soleusActivation01, float groundReactionForceN)
        {
            activeStiffening.soleusTonicTensionN = Mathf.Lerp(1400.0f, 4200.0f, soleusActivation01);
            activeStiffening.ankleQuasiStiffnessKNm = Mathf.Lerp(340.0f, 680.0f, soleusActivation01);

            // Restrains excessive anterior tibial translation:
            activeStiffening.tibialAnteriorShankLeanDeg = Mathf.Lerp(18.5f, 11.2f, soleusActivation01);
            activeStiffening.stanceMetabolicEfficiencyGainPercent = Mathf.Lerp(5.0f, 19.5f, soleusActivation01);

            Debug.Log($"[Soleus Antigravity Stiffener] 🦵 ŠIKMÝ SVAL LÝTKOVÝ (M. SOLEUS): Tonický tah: {activeStiffening.soleusTonicTensionN:F0} N | Tuhost hlezenní pružiny: {activeStiffening.ankleQuasiStiffnessKNm:F0} kN/m | Úhel náklonu holeně: {activeStiffening.tibialAnteriorShankLeanDeg:F1}° (Úspora metabolické energie: +{activeStiffening.stanceMetabolicEfficiencyGainPercent:F1}%)!");
            return activeStiffening;
        }
    }
}
