using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class StartingBlockDynamics
    {
        public float frontFootplateAngleDeg = 55.0f; // Front pedal inclination
        public float rearFootplateAngleDeg = 65.0f; // Rear pedal inclination
        public float peakLaunchReactionForceN = 1250.0f; // Explosive starting impulse
        public float reactionTimeToGunReductionMs = 12.0f; // Reaction latency savings
        public float initialBlockExitVelocityMs = 5.25f; // First stride velocity
        public bool isOlympicBlockCalibrationOptimal = true; // Optimal setup
    }

    /// <summary>
    /// Master Starting Block Footplate Calibration Engine.
    /// Simulates front/rear footplate angle optimization (55° / 65°),
    /// piezoelectric launch reaction force measurement (1250 N), and reaction time reduction (-12 ms).
    /// </summary>
    public class CampusStoreStartingBlockEngine : MonoBehaviour
    {
        public static CampusStoreStartingBlockEngine Instance { get; private set; }

        [Header("Starting Block Telemetry")]
        public StartingBlockDynamics activeBlock = new StartingBlockDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public StartingBlockDynamics CalibrateBlockAngles(string athleteName, float frontAngle, float rearAngle)
        {
            activeBlock.frontFootplateAngleDeg = frontAngle;
            activeBlock.rearFootplateAngleDeg = rearAngle;
            activeBlock.peakLaunchReactionForceN = 1250.0f;
            activeBlock.reactionTimeToGunReductionMs = 12.0f;
            activeBlock.initialBlockExitVelocityMs = 5.25f;
            activeBlock.isOlympicBlockCalibrationOptimal = true;

            Debug.Log($"[Campus Pro-Shop Starting Block Bench] 🚀 KALIBRACE SKLONU STARTOVNÍCH BLOKŮ: Atlet: {athleteName} | Úhly pedálů: Přední {activeBlock.frontFootplateAngleDeg:F0}° / Zadní {activeBlock.rearFootplateAngleDeg:F0}° | Explozivní odrazová síla: {activeBlock.peakLaunchReactionForceN:F0} N | Výstupní rychlost z bloků: {activeBlock.initialBlockExitVelocityMs:F2} m/s | Zkrácení reakční doby na výstřel: -{activeBlock.reactionTimeToGunReductionMs:F0} ms (Startovní nastavení: OLYMPIJSKÉ 🟢)!");
            return activeBlock;
        }
    }
}
