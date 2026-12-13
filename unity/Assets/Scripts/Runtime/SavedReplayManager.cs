using System;
using System.Collections.Generic;
using System.IO;
using UnityEngine;

[Serializable]
public sealed class SavedReplayMetadata
{
    public string id;
    public string discipline;
    public float finishTime;
    public float reactionTime;
    public float peakSpeed;
    public float raceDistanceMetres;
    public string dateRecordedIso;
    public bool isPhotoFinish;
    public float photoFinishMargin;
    public int sampleCount;
    public string customTitle;
}

[Serializable]
public sealed class SavedRaceReplayData
{
    public SavedReplayMetadata metadata;
    public List<RaceReplaySample> samples = new List<RaceReplaySample>();
}

/// <summary>
/// Manages persistence, indexing, and lifecycle (Save, Load, Delete, List)
/// of recorded race replays.
/// </summary>
public static class SavedReplayManager
{
    private const string ReplaysSubFolder = "replays";

    public static string GetReplaysDirectory(string basePath = null)
    {
        string root = string.IsNullOrEmpty(basePath) ? Application.persistentDataPath : basePath;
        string dir = Path.Combine(root, ReplaysSubFolder);
        if (!Directory.Exists(dir))
        {
            Directory.CreateDirectory(dir);
        }
        return dir;
    }

    public static string GetReplayFilePath(string replayId, string basePath = null)
    {
        string dir = GetReplaysDirectory(basePath);
        return Path.Combine(dir, $"{replayId}.json");
    }

    /// <summary>
    /// Persists a race run and returns the unique replay ID.
    /// </summary>
    public static string SaveReplay(
        string discipline,
        float finishTime,
        float reactionTime,
        float peakSpeed,
        float distance,
        IReadOnlyList<RaceReplaySample> samples,
        bool isPhotoFinish = false,
        float photoFinishMargin = 0f,
        string customTitle = null,
        string basePath = null)
    {
        if (samples == null || samples.Count == 0) return null;

        string id = $"replay_{DateTime.UtcNow:yyyyMMdd_HHmmss}_{Guid.NewGuid().ToString("N").Substring(0, 6)}";
        string title = string.IsNullOrEmpty(customTitle)
            ? $"{discipline} — {finishTime:F2}s"
            : customTitle;

        var metadata = new SavedReplayMetadata
        {
            id = id,
            discipline = discipline ?? "100m",
            finishTime = finishTime,
            reactionTime = reactionTime,
            peakSpeed = peakSpeed,
            raceDistanceMetres = distance,
            dateRecordedIso = DateTime.UtcNow.ToString("o"),
            isPhotoFinish = isPhotoFinish,
            photoFinishMargin = photoFinishMargin,
            sampleCount = samples.Count,
            customTitle = title
        };

        var replayData = new SavedRaceReplayData
        {
            metadata = metadata,
            samples = new List<RaceReplaySample>(samples)
        };

        try
        {
            string json = JsonUtility.ToJson(replayData, true);
            string filePath = GetReplayFilePath(id, basePath);
            File.WriteAllText(filePath, json);
            return id;
        }
        catch (Exception ex)
        {
            Debug.LogError($"[SavedReplayManager] Failed to save replay {id}: {ex.Message}");
            return null;
        }
    }

    /// <summary>
    /// Loads a full replay including all trajectory and input samples.
    /// </summary>
    public static SavedRaceReplayData LoadReplay(string replayId, string basePath = null)
    {
        if (string.IsNullOrEmpty(replayId)) return null;

        string filePath = GetReplayFilePath(replayId, basePath);
        if (!File.Exists(filePath)) return null;

        try
        {
            string json = File.ReadAllText(filePath);
            var data = JsonUtility.FromJson<SavedRaceReplayData>(json);
            return data;
        }
        catch (Exception ex)
        {
            Debug.LogError($"[SavedReplayManager] Failed to load replay {replayId}: {ex.Message}");
            return null;
        }
    }

    /// <summary>
    /// Deletes a saved replay file from disk.
    /// </summary>
    public static bool DeleteReplay(string replayId, string basePath = null)
    {
        if (string.IsNullOrEmpty(replayId)) return false;

        string filePath = GetReplayFilePath(replayId, basePath);
        if (!File.Exists(filePath)) return false;

        try
        {
            File.Delete(filePath);
            return true;
        }
        catch (Exception ex)
        {
            Debug.LogError($"[SavedReplayManager] Failed to delete replay {replayId}: {ex.Message}");
            return false;
        }
    }

    /// <summary>
    /// Retrieves a list of all saved replay metadata headers, sorted by newest first.
    /// </summary>
    public static List<SavedReplayMetadata> GetSavedReplays(string disciplineFilter = null, string basePath = null)
    {
        var list = new List<SavedReplayMetadata>();
        string dir = GetReplaysDirectory(basePath);
        if (!Directory.Exists(dir)) return list;

        string[] files = Directory.GetFiles(dir, "replay_*.json");
        foreach (var file in files)
        {
            try
            {
                string json = File.ReadAllText(file);
                var data = JsonUtility.FromJson<SavedRaceReplayData>(json);
                if (data != null && data.metadata != null)
                {
                    if (string.IsNullOrEmpty(disciplineFilter) ||
                        string.Equals(data.metadata.discipline, disciplineFilter, StringComparison.OrdinalIgnoreCase))
                    {
                        list.Add(data.metadata);
                    }
                }
            }
            catch (Exception ex)
            {
                Debug.LogWarning($"[SavedReplayManager] Skipping corrupt replay {file}: {ex.Message}");
            }
        }

        // Sort descending by date recorded
        list.Sort((a, b) => string.Compare(b.dateRecordedIso, a.dateRecordedIso, StringComparison.Ordinal));
        return list;
    }

    public static bool HasSavedReplays(string basePath = null)
    {
        string dir = GetReplaysDirectory(basePath);
        if (!Directory.Exists(dir)) return false;
        return Directory.GetFiles(dir, "replay_*.json").Length > 0;
    }

    public static void DeleteAllReplays(string basePath = null)
    {
        string dir = GetReplaysDirectory(basePath);
        if (!Directory.Exists(dir)) return;
        string[] files = Directory.GetFiles(dir, "replay_*.json");
        foreach (var file in files)
        {
            try { File.Delete(file); } catch { }
        }
    }
}
