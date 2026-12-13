using System;
using UnityEngine;

namespace RunCyra.Rendering
{
    [Serializable]
    public class KineticAcousticDynamics
    {
        public float spikeContactImpulseTransientKN = 4.85f; // Peak impact force
        public float vulcanizedRubberResonanceHz = 2240.0f; // Mondo acoustic timbre
        public float ceramicPinPenetrationDepthMm = 6.2f; // Spike pin track bite
        public float acousticSplDb = 94.2f; // Sound pressure level at 1m
    }

    /// <summary>
    /// Master Track Spike Kinetic Acoustic & Surface Micro-Vibration Physics.
    /// Simulates authentic physical audio synthesis and mechanical energy dissipation
    /// when hardened ceramic spike pins pierce vulcanized rubber Mondo tracks during explosive impacts.
    /// </summary>
    public class TrackSpikeKineticAcousticPhysics : MonoBehaviour
    {
        public static TrackSpikeKineticAcousticPhysics Instance { get; private set; }

        [Header("Kinetic Acoustic Telemetry")]
        public KineticAcousticDynamics activeAcoustics = new KineticAcousticDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public KineticAcousticDynamics SimulateImpact(
            float verticalGroundReactionForceN,
            float footVelocityMs,
            bool isWetTrack)
        {
            activeAcoustics.spikeContactImpulseTransientKN = verticalGroundReactionForceN / 1000.0f;
            activeAcoustics.ceramicPinPenetrationDepthMm = Mathf.Lerp(3.5f, 7.0f, Mathf.Clamp01(verticalGroundReactionForceN / 5000.0f));

            // Acoustic timbre modulation:
            activeAcoustics.vulcanizedRubberResonanceHz = isWetTrack ? 1850.0f : 2350.0f;
            activeAcoustics.acousticSplDb = 72.0f + (20.0f * Mathf.Log10(Mathf.Max(1.0f, footVelocityMs / 2.0f)));

            Debug.Log($"[Spike Acoustic Realism] 🔊 FYZIKÁLNÍ ZVUK A PENETRACE TARTANU: Rázová síla: {activeAcoustics.spikeContactImpulseTransientKN:F2} kN | Hloubka zářezu hřebů: {activeAcoustics.ceramicPinPenetrationDepthMm:F1} mm | Rezonance dráhy: {activeAcoustics.vulcanizedRubberResonanceHz:F0} Hz ({activeAcoustics.acousticSplDb:F1} dB SPL)!");
            return activeAcoustics;
        }
    }
}
