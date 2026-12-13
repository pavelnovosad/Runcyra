using System.IO;
using System.Reflection;
using UnityEngine;

/// <summary>
/// Test-only helpers for <see cref="WorldGameStateStore"/>. Centralises the (reflection-based)
/// reset so every test fixture isolates itself the same way after the store moved from a single
/// PlayerPrefs key to an integrity-checked file store in persistentDataPath.
/// </summary>
public static class SaveStoreTestUtil
{
    /// <summary>The store's current schema version, read via reflection so tests never go stale.</summary>
    public static int CurrentSaveVersion =>
        (int)typeof(WorldGameStateStore)
            .GetField("CurrentSaveVersion", BindingFlags.NonPublic | BindingFlags.Static)
            .GetValue(null);

    public static string SavePath =>
        Path.Combine(Application.persistentDataPath, "world_state.json");

    public static string BackupPath =>
        Path.Combine(Application.persistentDataPath, "world_state.bak.json");

    /// <summary>Deletes every persisted save artefact and clears the in-memory cache.</summary>
    public static void ResetStore()
    {
        SafeDelete(SavePath);
        SafeDelete(BackupPath);
        SafeDelete(SavePath + ".tmp");

        typeof(WorldGameStateStore)
            .GetField("_cachedState", BindingFlags.NonPublic | BindingFlags.Static)?
            .SetValue(null, null);
    }

    /// <summary>Overwrites the primary save file with raw bytes — used to simulate corruption.</summary>
    public static void WriteRawSave(string contents)
    {
        File.WriteAllText(SavePath, contents);
    }

    /// <summary>Clears only the in-memory cache, leaving files on disk (to test reload from file).</summary>
    public static void ClearCache()
    {
        typeof(WorldGameStateStore)
            .GetField("_cachedState", BindingFlags.NonPublic | BindingFlags.Static)?
            .SetValue(null, null);
    }

    private static void SafeDelete(string path)
    {
        try
        {
            if (File.Exists(path)) File.Delete(path);
        }
        catch
        {
            // Best-effort cleanup in tests.
        }
    }
}
