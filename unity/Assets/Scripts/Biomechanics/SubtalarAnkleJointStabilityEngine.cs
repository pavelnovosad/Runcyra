using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class SubtalarJointKinematics
    {
        public float initialContactInversionDeg = 4.2f; // Slight rearfoot inversion at touchdown
        public float midStancePronationDeg = 0.5f; // Shock absorption dampening
        public float terminalToeOffSupinationDeg = 5.8f; // Rigid lever lock
        public float subtalarTorsionalStiffnessNmRad = 35.0f; // Heel counter locking torque
        public bool isRigidPropulsionLeverLocked = true;
    }

    /// <summary>
    /// Master Calcaneal Inversion-Eversion Lateral Stability & Ankle Subtalar Joint Mechanics Engine.
    /// Simulates subtalar triplanar motion across initial ground contact shock absorption,
    /// mid-stance pronation buffering, and terminal stance rigid lever locking.
    /// </summary>
    public class SubtalarAnkleJointStabilityEngine : MonoBehaviour
    {
        public static SubtalarAnkleJointStabilityEngine Instance { get; private set; }

        [Header("Subtalar Joint Kinematics Telemetry")]
        public SubtalarJointKinematics activeSubtalar = new SubtalarJointKinematics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SubtalarJointKinematics CalculateSubtalarMechanics(float heelCounterStiffness01, float groundReactionForceN)
        {
            activeSubtalar.subtalarTorsionalStiffnessNmRad = Mathf.Lerp(22.0f, 48.0f, heelCounterStiffness01);

            // Stance phase angular progression
            activeSubtalar.initialContactInversionDeg = 4.2f;
            activeSubtalar.midStancePronationDeg = Mathf.Lerp(2.8f, 0.4f, heelCounterStiffness01); // Controlled pronation
            activeSubtalar.terminalToeOffSupinationDeg = Mathf.Lerp(4.5f, 6.8f, heelCounterStiffness01);

            activeSubtalar.isRigidPropulsionLeverLocked = (activeSubtalar.terminalToeOffSupinationDeg >= 4.0f);

            Debug.Log($"[Subtalar Joint] 🦶 SUBTALÁRNÍ KLOUB: Tuhost opory paty: {activeSubtalar.subtalarTorsionalStiffnessNmRad:F1} Nm/rad | Pronace ve stojné fázi: {activeSubtalar.midStancePronationDeg:F1}° | Supinační zámek páky: {activeSubtalar.terminalToeOffSupinationDeg:F1}° (Páka zamčena: {activeSubtalar.isRigidPropulsionLeverLocked})!");
            return activeSubtalar;
        }
    }
}
