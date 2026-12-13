using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class LateralColumnRigidityState
    {
        public float admMuscleTensionN = 290.0f; // Lateral arch tension
        public float fifthMetatarsalSplayMm = 1.1f; // Lateral base constraint
        public float lateralColumnStiffnessKNm = 490.0f; // Anti-inversion rigidity
        public float curveTangentialStabilityGainPercent = 14.2f; // Anti-rollover grip
    }

    /// <summary>
    /// Master Abductor Digiti Minimi Lateral Column Rigidity & Curve Roll Stabilization Engine.
    /// Simulates lateral longitudinal arch stabilization by m. abductor digiti minimi, constraining
    /// 5th metatarsal splay and preventing lateral ankle rollover during 200m/400m curve running.
    /// </summary>
    public class AbductorDigitiMinimiRigidityEngine : MonoBehaviour
    {
        public static AbductorDigitiMinimiRigidityEngine Instance { get; private set; }

        [Header("Abductor Digiti Minimi Telemetry")]
        public LateralColumnRigidityState activeRigidity = new LateralColumnRigidityState();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LateralColumnRigidityState CalculateLateralColumnRigidity(float admActivation01, float centripetalLoadN)
        {
            activeRigidity.admMuscleTensionN = Mathf.Lerp(90.0f, 340.0f, admActivation01);

            float loadRatio = Mathf.Clamp01(centripetalLoadN / 3500.0f);
            activeRigidity.fifthMetatarsalSplayMm = Mathf.Lerp(4.5f * loadRatio, 0.9f * loadRatio, admActivation01);

            activeRigidity.lateralColumnStiffnessKNm = Mathf.Lerp(260.0f, 540.0f, admActivation01);
            activeRigidity.curveTangentialStabilityGainPercent = Mathf.Lerp(3.5f, 16.5f, admActivation01);

            Debug.Log($"[Abductor Digiti Minimi] 🦶 ODTAHOVAČ MALÍKU & VNĚJŠÍ KLENBA (ADM): Tah svalu: {activeRigidity.admMuscleTensionN:F0} N | Vychýlení 5. metatarzu: {activeRigidity.fifthMetatarsalSplayMm:F1} mm | Tuhost vnějšího sloupce: {activeRigidity.lateralColumnStiffnessKNm:F0} kN/m (Stabilita v zatáčce: +{activeRigidity.curveTangentialStabilityGainPercent:F1}%)!");
            return activeRigidity;
        }
    }
}
