using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

public sealed class RacePostProcessingService : MonoBehaviour
{
    private Volume _volume;
    private Bloom _bloom;
    private Vignette _vignette;
    private ColorAdjustments _color;
    private MotionBlur _motionBlur;

    public void Initialize(string weatherLabel, int qualityPreset)
    {
        if (_volume == null)
        {
            var go = new GameObject("RacePostProcessingVolume");
            go.transform.SetParent(transform, false);
            _volume = go.AddComponent<Volume>();
            _volume.isGlobal = true;
            _volume.priority = 20f;
            _volume.profile = ScriptableObject.CreateInstance<VolumeProfile>();
            _volume.profile.name = "RuntimeRacePostProcessing";
            _bloom = _volume.profile.Add<Bloom>();
            _vignette = _volume.profile.Add<Vignette>();
            _color = _volume.profile.Add<ColorAdjustments>();
            _motionBlur = _volume.profile.Add<MotionBlur>();
        }

        ConfigureWeather(weatherLabel, qualityPreset);
        SetRaceIntensity(0f, false, qualityPreset);
    }

    public void ConfigureWeather(string weatherLabel, int qualityPreset)
    {
        EnsureReady();
        weatherLabel ??= "clear";

        _bloom.active = true;
        _bloom.intensity.Override(qualityPreset >= 2 ? 0.42f : 0.22f);
        _bloom.threshold.Override(1.08f);

        _vignette.active = true;
        _vignette.intensity.Override(0.08f);
        _vignette.smoothness.Override(0.42f);

        _color.active = true;
        _color.postExposure.Override(weatherLabel == "night" ? -0.10f : 0f);
        _color.contrast.Override(weatherLabel switch
        {
            "rain" => -5f,
            "hot" => 9f,
            "cold" => 2f,
            _ => 5f,
        });
        _color.saturation.Override(weatherLabel switch
        {
            "rain" => -16f,
            "hot" => 8f,
            "cold" => -4f,
            _ => 4f,
        });

        _motionBlur.active = qualityPreset >= 2;
        _motionBlur.intensity.Override(0f);
    }

    public void SetRaceIntensity(float progress, bool running, int qualityPreset)
    {
        EnsureReady();
        var finishPressure = Mathf.SmoothStep(0f, 1f, Mathf.InverseLerp(0.72f, 1f, progress));
        var startFocus = running ? Mathf.SmoothStep(1f, 0f, Mathf.InverseLerp(0f, 0.16f, progress)) : 0f;
        _vignette.intensity.Override(running ? 0.11f + finishPressure * 0.16f + startFocus * 0.10f : 0.075f);
        _bloom.intensity.Override((qualityPreset >= 2 ? 0.42f : 0.22f) + finishPressure * 0.16f);
        _motionBlur.active = qualityPreset >= 2;
        if (qualityPreset >= 2)
        {
            _motionBlur.intensity.Override(running ? Mathf.Lerp(0.08f, 0.30f, finishPressure) : 0f);
        }
    }

    private void EnsureReady()
    {
        if (_volume == null || _bloom == null || _vignette == null || _color == null || _motionBlur == null)
        {
            Initialize("clear", 1);
        }
    }
}
