using System;
using UnityEngine;
using RunCyra.Bridge;
using RunCyra.VFX;
using RunCyra;

/// <summary>
/// WeatherRenderer C# script for RunCyra.
/// Listens to real-time weather changes transmitted from the Flutter mobile app.
/// Updates the URP WeatherVFXController particle emission rates, post-processing, and lighting dynamically.
/// </summary>
public class WeatherRenderer : MonoBehaviour
{
    public static WeatherRenderer Instance { get; private set; }

    [Header("Current Weather State")]
    [SerializeField] private string activeWeatherCondition = "clear";
    [SerializeField] private float activeTemperature = 15f;
    [SerializeField] private float activeWindSpeed = 10f;
    [SerializeField] private int activeHumidity = 50;

    public string ActiveWeatherCondition => activeWeatherCondition;
    public float ActiveTemperature => activeTemperature;
    public float ActiveWindSpeed => activeWindSpeed;
    public int ActiveHumidity => activeHumidity;

#pragma warning disable 0649
    [System.Serializable]
    private struct WeatherPayload
    {
        public string condition;
        public float temperature;
        public float windSpeed;
        public int humidity;
    }
#pragma warning restore 0649

    private void Awake()
    {
        if (Instance == null)
        {
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }
        else
        {
            Destroy(gameObject);
        }
    }

    private void OnEnable()
    {
        // Subscribe to mobile bridge messages
        FlutterBridgeController.OnFlutterRawMessage += HandleInboundWeatherSignal;
    }

    private void OnDisable()
    {
        FlutterBridgeController.OnFlutterRawMessage -= HandleInboundWeatherSignal;
    }

    /// <summary>
    /// Processes incoming raw JSON messages from Flutter, routing weather updates safely.
    /// </summary>
    private void HandleInboundWeatherSignal(string jsonPayload)
    {
        if (string.IsNullOrEmpty(jsonPayload)) return;

        try
        {
            // Check if this payload represents a weather update
            if (jsonPayload.Contains("\"type\":\"system.weather\"") || jsonPayload.Contains("system.weather"))
            {
                // Simple extraction to avoid extensive external JSON dependency parsing
                int payloadStart = jsonPayload.IndexOf("\"payload\":\"");
                if (payloadStart != -1)
                {
                    payloadStart += 11;
                    int payloadEnd = jsonPayload.IndexOf("\"", payloadStart);
                    if (payloadEnd != -1)
                    {
                        string escapedPayload = jsonPayload.Substring(payloadStart, payloadEnd - payloadStart);
                        string unescapedJson = escapedPayload.Replace("\\\"", "\"").Replace("\\\\", "\\");
                        
                        ApplyWeatherJson(unescapedJson);
                    }
                }
            }
        }
        catch (Exception e)
        {
            GameLog.Warn($"[WeatherRenderer] Failed to parse inbound weather signal: {e.Message}");
        }
    }

    /// <summary>
    /// De-serializes the weather payload and applies URP particles and shaders.
    /// </summary>
    public void ApplyWeatherJson(string weatherJson)
    {
        try
        {
            WeatherPayload payload = JsonUtility.FromJson<WeatherPayload>(weatherJson);
            activeWeatherCondition = (payload.condition ?? "clear").ToLowerInvariant();
            activeTemperature = payload.temperature;
            activeWindSpeed = payload.windSpeed;
            activeHumidity = payload.humidity;

            UpdateVisualWeatherEffects();
        }
        catch (Exception e)
        {
            GameLog.Warn($"[WeatherRenderer] Failed to apply weather json: {e.Message}");
        }
    }

    /// <summary>
    /// Controls the WeatherVFXController and dynamically adjusts intensity coefficients.
    /// </summary>
    private void UpdateVisualWeatherEffects()
    {
        if (WeatherVFXController.Instance == null)
        {
            GameLog.Warn("[WeatherRenderer] WeatherVFXController instance is missing in stadium scene.");
            return;
        }

        WeatherVFXController.WeatherType type = WeatherVFXController.WeatherType.Clear;
        float intensityCoefficient = 1.0f;

        // 1. Map string conditions to VFX Enum
        if (activeWeatherCondition.Contains("déšť") || activeWeatherCondition.Contains("rain") || activeWeatherCondition.Contains("drizzle") || activeWeatherCondition.Contains("mholení"))
        {
            type = WeatherVFXController.WeatherType.Rain;
            // Scale rain density by humidity/precipitation strength indicators
            intensityCoefficient = Mathf.Clamp(activeHumidity / 70.0f, 0.4f, 2.0f);
        }
        else if (activeWeatherCondition.Contains("sněžení") || activeWeatherCondition.Contains("snow"))
        {
            type = WeatherVFXController.WeatherType.Snow;
            intensityCoefficient = activeTemperature < -5f ? 1.5f : 0.8f;
        }
        else if (activeTemperature <= 4.0f)
        {
            // Athlete breath steam condensation in freezing weather
            type = WeatherVFXController.WeatherType.Cold;
            intensityCoefficient = Mathf.Clamp((5f - activeTemperature) / 5f, 0.5f, 2.0f);
        }
        else if (activeTemperature >= 28.0f)
        {
            // Heat wave vertex shimmering shimmer
            type = WeatherVFXController.WeatherType.Hot;
            intensityCoefficient = Mathf.Clamp((activeTemperature - 25f) / 10f, 0.5f, 2.0f);
        }
        else if (activeWindSpeed > 18f)
        {
            // High wind with blowing debris
            type = WeatherVFXController.WeatherType.Wind;
            intensityCoefficient = Mathf.Clamp(activeWindSpeed / 20.0f, 0.5f, 2.0f);
        }
        else if (activeWeatherCondition.Contains("mlha") || activeWeatherCondition.Contains("fog"))
        {
            type = WeatherVFXController.WeatherType.Overcast;
        }

        // Apply smooth particle transitions in the 3D scene
        WeatherVFXController.Instance.TransitionTo(type, 2.5f);

        // Adjust specific multipliers inside WeatherVFXController
        if (type == WeatherVFXController.WeatherType.Rain)
        {
            WeatherVFXController.Instance.SetRainIntensity(intensityCoefficient);
        }
        
        GameLog.Log($"[WeatherRenderer] URP Weather set: {type.ToString()} (Intensity multiplier: {intensityCoefficient:F2}) for Temp: {activeTemperature}°C.");
    }
}
