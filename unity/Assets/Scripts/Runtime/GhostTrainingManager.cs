using System;
using System.Collections.Generic;
using System.IO;
using UnityEngine;

/// <summary>
/// Source of the ghost trajectory to race against in training mode.
/// </summary>
public enum GhostSourceType
{
    BestTime = 0,
    LastAttempt = 1
}

/// <summary>
/// Serializable record representing an entire recorded ghost attempt.
/// </summary>
[Serializable]
public sealed class GhostRunRecord
{
    public string discipline;
    public float finishTime;
    public float reactionTime;
    public float peakSpeed;
    public float raceDistanceMetres;
    public string recordedDateIso;
    public bool isPersonalBest;
    public List<RaceReplaySample> samples = new List<RaceReplaySample>();
}

/// <summary>
/// Active session wrapper providing fast lookup and time/distance delta evaluation.
/// </summary>
public sealed class GhostSession
{
    private readonly GhostRunRecord _record;

    public GhostRunRecord Record => _record;
    public bool HasSamples => _record?.samples != null && _record.samples.Count > 0;
    public float Duration => HasSamples ? _record.samples[_record.samples.Count - 1].Time : 0f;
    public float FinishTime => _record?.finishTime ?? Duration;

    public GhostSession(GhostRunRecord record)
    {
        _record = record;
    }

    /// <summary>
    /// Evaluates ghost pose and telemetry at the specified elapsed race time using linear interpolation.
    /// </summary>
    public bool TryEvaluate(float elapsed, out RaceReplaySample sample)
    {
        sample = null;
        if (!HasSamples) return false;
        var samples = _record.samples;

        if (elapsed <= samples[0].Time)
        {
            sample = samples[0];
            return true;
        }

        for (int i = 1; i < samples.Count; i++)
        {
            var prev = samples[i - 1];
            var next = samples[i];
            if (elapsed > next.Time) continue;

            float t = Mathf.InverseLerp(prev.Time, next.Time, elapsed);
            sample = new RaceReplaySample
            {
                Time = elapsed,
                Progress = Mathf.Lerp(prev.Progress, next.Progress, t),
                LocalPosition = Vector3.Lerp(prev.LocalPosition, next.LocalPosition, t),
                LocalRotation = Quaternion.Slerp(prev.LocalRotation, next.LocalRotation, t),
                Speed = Mathf.Lerp(prev.Speed, next.Speed, t),
                Rhythm = Mathf.Lerp(prev.Rhythm, next.Rhythm, t)
            };
            return true;
        }

        sample = samples[samples.Count - 1];
        return true;
    }

    /// <summary>
    /// Computes the time delta between player and ghost at the player's current race progress.
    /// Returns negative if player is ahead of ghost (e.g. -0.15s), positive if behind (e.g. +0.22s).
    /// </summary>
    public float CalculateTimeDelta(float playerProgress, float playerElapsed)
    {
        if (!HasSamples) return 0f;
        var samples = _record.samples;
        playerProgress = Mathf.Clamp01(playerProgress);

        for (int i = 1; i < samples.Count; i++)
        {
            var prev = samples[i - 1];
            var next = samples[i];
            if (playerProgress >= prev.Progress && playerProgress <= next.Progress)
            {
                float t = Mathf.InverseLerp(prev.Progress, next.Progress, playerProgress);
                float ghostTimeAtThisProgress = Mathf.Lerp(prev.Time, next.Time, t);
                return playerElapsed - ghostTimeAtThisProgress;
            }
        }

        return playerElapsed - samples[samples.Count - 1].Time;
    }

    /// <summary>
    /// Computes forward track distance delta (metres) between player and ghost at current elapsed time.
    /// Positive means player is ahead in metres.
    /// </summary>
    public float CalculateDistanceDelta(float playerDistance, float elapsed)
    {
        if (!TryEvaluate(elapsed, out var ghostSample)) return 0f;
        float ghostDist = ghostSample.Progress * (_record.raceDistanceMetres > 0f ? _record.raceDistanceMetres : 100f);
        return playerDistance - ghostDist;
    }
}

/// <summary>
/// Core system for recording, persisting, loading, and visualizing ghost runs.
/// Persists player preferences in PlayerPrefs and trajectories in JSON.
/// </summary>
public static class GhostTrainingManager
{
    private const string PrefKeyEnabled = "runcyra_ghost_enabled";
    private const string PrefKeySource = "runcyra_ghost_source";
    private const string PrefKeyOffset = "runcyra_ghost_lateral_offset";

    public static bool IsGhostEnabled
    {
        get => PlayerPrefs.GetInt(PrefKeyEnabled, 1) == 1;
        set
        {
            PlayerPrefs.SetInt(PrefKeyEnabled, value ? 1 : 0);
            PlayerPrefs.Save();
        }
    }

    public static GhostSourceType ActiveSourceType
    {
        get => (GhostSourceType)PlayerPrefs.GetInt(PrefKeySource, 0);
        set
        {
            PlayerPrefs.SetInt(PrefKeySource, (int)value);
            PlayerPrefs.Save();
        }
    }

    public static float LateralOffset
    {
        get => PlayerPrefs.GetFloat(PrefKeyOffset, 0.45f);
        set
        {
            PlayerPrefs.SetFloat(PrefKeyOffset, value);
            PlayerPrefs.Save();
        }
    }

    public static string NormalizeDisciplineName(string discipline)
    {
        if (string.IsNullOrEmpty(discipline)) return "default";
        var norm = discipline.Trim().ToLowerInvariant();
        var chars = norm.ToCharArray();
        for (int i = 0; i < chars.Length; i++)
        {
            if (!char.IsLetterOrDigit(chars[i])) chars[i] = '_';
        }
        return new string(chars);
    }

    public static string GetFilePath(string discipline, GhostSourceType sourceType, string basePath = null)
    {
        string dir = string.IsNullOrEmpty(basePath) ? Application.persistentDataPath : basePath;
        string norm = NormalizeDisciplineName(discipline);
        string prefix = sourceType == GhostSourceType.BestTime ? "ghost_pb_" : "ghost_last_";
        return Path.Combine(dir, $"{prefix}{norm}.json");
    }

    public static void SaveRun(
        string discipline,
        float finishTime,
        float reactionTime,
        float peakSpeed,
        float distance,
        IReadOnlyList<RaceReplaySample> samples,
        bool isPB,
        string basePath = null)
    {
        if (samples == null || samples.Count == 0) return;

        var record = new GhostRunRecord
        {
            discipline = discipline,
            finishTime = finishTime,
            reactionTime = reactionTime,
            peakSpeed = peakSpeed,
            raceDistanceMetres = distance,
            recordedDateIso = DateTime.UtcNow.ToString("o"),
            isPersonalBest = isPB,
            samples = new List<RaceReplaySample>(samples)
        };

        string json = JsonUtility.ToJson(record);

        // Save last run
        string lastPath = GetFilePath(discipline, GhostSourceType.LastAttempt, basePath);
        try
        {
            File.WriteAllText(lastPath, json);
        }
        catch (Exception e)
        {
            Debug.LogError($"[GhostTrainingManager] Failed to save last run: {e.Message}");
        }

        // If PB, also save as BestTime
        if (isPB)
        {
            string pbPath = GetFilePath(discipline, GhostSourceType.BestTime, basePath);
            try
            {
                File.WriteAllText(pbPath, json);
            }
            catch (Exception e)
            {
                Debug.LogError($"[GhostTrainingManager] Failed to save PB run: {e.Message}");
            }
        }
    }

    public static GhostRunRecord LoadRun(string discipline, GhostSourceType sourceType, string basePath = null)
    {
        string path = GetFilePath(discipline, sourceType, basePath);
        if (!File.Exists(path)) return null;

        try
        {
            string json = File.ReadAllText(path);
            var record = JsonUtility.FromJson<GhostRunRecord>(json);
            return record;
        }
        catch (Exception e)
        {
            Debug.LogError($"[GhostTrainingManager] Failed to load ghost from {path}: {e.Message}");
            return null;
        }
    }

    public static bool HasGhostRecord(string discipline, GhostSourceType sourceType, string basePath = null)
    {
        string path = GetFilePath(discipline, sourceType, basePath);
        return File.Exists(path);
    }

    /// <summary>
    /// Builds a translucent holographic avatar with pulse effect.
    /// </summary>
    public static GameObject BuildGhostAvatar(Transform parent, Color tint)
    {
        var root = new GameObject("TrainingGhostAvatar");
        if (parent != null) root.transform.SetParent(parent, false);

        var ghostShader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard") ?? Shader.Find("Unlit/Color");
        var ghostMat = new Material(ghostShader);
        ghostMat.SetFloat("_Surface", 1); // Transparent
        ghostMat.SetFloat("_Blend", 0);   // Alpha
        ghostMat.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
        ghostMat.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
        ghostMat.SetInt("_ZWrite", 0);
        ghostMat.renderQueue = (int)UnityEngine.Rendering.RenderQueue.Transparent;
        ghostMat.SetColor("_BaseColor", tint);
        ghostMat.color = tint;

        CreatePart(root.transform, PrimitiveType.Capsule, "GhostTorso", new Vector3(0f, 1.18f, 0f), new Vector3(0.38f, 0.70f, 0.28f), ghostMat);
        CreatePart(root.transform, PrimitiveType.Sphere, "GhostHead", new Vector3(0f, 1.84f, 0f), new Vector3(0.26f, 0.28f, 0.26f), ghostMat);
        CreatePart(root.transform, PrimitiveType.Cylinder, "GhostLeftLeg", new Vector3(-0.13f, 0.54f, 0f), new Vector3(0.08f, 0.52f, 0.08f), ghostMat);
        CreatePart(root.transform, PrimitiveType.Cylinder, "GhostRightLeg", new Vector3(0.13f, 0.54f, 0f), new Vector3(0.08f, 0.52f, 0.08f), ghostMat);
        CreatePart(root.transform, PrimitiveType.Cylinder, "GhostLeftArm", new Vector3(-0.28f, 1.25f, 0f), new Vector3(0.07f, 0.42f, 0.07f), ghostMat);
        CreatePart(root.transform, PrimitiveType.Cylinder, "GhostRightArm", new Vector3(0.28f, 1.25f, 0f), new Vector3(0.07f, 0.42f, 0.07f), ghostMat);
        CreatePart(root.transform, PrimitiveType.Cube, "GhostHologramTrail", new Vector3(0f, 1.05f, -0.65f), new Vector3(0.40f, 0.06f, 1.20f), ghostMat);

        var effect = root.AddComponent<GhostHologramPulseEffect>();
        effect.material = ghostMat;
        effect.baseColor = tint;

        return root;
    }

    private static void CreatePart(Transform parent, PrimitiveType type, string name, Vector3 localPos, Vector3 localScale, Material mat)
    {
        var go = GameObject.CreatePrimitive(type);
        go.name = name;
        go.transform.SetParent(parent, false);
        go.transform.localPosition = localPos;
        go.transform.localScale = localScale;
        var col = go.GetComponent<Collider>();
        if (col != null) UnityEngine.Object.Destroy(col);
        var r = go.GetComponent<Renderer>();
        if (r != null) r.sharedMaterial = mat;
    }
}

/// <summary>
/// Subtle pulsating shader/color modulator creating a futuristic athletic hologram feel.
/// </summary>
public sealed class GhostHologramPulseEffect : MonoBehaviour
{
    public Material material;
    public Color baseColor = new Color(0f, 0.82f, 0.98f, 0.45f);

    public void SetBaseColor(Color newColor)
    {
        baseColor = newColor;
        if (material != null)
        {
            material.SetColor("_BaseColor", baseColor);
            material.color = baseColor;
        }
    }

    private void Update()
    {
        if (material == null) return;
        float pulse = 0.82f + 0.18f * Mathf.Sin(Time.time * 5.5f);
        Color c = baseColor;
        c.a = baseColor.a * pulse;
        material.SetColor("_BaseColor", c);
        material.color = c;
    }
}
