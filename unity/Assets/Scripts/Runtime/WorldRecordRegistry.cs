using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// World record tracking per event and gender.
///
/// Maintains current world records and detects when the player breaks one.
/// Persists records in WorldGameState.inventory using keys:
///   "wr_{event}_{gender}" → time in milliseconds (quantity field)
///
/// Current real-world records seeded as defaults (WA-verified as of Jan 2025):
///   Men:    100m 9.58, 200m 19.19, 400m 43.03, 800m 100.91, 1500m 206.00, 110h 12.80, 400h 46.70
///   Women:  100m 10.49, 200m 21.34, 400m 47.60, 800m 113.28, 1500m 230.07, 100h 12.12, 400h 50.65
///
/// Player breaking a WR is checked in StadiumRaceController.ApplyRaceProgression.
/// Records are stored in milliseconds (int) in inventory to avoid float fields.
/// </summary>
public static class WorldRecordRegistry
{
    // ── Real-world WR baseline (seconds, WA verified Jan 2025) ──────────────────
    private static readonly Dictionary<string, float> WRBaseline = new()
    {
        // Men — track events in seconds, field events in metres
        ["wr_60m_male"]    = 6.34f,
        ["wr_100m_male"]   = 9.58f,
        ["wr_200m_male"]   = 19.19f,
        ["wr_300m_male"]   = 30.81f,   // Wayde van Niekerk, Ostrava 2017
        ["wr_400m_male"]   = 43.03f,
        ["wr_800m_male"]   = 100.91f,
        ["wr_1500m_male"]  = 206.00f,
        ["wr_110h_male"]   = 12.80f,
        ["wr_300h_male"]   = 34.48f,   // 300m hurdles (non-WA standard; best known men's mark)
        ["wr_400h_male"]   = 45.94f,   // Karsten Warholm, Tokyo 2021
        ["wr_lj_male"]     = 8.95f,   // long jump in metres
        ["wr_tj_male"]     = 18.29f,  // Jonathan Edwards, 1995 — triple jump in metres
        ["wr_hj_male"]     = 2.45f,   // Javier Sotomayor, Salamanca 1993 — high jump in metres
        ["wr_pv_male"]     = 6.26f,   // Armand Duplantis, Chorzow 2024 — pole vault in metres
        ["wr_jt_male"]     = 98.48f,  // Jan Železný, Jena 1996 — javelin throw in metres
        ["wr_sp_male"]     = 23.56f,  // Ryan Crouser, Los Angeles 2023 — shot put in metres
        ["wr_dt_male"]     = 74.35f,  // Mykolas Alekna, Ramona 2024 — discus throw in metres
        ["wr_ht_male"]     = 86.74f,  // Yuriy Sedykh, Stuttgart 1986 — hammer throw in metres
        ["wr_3000sc_male"] = 472.11f, // Lamecha Girma, Paris 2023 (7:52.11)
        ["wr_4x100_male"]  = 36.84f,  // Jamaica, London 2012
        ["wr_4x400_male"]  = 174.29f, // USA (Valmon, Watts, Reynolds, Johnson), Stuttgart 1993 (2:54.29)
        ["wr_4x400x_male"] = 187.41f, // USA (Norwood, Little, Deadmon, Brown), Paris 2024 (3:07.41)
        ["wr_20kw_male"]   = 4596.0f, // Yusuke Suzuki, Nomi 2015 (1:16:36)
        ["wr_halfmarathon_male"] = 3450.0f, // Yomif Kejelcha, Valencia 2024 (57:30)
        ["wr_marathon_male"]     = 7235.0f, // Kelvin Kiptum, Chicago 2023 (2:00:35)

        // Women — track events in seconds, field events in metres
        ["wr_60m_female"]  = 6.92f,
        ["wr_100m_female"] = 10.49f,
        ["wr_200m_female"] = 21.34f,
        ["wr_300m_female"] = 35.30f,   // approximate women's 300m WR
        ["wr_400m_female"] = 47.60f,
        ["wr_800m_female"] = 113.28f,
        ["wr_1500m_female"]= 230.07f,
        ["wr_3000sc_female"]= 524.32f, // Beatrice Chepkoech, Monaco 2018 (8:44.32)
        ["wr_100h_female"] = 12.12f,
        ["wr_300h_female"] = 38.16f,   // women's 300m hurdles best known mark
        ["wr_400h_female"] = 50.65f,   // Sydney McLaughlin-Levrone (2023)
        ["wr_lj_female"]   = 7.52f,
        ["wr_tj_female"]   = 15.67f,  // Yulimar Rojas, 2021 — triple jump in metres
        ["wr_hj_female"]   = 2.10f,   // Yaroslava Mahuchikh, Paris 2024 — high jump in metres
        ["wr_pv_female"]   = 5.06f,   // Yelena Isinbayeva, Zurich 2009 — pole vault in metres
        ["wr_jt_female"]   = 72.28f,  // Barbora Špotáková, Stuttgart 2008 — javelin throw in metres
        ["wr_sp_female"]   = 22.63f,  // Natalya Lisovskaya, Moscow 1987 — shot put in metres
        ["wr_dt_female"]   = 76.80f,  // Gabriele Reinsch, Neubrandenburg 1988 — discus throw in metres
        ["wr_ht_female"]   = 82.98f,  // Anita Włodarczyk, Warsaw 2016 — hammer throw in metres
        ["wr_4x100_female"]= 40.82f,  // USA, London 2012
        ["wr_4x400_female"]= 195.17f, // Soviet Union, Seoul 1988 (3:15.17)
        ["wr_4x400x_female"]= 187.41f, // USA (Norwood, Little, Deadmon, Brown), Paris 2024 (3:07.41)
        ["wr_20kw_female"] = 5029.0f, // Jiayu Yang, Huangshan 2021 (1:23:49)
        ["wr_halfmarathon_female"] = 3772.0f, // Letesenbet Gidey, Valencia 2021 (1:02:52)
        ["wr_marathon_female"]     = 7796.0f, // Ruth Chepngetich, Chicago 2024 (2:09:56)
    };

    public struct WRCheckResult
    {
        public bool   isWorldRecord;
        public bool   isNewRecord;      // broke the existing stored record (may already be sub-WR)
        public float  previousRecord;   // seconds (0 if first entry)
        public float  newRecord;
        public float  improvement;
        public string eventKey;
    }

    // ── Check and update world record ────────────────────────────────────────────
    /// <summary>
    /// Check if finishTime is a new world record for this event/gender.
    /// Updates the stored record in state.inventory if so.
    /// For track events: lower is better. For field events (lj): higher is better.
    /// </summary>
    public static WRCheckResult CheckAndUpdate(
        WorldGameState state,
        string eventName,
        float finishTime,
        bool isFemale)
    {
        string genderKey = isFemale ? "female" : "male";
        string eventKey  = NormaliseEventKey(eventName, isFemale);
        string invKey    = $"wr_{eventKey}";

        bool isField  = IsFieldEvent(eventName);

        // Get current stored record (in milliseconds for time events, centimetres for field)
        int storedMs  = GetInventoryQuantity(state, invKey);
        float baseline = WRBaseline.TryGetValue($"wr_{eventKey}", out float b) ? b : 9999f;

        float storedRecord;
        if (storedMs <= 0)
            storedRecord = baseline;
        else
            storedRecord = isField ? storedMs / 100f : storedMs / 1000f;

        bool isBetter = isField ? finishTime > storedRecord : finishTime < storedRecord;
        bool isWR     = isField ? finishTime > baseline : finishTime <= baseline;

        var result = new WRCheckResult
        {
            eventKey       = invKey,
            previousRecord = storedRecord,
            newRecord      = finishTime,
            improvement    = isField
                ? finishTime - storedRecord
                : storedRecord - finishTime,
            isNewRecord    = isBetter,
            isWorldRecord  = isWR && isBetter,
        };

        if (isBetter)
        {
            int newMs = isField ? Mathf.RoundToInt(finishTime * 100) : Mathf.RoundToInt(finishTime * 1000);
            SetInventoryQuantity(state, invKey, newMs);

            if (result.isWorldRecord)
            {
                string unit = isField ? "m" : "s";
                GameLog.Log($"[WorldRecordRegistry] NEW WR! {eventName} ({genderKey}): {finishTime:F2}{unit} " +
                          $"(prev {storedRecord:F2}{unit})");
            }
        }

        return result;
    }

    // ── Query ─────────────────────────────────────────────────────────────────────
    /// <summary>
    /// Get the current world record for an event (from state if set, else baseline).
    /// </summary>
    public static float GetCurrentWR(WorldGameState state, string eventName, bool isFemale)
    {
        string eventKey = NormaliseEventKey(eventName, isFemale);
        string invKey   = $"wr_{eventKey}";

        int  storedMs = GetInventoryQuantity(state, invKey);
        bool isField  = IsFieldEvent(eventName);
        if (storedMs > 0)
            return isField ? storedMs / 100f : storedMs / 1000f;

        return WRBaseline.TryGetValue($"wr_{eventKey}", out float b) ? b : 9999f;
    }

    /// <summary>
    /// Get the real-world WR baseline regardless of player state.
    /// </summary>
    public static float GetBaselineWR(string eventName, bool isFemale)
    {
        string eventKey = NormaliseEventKey(eventName, isFemale);
        return WRBaseline.TryGetValue($"wr_{eventKey}", out float b) ? b : 9999f;
    }

    /// <summary>
    /// Returns a human-readable formatted time/distance for the WR.
    /// </summary>
    public static string FormatRecord(string eventName, float value)
    {
        if (IsFieldEvent(eventName))
            return $"{value:F2}m";
        if (value >= 3600f)
        {
            int hours = (int)(value / 3600);
            int mins = (int)((value % 3600) / 60);
            float secs = value % 60;
            return $"{hours}:{mins:00}:{secs:00.00}";
        }
        if (value >= 60f)
        {
            int mins = (int)(value / 60);
            float secs = value % 60;
            return $"{mins}:{secs:00.00}";
        }
        return $"{value:F2}s";
    }

    // ── Catalogue of all stored records for UI ─────────────────────────────────
    public struct RecordEntry
    {
        public string eventName;
        public string gender;
        public float  record;
        public bool   isPlayerHeld;    // true if the stored value beats the real baseline
    }

    public static List<RecordEntry> GetAllRecords(WorldGameState state, bool isFemale)
    {
        var events  = new[] { "60m", "100m", "200m", "300m", "400m", "800m", "1500m", "3000sc", isFemale ? "100h" : "110h", "300h", "400h", "lj", "tj", "hj", "pv", "jt", "sp", "dt", "ht", "4x100", "4x400", "4x400x", "20kw", "halfmarathon", "marathon" };
        var entries = new List<RecordEntry>();

        foreach (var ev in events)
        {
            float  baseline    = GetBaselineWR(ev, isFemale);
            float  current     = GetCurrentWR(state, ev, isFemale);
            bool   isFieldEv   = IsFieldEvent(ev);
            bool   playerBroke = isFieldEv ? current > baseline + 0.001f : current < baseline - 0.001f;

            entries.Add(new RecordEntry
            {
                eventName    = ev,
                gender       = isFemale ? "female" : "male",
                record       = current,
                isPlayerHeld = playerBroke,
            });
        }

        return entries;
    }

    // ── Helpers ───────────────────────────────────────────────────────────────────

    /// <summary>
    /// Returns true for field events (LJ, TJ, HJ, PV, JT, SP, DT, HT) where
    /// higher value is better and the unit is metres (stored as centimetres).
    /// Handles both canonical full names and abbreviated keys.
    /// </summary>
    public static bool IsFieldEvent(string eventName)
    {
        var ev = eventName?.ToLowerInvariant().Trim() ?? string.Empty;
        return ev == "lj" || ev == "long jump" || ev == "tj" || ev == "triple jump" ||
               ev == "hj" || ev == "high jump" || ev == "pv" || ev == "pole vault" ||
               ev == "jt" || ev == "javelin" || ev == "javelin throw" ||
               ev == "sp" || ev == "shot put" ||
               ev == "dt" || ev == "discus" || ev == "discus throw" ||
               ev == "ht" || ev == "hammer" || ev == "hammer throw";
    }

    private static string NormaliseEventKey(string eventName, bool isFemale)
    {
        string ev = (eventName ?? string.Empty).ToLowerInvariant().Trim();
        // Map full discipline names (DisciplineProfile.Name) to abbreviated WR keys
        ev = ev switch
        {
            "3000m steeplechase" => "3000sc",
            "steeplechase"  => "3000sc",
            "3000sc"        => "3000sc",
            "sc"            => "3000sc",
            "110m hurdles"  => "110h",
            "100m hurdles"  => "100h",
            "300m hurdles"  => "300h",
            "400m hurdles"  => "400h",
            "long jump"     => "lj",
            "triple jump"   => "tj",
            "high jump"     => "hj",
            "pole vault"    => "pv",
            "javelin"       => "jt",
            "javelin throw" => "jt",
            "shot put"      => "sp",
            "discus"        => "dt",
            "discus throw"  => "dt",
            "hammer"        => "ht",
            "hammer throw"  => "ht",
            "4x100m relay"  => "4x100",
            "4x100 relay"   => "4x100",
            "4x100"         => "4x100",
            "4x400m relay"  => "4x400",
            "4x400 relay"   => "4x400",
            "4x400"         => "4x400",
            "mixed 4x400m relay" => "4x400x",
            "mixed 4x400m"  => "4x400x",
            "4x400m mixed"  => "4x400x",
            "4x400x"        => "4x400x",
            "20km race walk"=> "20kw",
            "20km walk"     => "20kw",
            "20kw"          => "20kw",
            "half marathon" => "halfmarathon",
            "half-marathon" => "halfmarathon",
            "halfmarathon"  => "halfmarathon",
            "21k"           => "halfmarathon",
            "marathon"      => "marathon",
            "42k"           => "marathon",
            _               => ev,
        };
        // Map hurdles abbreviation: always store with gender-appropriate prefix
        if (ev == "110h" || ev == "100h")
            ev = isFemale ? "100h" : "110h";
        return $"{ev}_{(isFemale ? "female" : "male")}";
    }

    private static int GetInventoryQuantity(WorldGameState state, string key)
    {
        foreach (var e in state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    private static void SetInventoryQuantity(WorldGameState state, string key, int quantity)
    {
        foreach (var e in state.inventory)
        {
            if (e.itemId == key) { e.quantity = quantity; return; }
        }
        state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = quantity });
    }
}
