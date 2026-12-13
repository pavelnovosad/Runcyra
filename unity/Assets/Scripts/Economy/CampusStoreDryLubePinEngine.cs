using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class DryLubePinDynamics
    {
        public float mos2DryFilmThicknessMicrons = 2.5f; // Molybdenum disulfide micro-film
        public float threadSeizurePreventionPercent = 100.0f; // Zero galling in carbon sockets
        public float launchTorqueResistanceSurgeN = 1500.0f; // Explosive torque handling
        public float threadTorqueSmoothnessNm = 1.8f; // Consistent tightening torque
        public bool isSpikeThreadDryLubed = true; // Coating applied
    }

    /// <summary>
    /// Master Dry-Lube Thread Anti-Galling Friction Engine.
    /// Simulates ultrasonic micro-spraying and induction curing of MoS2/PTFE dry lubricant (2.5 microns),
    /// eliminating carbon socket thread galling (100%) under 1500 N explosive launch impulses.
    /// </summary>
    public class CampusStoreDryLubePinEngine : MonoBehaviour
    {
        public static CampusStoreDryLubePinEngine Instance { get; private set; }

        [Header("Dry-Lube Telemetry")]
        public DryLubePinDynamics activeLube = new DryLubePinDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public DryLubePinDynamics CoatSpikeThreads(string pinMaterial, int pinCount)
        {
            activeLube.mos2DryFilmThicknessMicrons = 2.5f;
            activeLube.threadSeizurePreventionPercent = 100.0f;
            activeLube.launchTorqueResistanceSurgeN = 1500.0f;
            activeLube.threadTorqueSmoothnessNm = 1.8f;
            activeLube.isSpikeThreadDryLubed = true;

            Debug.Log($"[Campus Pro-Shop Dry-Lube Station] ⚙️ NANO-NÁSTŘIK SUCHÉHO MAZIVA ZÁVITŮ (MoS2/PTFE): Materiál hřebů: {pinMaterial} ({pinCount} ks) | Tloušťka mikro-filmu: {activeLube.mos2DryFilmThicknessMicrons:F1} µm | Prevence zadření v karbonovém lůžku: {activeLube.threadSeizurePreventionPercent:F0}% | Utahovací moment: {activeLube.threadTorqueSmoothnessNm:F1} N·m (Závitová ochrana: 100% 🟢)!");
            return activeLube;
        }
    }
}
