using UnityEngine;

public static class UnityPerformanceBootstrap
{
    private const int TargetMobileFrameRate = 60;

    public static void Apply()
    {
        var state = WorldGameStateStore.Load();
        ApplyPreset(state.qualityPreset);
        AdaptiveQualityScaler.EnsureInstalled(state.qualityPreset);
    }

    public static bool IsAdaptiveQualityEnabled => AdaptiveQualityScaler.IsEnabled;

    public static void SetAdaptiveQualityEnabled(bool enabled)
    {
        AdaptiveQualityScaler.IsEnabled = enabled;
    }

    public static void ApplyPreset(int qualityPreset)
    {
        if (Application.isMobilePlatform)
        {
            QualitySettings.vSyncCount = 0;
            Application.targetFrameRate = qualityPreset <= 0 ? 30 : TargetMobileFrameRate;
            QualitySettings.maxQueuedFrames = 2;
            QualitySettings.antiAliasing = qualityPreset >= 2 ? 4 : qualityPreset == 1 ? 2 : 0;
            QualitySettings.pixelLightCount = 1;
            QualitySettings.shadowDistance = qualityPreset >= 2 ? 34f : qualityPreset == 1 ? 24f : 0f;
            QualitySettings.shadows = qualityPreset <= 0 ? ShadowQuality.Disable : ShadowQuality.HardOnly;
            QualitySettings.lodBias = qualityPreset >= 2 ? 1.05f : qualityPreset == 1 ? 0.85f : 0.55f;
            QualitySettings.realtimeReflectionProbes = false;
            QualitySettings.anisotropicFiltering = qualityPreset >= 2 ? AnisotropicFiltering.Enable : AnisotropicFiltering.Disable;

            // Texture Streaming for mobile platforms: stream mipmaps on-demand to cap VRAM and prevent OOM
            QualitySettings.streamingMipmapsActive = true;
            QualitySettings.streamingMipmapsMemoryBudget = qualityPreset <= 0 ? 128 : (qualityPreset == 1 ? 256 : 512);
            QualitySettings.streamingMipmapsRenderersPerFrame = 256;
            QualitySettings.streamingMipmapsMaxLevelReduction = 2;
            QualitySettings.streamingMipmapsAddAllCameras = true;

            Time.fixedDeltaTime = 1f / TargetMobileFrameRate;
            Time.maximumDeltaTime = 0.066f;
            return;
        }

        QualitySettings.vSyncCount = 1;
        QualitySettings.antiAliasing = qualityPreset >= 2 ? 4 : qualityPreset == 1 ? 2 : 0;
        QualitySettings.shadowDistance = qualityPreset >= 2 ? 55f : 35f;
        QualitySettings.lodBias = qualityPreset >= 2 ? 1.2f : 0.9f;
        Application.targetFrameRate = -1;
        Time.fixedDeltaTime = 1f / 60f;
        Time.maximumDeltaTime = 0.066f;
    }
}
