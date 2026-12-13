using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class KerbInfringementDynamics
    {
        public float cameraSamplingRateFps = 500.0f; // High-speed micro-camera
        public float shoeProximityToKerbEdgeMm = 4.2f; // Distance from raised kerb edge
        public bool isSteppingOnInnerKerb = false; // Illegal curb contact
        public int consecutiveIllegalStepsCount = 0; // Rule TR17 count threshold
        public bool isWorldAthleticsTR17Disqualified = false; // Instant disqualification flag
    }

    /// <summary>
    /// Master Curve Inner Kerb Lane-Infringement Optical Detection Engine.
    /// Simulates 500 FPS downward micro-camera kerb tracking along the 50mm raised white aluminum kerb,
    /// measuring millimeter shoe proximity to the inner border line, detecting illegal curb steps under World Athletics Rule TR17.
    /// </summary>
    public class InnerKerbLaneInfringementEngine : MonoBehaviour
    {
        public static InnerKerbLaneInfringementEngine Instance { get; private set; }

        [Header("Kerb Infringement Telemetry")]
        public KerbInfringementDynamics activeKerb = new KerbInfringementDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public KerbInfringementDynamics TrackRunnerKerbClearance(string athleteName, float proximityMm, bool touchedKerb)
        {
            activeKerb.shoeProximityToKerbEdgeMm = proximityMm;
            activeKerb.isSteppingOnInnerKerb = touchedKerb;
            if (touchedKerb) activeKerb.consecutiveIllegalStepsCount++;
            activeKerb.isWorldAthleticsTR17Disqualified = activeKerb.consecutiveIllegalStepsCount >= 1;

            Debug.Log($"[Kerb Infringement Realism] 🚫 KONTROLA OBRUBNÍKU V ZATÁČCE (RULE TR17): Atlet: {athleteName} | Vzdálenost od obrubníku: {activeKerb.shoeProximityToKerbEdgeMm:F1} mm | Došlap na vnitřní obrubník: {(activeKerb.isSteppingOnInnerKerb ? "ANO (PŘEKROČENÍ DRÁHY ❌)" : "NE (ČISTÝ BĚH ⚪)")} | Stav: {(activeKerb.isWorldAthleticsTR17Disqualified ? "DISKVALIFIKACE" : "REGULÉRNÍ")}!");
            return activeKerb;
        }
    }
}
