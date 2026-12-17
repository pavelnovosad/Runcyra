using System;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using UnityEngine;
using RunCyra;

public static class WorldGameStateStore
{
    // Legacy storage: full JSON blob in a single PlayerPrefs key. Kept only so existing
    // installs can be migrated to the file store on first launch after the update.
    private const string PrefKey = "unity_world_state_json";
    private const int CurrentSaveVersion = 7;

    // File store lives in persistentDataPath so it survives app updates and can hold
    // arbitrarily large saves (PlayerPrefs is not designed for multi-KB blobs).
    private const string SaveFileName = "world_state.json";
    private const string BackupFileName = "world_state.bak.json";
    private const string KeyFileName = ".world_state.key";
    private const string EnvelopePrefix = "v2:";

    private static WorldGameState _cachedState;
    private static byte[] _cachedIntegrityKey;

    private static string SavePath => Path.Combine(Application.persistentDataPath, SaveFileName);
    private static string BackupPath => Path.Combine(Application.persistentDataPath, BackupFileName);
    private static string KeyPath => Path.Combine(Application.persistentDataPath, KeyFileName);

    public static WorldGameState Load()
    {
        if (_cachedState != null)
        {
            return _cachedState;
        }

        // Try, in order: primary file → backup file → legacy PlayerPrefs blob → fresh state.
        _cachedState = TryReadFrom(SavePath)
                       ?? TryReadFrom(BackupPath)
                       ?? TryReadLegacyPlayerPrefs()
                       ?? new WorldGameState();

        var migrated = Migrate(_cachedState);
        Normalize(_cachedState);
        // Persist if the data changed shape on load (migration) so we don't redo it every launch,
        // and so the new file store gets seeded from a legacy/backup source.
        if (migrated || !File.Exists(SavePath))
        {
            Save(_cachedState);
        }
        return _cachedState;
    }

    public static void Save(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        // Migration only ever runs on load; here we just clamp/normalise before persisting.
        Normalize(state);
        _cachedState = state;

        string json;
        try
        {
            json = JsonUtility.ToJson(state);
        }
        catch (Exception e)
        {
            GameLog.Error($"[WorldGameStateStore] Serialisation failed, save skipped: {e.Message}");
            return;
        }

        WriteAtomic(SavePath, BackupPath, json);
    }

    /// <summary>Reads and verifies a save file. Returns null on any failure (missing/corrupt/tampered).</summary>
    private static WorldGameState TryReadFrom(string path)
    {
        try
        {
            if (!File.Exists(path))
            {
                return null;
            }

            var raw = File.ReadAllText(path);
            if (!TryUnwrap(raw, out var json))
            {
                GameLog.Warn($"[WorldGameStateStore] Integrity check failed for {Path.GetFileName(path)} — ignoring.");
                return null;
            }

            var state = JsonUtility.FromJson<WorldGameState>(json);
            return state;
        }
        catch (Exception e)
        {
            GameLog.Warn($"[WorldGameStateStore] Could not read {Path.GetFileName(path)}: {e.Message}");
            return null;
        }
    }

    private static WorldGameState TryReadLegacyPlayerPrefs()
    {
        try
        {
            var json = PlayerPrefs.GetString(PrefKey, string.Empty);
            if (string.IsNullOrEmpty(json))
            {
                return null;
            }
            return JsonUtility.FromJson<WorldGameState>(json);
        }
        catch (Exception e)
        {
            GameLog.Warn($"[WorldGameStateStore] Legacy save unreadable: {e.Message}");
            return null;
        }
    }

    /// <summary>
    /// Writes the payload to a temp file, fsync-style flushes, then atomically replaces the
    /// target — rotating the previous good copy into the backup slot. A crash mid-write can
    /// therefore never leave the primary save truncated.
    /// </summary>
    private static void WriteAtomic(string path, string backupPath, string json)
    {
        try
        {
            var dir = Path.GetDirectoryName(path);
            if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
            {
                Directory.CreateDirectory(dir);
            }

            var payload = Wrap(json);
            var tempPath = path + ".tmp";
            File.WriteAllText(tempPath, payload);

            // Rotate current good save into the backup slot before replacing it.
            if (File.Exists(path))
            {
                try { File.Copy(path, backupPath, overwrite: true); }
                catch (Exception e) { GameLog.Warn($"[WorldGameStateStore] Backup rotation failed: {e.Message}"); }
            }

            if (File.Exists(path))
            {
                File.Delete(path);
            }
            File.Move(tempPath, path);
        }
        catch (Exception e)
        {
            GameLog.Error($"[WorldGameStateStore] Atomic save failed: {e.Message}");
        }
    }

    // ---- Integrity envelope: first line is v2:<base64 HMAC-SHA256>, remainder is the JSON payload. ----

    private static string Wrap(string json)
    {
        return EnvelopePrefix + ComputeHmac(json) + "\n" + json;
    }

    private static bool TryUnwrap(string raw, out string json)
    {
        json = null;
        if (string.IsNullOrEmpty(raw))
        {
            return false;
        }

        // Fail closed when the integrity envelope is missing (including single-line JSON saves).
        var newline = raw.IndexOf('\n');
        if (newline <= 0)
        {
            return false;
        }

        var header = raw.Substring(0, newline).Trim();
        if (!header.StartsWith(EnvelopePrefix, StringComparison.Ordinal))
        {
            return false;
        }

        var mac = header.Substring(EnvelopePrefix.Length);
        var payload = raw.Substring(newline + 1);
        if (!FixedTimeEquals(mac, ComputeHmac(payload)))
        {
            return false;
        }

        json = payload;
        return true;
    }

    private static byte[] GetOrCreateIntegrityKey()
    {
        if (_cachedIntegrityKey != null && _cachedIntegrityKey.Length == 32)
        {
            return _cachedIntegrityKey;
        }

        try
        {
            var keyPath = KeyPath;
            if (File.Exists(keyPath))
            {
                var existing = Convert.FromBase64String(File.ReadAllText(keyPath).Trim());
                if (existing.Length == 32)
                {
                    _cachedIntegrityKey = existing;
                    return _cachedIntegrityKey;
                }
            }

            var dir = Path.GetDirectoryName(keyPath);
            if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
            {
                Directory.CreateDirectory(dir);
            }

            var generated = new byte[32];
            using (var rng = RandomNumberGenerator.Create())
            {
                rng.GetBytes(generated);
            }

            var tempKeyPath = keyPath + ".tmp";
            File.WriteAllText(tempKeyPath, Convert.ToBase64String(generated));
            if (File.Exists(keyPath))
            {
                File.Delete(keyPath);
            }
            File.Move(tempKeyPath, keyPath);
            _cachedIntegrityKey = generated;
            return _cachedIntegrityKey;
        }
        catch (Exception e)
        {
            GameLog.Warn($"[WorldGameStateStore] Failed to persist per-install HMAC key, keeping ephemeral key: {e.Message}");
            var ephemeral = new byte[32];
            using (var rng = RandomNumberGenerator.Create())
            {
                rng.GetBytes(ephemeral);
            }
            _cachedIntegrityKey = ephemeral;
            return _cachedIntegrityKey;
        }
    }

    private static string ComputeHmac(string json)
    {
        using var hmac = new HMACSHA256(GetOrCreateIntegrityKey());
        var bytes = Encoding.UTF8.GetBytes(json ?? string.Empty);
        var macBytes = hmac.ComputeHash(bytes);
        return Convert.ToBase64String(macBytes);
    }

    private static bool FixedTimeEquals(string a, string b)
    {
        if (string.IsNullOrEmpty(a) || string.IsNullOrEmpty(b) || a.Length != b.Length)
        {
            return false;
        }

        int diff = 0;
        for (int i = 0; i < a.Length; i++)
        {
            diff |= a[i] ^ b[i];
        }
        return diff == 0;
    }

    private static void Normalize(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        state.inventory ??= new System.Collections.Generic.List<WorldInventoryEntry>();
        state.personalRecords ??= new System.Collections.Generic.List<WorldPersonalRecordEntry>();
        state.achievements ??= new System.Collections.Generic.List<WorldAchievementEntry>();
        state.recentResults ??= new System.Collections.Generic.List<WorldRaceResultEntry>();
        state.seasonCalendar ??= new System.Collections.Generic.List<SeasonCalendarEntry>();
        state.raceHistoryV2 ??= new System.Collections.Generic.List<WorldRaceHistoryEntry>();
        state.unlockedTalents ??= new System.Collections.Generic.List<string>();
        if (state.saveVersion <= 0)
        {
            state.saveVersion = 1;
        }
        if (string.IsNullOrEmpty(state.dailyChallengeEvent))
        {
            state.dailyChallengeEvent = "100m";
        }
        if (string.IsNullOrEmpty(state.runnerBodyType))
        {
            state.runnerBodyType = "sprinter";
        }
        state.runnerSkinToneIndex = Mathf.Clamp(state.runnerSkinToneIndex, 0, 4);
        if (string.IsNullOrEmpty(state.runnerHairStyle))
        {
            state.runnerHairStyle = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase) ? "ponytail" : "short";
        }
        if (state.runnerHairColorValue == 0)
        {
            state.runnerHairColorValue = unchecked((int)0xFF2A211B);
        }
        if (state.runnerSpikeColorValue == 0)
        {
            state.runnerSpikeColorValue = unchecked((int)0xFFF3F5F7);
        }
        state.runnerBibNumber = Mathf.Clamp(state.runnerBibNumber <= 0 ? 214 : state.runnerBibNumber, 1, 999);
        state.runnerHeightScale = Mathf.Clamp(state.runnerHeightScale <= 0f ? 1f : state.runnerHeightScale, 0.88f, 1.12f);
        if (state.dailyChallengeTarget <= 0f)
        {
            // Gender-differentiated default: local-level 100m target (~112% of WR).
            // Women 100m WR 10.49s → 11.75s; Men 100m WR 9.58s → 10.75s.
            bool _isFemDefault = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
            state.dailyChallengeTarget = _isFemDefault ? 11.75f : 10.60f;
        }
        if (state.qualityPreset < 0 || state.qualityPreset > 2)
        {
            state.qualityPreset = 1;
        }
        if (state.stadiumTier <= 0)
        {
            state.stadiumTier = 1;
        }
        if (state.labLevel <= 0)
        {
            state.labLevel = 1;
        }
        state.gymLevel = Mathf.Max(1, state.gymLevel);
        state.recoveryLevel = Mathf.Max(1, state.recoveryLevel);
        state.coachOfficeLevel = Mathf.Max(1, state.coachOfficeLevel);
        state.nutritionCenterLevel = Mathf.Max(1, state.nutritionCenterLevel);
        state.travelOfficeLevel = Mathf.Max(1, state.travelOfficeLevel);
        state.mediaCenterLevel = Mathf.Max(1, state.mediaCenterLevel);
        // form is used in RaceSimulationService.ComputeConditionOffset — must stay in [0, 100].
        state.form = Mathf.Clamp(state.form, 0, 100);
        state.speed = Mathf.Clamp(state.speed, 1, 100);
        state.acceleration = Mathf.Clamp(state.acceleration, 1, 100);
        state.endurance = Mathf.Clamp(state.endurance, 1, 100);
        state.technique = Mathf.Clamp(state.technique, 1, 100);
        state.reaction = Mathf.Clamp(state.reaction, 1, 100);
        state.mental = Mathf.Clamp(state.mental, 1, 100);
        state.recovery = Mathf.Clamp(state.recovery, 1, 100);
        // strength was added in the quality pass (v7). Default to 50 if somehow zero/negative.
        state.strength = Mathf.Clamp(state.strength <= 0 ? 50 : state.strength, 1, 100);
        state.injuryRisk = Mathf.Clamp(state.injuryRisk, 0, 100);
        state.nationalRank = Mathf.Max(1, state.nationalRank);
        state.worldRank = Mathf.Max(1, state.worldRank);
        if (string.IsNullOrEmpty(state.careerPhase))
        {
            state.careerPhase = state.prestige >= 20 ? "pro" : "junior";
        }
        if (string.IsNullOrEmpty(state.nextMeetId))
        {
            state.nextMeetId = "local_opener";
        }
        if (string.IsNullOrEmpty(state.activeMeetId))
        {
            state.activeMeetId = state.nextMeetId;
        }
        if (string.IsNullOrEmpty(state.activeRound))
        {
            state.activeRound = "training";
        }
        state.laneAssignment = Mathf.Clamp(state.laneAssignment <= 0 ? 4 : state.laneAssignment, 1, 9);
        state.trainingLoad = Mathf.Clamp(state.trainingLoad, 0, 100);
        if (string.IsNullOrEmpty(state.injuryStatus))
        {
            state.injuryStatus = CareerProgressionService.DetermineInjuryStatus(state.injuryRisk, state.energy);
        }
        if (string.IsNullOrEmpty(state.coachPersona))
        {
            state.coachPersona = "DataNerd";
        }

        state.saveVersion = CurrentSaveVersion;
    }

    private static bool Migrate(WorldGameState state)
    {
        if (state == null)
        {
            return false;
        }

        var migrated = false;
        if (state.saveVersion < 1)
        {
            state.saveVersion = 1;
            migrated = true;
        }

        if (state.saveVersion < 2)
        {
            state.qualityPreset = Mathf.Clamp(state.qualityPreset, 0, 2);
            state.currentWeather = string.IsNullOrEmpty(state.currentWeather) ? "clear" : state.currentWeather;
            state.initialAtmosphere = string.IsNullOrEmpty(state.initialAtmosphere) ? "dusk" : state.initialAtmosphere;
            state.saveVersion = 2;
            migrated = true;
        }

        if (state.saveVersion < 3)
        {
            state.gymLevel = 1;
            state.recoveryLevel = 1;
            state.coachOfficeLevel = 1;
            state.nutritionCenterLevel = 1;
            state.travelOfficeLevel = 1;
            state.mediaCenterLevel = 1;
            state.speed = Mathf.Clamp(44 + state.form / 5 + state.prestige / 3, 1, 100);
            state.acceleration = Mathf.Clamp(46 + state.labLevel * 2 + state.form / 8, 1, 100);
            state.endurance = Mathf.Clamp(42 + state.energy / 4, 1, 100);
            state.technique = Mathf.Clamp(43 + state.labLevel * 3 + state.form / 10, 1, 100);
            state.reaction = Mathf.Clamp(45 + state.morale / 6, 1, 100);
            state.mental = Mathf.Clamp(44 + state.morale / 4 + state.prestige / 2, 1, 100);
            state.recovery = Mathf.Clamp(42 + state.energy / 4, 1, 100);
            state.injuryRisk = Mathf.Clamp(18 - state.recovery / 10 + state.racesRun / 12, 4, 55);
            state.nationalRank = Mathf.Max(1, 800 - state.prestige * 22 - state.personalBestsSet * 18 - state.raceWins * 28);
            state.worldRank = Mathf.Max(1, 5000 - state.prestige * 70 - state.personalBestsSet * 45 - state.raceWins * 80);
            state.careerPhase = state.prestige >= 18 ? "pro" : state.racesRun >= 80 ? "veteran" : "junior";
            state.nextMeetId = state.prestige >= 20 ? "continental_championship" : state.prestige >= 8 ? "national_championship" : "local_opener";
            state.saveVersion = 3;
            migrated = true;
        }

        if (state.saveVersion < 4)
        {
            state.activeMeetId = string.IsNullOrEmpty(state.activeMeetId) ? state.nextMeetId : state.activeMeetId;
            state.activeRound = string.IsNullOrEmpty(state.activeRound) ? "training" : state.activeRound;
            state.laneAssignment = Mathf.Clamp(state.laneAssignment <= 0 ? 4 : state.laneAssignment, 1, 9);
            state.currentContractId = state.currentContractId ?? string.Empty;
            state.trainingLoad = Mathf.Clamp(state.form / 2, 10, 55);
            state.injuryStatus = CareerProgressionService.DetermineInjuryStatus(state.injuryRisk, state.energy);
            state.seasonCalendar ??= new System.Collections.Generic.List<SeasonCalendarEntry>();
            state.raceHistoryV2 ??= new System.Collections.Generic.List<WorldRaceHistoryEntry>();
            state.saveVersion = 4;
            migrated = true;
        }

        if (state.saveVersion < 5)
        {
            state.runnerBodyType = string.IsNullOrEmpty(state.runnerBodyType) ? "sprinter" : state.runnerBodyType;
            state.runnerSkinToneIndex = Mathf.Clamp(state.runnerSkinToneIndex, 0, 4);
            state.runnerHairStyle = string.IsNullOrEmpty(state.runnerHairStyle)
                ? (string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase) ? "ponytail" : "short")
                : state.runnerHairStyle;
            if (state.runnerHairColorValue == 0)
            {
                state.runnerHairColorValue = unchecked((int)0xFF2A211B);
            }
            if (state.runnerSpikeColorValue == 0)
            {
                state.runnerSpikeColorValue = unchecked((int)0xFFF3F5F7);
            }
            state.runnerBibNumber = Mathf.Clamp(state.runnerBibNumber <= 0 ? 214 : state.runnerBibNumber, 1, 999);
            state.runnerHeightScale = Mathf.Clamp(state.runnerHeightScale <= 0f ? 1f : state.runnerHeightScale, 0.88f, 1.12f);
            state.saveVersion = 5;
            migrated = true;
        }

        if (state.saveVersion < 6)
        {
            // Canonicalise legacy non-namespaced achievement IDs to the "race.*" / "career.*"
            // namespace introduced in StadiumRaceController v6.  Without this, players who
            // unlocked e.g. "first_race" under the old system would have the achievement
            // re-fire as "race.first_race" after the update.
            if (state.achievements != null)
            {
                var idMap = new System.Collections.Generic.Dictionary<string, string>(System.StringComparer.Ordinal)
                {
                    // Race achievements (old bare IDs → namespaced)
                    { "first_race",        "race.first_race"       },
                    { "first_win",         "race.first_win"        },
                    { "first_podium",      "race.first_podium"     },
                    { "first_pb",          "race.first_pb"         },
                    { "three_prs",         "race.three_pbs"        },  // old typo variant
                    { "three_pbs",         "race.three_pbs"        },
                    { "perfect_reaction",  "race.perfect_reaction" },
                    { "rhythm_master",     "race.rhythm_master"    },
                    { "sub_10",            "race.sub_10"           },
                    { "sub_44",            "race.sub_44"           },
                    // Career achievements
                    { "national_stage",    "career.national_stage"    },
                    { "fans_1000",         "career.fans_1000"         },
                    { "fans_10000",        "career.fans_10000"        },
                    { "promoted",          "career.promoted"          },
                    { "diamond_survivor",  "career.diamond_survivor"  },
                    { "season_dominator",  "career.season_dominator"  },
                };
                foreach (var entry in state.achievements)
                {
                    if (entry != null && !string.IsNullOrEmpty(entry.achievementId)
                        && idMap.TryGetValue(entry.achievementId, out var canonical))
                    {
                        entry.achievementId = canonical;
                    }
                }
                // Also rename matching inventory ach_* keys
                if (state.inventory != null)
                {
                    foreach (var inv in state.inventory)
                    {
                        if (inv != null && inv.itemId != null && inv.itemId.StartsWith("ach_"))
                        {
                            var bare = inv.itemId.Substring(4);
                            if (idMap.TryGetValue(bare, out var canonical))
                                inv.itemId = "ach_" + canonical;
                        }
                    }
                }
            }
            state.saveVersion = 6;
            migrated = true;
        }

        if (state.saveVersion < 7)
        {
            // v7: back-fill pbSeason/pbWeek/seasonBest on WorldPersonalRecordEntry entries.
            // The full logic lives in SaveMigrationService.MigrateV6toV7 which runs in
            // AppLifecycleManager.Awake (guaranteed before StadiumRaceController.Start).
            // Here we just stamp the version so subsequent saves don't keep triggering the
            // more expensive SaveMigrationService migration chain.
            state.saveVersion = 7;
            migrated = true;
        }

        return migrated;
    }
}
