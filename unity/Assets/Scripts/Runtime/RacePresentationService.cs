using UnityEngine;

public static class RacePresentationService
{
    public static string EscapeJson(string value)
    {
        return string.IsNullOrEmpty(value) ? string.Empty : value.Replace("\\", "\\\\").Replace("\"", "\\\"");
    }

    public static AudioClip CreateToneClip(string name, float frequency, float duration, float volume)
    {
        const int sampleRate = 22050;
        var sampleCount = Mathf.Max(1, Mathf.RoundToInt(sampleRate * duration));
        var data = new float[sampleCount];
        for (var i = 0; i < sampleCount; i++)
        {
            var t = i / (float)sampleRate;
            var envelope = Mathf.Clamp01(1f - i / (float)sampleCount);
            data[i] = Mathf.Sin(t * frequency * Mathf.PI * 2f) * volume * envelope;
        }

        var clip = AudioClip.Create(name, sampleCount, 1, sampleRate, false);
        clip.SetData(data, 0);
        return clip;
    }
}
