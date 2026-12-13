using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class MetatarsalTieDynamics
    {
        public float transverseHeadTensionN = 420.0f; // Transverse metatarsal clamp
        public float obliqueHeadTensionN = 680.0f; // Oblique longitudinal pull
        public float firstRaySplaySuppressionDeg = 0.8f; // Prevents hallux valgus deviation
        public float forwardPropulsionForceGainPercent = 15.5f; // Rigid sesamoid track launch
    }

    /// <summary>
    /// Master Adductor Hallucis Dual-Head Dynamic Metatarsal Binding & Hallux Valgus Prevention Engine.
    /// Simulates dual-head adductor hallucis muscular tension clamping the 1st metatarsal head firmly
    /// against the 2nd ray, stabilizing the sesamoid apparatus for maximum forward explosive launch.
    /// </summary>
    public class AdductorHallucisMetatarsalTieEngine : MonoBehaviour
    {
        public static AdductorHallucisMetatarsalTieEngine Instance { get; private set; }

        [Header("Adductor Hallucis Telemetry")]
        public MetatarsalTieDynamics activeTie = new MetatarsalTieDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public MetatarsalTieDynamics CalculateMetatarsalTie(float addHallucisActivation01, float takeoffImpulseN)
        {
            activeTie.transverseHeadTensionN = Mathf.Lerp(160.0f, 480.0f, addHallucisActivation01);
            activeTie.obliqueHeadTensionN = Mathf.Lerp(240.0f, 750.0f, addHallucisActivation01);

            float impulseRatio = Mathf.Clamp01(takeoffImpulseN / 5000.0f);
            activeTie.firstRaySplaySuppressionDeg = Mathf.Lerp(4.2f * impulseRatio, 0.6f * impulseRatio, addHallucisActivation01);
            activeTie.forwardPropulsionForceGainPercent = Mathf.Lerp(4.0f, 17.5f, addHallucisActivation01);

            Debug.Log($"[Adductor Hallucis Tie] 🦶 PŘITAHOVAČ PALCE & PŘÍČNÝ TÁHLOVÝ ZÁVĚS (ADDUCTOR HALLUCIS): Příčná hlava: {activeTie.transverseHeadTensionN:F0} N | Šikmá hlava: {activeTie.obliqueHeadTensionN:F0} N | Vyosení 1. metatarzu: {activeTie.firstRaySplaySuppressionDeg:F1}° (Zisk propulzní síly: +{activeTie.forwardPropulsionForceGainPercent:F1}%)!");
            return activeTie;
        }
    }
}
