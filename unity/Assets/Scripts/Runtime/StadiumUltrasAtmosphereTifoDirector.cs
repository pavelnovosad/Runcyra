using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Stadium Ultras Tifo Choreography, Smoke Flares & Slow-Clap Director.
    /// Simulates vibrant stadium culture: 40-meter unfurled national tifo banners,
    /// colored atmospheric flare smoke, and building rhythmic synchronized crowd "Slow-Clap" (0.5 Hz to 2.4 Hz).
    /// </summary>
    public class StadiumUltrasAtmosphereTifoDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct UltrasAtmosphereState
        {
            public bool isTifoBannerUnfurled;
            public string tifoBannerCountryLabel;
            public Color primarySmokeColor;
            public float smokeVolumetricDensity01; // 0.0 to 0.85
            public float slowClapFrequencyHz;      // 0.5 Hz (slow) to 2.4 Hz (rapid roar)
            public float crowdDecibelLevelDb;      // 95 dB to 122 dB
            public float athleteAdrenalineBoostPct;// +5% to +15%
            public string ultrasChoreoSummary;
        }

        /// <summary>
        /// Pure static calculation of ultras stadium atmosphere and rhythmic crowd clapping.
        /// </summary>
        public static UltrasAtmosphereState EvaluateUltrasAtmosphere(
            string countryIso,
            float eventExcitement01,
            bool isFieldEventSlowClapActive = false,
            float slowClapBuildProgress01 = 0f)
        {
            Color smokeColor;
            switch (countryIso?.ToUpperInvariant())
            {
                case "JAM":
                    smokeColor = new Color(0.05f, 0.75f, 0.15f, 0.8f); // Green
                    break;
                case "USA":
                    smokeColor = new Color(0.10f, 0.35f, 0.95f, 0.8f); // Royal Blue
                    break;
                case "CZE":
                default:
                    smokeColor = new Color(0.95f, 0.15f, 0.15f, 0.8f); // Red
                    break;
            }

            float clapFreq = isFieldEventSlowClapActive
                ? Mathf.Lerp(0.5f, 2.4f, slowClapBuildProgress01)
                : 0.0f;

            float db = Mathf.Lerp(98f, 122f, eventExcitement01);
            float adrenaline = eventExcitement01 * 15.0f;

            string summary = isFieldEventSlowClapActive
                ? $"ULTRAS RHYTHM: Slow-Clap @ {clapFreq:F1} Hz | Crowd {db:F0} dB | Adrenaline +{adrenaline:F0}%"
                : $"ULTRAS TIFO: [{countryIso}] 40m Banner Active | Smoke Flare Density: {eventExcitement01 * 80:F0}%";

            return new UltrasAtmosphereState
            {
                isTifoBannerUnfurled = eventExcitement01 > 0.4f,
                tifoBannerCountryLabel = $"TIFO_{countryIso}",
                primarySmokeColor = smokeColor,
                smokeVolumetricDensity01 = eventExcitement01 * 0.75f,
                slowClapFrequencyHz = clapFreq,
                crowdDecibelLevelDb = db,
                athleteAdrenalineBoostPct = adrenaline,
                ultrasChoreoSummary = summary
            };
        }
    }
}
