using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class TransverseArchRigidity
    {
        public float forefootSplayMm = 2.2f; // Transversal width expansion under 4kN
        public float transverseDomeHeightMm = 6.8f; // Curved rigid dome height
        public float metatarsalForceFocusEfficiencyPercent = 97.5f; // Longitudinal beam efficiency
        public bool isTransverseArchRigidLocked = true;
    }

    /// <summary>
    /// Master Dorsal Interossei Transverse Metatarsal Arch Rigidity & Forefoot Splay Suppression Engine.
    /// Simulates dynamic transverse dome compression and dorsal interossei contraction preventing
    /// forefoot transversal collapse under peak sprint loads, channeling forces along metatarsal shafts.
    /// </summary>
    public class DorsalInterosseiArchRigidityEngine : MonoBehaviour
    {
        public static DorsalInterosseiArchRigidityEngine Instance { get; private set; }

        [Header("Transverse Arch Telemetry")]
        public TransverseArchRigidity activeArch = new TransverseArchRigidity();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TransverseArchRigidity CalculateTransverseArchRigidity(float interosseiActivation01, float groundReactionForceN)
        {
            float loadRatio = Mathf.Clamp01(groundReactionForceN / 4500.0f);

            // Active muscular contraction counters load splay:
            activeArch.forefootSplayMm = Mathf.Lerp(8.5f * loadRatio, 1.8f * loadRatio, interosseiActivation01);
            activeArch.transverseDomeHeightMm = Mathf.Lerp(1.2f, 7.2f, interosseiActivation01);

            activeArch.metatarsalForceFocusEfficiencyPercent = Mathf.Lerp(82.0f, 98.8f, interosseiActivation01);
            activeArch.isTransverseArchRigidLocked = (interosseiActivation01 >= 0.45f);

            Debug.Log($"[Transverse Arch] 🦶 PŘÍČNÁ KLENBA CHODIDLA & MEZIKOSTNÍ SVALY (DORZÁLNÍ INTEROSSEI): Roztažení přednoží: {activeArch.forefootSplayMm:F1} mm | Výška klenbové klenby: {activeArch.transverseDomeHeightMm:F1} mm | Směrová efektivita síly: {activeArch.metatarsalForceFocusEfficiencyPercent:F1}% (Příčný zámek: {activeArch.isTransverseArchRigidLocked})!");
            return activeArch;
        }
    }
}
