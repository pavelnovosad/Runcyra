using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Graphene Nanomesh Bio-Interface & Motor Unit Sync Service.
    /// Manages clinical bio-electronic neuromuscular synchronization using atom-thick flexible graphene nanomesh patches:
    /// Synchronizes alpha-motor neuron firing rates (+45%), eliminates neuromuscular excitation lag, and reduces high-intensity muscular fatigue (-50%).
    /// </summary>
    public class AthleticGrapheneNanomeshElectricalService : MonoBehaviour
    {
        [System.Serializable]
        public struct GrapheneNanomeshState
        {
            public float motorUnitSynchronizationBoostPct;// +45.0%
            public float neuralFiringLatencyReductionMs; // -25.0 ms
            public float neuromuscularFatigueReliefPct;  // +50.0%
            public bool isGrapheneInterfaceActive;
            public string grapheneClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of graphene nanomesh neuromuscular synchronization.
        /// </summary>
        public static GrapheneNanomeshState EvaluateGrapheneDrill(
            int sessionDurationMinutes)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 10, 30);
            float sync = 25.0f + ((mins / 30.0f) * 20.0f);    // Up to +45%
            float latency = 12.0f + ((mins / 30.0f) * 13.0f); // Up to -25 ms
            float fatigue = 25.0f + ((mins / 30.0f) * 25.0f); // Up to +50%

            string report = $"GRAPHENE NANOMESH SYNC: {mins} Mins | Motor Sync: +{sync:F0}% | Latency: -{latency:F0}ms | Fatigue Defense: +{fatigue:F0}%";

            return new GrapheneNanomeshState
            {
                motorUnitSynchronizationBoostPct = sync,
                neuralFiringLatencyReductionMs = latency,
                neuromuscularFatigueReliefPct = fatigue,
                isGrapheneInterfaceActive = true,
                grapheneClinicalReport = report
            };
        }
    }
}
