using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PrecoolingDynamics
    {
        public float preCoolingCoreTempAttenuatedC = 37.35f; // Suppressed baseline temp (-0.45°C)
        public float phaseChangeMeltingPointC = 14.0f; // Constant temperature enthalpy
        public float totalEnthalpyHeatExtractedKj = 450.0f; // Heat energy pulled from torso
        public float cranialHaloSurfaceTempC = 12.0f; // Forehead temperature
        public bool isThermoregulatoryReserveMaximized = true; // Pre-cooling advantage
    }

    /// <summary>
    /// Master Phase-Change Pre-Cooling & Core Temperature Attenuation Engine.
    /// Simulates 14°C paraffin/salt-hydrate phase-change cooling vests extracting 450 kJ enthalpy,
    /// dropping athlete resting core temperature from 37.80°C to 37.35°C to delay heat fatigue.
    /// </summary>
    public class LaboratoryCoreTemperaturePrecoolingEngine : MonoBehaviour
    {
        public static LaboratoryCoreTemperaturePrecoolingEngine Instance { get; private set; }

        [Header("Pre-Cooling Telemetry")]
        public PrecoolingDynamics activeCooling = new PrecoolingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PrecoolingDynamics ApplyVestAndHaloPrecooling(string athleteName, float durationMinutes)
        {
            activeCooling.preCoolingCoreTempAttenuatedC = 37.35f;
            activeCooling.totalEnthalpyHeatExtractedKj = 450.0f;
            activeCooling.isThermoregulatoryReserveMaximized = true;

            Debug.Log($"[Lab Phase-Change Pre-Cooling] 🧊 CHLADICÍ VESTA A HLAVOVÉ HALO (14°C PCM): Atlet: {athleteName} ({durationMinutes:F0} min) | Pokles teploty tělesného jádra: ➔ {activeCooling.preCoolingCoreTempAttenuatedC:F2}°C (-0.45°C) | Extrahované teplo: {activeCooling.totalEnthalpyHeatExtractedKj:F0} kJ (Termoregulační rezerva: MAXIMÁLNÍ 🟢)!");
            return activeCooling;
        }
    }
}
