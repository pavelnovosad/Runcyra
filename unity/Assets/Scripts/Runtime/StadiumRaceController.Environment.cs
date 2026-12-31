using System;
using UnityEngine;
using RunCyra;
using RunCyra.Career;
using RunCyra.Track;

public partial class StadiumRaceController
{
    private float ComputeConditionOffset()
    {
        var state = _state ?? WorldGameStateStore.Load();
        var equipmentBonus = RaceProgressionService.ComputeEquipmentTimeBonus(state);
        var discipline = GetCurrentDisciplineData();
        var laneBias = RaceResultRulesServiceV2.ComputeLaneBias(discipline, state.laneAssignment);
        float offset = RaceSimulationService.ComputeConditionOffset(state, _weatherLabel, _windMetersPerSecond, equipmentBonus) + laneBias;

        if (WeatherController.Instance != null)
        {
            offset += WeatherController.CalculateTractionTimePenalty(WeatherController.Instance.CurrentTraction, _baseRunDurationSeconds);
        }

        return offset;
    }

    private void PrepareMeetConditions()
    {
        _state ??= WorldGameStateStore.Load();
        
        if (WeatherController.Instance != null)
        {
            var meetId = string.IsNullOrEmpty(_state.activeMeetId) ? _state.nextMeetId : _state.activeMeetId;
            var forecast = WeatherController.Instance.GeneratePreRaceForecast(meetId, _state.seasonWeek);
            _weatherLabel = forecast.condition switch
            {
                WeatherCondition.Rain => "rain",
                WeatherCondition.Windy => "wind",
                WeatherCondition.Overcast => "overcast",
                _ => "clear"
            };
            _windMetersPerSecond = forecast.windMetersPerSecond;
            WeatherController.Instance.SetConditionImmediate(forecast.condition, forecast.windMetersPerSecond, forecast.temperatureCelsius, forecast.crosswindAngleDegrees);
        }
        else if (useLiveWeatherOverride && WeatherRenderer.Instance != null)
        {
            string cond = WeatherRenderer.Instance.ActiveWeatherCondition ?? "clear";
            if (cond.Contains("déšť") || cond.Contains("rain") || cond.Contains("drizzle") || cond.Contains("mholení"))
                _weatherLabel = "rain";
            else if (cond.Contains("sněžení") || cond.Contains("snow"))
                _weatherLabel = "cold";
            else if (WeatherRenderer.Instance.ActiveTemperature <= 4.0f)
                _weatherLabel = "cold";
            else if (WeatherRenderer.Instance.ActiveTemperature >= 28.0f)
                _weatherLabel = "hot";
            else
                _weatherLabel = "clear";
                
            // Convert windSpeed from km/h to m/s
            _windMetersPerSecond = Mathf.Round((WeatherRenderer.Instance.ActiveWindSpeed / 3.6f) * 10f) / 10f;
            GameLog.Log($"[StadiumRace] Live geolocated weather overridden from WeatherRenderer: {_weatherLabel} with wind {_windMetersPerSecond} m/s");
        }
        else
        {
            // Keep the race scene in lockstep with the lobby/replay briefing.  Do
            // not use string.GetHashCode here: its result is not stable between
            // platforms and used to make the lobby forecast disagree with the race.
            var meetId = string.IsNullOrEmpty(_state.activeMeetId) ? _state.nextMeetId : _state.activeMeetId;
            var briefing = VenueRaceBriefingService.Build(
                meetId,
                SeasonProgressionService.GetCurrentTier(_state),
                _currentDiscipline?.Name ?? _state.focusEvent,
                _state.season,
                _state.seasonWeek);
            _weatherLabel = briefing.conditions.weather;
            _windMetersPerSecond = briefing.conditions.windMps;
        }

        _state.currentWeather = _weatherLabel;
        _state.currentWind = _windMetersPerSecond;
        _state.activeMeetId = string.IsNullOrEmpty(_state.activeMeetId) ? _state.nextMeetId : _state.activeMeetId;
        _state.laneAssignment = RaceResultRulesServiceV2.DrawLane(_state, GetCurrentDisciplineData(), 0);
        WorldGameStateStore.Save(_state);
        ApplyWeatherVisuals();
        BuildWeatherEffects();
        _postProcessing?.ConfigureWeather(_weatherLabel, _state?.qualityPreset ?? 1);

        if (CrowdReactionManager.Instance != null)
        {
            var atmo = (_state?.initialAtmosphere ?? "day").ToLowerInvariant();
            var preset = atmo.Contains("night") ? StadiumLightingPreset.Night
                       : atmo.Contains("dusk") || atmo.Contains("golden") ? StadiumLightingPreset.Dusk
                       : StadiumLightingPreset.Day;
            CrowdReactionManager.Instance.ApplyLightingPreset(preset);
        }

        // Sync Thermodynamic Track Atmosphere & Aerodynamic Drag Matrix
        float tempC = _weatherLabel == "hot" ? 32f : _weatherLabel == "cold" ? 9f : _weatherLabel == "rain" ? 17f : 23f;
        float humidity = _weatherLabel == "rain" ? 0.92f : 0.55f;
        bool isWet = _weatherLabel == "rain";
        float altitudeM = 45f;

        RunCyra.Biomechanics.ThermodynamicTrackAtmosphereEngine.Instance?.SetWeatherParameters(
            tempC, humidity * 100f, altitudeM, isWet);

        RunCyra.Biomechanics.AtmosphericAirDensityDragMatrix.Instance?.CalculateAerodynamicDrag(
            athleteSpeedMs: 11.5f,
            windTailVelocityMs: _windMetersPerSecond,
            altitudeMeters: altitudeM,
            temperatureCelsius: tempC,
            relativeHumidity01: humidity);
    }

    private void ApplyWeatherVisuals()
    {
        // Full physically-plausible lighting: blue-sky trilight ambient, warm sun
        // with soft shadows, weather-matched fog and camera background. Replaces
        // the old fog-only tweaks that left the scene's authored ambient (a pink
        // dusk) in place for clear weather.
        var preset = WeatherLightingPresetService.GetPreset(_weatherLabel, _state?.initialAtmosphere);

        Light sun = RenderSettings.sun;
        if (sun == null)
        {
            foreach (var sceneLight in FindObjectsByType<Light>(FindObjectsInactive.Exclude))
            {
                if (sceneLight.type == LightType.Directional)
                {
                    sun = sceneLight;
                    break;
                }
            }
        }

        WeatherLightingPresetService.ApplyPresetToScene(preset, sun, UnityEngine.Camera.main);

        // Catalog fog data (when present) stays authoritative for density/colour.
        var weather = GameDataProvider.FindWeather(_weatherLabel);
        if (weather != null)
        {
            RenderSettings.fogDensity = weather.fogDensity;
            RenderSettings.fogColor = weather.fogColor;
        }
    }

    private void BuildWeatherEffects()
    {
        if (_weatherEffectsRoot != null)
        {
            Destroy(_weatherEffectsRoot.gameObject);
        }

        var stadiumRoot = StadiumRoot;
        if (stadiumRoot == null)
        {
            return;
        }

        _weatherEffectsRoot = new GameObject("WeatherRuntimeEffects").transform;
        _weatherEffectsRoot.SetParent(stadiumRoot, false);
        var weather = GameDataProvider.FindWeather(_weatherLabel);
        var rain = weather?.enablesRainParticles == true || _weatherLabel == "rain";
        var cold = weather?.enablesColdBreath == true || _weatherLabel == "cold";
        var heat = weather?.enablesHeatHaze == true || _weatherLabel == "hot";

        if (rain)
        {
            if (WeatherController.Instance != null)
            {
                WeatherController.Instance.EnsureVisualEffects(_weatherEffectsRoot);
            }
            CreateRainParticles(_weatherEffectsRoot);
            CreateWetTrackSheen(_weatherEffectsRoot);
        }
        if (cold)
        {
            CreateColdBreathParticles(_weatherEffectsRoot);
        }
        if (heat)
        {
            CreateHeatHazePanels(_weatherEffectsRoot);
        }
    }

    private static void CreateRainParticles(Transform parent)
    {
        var go = new GameObject("RainParticleSystem");
        go.transform.SetParent(parent, false);
        go.transform.localPosition = new Vector3(0f, 8f, 0f);
        var particles = go.AddComponent<ParticleSystem>();
        var main = particles.main;
        main.loop = true;
        main.startLifetime = 1.4f;
        main.startSpeed = 13f;
        main.startSize = 0.035f;

        var tier = AdaptiveQualityScaler.Instance != null ? AdaptiveQualityScaler.Instance.CurrentTier : QualityTier.Balanced;
        float particleMultiplier = AdaptiveQualityScaler.GetParticleCountMultiplier(tier, isRaining: true);

        main.maxParticles = Mathf.RoundToInt(900 * particleMultiplier);
        main.simulationSpace = ParticleSystemSimulationSpace.Local;

        var emission = particles.emission;
        emission.rateOverTime = 360f * particleMultiplier;

        var shape = particles.shape;
        shape.shapeType = ParticleSystemShapeType.Box;
        shape.scale = new Vector3(18f, 1f, 24f);

        var velocity = particles.velocityOverLifetime;
        velocity.enabled = true;
        velocity.y = -12f;
        velocity.x = -1.4f;

        var renderer = particles.GetComponent<ParticleSystemRenderer>();
        renderer.renderMode = ParticleSystemRenderMode.Stretch;
        renderer.lengthScale = 2.8f;
        renderer.velocityScale = 0.18f;
        particles.Play();
    }

    private static void CreateWetTrackSheen(Transform parent)
    {
        for (var i = 0; i < 7; i++)
        {
            var panel = CreateRuntimePrimitive(parent, PrimitiveType.Cube, "WetTrackReflection", new Vector3(-3f + i, 0.142f, -5f + i * 1.8f), new Vector3(0.68f, 0.012f, 2.4f), new Color(0.55f, 0.82f, 0.96f, 0.32f));
            panel.transform.localRotation = Quaternion.Euler(0f, 12f + i * 4f, 0f);
        }
    }

    private static void CreateColdBreathParticles(Transform parent)
    {
        for (var i = 0; i < 5; i++)
        {
            var puff = CreateRuntimePrimitive(parent, PrimitiveType.Sphere, "ColdBreathParticle", new Vector3(-0.35f + i * 0.18f, 1.9f + Mathf.Sin(i) * 0.05f, -7.0f + i * 0.08f), new Vector3(0.14f, 0.08f, 0.14f), new Color(0.78f, 0.92f, 1f, 0.38f));
            var motion = puff.AddComponent<WorldRuntimeMotion>();
            motion.axis = Vector3.up + Vector3.forward * 0.25f;
            motion.amplitude = 0.20f + i * 0.025f;
            motion.speed = 0.42f + i * 0.05f;
        }
    }

    private static void CreateHeatHazePanels(Transform parent)
    {
        for (var i = 0; i < 8; i++)
        {
            var panel = CreateRuntimePrimitive(parent, PrimitiveType.Cube, "HeatHazePanel", new Vector3(-5.2f + i * 1.5f, 0.85f, -2.8f + Mathf.Sin(i) * 3.5f), new Vector3(0.045f, 1.35f, 1.15f), new Color(1f, 0.72f, 0.36f, 0.22f));
            var motion = panel.AddComponent<WorldRuntimeMotion>();
            motion.axis = Vector3.right;
            motion.amplitude = 0.08f;
            motion.speed = 0.72f + i * 0.05f;
        }
    }

    private static string FormatWeather(string value)
    {
        return value switch
        {
            "rain" => "Rain",
            "cold" => "Cold",
            "hot" => "Hot",
            _ => "Clear",
        };
    }


}
