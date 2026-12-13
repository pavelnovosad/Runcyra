using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class MedialArchPillarState
    {
        public float abductorHallucisTorqueNm = 28.5f; // Medial arch buttress torque
        public float navicularDropMm = 1.4f; // Microscopic navicular displacement
        public float medialColumnRigidityIndex01 = 0.97f; // Osseous vault lock
        public float pushOffEnergyEfficiencyGainPercent = 11.8f; // Minimal midfoot energy leak
    }

    /// <summary>
    /// Master Abductor Hallucis Medial Arch Pillar & Navicular Drop Prevention Engine.
    /// Simulates active buttressing of the medial longitudinal arch by m. abductor hallucis,
    /// preventing navicular drop and pronatory collapse, locking the medial column into a rigid vault.
    /// </summary>
    public class AbductorHallucisArchPillarEngine : MonoBehaviour
    {
        public static AbductorHallucisArchPillarEngine Instance { get; private set; }

        [Header("Abductor Hallucis Telemetry")]
        public MedialArchPillarState activePillar = new MedialArchPillarState();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public MedialArchPillarState CalculateMedialArchPillar(float abductorHallucisActivation01, float groundReactionForceN)
        {
            activePillar.abductorHallucisTorqueNm = Mathf.Lerp(12.0f, 34.0f, abductorHallucisActivation01);

            float loadRatio = Mathf.Clamp01(groundReactionForceN / 4500.0f);
            // High activation prevents navicular bone drop:
            activePillar.navicularDropMm = Mathf.Lerp(6.8f * loadRatio, 1.2f * loadRatio, abductorHallucisActivation01);

            activePillar.medialColumnRigidityIndex01 = Mathf.Lerp(0.75f, 0.99f, abductorHallucisActivation01);
            activePillar.pushOffEnergyEfficiencyGainPercent = Mathf.Lerp(3.0f, 14.5f, abductorHallucisActivation01);

            Debug.Log($"[Abductor Hallucis Pillar] 🦶 ODTAHOVAČ PALCE & VNITŘNÍ KLENBA (ABDUCTOR HALLUCIS): Moment pilíře klenby: {activePillar.abductorHallucisTorqueNm:F1} Nm | Pokles člunkové kosti: {activePillar.navicularDropMm:F1} mm | Tuhost vnitřního sloupce: {activePillar.medialColumnRigidityIndex01 * 100f:F1}% (Zisk efektivity odrazu: +{activePillar.pushOffEnergyEfficiencyGainPercent:F1}%)!");
            return activePillar;
        }
    }
}
