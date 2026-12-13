using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class STDynamics
    {
        public float semitendinosusTensionN = 3920.0f; // Medial hamstring tension
        public float pesAnserinusInternalRotationTorqueNm = 74.5f; // Medial knee locking torque
        public float valgusCollapseDefensePercent = 96.5f; // ACL & MCL protection
        public float curveSprintCentripetalGainPercent = 15.4f; // Curve tangential stability
    }

    /// <summary>
    /// Master Semitendinosus Pes Anserinus Medial Knee Lock & Valgus Collapse Defense Engine.
    /// Simulates medial hamstring stabilization inserting into the pes anserinus on the proximal tibia,
    /// generating active internal tibial rotation torque to prevent catastrophic knee valgus collapse in curve sprinting.
    /// </summary>
    public class SemitendinosusPesAnserinusEngine : MonoBehaviour
    {
        public static SemitendinosusPesAnserinusEngine Instance { get; private set; }

        [Header("Semitendinosus Telemetry")]
        public STDynamics activeST = new STDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public STDynamics CalculateMedialKneeLock(float stActivation01, float curveRadiusM)
        {
            activeST.semitendinosusTensionN = Mathf.Lerp(1300.0f, 4450.0f, stActivation01);
            activeST.pesAnserinusInternalRotationTorqueNm = Mathf.Lerp(24.0f, 88.0f, stActivation01);

            // Valgus collapse defense & centripetal grip:
            activeST.valgusCollapseDefensePercent = Mathf.Lerp(65.0f, 99.2f, stActivation01);
            activeST.curveSprintCentripetalGainPercent = Mathf.Lerp(3.5f, 17.8f, stActivation01);

            Debug.Log($"[Semitendinosus Pes Anserinus] 🦵 POLOŠLAŠITÝ SVAL (M. SEMITENDINOSUS & PES ANSERINUS): Tah šlachy: {activeST.semitendinosusTensionN:F0} N | Vnitřní rotační moment: {activeST.pesAnserinusInternalRotationTorqueNm:F1} Nm | Ochrana před valgózním kolapsem kolene: {activeST.valgusCollapseDefensePercent:F1}% (Zisk stability v zatáčce: +{activeST.curveSprintCentripetalGainPercent:F1}%)!");
            return activeST;
        }
    }
}
