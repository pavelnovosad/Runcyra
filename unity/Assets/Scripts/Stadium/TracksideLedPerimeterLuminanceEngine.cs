using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class LedPerimeterDynamics
    {
        public float panelLuminanceNits = 6500.0f; // Ultra-high-brightness outdoor LED
        public float refreshRateHz = 3840.0f; // High broadcast refresh rate
        public float bloomEmissionIntensity = 1.45f; // HDR camera glint
        public int activePerimeterPanelCount = 120; // 360-degree ribbon chain
        public string currentDisplayTheme = "World Athletics Diamond League Final";
    }

    /// <summary>
    /// Master Trackside Dynamic LED Ribbon Perimeter & Luminance Shader Engine.
    /// Simulates 6,500 nits high-brightness outdoor LED perimeter banner boards,
    /// dynamic HDR bloom emission, 3,840 Hz flicker-free broadcast scan rates, and sponsor animation cycles.
    /// </summary>
    public class TracksideLedPerimeterLuminanceEngine : MonoBehaviour
    {
        public static TracksideLedPerimeterLuminanceEngine Instance { get; private set; }

        [Header("LED Perimeter Telemetry")]
        public LedPerimeterDynamics activeLed = new LedPerimeterDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LedPerimeterDynamics UpdatePerimeterLuminance(bool isNightSession, string activeEventName)
        {
            activeLed.currentDisplayTheme = activeEventName;
            activeLed.panelLuminanceNits = isNightSession ? 4800.0f : 7200.0f;
            activeLed.bloomEmissionIntensity = isNightSession ? 1.85f : 1.25f;

            Debug.Log($"[LED Perimeter Realism] 🎛️ SVĚTELNÝ LED MANTINEL DRÁHY: Jas: {activeLed.panelLuminanceNits:F0} nits | Snímková frekvence: {activeLed.refreshRateHz:F0} Hz | Režim zobrazení: {activeLed.currentDisplayTheme} ({activeLed.activePerimeterPanelCount} panelů)!");
            return activeLed;
        }
    }
}
