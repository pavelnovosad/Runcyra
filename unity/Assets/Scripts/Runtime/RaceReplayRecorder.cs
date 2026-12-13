using System;
using System.Collections.Generic;
using System.IO;
using UnityEngine;

[Serializable]
public sealed class RaceReplaySample
{
    public float Time;
    public float Progress;
    public Vector3 LocalPosition;
    public Quaternion LocalRotation;
    public float Speed;
    public float Rhythm;
    public bool InputTapped;
    public float TapQuality;
    public bool LeanActive;
}

[Serializable]
public class RaceReplaySaveData
{
    public List<RaceReplaySample> samples = new List<RaceReplaySample>();
}

public sealed class RaceReplayRecorder
{
    private readonly List<RaceReplaySample> _samples = new List<RaceReplaySample>(256);
    private float _lastSampleTime = -999f;

    public IReadOnlyList<RaceReplaySample> Samples => _samples;

    /// <summary>
    /// Length of the race being recorded, in metres. Samples carry progress, and
    /// playback needs metres to know when the athlete is close enough to the line
    /// to dip. Zero means unknown, and playback falls back to a fraction.
    /// </summary>
    public float RaceDistanceMetres { get; set; }

    public void Reset()
    {
        _samples.Clear();
        _lastSampleTime = -999f;
    }

    public void Capture(float elapsed, float progress, Transform runnerRoot, float speed, float rhythm, bool inputTapped = false, float tapQuality = 0f, bool leanActive = false)
    {
        if (runnerRoot == null || elapsed - _lastSampleTime < 0.05f)
        {
            return;
        }

        _lastSampleTime = elapsed;
        _samples.Add(new RaceReplaySample
        {
            Time = elapsed,
            Progress = progress,
            LocalPosition = runnerRoot.localPosition,
            LocalRotation = runnerRoot.localRotation,
            Speed = speed,
            Rhythm = rhythm,
            InputTapped = inputTapped,
            TapQuality = tapQuality,
            LeanActive = leanActive,
        });
    }

    public bool TryEvaluate(float replayTime, out RaceReplaySample sample)
    {
        sample = null;
        if (_samples.Count == 0)
        {
            return false;
        }

        if (replayTime <= _samples[0].Time)
        {
            sample = _samples[0];
            return true;
        }

        for (var i = 1; i < _samples.Count; i++)
        {
            var previous = _samples[i - 1];
            var next = _samples[i];
            if (replayTime > next.Time)
            {
                continue;
            }

            var t = Mathf.InverseLerp(previous.Time, next.Time, replayTime);
            sample = new RaceReplaySample
            {
                Time = replayTime,
                Progress = Mathf.Lerp(previous.Progress, next.Progress, t),
                LocalPosition = Vector3.Lerp(previous.LocalPosition, next.LocalPosition, t),
                LocalRotation = Quaternion.Slerp(previous.LocalRotation, next.LocalRotation, t),
                Speed = Mathf.Lerp(previous.Speed, next.Speed, t),
                Rhythm = Mathf.Lerp(previous.Rhythm, next.Rhythm, t),
                InputTapped = t < 0.5f ? previous.InputTapped : next.InputTapped,
                TapQuality = Mathf.Lerp(previous.TapQuality, next.TapQuality, t),
                LeanActive = t < 0.5f ? previous.LeanActive : next.LeanActive,
            };
            return true;
        }

        sample = _samples[_samples.Count - 1];
        return true;
    }

    public float Duration => _samples.Count == 0 ? 0f : _samples[_samples.Count - 1].Time;

    public void SaveToJson(string path)
    {
        try
        {
            var data = new RaceReplaySaveData { samples = new List<RaceReplaySample>(_samples) };
            var json = JsonUtility.ToJson(data);
            File.WriteAllText(path, json);
        }
        catch (Exception e)
        {
            Debug.LogError($"[RaceReplayRecorder] Failed to save JSON: {e.Message}");
        }
    }

    public void LoadFromJson(string path)
    {
        try
        {
            _samples.Clear();
            if (!File.Exists(path))
            {
                return;
            }
            var json = File.ReadAllText(path);
            var data = JsonUtility.FromJson<RaceReplaySaveData>(json);
            if (data != null && data.samples != null)
            {
                _samples.AddRange(data.samples);
            }
        }
        catch (Exception e)
        {
            Debug.LogError($"[RaceReplayRecorder] Failed to load JSON: {e.Message}");
        }
    }

    public void LoadSamples(IEnumerable<RaceReplaySample> samples, float raceDistanceMetres = 0f)
    {
        _samples.Clear();
        if (samples != null)
        {
            _samples.AddRange(samples);
        }
        if (raceDistanceMetres > 0f)
        {
            RaceDistanceMetres = raceDistanceMetres;
        }
    }
}
