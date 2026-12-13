using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class LumbricalCoordinationState
    {
        public float mtpFlexionAngleDeg = 45.0f; // Metatarsophalangeal flexion
        public float pipDipExtensionAngleDeg = 0.0f; // Interphalangeal flat alignment
        public float spikePinPenetrationDepthGainMm = 1.8f; // Deeper track engagement
        public float toePushOffImpulseEfficiencyPercent = 98.2f; // Zero curling dissipation
    }

    /// <summary>
    /// Master Plantar Lumbrical Coordination & Interphalangeal Extension Engine.
    /// Simulates intrinsic lumbrical coordination creating simultaneous MTP flexion and IP extension,
    /// flattening lesser toes against the track surface, maximizing spike pin penetration and propulsion.
    /// </summary>
    public class PlantarLumbricalsExtensionEngine : MonoBehaviour
    {
        public static PlantarLumbricalsExtensionEngine Instance { get; private set; }

        [Header("Plantar Lumbricals Telemetry")]
        public LumbricalCoordinationState activeLumbricals = new LumbricalCoordinationState();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LumbricalCoordinationState CalculateLumbricalExtension(float lumbricalActivation01, float stancePhaseProgress01)
        {
            activeLumbricals.mtpFlexionAngleDeg = Mathf.Lerp(10.0f, 52.0f, stancePhaseProgress01);
            // High activation keeps IP joints completely flat (0°) despite MTP bending:
            activeLumbricals.pipDipExtensionAngleDeg = Mathf.Lerp(24.0f, 0.0f, lumbricalActivation01);

            activeLumbricals.spikePinPenetrationDepthGainMm = Mathf.Lerp(0.4f, 2.2f, lumbricalActivation01);
            activeLumbricals.toePushOffImpulseEfficiencyPercent = Mathf.Lerp(88.0f, 99.4f, lumbricalActivation01);

            Debug.Log($"[Plantar Lumbricals] 🦶 ČERVOVITÉ SVALY PLOSKY (LUMBRICALS): Ohyb MTP: {activeLumbricals.mtpFlexionAngleDeg:F0}° | Narovnání článků prstů: {activeLumbricals.pipDipExtensionAngleDeg:F1}° | Hloubka záseku hřebů: +{activeLumbricals.spikePinPenetrationDepthGainMm:F1} mm (Efektivita odrazu prstů: {activeLumbricals.toePushOffImpulseEfficiencyPercent:F1}%)!");
            return activeLumbricals;
        }
    }
}
