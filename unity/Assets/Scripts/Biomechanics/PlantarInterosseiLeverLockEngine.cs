using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class ForefootLeverLockDynamics
    {
        public float digitAdductionTightness01 = 0.96f; // Clamped digits to 2nd ray
        public float plantarInterosseiForceN = 380.0f; // Multi-digit compressive tension
        public float sagittalMomentArmGainPercent = 12.4f; // Rigid composite beam extension
        public float pushOffPowerTransferPercent = 98.6f; // Monolithic propulsion lever
    }

    /// <summary>
    /// Master Plantar Interossei Multi-Digit Adduction & Forefoot Rigid Lever Lock Engine.
    /// Simulates plantar interossei muscle contraction adducting 3rd, 4th, and 5th digits tightly against
    /// the 2nd ray, creating a single monolithic composite forefoot lever beam during terminal push-off.
    /// </summary>
    public class PlantarInterosseiLeverLockEngine : MonoBehaviour
    {
        public static PlantarInterosseiLeverLockEngine Instance { get; private set; }

        [Header("Plantar Interossei Telemetry")]
        public ForefootLeverLockDynamics activeLever = new ForefootLeverLockDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ForefootLeverLockDynamics CalculateForefootLeverLock(float interosseiActivation01, float groundReactionForceN)
        {
            activeLever.digitAdductionTightness01 = Mathf.Lerp(0.40f, 0.99f, interosseiActivation01);
            activeLever.plantarInterosseiForceN = Mathf.Lerp(140.0f, 440.0f, interosseiActivation01);

            // Monolithic lever extension increases sagittal moment arm:
            activeLever.sagittalMomentArmGainPercent = Mathf.Lerp(2.5f, 14.8f, interosseiActivation01);
            activeLever.pushOffPowerTransferPercent = Mathf.Lerp(86.0f, 99.2f, interosseiActivation01);

            Debug.Log($"[Plantar Interossei Lock] 🦶 PLANTOVÉ MEZIKOSTNÍ SVALY (PLANTAR INTEROSSEI): Přitažení prstů k 2. paprsku: {activeLever.digitAdductionTightness01 * 100f:F1}% | Sevření prstců: {activeLever.plantarInterosseiForceN:F0} N | Prodloužení odrazové páky: +{activeLever.sagittalMomentArmGainPercent:F1}% (Přenos výkonu: {activeLever.pushOffPowerTransferPercent:F1}%)!");
            return activeLever;
        }
    }
}
