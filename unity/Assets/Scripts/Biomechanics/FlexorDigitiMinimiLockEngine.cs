using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FifthRayLockState
    {
        public float fifthToePlantarPressureKPa = 310.0f; // Firm 5th digit ground grip
        public float contactPolygonAreaCm2 = 142.5f; // Full 5-ray contact footprint
        public float lateralPressurePeakMitigationPercent = 32.5f; // Pressure redistribution
        public bool isFiveRayGroundLeverComplete = true;
    }

    /// <summary>
    /// Master Flexor Digiti Minimi Brevis (FDMB) 5th Ray Ground Contact Locking Engine.
    /// Simulates terminal plantarflexion anchoring of the 5th digit, completing the 5-ray ground
    /// contact polygon, preventing lateral liftoff and evening out lateral forefoot pressure distribution.
    /// </summary>
    public class FlexorDigitiMinimiLockEngine : MonoBehaviour
    {
        public static FlexorDigitiMinimiLockEngine Instance { get; private set; }

        [Header("Flexor Digiti Minimi Telemetry")]
        public FifthRayLockState activeLock = new FifthRayLockState();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FifthRayLockState CalculateFifthRayLock(float fdmbActivation01, float groundReactionForceN)
        {
            activeLock.fifthToePlantarPressureKPa = Mathf.Lerp(120.0f, 380.0f, fdmbActivation01);
            activeLock.contactPolygonAreaCm2 = Mathf.Lerp(118.0f, 146.5f, fdmbActivation01);

            // Pressure redistribution prevents painful lateral focal hotspots:
            activeLock.lateralPressurePeakMitigationPercent = Mathf.Lerp(10.0f, 36.5f, fdmbActivation01);
            activeLock.isFiveRayGroundLeverComplete = (fdmbActivation01 >= 0.35f);

            Debug.Log($"[FDMB 5th Toe Lock] 🦶 KRÁTKÝ OHYBAČ MALÍKU (FDMB): Tlak 5. prstce: {activeLock.fifthToePlantarPressureKPa:F0} kPa | Plocha polygonu došlapu: {activeLock.contactPolygonAreaCm2:F1} cm² | Tlumení tlaku na vnější hranu: -{activeLock.lateralPressurePeakMitigationPercent:F1}% (5-paprskový zámek: {activeLock.isFiveRayGroundLeverComplete})!");
            return activeLock;
        }
    }
}
