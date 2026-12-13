using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PeroneusTertiusDynamics
    {
        public float peroneusTertiusPreTensionN = 310.0f; // Active eversion-dorsiflexion pre-load
        public float ankleDorsiflexionAngleDeg = 16.5f; // Pre-strike toe elevation
        public float ankleEversionAngleDeg = 4.8f; // Lateral plate alignment
        public float hurdleClearanceTransitionGainPercent = 11.2f; // Zero drag obstacle turnover
    }

    /// <summary>
    /// Master Peroneus Tertius Eversion-Dorsiflexion Pre-Strike Posture Engine.
    /// Simulates dynamic swing-phase co-activation of m. peroneus tertius combining ankle dorsiflexion
    /// with slight eversion, optimizing spike plate attack angle and eliminating medial foot drag.
    /// </summary>
    public class PeroneusTertiusPostureEngine : MonoBehaviour
    {
        public static PeroneusTertiusPostureEngine Instance { get; private set; }

        [Header("Peroneus Tertius Telemetry")]
        public PeroneusTertiusDynamics activePosture = new PeroneusTertiusDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PeroneusTertiusDynamics CalculatePreStrikePosture(float peroneusTertiusActivation01, float hurdleFlightVelocityMs)
        {
            activePosture.peroneusTertiusPreTensionN = Mathf.Lerp(90.0f, 380.0f, peroneusTertiusActivation01);
            activePosture.ankleDorsiflexionAngleDeg = Mathf.Lerp(6.0f, 18.5f, peroneusTertiusActivation01);

            // Ankle eversion alignment prevents medial trip catches over hurdles:
            activePosture.ankleEversionAngleDeg = Mathf.Lerp(1.2f, 5.8f, peroneusTertiusActivation01);
            activePosture.hurdleClearanceTransitionGainPercent = Mathf.Lerp(2.5f, 13.5f, peroneusTertiusActivation01);

            Debug.Log($"[Peroneus Tertius Posture] 🦶 TŘETÍ LÝTKOVÝ SVAL (M. PERONEUS TERTIUS): Předpínací tah: {activePosture.peroneusTertiusPreTensionN:F0} N | Dorzální flexe: {activePosture.ankleDorsiflexionAngleDeg:F1}° | Everze: {activePosture.ankleEversionAngleDeg:F1}° (Přechod přes překážku: +{activePosture.hurdleClearanceTransitionGainPercent:F1}%)!");
            return activePosture;
        }
    }
}
