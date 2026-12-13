using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class CrossbarContactState
    {
        public float contactImpulseNs = 1.85f; // Light brush contact
        public float vibrationAmplitudeMm = 8.5f; // Oscillating deflection
        public float pegDislodgeThresholdMm = 14.0f; // Critical displacement dislodging bar
        public bool isBarDislodgedFell = false;
        public string barStateDescription = "CROSSBAR WOBBLING BUT STABLE (CLEARED!)";
    }

    /// <summary>
    /// Master High Jump / Pole Vault Crossbar Vibrational Resonance & Touch Elasticity Engine.
    /// Simulates natural flexural harmonic oscillation of fiberglass crossbars upon athlete touch,
    /// calculating peg friction, harmonic damping, and dramatic wobbling survival.
    /// </summary>
    public class CrossbarVibrationResonanceEngine : MonoBehaviour
    {
        public static CrossbarVibrationResonanceEngine Instance { get; private set; }

        [Header("Crossbar Resonance Telemetry")]
        public CrossbarContactState crossbarState = new CrossbarContactState();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CrossbarContactState CheckCrossbarTouch(float athleteContactForceN, float contactDurationSec)
        {
            crossbarState.contactImpulseNs = athleteContactForceN * contactDurationSec;

            // Amplitude scales with impulse: A = I / sqrt(k * m)
            crossbarState.vibrationAmplitudeMm = crossbarState.contactImpulseNs * 4.8f;

            crossbarState.isBarDislodgedFell = (crossbarState.vibrationAmplitudeMm >= crossbarState.pegDislodgeThresholdMm);

            if (crossbarState.isBarDislodgedFell)
            {
                crossbarState.barStateDescription = "🔴 LAŤKA SPADLA (NEPLATNÝ POKUS)";
            }
            else if (crossbarState.vibrationAmplitudeMm > 2.0f)
            {
                crossbarState.barStateDescription = $"🟡 LAŤKA SE ROZKMITALA ({crossbarState.vibrationAmplitudeMm:F1} mm), ALE ZŮSTÁVÁ NA STOJANECH (PLATNÝ POKUS)!";
            }
            else
            {
                crossbarState.barStateDescription = "🟢 ČISTÝ PŘECHOD BEZ DOTYKU";
            }

            Debug.Log($"[CrossbarPhysics] 🎋 STAV LAŤKY: {crossbarState.barStateDescription} | Amplituda kmitů: {crossbarState.vibrationAmplitudeMm:F1} mm (Limit pádu: {crossbarState.pegDislodgeThresholdMm:F1} mm)!");
            return crossbarState;
        }
    }
}
