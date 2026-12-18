using System;
using UnityEngine;

namespace RunCyra.World
{
    /// <summary>
    /// AAA In-Game 3D Sports Medicine & Bio-Tree Recovery Clinic.
    /// Manages the physical 3D Sports Science, Cryo-Chamber, and Bio-Tree RPG Hologram within the Unity game world:
    /// 3D Hyperbaric Xenon Pod, cryotherapy mist chamber, interactive 3D talent network nodes, and clinical recovery protocols.
    /// </summary>
    public class InGameSportsMedicine3DClinic : MonoBehaviour
    {
        [System.Serializable]
        public struct MedicineClinicState
        {
            public string activeTreatmentProtocol;// "HYPERBARIC XENON & AÇAÍ INFUSION"
            public float cnsRecoveryBoostPct;    // e.g. +85.0%
            public float muscularRepairRatePct;  // e.g. +70.0%
            public int unlockedBioTreeNodes;     // e.g. 18 / 24 nodes
            public bool isClinicActiveInWorld;
            public string clinicDiagnosticReport;
        }

        [Header("3D Clinic References")]
        public Transform hyperbaricCapsulePod;
        public ParticleSystem cryoMistParticleEffect;

        /// <summary>
        /// Pure static calculation of 3D Sports Medicine Clinic state.
        /// </summary>
        public static MedicineClinicState EvaluateClinicState(
            string protocol = "HYPERBARIC XENON & AÇAÍ INFUSION",
            int bioNodes = 18)
        {
            int clampedNodes = Mathf.Clamp(bioNodes, 0, 24);
            float cns = 50.0f + (clampedNodes * 1.5f);
            float repair = 45.0f + (clampedNodes * 1.2f);

            string report = $"3D MEDICINE CLINIC: Protocol: {protocol} | CNS Recovery: +{cns:F0}% | Muscle Repair: +{repair:F0}% | Bio-Tree: {clampedNodes}/24 Nodes [3D CLINIC ACTIVE]";

            return new MedicineClinicState
            {
                activeTreatmentProtocol = protocol,
                cnsRecoveryBoostPct = cns,
                muscularRepairRatePct = repair,
                unlockedBioTreeNodes = clampedNodes,
                isClinicActiveInWorld = true,
                clinicDiagnosticReport = report
            };
        }
    }
}
