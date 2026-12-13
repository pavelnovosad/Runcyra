using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class QuadratusVectorDynamics
    {
        public float obliqueAngleCorrectionDeg = 18.5f; // Pull angle corrected to 0° sagittal
        public float effectiveLongitudinalForceN = 1420.0f; // Direct straight toe push-off
        public float planarContactSurfaceAreaGainCm2 = 16.5f; // Uncurled flat toe grip
        public bool isClawingEffectFullyNeutralized = true;
    }

    /// <summary>
    /// Master Quadratus Plantae Oblique Vector Realignment & Lesser Toes Clawing Prevention Engine.
    /// Simulates anatomical oblique-to-sagittal force vector correction, neutralizing the medial pull
    /// of flexor digitorum longus, preventing toe clawing and expanding active plantar ground surface area.
    /// </summary>
    public class QuadratusPlantaeVectorAlignmentEngine : MonoBehaviour
    {
        public static QuadratusPlantaeVectorAlignmentEngine Instance { get; private set; }

        [Header("Quadratus Plantae Vector Telemetry")]
        public QuadratusVectorDynamics activeVector = new QuadratusVectorDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public QuadratusVectorDynamics CalculateVectorAlignment(float quadratusPlantaeActivation01, float rawFdlForceN)
        {
            activeVector.obliqueAngleCorrectionDeg = Mathf.Lerp(18.5f, 0.0f, quadratusPlantaeActivation01);
            activeVector.effectiveLongitudinalForceN = rawFdlForceN * Mathf.Cos(activeVector.obliqueAngleCorrectionDeg * Mathf.Deg2Rad);

            // Neutralizing clawing flattens lesser toes:
            activeVector.planarContactSurfaceAreaGainCm2 = Mathf.Lerp(4.5f, 18.2f, quadratusPlantaeActivation01);
            activeVector.isClawingEffectFullyNeutralized = (quadratusPlantaeActivation01 >= 0.40f);

            Debug.Log($"[Quadratus Plantae] 🦶 ČTVERCOVÝ SVAL CHODIDLA (QUADRATUS PLANTAE): Korekce šikmého tahu: {activeVector.obliqueAngleCorrectionDeg:F1}° ➔ Efektivní přímá síla: {activeVector.effectiveLongitudinalForceN:F0} N | Nárůst plochy došlapu: +{activeVector.planarContactSurfaceAreaGainCm2:F1} cm² (Kladívkovité drápání prstů neutralizováno: {activeVector.isClawingEffectFullyNeutralized})!");
            return activeVector;
        }
    }
}
