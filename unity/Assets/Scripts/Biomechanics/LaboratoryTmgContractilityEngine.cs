using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class TmgMuscleDynamics
    {
        public float contractionTimeTcMs = 18.5f; // Fast twitch (< 25ms = high Type IIx)
        public float delayTimeTdMs = 14.2f; // Electrical stimulus to 10% displacement
        public float sustainTimeTsMs = 62.0f; // Contraction sustain phase
        public float radialDisplacementDmRadiusMm = 4.2f; // Muscle belly displacement
        public float fastTwitchFiberPercentage = 74.5f; // % Type IIx explosive fibers
    }

    /// <summary>
    /// Master Tensiomyography (TMG) Muscle Fiber Composition & Contractility Engine.
    /// Simulates single-twitch electrical stimulus (100mA), radial muscle displacement (Dm 4.2mm),
    /// contraction time (Tc 18.5ms), and non-invasive classification of fast-twitch Type IIx motor units.
    /// </summary>
    public class LaboratoryTmgContractilityEngine : MonoBehaviour
    {
        public static LaboratoryTmgContractilityEngine Instance { get; private set; }

        [Header("TMG Telemetry")]
        public TmgMuscleDynamics activeTmg = new TmgMuscleDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TmgMuscleDynamics MeasureMuscleTwitch(string muscleName, float measuredTcMs, float measuredDmMm)
        {
            activeTmg.contractionTimeTcMs = measuredTcMs;
            activeTmg.radialDisplacementDmRadiusMm = measuredDmMm;
            activeTmg.fastTwitchFiberPercentage = Mathf.Clamp(100.0f - (measuredTcMs * 1.4f), 45.0f, 88.0f);

            Debug.Log($"[Lab TMG Contractility] ⚡ TENZIOMYOGRAFIE SVALŮ (TMG): Sval: {muscleName.ToUpper()} | Čas kontrakce (Tc): {activeTmg.contractionTimeTcMs:F1} ms | Radiální posun svalu (Dm): {activeTmg.radialDisplacementDmRadiusMm:F2} mm | Podíl rychlých svalových vláken Type IIx: {activeTmg.fastTwitchFiberPercentage:F1}% (Explozivní sprinterský fenotyp 🟢)!");
            return activeTmg;
        }
    }
}
