using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class PlasticineProfilometryDynamics
    {
        public float opticalLaserScanResolutionMicrons = 20.0f; // 20 um micro-profile
        public float measuredIndentationDepthMm = 0.00f; // Indentation depth (0 = clean, >0 = foul)
        public float shoeSpikeEdgeOverlapMm = 0.00f; // Distance crossing foul datum line
        public bool isTakeoffFoul = false; // Illegal toe strike
        public bool isLaserProfileArchivedForJury = true; // High-res 3D proof for appeals
    }

    /// <summary>
    /// Master Plasticine Foul Indentation Optical Profilometry Engine.
    /// Simulates 20 um optical laser scanning of the long jump / triple jump plasticine indicator board,
    /// measuring sub-millimeter shoe sole indentations (0.1mm - 4.5mm), and providing instant foul verification under World Athletics Rule TR30.
    /// </summary>
    public class PlasticineFoulProfilometryEngine : MonoBehaviour
    {
        public static PlasticineFoulProfilometryEngine Instance { get; private set; }

        [Header("Plasticine Scanner Telemetry")]
        public PlasticineProfilometryDynamics activeScan = new PlasticineProfilometryDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PlasticineProfilometryDynamics ScanPlasticineBoard(string athleteName, float indentationMm, float overlapMm)
        {
            activeScan.measuredIndentationDepthMm = indentationMm;
            activeScan.shoeSpikeEdgeOverlapMm = overlapMm;
            activeScan.isTakeoffFoul = indentationMm > 0.15f || overlapMm > 0.0f;
            activeScan.isLaserProfileArchivedForJury = true;

            Debug.Log($"[Plasticine Laser Scanner] 🔴 LASEROVÝ SKENER PLASTELÍNY (RULE TR30): Atlet: {athleteName} | Hloubka otisku: {activeScan.measuredIndentationDepthMm:F2} mm | Přesah za odrazové břevno: {activeScan.shoeSpikeEdgeOverlapMm:F2} mm | Výsledek odrazu: {(activeScan.isTakeoffFoul ? "PŘEŠLAP (NEPLATNÝ POKUS ❌)" : "ČISTÝ ODRAZ (PLATNÝ POKUS ⚪)")}!");
            return activeScan;
        }
    }
}
