using System;
using TMPro;
using UnityEngine;
using UnityEngine.UI;

namespace RunCyra.UI
{
    /// <summary>
    /// Live Olympic TV Broadcast HUD & Biomechanical Telemetry Director.
    /// Displays speedometer in km/h, stride frequency, 10m interval split deltas vs World Record,
    /// wind gauge (+0.9 m/s), and reaction time.
    /// </summary>
    public class AthleticBroadcastHUDDirector : MonoBehaviour
    {
        [Header("Telemetry Labels")]
        public TMP_Text athleteNameText;
        public TMP_Text countryCodeText;
        public TMP_Text speedKmHText;
        public TMP_Text reactionTimeText;
        public TMP_Text worldRecordDeltaText;
        public TMP_Text windGaugeText;
        public TMP_Text laneInfoText;

        [Header("Pacing Dynamics")]
        public Slider raceProgressSlider;
        public Image wrComparisonPacer;

        private float _currentSpeedMps = 0f;

        private void Start()
        {
            SetAthleteInfo("Pavel Novosad", "CZE", 4);
            SetWindSpeed(0.9f);
        }

        public void SetAthleteInfo(string name, string country, int lane)
        {
            if (athleteNameText != null) athleteNameText.text = name.ToUpper();
            if (countryCodeText != null) countryCodeText.text = country.ToUpper();
            if (laneInfoText != null) laneInfoText.text = $"LANE {lane}";
        }

        public void SetWindSpeed(float windMps)
        {
            if (windGaugeText != null)
            {
                string sign = windMps >= 0 ? "+" : "";
                windGaugeText.text = $"WIND {sign}{windMps:F1} m/s";
                windGaugeText.color = Mathf.Abs(windMps) <= 2.0f ? Color.white : new Color(1f, 0.3f, 0.3f);
            }
        }

        public void UpdateTelemetry(float speedMps, float distanceMeters, float timeSeconds, float targetWRTimeSeconds)
        {
            _currentSpeedMps = speedMps;
            float speedKmH = speedMps * 3.6f;

            if (speedKmHText != null)
            {
                speedKmHText.text = $"{speedKmH:F1} km/h";
            }

            if (raceProgressSlider != null)
            {
                raceProgressSlider.value = Mathf.Clamp01(distanceMeters / 100f);
            }

            if (worldRecordDeltaText != null && distanceMeters > 5f)
            {
                float delta = timeSeconds - targetWRTimeSeconds;
                string sign = delta >= 0 ? "+" : "-";
                worldRecordDeltaText.text = $"{sign}{Mathf.Abs(delta):F2}s vs WR";
                worldRecordDeltaText.color = delta <= 0 ? new Color(0.1f, 1.0f, 0.4f) : new Color(1.0f, 0.75f, 0.1f);
            }
        }

        public void SetReactionTime(float seconds)
        {
            if (reactionTimeText != null)
            {
                reactionTimeText.text = $"RT: {seconds:F3}s";
            }
        }
    }
}
