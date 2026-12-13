using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class BoxLensAtmosphericDynamics
    {
        public float focalLengthMm = 1000.0f; // Extreme optical zoom
        public float trackSurfaceThermalShimmerFrequencyHz = 14.5f; // Heat haze oscillation
        public float facialPoreMicroResolutionPercent = 99.6f; // Sweat & emotion detail
        public float shallowDepthOfFieldBlurRadius = 12.5f; // Cinematic bokeh separation
        public bool isDualPanBarDemandLocked = true; // Fluid servo head locked
    }

    /// <summary>
    /// Master 1000mm Box-Lens Super-Telephoto Atmospheric Heat Shimmer Engine.
    /// Simulates 1000mm super-telephoto optical compression, shallow depth-of-field (f/2.8),
    /// atmospheric thermal heat distortion shimmer above the Mondo track, and facial expression focus tracking.
    /// </summary>
    public class BroadcastBoxLensAtmosphericEngine : MonoBehaviour
    {
        public static BroadcastBoxLensAtmosphericEngine Instance { get; private set; }

        [Header("Box Lens Telemetry")]
        public BoxLensAtmosphericDynamics activeLens = new BoxLensAtmosphericDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public BoxLensAtmosphericDynamics FrameAthleteStartingBlock(string athleteName, float trackTemperatureC)
        {
            activeLens.trackSurfaceThermalShimmerFrequencyHz = Mathf.Lerp(6.0f, 22.0f, Mathf.Clamp01((trackTemperatureC - 20.0f) / 30.0f));
            activeLens.facialPoreMicroResolutionPercent = 99.8f;
            activeLens.shallowDepthOfFieldBlurRadius = 14.0f;

            Debug.Log($"[1000mm Box-Lens Telephoto] 🎥 1000MM TELEVIZNÍ BOX-OBJEKTIV: Atlet: {athleteName} v blocích | Ohnisko: {activeLens.focalLengthMm:F0} mm | Teplota dráhy: {trackTemperatureC:F1}°C (Frekvence tetelení horkého vzduchu: {activeLens.trackSurfaceThermalShimmerFrequencyHz:F1} Hz)!");
            return activeLens;
        }
    }
}
