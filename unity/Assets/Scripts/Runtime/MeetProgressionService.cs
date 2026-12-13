using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// Multi-round meet management — heat → semi-final → final.
///
/// Manages:
///   1. Drawing athletes into heats (seeded by PB, lane draw)
///   2. Qualifying from heat to semi (top N + time qualifiers)
///   3. Qualifying from semi to final (top N)
///   4. Lane assignment for each round
///   5. Determining if player qualifies or is eliminated
///   6. Building the "start list" passed to StadiumRaceController
///
/// Qualification rules (mirrors World Athletics regulations):
///   Heats    → top 3 per heat + next N fastest times advance
///   Semis    → top 2 per semi + next 2 fastest times advance to final
///   Finals   → all 8 compete
///
/// State stored in inventory:
///   meet_{meetId}_round         — current round ("heat"/"semi"/"final"/"done")
///   meet_{meetId}_heat          — which heat number (1-based)
///   meet_{meetId}_qualified     — 1 if player has qualified into current round
///   meet_{meetId}_eliminated    — 1 if player was eliminated
/// </summary>
public static class MeetProgressionService
{
    public enum RoundType { Heat, Semi, Final, Done }

    public struct MeetState
    {
        public string meetId;
        public RoundType currentRound;
        public int       heatNumber;
        public bool      playerQualified;
        public bool      playerEliminated;
        public int       playerLane;
    }

    public struct StartListEntry
    {
        public string name;
        public float  seedTime;   // seconds (personal best)
        public int    lane;
        public bool   isPlayer;
    }

    // ── Qualification thresholds ──────────────────────────────────────────────
    // How many athletes advance per heat/semi
    private const int HeatAutoAdvance  = 3;   // top 3 per heat auto-qualify
    private const int HeatTimeQualify  = 3;   // next 3 fastest times overall
    private const int SemiAutoAdvance  = 2;   // top 2 per semi auto-qualify
    private const int SemiTimeQualify  = 2;   // next 2 fastest overall
    private const int FinalFieldSize   = 8;

    // ── Initialise a meet ─────────────────────────────────────────────────────
    public static MeetState StartMeet(WorldGameState state, string meetId,
        string calendarRound, System.Random rng = null)
    {
        rng ??= new System.Random();

        // Determine starting round from calendar entry
        RoundType startRound = ParseRound(calendarRound);

        // If no saved state, initialise
        int savedRound = GetInt(state, $"meet_{meetId}_round");
        if (savedRound == 0)
        {
            SetInt(state, $"meet_{meetId}_round",      (int)startRound + 1); // 1-indexed
            SetInt(state, $"meet_{meetId}_heat",       1);
            SetInt(state, $"meet_{meetId}_qualified",  1);  // starts as qualified
            SetInt(state, $"meet_{meetId}_eliminated", 0);
        }

        var ms = BuildMeetState(state, meetId);

        // Find calendar entry for this meet to get event + round info
        string eventName = state.focusEvent ?? "100m";
        string calendarRoundStr = calendarRound ?? "final";
        if (state.seasonCalendar != null)
        {
            foreach (var entry in state.seasonCalendar)
            {
                if (entry.meetId == meetId) { eventName = entry.eventName; break; }
            }
        }

        SendMeetLobbyToFlutter(state, ms, meetId, eventName);
        return ms;
    }

    /// <summary>
    /// Sends meet_lobby message to Flutter so the pre-race lobby screen can be displayed.
    /// </summary>
    public static void SendMeetLobbyToFlutter(WorldGameState state, MeetState ms,
        string meetId, string eventName, System.Random rng = null)
    {
        rng ??= new System.Random();

        string meetName = meetId.Replace('_', ' ');
        // Title-case
        var words = meetName.Split(' ');
        for (int i = 0; i < words.Length; i++)
            if (words[i].Length > 0)
                words[i] = char.ToUpper(words[i][0]) + words[i].Substring(1);
        meetName = string.Join(" ", words);

        string tier = SeasonProgressionService.GetCurrentTier(state);
        // A venue's conditions are fixed for the meet/week.  The exact same briefing is
        // shown before every round, and the state values feed the race scene afterwards.
        var venueBriefing = VenueRaceBriefingService.Build(
            meetId, tier, eventName, state.season, state.seasonWeek);
        state.currentWeather = venueBriefing.conditions.weather;
        state.currentWind = venueBriefing.conditions.windMps;

        // ── Build start list ─────────────────────────────────────────────────────
        // Get all tracked rivals (up to 5)
        var rivals  = RivalAthleteService.GetRivals(state);
        var rivalNames = new System.Collections.Generic.HashSet<string>();
        var opponents  = new List<(string name, float seedTime)>();

        foreach (var r in rivals)
        {
            opponents.Add((r.displayName, r.personalBest));
            rivalNames.Add(r.displayName);
        }

        // Fill remaining slots with generic field athletes so we always have 8 in the race
        // Filler PB range: player PB ± tier-based spread
        float playerPB = GetPlayerPB(state);
        string[] fillerNames = {
            "A. Morrison", "D. Okafor", "J. Petrov", "R. Nakamura",
            "S. Abebe",    "M. Traore", "C. Herrera", "L. Fischer",
        };
        // Tier-based PB spread around the player's personal best.
        // Higher tiers bring faster competitors: some faster, some slower.
        float spreadFraction = tier switch
        {
            "local"         => 0.04f,   // ±4%  — easy local competition
            "regional"      => 0.03f,   // ±3%
            "national"      => 0.02f,   // ±2%  — tighter field
            "continental"   => 0.015f,  // ±1.5%
            "world"         => 0.01f,   // ±1%  — elite: 3 faster, 4 slower
            "diamond"       => 0.008f,  // ±0.8% — everyone is near-equal
            _               => 0.035f,
        };
        // Place first 3 opponents slightly better (challenging), rest slightly worse.
        // Track: better = smaller time → negative offset. Field: better = larger distance → positive offset.
        string focEvN = (state.focusEvent ?? "100m").ToUpperInvariant();
        bool isFieldEv = focEvN == "LJ" || focEvN == "LONG JUMP" || focEvN == "TJ" || focEvN == "TRIPLE JUMP";
        int fillerIdx = 0;
        while (opponents.Count < 7 && fillerIdx < fillerNames.Length)
        {
            float offset;
            if (fillerIdx < 3)
                // First 3: slightly better than player (challenging rivals)
                // Track: offset < 0 = faster; Field: offset > 0 = longer
                offset = isFieldEv
                    ? (float)(rng.NextDouble() * spreadFraction)             // field: +offset = further
                    : -(float)(rng.NextDouble() * spreadFraction);           // track: -offset = faster
            else
                // Rest: slightly worse than player
                offset = isFieldEv
                    ? -(float)(rng.NextDouble() * spreadFraction + 0.002f)   // field: -offset = shorter
                    : (float)(rng.NextDouble() * spreadFraction + 0.002f);   // track: +offset = slower
            float fillerPB = playerPB * (1.00f + offset);
            opponents.Add((fillerNames[fillerIdx], fillerPB));
            fillerIdx++;
        }

        var startListEntries = BuildStartList(state, meetId, opponents, rng);

        // Serialise into the dict format Flutter expects:
        // {lane:int, name:string, pbMs:int, isPlayer:bool, isRival:bool}
        // For field events (LJ/TJ), pbMs stores millimetres (e.g. 8050 = 8.050m), NOT milliseconds.
        // Flutter must check the outer isFieldEvent flag to format pbMs correctly.
        var startListSerialized = new List<object>();
        foreach (var entry in startListEntries)
        {
            startListSerialized.Add(new System.Collections.Generic.Dictionary<string, object>
            {
                ["lane"]     = entry.lane,
                ["name"]     = entry.isPlayer ? (state.athleteName ?? "You") : entry.name,
                // Track: seedTime is seconds → pbMs is milliseconds. Field: seedTime is metres → pbMs is millimetres.
                ["pbMs"]     = Mathf.RoundToInt(entry.seedTime * 1000f),
                ["isPlayer"] = entry.isPlayer,
                ["isRival"]  = !entry.isPlayer && rivalNames.Contains(entry.name),
            });
        }

        var dict = new System.Collections.Generic.Dictionary<string, object>
        {
            ["type"]          = "meet_lobby",
            ["meetId"]        = meetId,
            ["meetName"]      = meetName,
            ["round"]         = RoundDisplayName(ms.currentRound).ToLowerInvariant(),
            ["heat"]          = ms.heatNumber,
            ["seasonWeek"]    = state.seasonWeek,
            ["eventName"]     = eventName,
            // isFieldEvent: true for Long Jump / Triple Jump — pbMs values are millimetres, not milliseconds.
            ["isFieldEvent"]  = isFieldEv,
            ["lane"]          = ms.playerLane > 0 ? ms.playerLane : state.laneAssignment,
            ["currentTier"]   = tier,
            ["stadiumName"]   = $"{tier.Substring(0, 1).ToUpper()}{tier.Substring(1)} Stadium",
            ["weather"]       = venueBriefing.conditions.weather,
            ["windSpeed"]     = venueBriefing.conditions.windMps,
            ["temperatureC"]  = venueBriefing.conditions.temperatureC,
            ["altitudeMetres"] = venueBriefing.conditions.altitudeMetres,
            ["windLegal"]     = venueBriefing.windLegal,
            ["conditionMultiplier"] = venueBriefing.sprintTimeMultiplier,
            ["conditionsHeadline"] = venueBriefing.headline,
            ["tacticalCue"]   = venueBriefing.tacticalCue,
            ["visualPreset"]  = venueBriefing.visualPreset,
            ["venueSeed"]     = venueBriefing.seed,
            ["energy"]        = state.energy,
            ["morale"]        = state.morale,
            ["trainingLoad"]  = state.trainingLoad,
            ["injuryStatus"]  = state.injuryStatus ?? "healthy",
            ["startList"]     = startListSerialized,
        };

        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "meet_lobby", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        GameLog.Log($"[MeetProgression] meet_lobby sent → {meetId} round={ms.currentRound} lane={ms.playerLane} athletes={startListEntries.Count}");
    }

    /// <summary>
    /// Record a round result. Returns the updated MeetState — check playerEliminated / currentRound.
    /// </summary>
    public static MeetState RecordRoundResult(WorldGameState state, string meetId,
        int playerPlace, float playerTime, int heatSize, System.Random rng = null)
    {
        rng ??= new System.Random();
        var ms = BuildMeetState(state, meetId);
        if (ms.playerEliminated || ms.currentRound == RoundType.Done) return ms;

        bool advances = DoesPlayerAdvance(ms.currentRound, playerPlace, heatSize, playerTime);

        if (!advances)
        {
            RoundType eliminatedIn = ms.currentRound;   // capture before mutation
            SetInt(state, $"meet_{meetId}_eliminated", 1);
            ms.playerEliminated = true;
            SetInt(state, $"meet_{meetId}_round", (int)RoundType.Done + 1);
            ms.currentRound = RoundType.Done;
            GameLog.Log($"[MeetProgression] Player eliminated from {meetId} in {eliminatedIn}");
        }
        else
        {
            RoundType prev = ms.currentRound;           // capture before mutation
            RoundType next = prev switch
            {
                RoundType.Heat => RoundType.Semi,
                RoundType.Semi => RoundType.Final,
                _              => RoundType.Done,
            };
            SetInt(state, $"meet_{meetId}_round", (int)next + 1);
            ms.currentRound = next;

            // Assign new lane for next round (center-biased for better finishers)
            int newLane = AssignLane(playerPlace, next, rng);
            SetInt(state, $"meet_{meetId}_lane", newLane);
            ms.playerLane = newLane;

            GameLog.Log($"[MeetProgression] Player advances from {prev} → {next}, lane {newLane}");
        }

        return ms;
    }

    /// <summary>
    /// Generate a start list for the current round.
    /// Returns 8 entries with lane assignments. Player is always included if qualified.
    /// </summary>
    public static List<StartListEntry> BuildStartList(WorldGameState state, string meetId,
        List<(string name, float seedTime)> opponents, System.Random rng = null)
    {
        rng ??= new System.Random();
        var ms   = BuildMeetState(state, meetId);
        int size = ms.currentRound == RoundType.Heat ? 8 : FinalFieldSize;

        // Sort opponents by seed: track ascending (fastest first), field descending (furthest first).
        string focEvField = (state.focusEvent ?? "100m").ToUpperInvariant();
        bool isFieldSort = focEvField == "LJ" || focEvField == "LONG JUMP" || focEvField == "TJ" || focEvField == "TRIPLE JUMP";
        if (isFieldSort)
            opponents.Sort((a, b) => b.seedTime.CompareTo(a.seedTime));  // highest distance first
        else
            opponents.Sort((a, b) => a.seedTime.CompareTo(b.seedTime));  // lowest time first

        var entries = new List<StartListEntry>();
        float playerPB = GetPlayerPB(state);
        entries.Add(new StartListEntry
        {
            name     = state.athleteName,
            seedTime = playerPB,
            lane     = ms.playerLane > 0 ? ms.playerLane : 4,
            isPlayer = true,
        });

        // Fill remaining lanes with opponents (take top N by seed time)
        var usedLanes = new HashSet<int> { entries[0].lane };
        int opIdx = 0;
        while (entries.Count < size && opIdx < opponents.Count)
        {
            var opp  = opponents[opIdx++];
            int lane = DrawUnusedLane(usedLanes, size, rng);
            usedLanes.Add(lane);
            entries.Add(new StartListEntry { name = opp.name, seedTime = opp.seedTime, lane = lane });
        }

        entries.Sort((a, b) => a.lane.CompareTo(b.lane));
        return entries;
    }

    // ── Qualification logic ───────────────────────────────────────────────────
    private static bool DoesPlayerAdvance(RoundType round, int place, int heatSize, float time)
    {
        return round switch
        {
            RoundType.Heat => place <= HeatAutoAdvance,        // top 3 auto-advance; time qualifiers handled server-side
            RoundType.Semi => place <= SemiAutoAdvance,        // top 2 auto-advance
            RoundType.Final => true,                           // finals — always "completes"
            _ => false,
        };
    }

    // ── Lane assignment ───────────────────────────────────────────────────────
    private static int AssignLane(int place, RoundType round, System.Random rng)
    {
        if (round == RoundType.Final)
        {
            // Snake seeding: 1st→4, 2nd→5, 3rd→3, 4th→6, 5th→2, 6th→7, 7th→1, 8th→8
            int[] snake = { 4, 5, 3, 6, 2, 7, 1, 8 };
            int idx = Mathf.Clamp(place - 1, 0, snake.Length - 1);
            return snake[idx];
        }
        return rng.Next(2, 7); // lanes 2-6 for earlier rounds
    }

    private static int DrawUnusedLane(HashSet<int> used, int maxLane, System.Random rng)
    {
        for (int attempt = 0; attempt < 20; attempt++)
        {
            int lane = rng.Next(1, maxLane + 1);
            if (!used.Contains(lane)) return lane;
        }
        for (int l = 1; l <= maxLane; l++)
            if (!used.Contains(l)) return l;
        return 1;
    }

    // ── Query helpers ─────────────────────────────────────────────────────────
    public static bool IsMeetComplete(WorldGameState state, string meetId)
    {
        var ms = BuildMeetState(state, meetId);
        return ms.currentRound == RoundType.Done || ms.playerEliminated;
    }

    public static void MarkMeetDone(WorldGameState state, string meetId)
    {
        SetInt(state, $"meet_{meetId}_round", (int)RoundType.Done + 1);

        // Mark in season calendar
        foreach (var entry in state.seasonCalendar)
        {
            if (entry.meetId == meetId)
                entry.completed = true;
        }
        state.meetsCompletedThisSeason++;

        // Find next meet
        foreach (var entry in state.seasonCalendar)
        {
            if (!entry.completed)
            {
                state.nextMeetId = entry.meetId;
                break;
            }
        }
    }

    /// <summary>
    /// Returns true if all meets in the calendar are completed (season is over).
    /// </summary>
    public static bool IsSeasonComplete(WorldGameState state)
    {
        if (state.seasonCalendar == null || state.seasonCalendar.Count == 0) return false;
        foreach (var entry in state.seasonCalendar)
            if (!entry.completed) return false;
        return true;
    }

    // ── Round display helpers ─────────────────────────────────────────────────
    public static string RoundDisplayName(RoundType round) => round switch
    {
        RoundType.Heat  => "Heat",
        RoundType.Semi  => "Semi-Final",
        RoundType.Final => "Final",
        RoundType.Done  => "Complete",
        _               => "Unknown",
    };

    // ── Internal ──────────────────────────────────────────────────────────────
    private static MeetState BuildMeetState(WorldGameState state, string meetId)
    {
        int rawRound = GetInt(state, $"meet_{meetId}_round");
        RoundType round = rawRound <= 0 ? RoundType.Heat : (RoundType)(rawRound - 1);

        return new MeetState
        {
            meetId           = meetId,
            currentRound     = round,
            heatNumber       = Mathf.Max(1, GetInt(state, $"meet_{meetId}_heat")),
            playerQualified  = GetInt(state, $"meet_{meetId}_qualified") == 1,
            playerEliminated = GetInt(state, $"meet_{meetId}_eliminated") == 1,
            playerLane       = GetInt(state, $"meet_{meetId}_lane") > 0
                ? GetInt(state, $"meet_{meetId}_lane") : state.laneAssignment,
        };
    }

    private static RoundType ParseRound(string s) => s?.ToLowerInvariant() switch
    {
        "heat"  => RoundType.Heat,
        "semi"  => RoundType.Semi,
        "final" => RoundType.Final,
        _       => RoundType.Final,
    };

    private static float GetPlayerPB(WorldGameState state)
    {
        var target = state.focusEvent ?? "100m";
        foreach (var pr in state.personalRecords)
        {
            if (pr.bestTime > 0 &&
                string.Equals(pr.eventName, target, System.StringComparison.OrdinalIgnoreCase))
                return pr.bestTime;
        }
        // Fallback: sensible club/beginner level value per event and gender.
        // Used when the player has no stored personal record (e.g. first session in an event).
        // Field events: metres (higher = better). Track events: seconds (lower = better).
        bool isFemale = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        string evN = target.ToUpperInvariant();
        return evN switch
        {
            // ── Field events ───────────────────────────────────────────────────────
            "TJ" or "TRIPLE JUMP"
                => isFemale ? 10.80f : 12.80f,   // women ~11m, men ~13m  at club level
            "LJ" or "LONG JUMP"
                => isFemale ?  5.00f :  6.80f,   // women ~5m,  men ~6.5m at club level

            // ── Sprint / hurdle events (seconds) ──────────────────────────────────
            "60M"
                => isFemale ?  8.50f :  7.80f,
            "100M"
                => isFemale ? 14.00f : 12.50f,
            "200M"
                => isFemale ? 29.00f : 26.00f,
            "300M"
                => isFemale ? 45.00f : 41.00f,
            "400M"
                => isFemale ? 65.00f : 58.00f,
            "100M HURDLES" or "100H"
                => 17.50f,   // women's event only
            "110M HURDLES" or "110H"
                => 18.00f,   // men's event only
            "300M HURDLES" or "300H"
                => isFemale ? 52.00f : 46.00f,
            "400M HURDLES" or "400H"
                => isFemale ? 75.00f : 67.00f,

            // ── Middle distance (seconds) ──────────────────────────────────────────
            "800M"
                => isFemale ? 175.00f : 160.00f,  // ~2:55 / ~2:40
            "1500M"
                => isFemale ? 380.00f : 345.00f,  // ~6:20 / ~5:45

            // ── Generic fallback (100m-ish) ────────────────────────────────────────
            _ => isFemale ? 14.00f : 12.50f,
        };
    }

    private static int GetInt(WorldGameState state, string key)
    {
        foreach (var e in state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    private static void SetInt(WorldGameState state, string key, int value)
    {
        foreach (var e in state.inventory)
        {
            if (e.itemId == key) { e.quantity = value; return; }
        }
        state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = value });
    }
}
