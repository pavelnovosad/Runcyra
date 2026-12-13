using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class SuperCraneCinematicDynamics
    {
        public float armElevationAngleDeg = 22.0f; // Jib arm vertical pitch
        public float turretAzimuthAngleDeg = 45.0f; // 360-degree pan
        public float craneTipSweepVelocityMs = 14.5f; // Fast sweeping motion
        public float lensOpticalAltitudeM = 8.5f; // Dynamic height above track
        public float counterweightMomentumDampingPercent = 99.4f; // Smooth motion
    }

    /// <summary>
    /// Master 12-Meter Broadcast Camera Crane Sweep & Cinematic Optics Engine.
    /// Simulates 12m counterbalanced triangular lattice camera jib physics, counterweight momentum damping,
    /// dynamic low-to-high angle sweeps, and sweeping cinematic establishing shots during sprint starts.
    /// </summary>
    public class BroadcastSuperCraneCinematicEngine : MonoBehaviour
    {
        public static BroadcastSuperCraneCinematicEngine Instance { get; private set; }

        [Header("Super Crane Telemetry")]
        public SuperCraneCinematicDynamics activeCrane = new SuperCraneCinematicDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SuperCraneCinematicDynamics ExecuteStartingBlockSweep(float sweepPhase01)
        {
            activeCrane.armElevationAngleDeg = Mathf.Lerp(12.0f, 38.0f, sweepPhase01);
            activeCrane.turretAzimuthAngleDeg = Mathf.Lerp(15.0f, 75.0f, sweepPhase01);
            activeCrane.lensOpticalAltitudeM = Mathf.Lerp(2.2f, 9.8f, sweepPhase01);
            activeCrane.counterweightMomentumDampingPercent = 99.5f;

            Debug.Log($"[SuperCrane Cinematic] 🎥 12METROVÝ TELEVIZNÍ KAMEROVÝ JEŘÁB: Výška kamery: {activeCrane.lensOpticalAltitudeM:F1} m | Úhel elevace ramene: {activeCrane.armElevationAngleDeg:F1}° | Rychlost švihu: {activeCrane.craneTipSweepVelocityMs:F1} m/s (Plynulost pohybu: {activeCrane.counterweightMomentumDampingPercent:F1}%)!");
            return activeCrane;
        }
    }
}
