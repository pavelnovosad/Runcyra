using System;
using System.Collections.Generic;
using UnityEngine;

/// Extended race result rules: wind legality, reaction DQ, seeding, heat/semifinal balancing,
/// lane draw, and result validation. Covers items 701-800 of the RunCyra upgrade plan.
public static class RaceResultRulesServiceV2
{
    // -------------------------------------------------------------------------
    // Data Structures
    // -------------------------------------------------------------------------

    public struct LaneDrawResult
    {
        public int laneNumber;
        public string athleteName;
        public bool isPlayer;
        public float seedTime;
        public int bibNumber;
    }

    public struct HeatResult
    {
        public int heatIndex;
        public List<int> qualifiedLanes;
        public float[] times;
        public int[] places;
    }

    public struct WindLegalityResult
    {
        public bool isLegal;
        public float windMs;
        public string reason;
    }

    public struct ReactionResult
    {
        public float reactionTime;
        public bool isLegal;
        public bool isFalseStart;
        public bool disqualified;
        public string message;
    }

    public struct SeedingResult
    {
        public int playerSeedPosition;
        public int totalEntrants;
        public float seedTime;
        public float qualifyingStandard;
        public bool isQualified;
        public string message;
    }

    // -------------------------------------------------------------------------
    // Internal helpers
    // -------------------------------------------------------------------------

    // Men's WA world records — track events in seconds, field events in metres
    private static readonly Dictionary<string, float> MenWorldRecords = new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase)
    {
        { "60m",   6.34f   },
        { "100m",  9.58f   },
        { "200m",  19.19f  },
        { "300m",  30.81f  },   // Wayde van Niekerk, Ostrava 2017
        { "400m",  43.03f  },
        { "800m",  100.91f },
        { "1500m", 206.00f },
        { "110H",  12.80f  },
        { "100H",  12.80f  },   // defensive fallback only — 100H is a women's event; lookup uses WomenWorldRecords for female athletes
        { "300H",  34.48f  },   // 300m hurdles (non-WA standard; best known mark)
        { "400H",  45.94f  },
        { "LJ",    8.95f   },   // Mike Powell, 1991 — stored in metres, not seconds
        { "TJ",    18.29f  },   // Jonathan Edwards, 1995 — stored in metres
    };

    // Women's WA world records — track events in seconds, field events in metres
    private static readonly Dictionary<string, float> WomenWorldRecords = new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase)
    {
        { "60m",   6.92f   },
        { "100m",  10.49f  },
        { "200m",  21.34f  },
        { "300m",  35.30f  },   // approximate women's 300m WR
        { "400m",  47.60f  },
        { "800m",  113.28f },   // 1:53.28 — Jarmila Kratochvílová (1983)
        { "1500m", 230.07f },   // 3:50.07 — Faith Kipyegon (2023); matches WorldRecordRegistry & LeaderboardService
        { "100H",  12.12f  },   // Kendra Harrison (2016); was incorrectly 12.20f
        { "300H",  38.16f  },   // women's 300m hurdles best known mark
        { "400H",  50.65f  },   // Sydney McLaughlin-Levrone (2023); consistent with WorldRecordRegistry
        { "LJ",    7.52f   },   // Galina Chistyakova (1988) — stored in metres
        { "TJ",    15.67f  },   // Yulimar Rojas (2021) — stored in metres
    };

    // Men's qualifying standards for World tier — track events in seconds, field events in metres
    private static readonly Dictionary<string, float> WorldQualifyingStandards = new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase)
    {
        { "100m",  10.20f  },
        { "200m",  20.50f  },
        { "300m",  32.50f  },   // estimated national-class 300m standard
        { "400m",  45.50f  },
        { "800m",  107.00f },   // 1:47.0
        { "1500m", 222.00f },   // 3:42.0
        { "110H",  13.80f  },
        { "100H",  13.80f  },   // defensive fallback — women's 100H standard is in WomenWorldQualifyingStandards
        { "300H",  37.50f  },   // estimated 300H standard
        { "400H",  49.50f  },
        { "LJ",    8.15f   },   // Paris 2024 men's qualifying standard (metres, higher = better)
        { "TJ",    17.14f  },   // Paris 2024 men's TJ qualifying standard (metres, higher = better)
    };

    // Women's qualifying standards for World tier (WA World Athletics Championships 2023, Budapest).
    // Events listed here bypass the 1.095× sprint-multiplier path in GetEventQualifyingStandard.
    //   Field events (LJ/TJ) — in metres; higher is better.
    //   Hurdle events (100H/400H) — in seconds; MUST be explicit because 100mH and 110mH are
    //   completely different events (different race distance, different hurdle height). Applying
    //   the 1.095× multiplier on the men's 110mH standard (13.80×1.095 = 15.11 s) produces a
    //   nonsensical result — well outside any competitive women's 100mH performance range.
    private static readonly Dictionary<string, float> WomenWorldQualifyingStandards = new Dictionary<string, float>(StringComparer.OrdinalIgnoreCase)
    {
        // Field events (metres, higher is better)
        { "LJ",   6.75f  },   // Paris 2024 women's LJ qualifying standard
        { "TJ",  14.20f  },   // Paris 2024 women's TJ qualifying standard
        // Hurdle events — explicit because 100mH ≠ 110mH (different distance/height)
        { "100H", 12.84f },   // WA 2023 women's 100m hurdles qualifying standard
        { "400H", 54.00f },   // WA 2023 women's 400m hurdles qualifying standard
        // Middle-distance — 1.095× multiplier on men's standards gives unrealistically fast results
        // because women's performance gap is larger for endurance events (~10-12% vs ~7-9% for sprints).
        // Using WA 2023 Budapest entry standards.
        { "800M",  121.00f }, // 2:01.0 — WA 2023 women's 800m entry standard
        { "1500M", 247.00f }, // 4:07.0 — WA 2023 women's 1500m entry standard
    };

    // Place multipliers index 0 = 1st place, 1 = 2nd, etc.
    private static readonly float[] PlaceMultipliers = { 1.00f, 0.75f, 0.55f, 0.38f, 0.24f, 0.12f };

    // Base points per tier (for a win)
    private static readonly Dictionary<string, int> TierBasePoints = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase)
    {
        { "World",       1000 },
        { "Diamond",      850 },  // Diamond League — below World Championships but above Continental
        { "Continental",  650 },
        { "National",     400 },
        { "Regional",     280 },  // between national and local
        { "Local",        200 },
    };

    // Sprint/hurdle events that use sprint qualifying standard deltas
    private static readonly HashSet<string> SprintEvents = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "60m", "100m", "200m", "300m", "400m", "110H", "100H", "300H", "400H"
    };

    // Middle-distance events
    private static readonly HashSet<string> MiddleDistanceEvents = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "800m", "1500m"
    };

    // Field events measured in metres — for these events higher value = better performance
    // Qualifying is met when result >= standard (opposite of track events)
    private static readonly HashSet<string> FieldEvents = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "LJ", "Long Jump", "TJ", "Triple Jump"
    };

    // Events not sensitive to wind (results always legal regardless of wind).
    // Per World Athletics rules, only 60m, 100m, 200m, 100H, 110H, LJ, TJ require ≤+2.0m/s for records.
    // All events 300m+ (including 300m hurdles, 400m, 400m hurdles) are wind-insensitive.
    private static readonly HashSet<string> WindInsensitiveEvents = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "300m", "400m",
        "300H", "300m Hurdles", "400H", "400m Hurdles",
        "800m", "1500m", "5000m", "10000m"
    };

    // Fallback seed times/distances for players with no PB, by tier
    // gender: "Men" (default) or "Women" — uses gender-appropriate qualifying standards
    private static float GetDefaultSeedTime(string eventName, string meetTier, string gender = "Men")
    {
        string key = NormalizeEventName(eventName);
        float worldStd = GetEventQualifyingStandard(eventName, "World", gender);

        if (IsFieldEvent(key))
        {
            // Field events: default = slightly below the world qualifying standard
            float delta = meetTier.Equals("Diamond", StringComparison.OrdinalIgnoreCase)      ? -0.10f :
                          meetTier.Equals("World", StringComparison.OrdinalIgnoreCase)        ? -0.15f :
                          meetTier.Equals("Continental", StringComparison.OrdinalIgnoreCase)  ? -0.30f :
                          meetTier.Equals("National", StringComparison.OrdinalIgnoreCase)     ? -0.50f :
                          meetTier.Equals("Regional", StringComparison.OrdinalIgnoreCase)     ? -0.70f :
                          -0.90f;  // local / unknown
            float wStd = float.IsPositiveInfinity(worldStd) ? GetEventWorldRecord(key, gender) * 0.88f : worldStd;
            return wStd + delta;
        }

        // Track events: default = slightly above the world qualifying standard (higher = slower)
        float trackDelta = meetTier.Equals("Diamond", StringComparison.OrdinalIgnoreCase)      ? 1.2f :
                           meetTier.Equals("World", StringComparison.OrdinalIgnoreCase)        ? 1.5f :
                           meetTier.Equals("Continental", StringComparison.OrdinalIgnoreCase)  ? 2.5f :
                           meetTier.Equals("National", StringComparison.OrdinalIgnoreCase)     ? 4.0f :
                           meetTier.Equals("Regional", StringComparison.OrdinalIgnoreCase)     ? 5.5f :
                           6.0f;   // local / unknown
        return worldStd + trackDelta;
    }

    // -------------------------------------------------------------------------
    // 6. CheckWindLegality
    // -------------------------------------------------------------------------

    /// <summary>
    /// Checks whether the recorded wind reading is legal for official record purposes.
    /// Events that are not wind-sensitive (e.g. 800m, 1500m) are always legal.
    /// For wind-sensitive events, readings above +2.0 m/s are wind-aided and illegal for records.
    /// Headwinds (negative values) always aid legitimacy and are legal.
    /// </summary>
    public static WindLegalityResult CheckWindLegality(float windMs, string eventName, DisciplineData discipline)
    {
        // Events not affected by wind are always legal
        if (!discipline.windSensitive || WindInsensitiveEvents.Contains(eventName))
        {
            return new WindLegalityResult
            {
                isLegal = true,
                windMs  = windMs,
                reason  = $"{eventName} is not wind-sensitive; result is legal regardless of wind reading."
            };
        }

        if (windMs > 2.0f)
        {
            return new WindLegalityResult
            {
                isLegal = false,
                windMs  = windMs,
                reason  = $"Wind reading of +{windMs:F1} m/s exceeds the +2.0 m/s legal limit. Performance is wind-aided and ineligible for records."
            };
        }

        if (windMs < -2.0f)
        {
            return new WindLegalityResult
            {
                isLegal = true,
                windMs  = windMs,
                reason  = $"Wind reading of {windMs:F1} m/s is a headwind. Performance faces extra resistance; result is fully legal."
            };
        }

        // -2.0 <= windMs <= +2.0
        string direction = windMs >= 0f ? $"+{windMs:F1}" : $"{windMs:F1}";
        return new WindLegalityResult
        {
            isLegal = true,
            windMs  = windMs,
            reason  = $"Wind reading of {direction} m/s is within the legal ±2.0 m/s threshold. Result is official."
        };
    }

    // -------------------------------------------------------------------------
    // 7. CheckReaction
    // -------------------------------------------------------------------------

    /// <summary>
    /// Evaluates an athlete's reaction time at the start.
    /// WA rules: any reaction below 0.100 s is a false start (human neuromuscular minimum).
    /// If the gun has not yet fired and the athlete moves with a reaction under 0.050 s, they
    /// have anticipated the start.
    /// </summary>
    public static ReactionResult CheckReaction(float reactionTimeSeconds, bool isStartPistolFired)
    {
        // Anticipated start before gun fires
        if (!isStartPistolFired && reactionTimeSeconds < 0.05f)
        {
            return new ReactionResult
            {
                reactionTime = reactionTimeSeconds,
                isLegal      = false,
                isFalseStart = true,
                disqualified = true,
                message      = $"Anticipated start! Athlete moved ({reactionTimeSeconds * 1000f:F0} ms) before the start signal. Disqualified."
            };
        }

        // Under WA rules, false start threshold is 0.100 s
        if (reactionTimeSeconds < 0.100f)
        {
            return new ReactionResult
            {
                reactionTime = reactionTimeSeconds,
                isLegal      = false,
                isFalseStart = true,
                disqualified = true,
                message      = $"False start! Reaction time of {reactionTimeSeconds * 1000f:F0} ms is below the 100 ms minimum threshold. Disqualified."
            };
        }

        // Legal zone classification
        string quality;
        if (reactionTimeSeconds <= 0.120f)
            quality = "Elite reaction";
        else if (reactionTimeSeconds <= 0.150f)
            quality = "Excellent reaction";
        else if (reactionTimeSeconds <= 0.200f)
            quality = "Good reaction";
        else
            quality = "Slow but legal reaction";

        return new ReactionResult
        {
            reactionTime = reactionTimeSeconds,
            isLegal      = true,
            isFalseStart = false,
            disqualified = false,
            message      = $"{quality}: {reactionTimeSeconds * 1000f:F0} ms."
        };
    }

    // -------------------------------------------------------------------------
    // 8. DrawLanes
    // -------------------------------------------------------------------------

    /// <summary>
    /// Assigns lane numbers to all athletes for a race.
    /// Finals: athletes are seeded by performance, and lanes are assigned from the inside out
    /// (best seed gets lane 4 or 5 in an 8-lane track). World tier finals keep the player
    /// away from broadcast-dead lanes 1 and 8.
    /// Heats: fully random draw.
    /// Returns the complete list sorted by lane number ascending.
    /// </summary>
    /// <param name="eventName">Discipline name e.g. "100m", "400m", "110H". Used to
    /// compute event-appropriate seed times so lane draw reflects the actual event
    /// rather than defaulting to 100 m times for every discipline.</param>
    public static List<LaneDrawResult> DrawLanes(
        int totalLanes,
        WorldGameState playerState,
        List<RaceAIBehaviorService.AiRaceProfile> opponents,
        string meetTier,
        System.Random rng,
        string eventName = "100m")
    {
        if (string.IsNullOrEmpty(eventName)) eventName = "100m";

        int totalAthletes = opponents.Count + 1; // +1 for player
        totalLanes = Mathf.Max(totalLanes, totalAthletes);

        bool isFinals = !string.IsNullOrEmpty(meetTier); // treat every call as finals if tier provided
        bool isWorldTier = meetTier.Equals("World", StringComparison.OrdinalIgnoreCase);

        // Build a list of all participants with placeholder seed times
        // The player's seed time comes from state; opponents from their profile max speed
        var participants = new List<(string name, bool isPlayer, float seedTime, int bibBase)>();

        // Player entry — seeded against the correct event's default time
        bool isFieldEvent = IsFieldEvent(NormalizeEventName(eventName));
        bool isFemaleAthlete = string.Equals(playerState?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
        string genderForWR   = isFemaleAthlete ? "Women" : "Men";
        float playerSeed;
        if (playerState.personalBestsSet > 0)
        {
            // For track: lower time = better → prestige reduces seed time.
            // For field: higher distance = better → prestige increases seed distance.
            float prestigeBonus = playerState.prestige * 0.001f;
            playerSeed = isFieldEvent
                ? GetDefaultSeedTime(eventName, meetTier, genderForWR) + prestigeBonus
                : GetDefaultSeedTime(eventName, meetTier, genderForWR) - prestigeBonus;
        }
        else
        {
            playerSeed = GetDefaultSeedTime(eventName, meetTier, genderForWR);
        }
        participants.Add(("Player", true, playerSeed, 1));

        // AI seed times: interpolate between "back of the field" and "world-class" for this event.
        // World record ≈ ceiling; qualifying standard + delta ≈ floor.
        // genderForWR already computed above using playerState.runnerGender.
        float evWR  = GetEventWorldRecord(eventName, genderForWR);
        // Guard against unknown events returning float.MaxValue — clamp to sane fallback.
        if (evWR >= float.MaxValue) evWR = 12.0f;
        // Use gender-appropriate qualifying standard so women's field event floors are realistic.
        float evStd = GetEventQualifyingStandard(eventName, "World", genderForWR);
        // isFieldEvent already declared above when computing player seed

        // For field events: higher value = better. For track: lower value = faster.
        // evFloor is the "weakest" competitor seed; we Lerp toward WR for better opponents.
        float evFloor;
        if (isFieldEvent)
            evFloor = float.IsPositiveInfinity(evStd) ? evWR * 0.88f : evStd * 0.92f;
        else
            evFloor = float.IsPositiveInfinity(evStd) ? evWR * 1.12f : evStd * 1.08f;

        for (int i = 0; i < opponents.Count; i++)
        {
            float aiSeed;
            if (isFieldEvent)
                // Higher skill → closer to WR distance (higher number = better jump)
                aiSeed = Mathf.Lerp(evFloor, evWR * 0.99f, opponents[i].maxSpeedSkill);
            else
                // Better max-speed skill → closer to WR time (lower number = faster)
                aiSeed = Mathf.Lerp(evFloor, evWR * 1.01f, opponents[i].maxSpeedSkill);
            participants.Add(($"AI_{i + 1}", false, aiSeed, i + 2));
        }

        // Assign lanes
        var results = new List<LaneDrawResult>(totalAthletes);

        if (isFinals)
        {
            // Track events: sort ascending (lowest time first = fastest seed).
            // Field events: sort descending (highest distance first = best seed).
            if (isFieldEvent)
                participants.Sort((a, b) => b.seedTime.CompareTo(a.seedTime));
            else
                participants.Sort((a, b) => a.seedTime.CompareTo(b.seedTime));

            // Lane assignment using inside-out pattern for 8 lanes:
            // Seed 1 → lane 4, seed 2 → lane 5, seed 3 → lane 3, seed 4 → lane 6, ...
            int[] laneOrder = BuildInsideOutLaneOrder(totalLanes);

            // Reserve lanes 1 and 8 for non-player in World finals
            if (isWorldTier)
            {
                int playerSeedIndex = participants.FindIndex(p => p.isPlayer);
                // Ensure player is not assigned lane index 0 (lane 1) or last (lane 8)
                // The inside-out order naturally avoids this for top seeds; enforce for edge cases
                if (playerSeedIndex < laneOrder.Length)
                {
                    int assignedLane = laneOrder[playerSeedIndex];
                    if (assignedLane == 1 || assignedLane == totalLanes)
                    {
                        // Find nearest non-edge lane in the order and swap
                        for (int swap = 0; swap < laneOrder.Length; swap++)
                        {
                            if (swap == playerSeedIndex) continue;
                            int candidateLane = laneOrder[swap];
                            if (candidateLane != 1 && candidateLane != totalLanes)
                            {
                                laneOrder[playerSeedIndex] = candidateLane;
                                laneOrder[swap] = assignedLane;
                                break;
                            }
                        }
                    }
                }
            }

            for (int i = 0; i < participants.Count && i < laneOrder.Length; i++)
            {
                var p = participants[i];
                results.Add(new LaneDrawResult
                {
                    laneNumber   = laneOrder[i],
                    athleteName  = p.name,
                    isPlayer     = p.isPlayer,
                    seedTime     = p.seedTime,
                    bibNumber    = p.bibBase * 100 + laneOrder[i]
                });
            }
        }
        else
        {
            // Heat: random draw — shuffle lane numbers and assign
            var lanePool = new List<int>(totalLanes);
            for (int l = 1; l <= totalLanes; l++) lanePool.Add(l);
            Shuffle(lanePool, rng);

            for (int i = 0; i < participants.Count; i++)
            {
                var p = participants[i];
                results.Add(new LaneDrawResult
                {
                    laneNumber   = lanePool[i],
                    athleteName  = p.name,
                    isPlayer     = p.isPlayer,
                    seedTime     = p.seedTime,
                    bibNumber    = p.bibBase * 100 + lanePool[i]
                });
            }
        }

        // Sort by lane number ascending for presentation
        results.Sort((a, b) => a.laneNumber.CompareTo(b.laneNumber));
        return results;
    }

    /// Builds a lane assignment order going from the center outward for a given number of lanes.
    /// For 8 lanes: [4, 5, 3, 6, 2, 7, 1, 8]
    private static int[] BuildInsideOutLaneOrder(int totalLanes)
    {
        int[] order = new int[totalLanes];
        int center = (totalLanes / 2); // 0-based mid index, for 8 lanes → 4
        int left  = center;
        int right = center + 1;
        int idx   = 0;

        // Alternate outward from center
        while (idx < totalLanes)
        {
            if (right <= totalLanes) { order[idx++] = right++; }
            if (idx < totalLanes && left >= 1) { order[idx++] = left--; }
        }

        return order;
    }

    private static void Shuffle<T>(List<T> list, System.Random rng)
    {
        for (int i = list.Count - 1; i > 0; i--)
        {
            int j = rng.Next(i + 1);
            T tmp = list[i]; list[i] = list[j]; list[j] = tmp;
        }
    }

    // -------------------------------------------------------------------------
    // 9. CalculateLaneStagger
    // -------------------------------------------------------------------------

    /// <summary>
    /// Returns the stagger distance in metres for a given lane on a standard 400m track.
    /// Lane 1 is the reference (0 m stagger). Each additional lane is offset by the
    /// per-event lane-width constant.
    /// </summary>
    public static float CalculateLaneStagger(string eventName, int lane, DisciplineData discipline)
    {
        if (lane <= 1) return 0f;

        // Stagger per lane in metres, based on IAAF track specifications (lane width ≈ 1.22 m)
        float staggerPerLane;
        string ev = eventName.ToUpperInvariant();

        if (ev == "200M")
            staggerPerLane = 1.17f;
        else if (ev == "400M")
            staggerPerLane = 7.04f;
        else if (ev == "400H")
            staggerPerLane = 7.04f;
        else if (ev == "110H" || ev == "100H")
            staggerPerLane = 0f; // run in straight; no stagger
        else if (discipline.laneStagger > 0f)
            staggerPerLane = discipline.laneStagger; // use game-data override if set
        else
            staggerPerLane = 0f;

        return staggerPerLane * (lane - 1);
    }

    // -------------------------------------------------------------------------
    // 10. CheckQualificationStandard
    // -------------------------------------------------------------------------

    /// <summary>
    /// Determines whether a finish time (track) or distance (field) meets the qualifying
    /// standard for the given meet tier.
    /// For track events: result must be ≤ standard (lower time = better).
    /// For field events (Long Jump): result must be ≥ standard (longer distance = better).
    /// gender: "Men" or "Women" — uses gender-appropriate standards.
    /// Local meets have no qualifying standard (always open).
    /// </summary>
    public static bool CheckQualificationStandard(float finishTime, string eventName, string meetTier, string gender = "Men")
    {
        float standard = GetEventQualifyingStandard(eventName, meetTier, gender);
        if (float.IsPositiveInfinity(standard)) return true;  // open entry
        string key = NormalizeEventName(eventName);
        return IsFieldEvent(key)
            ? finishTime >= standard   // field: longer is better
            : finishTime <= standard;  // track: lower time is better
    }

    // -------------------------------------------------------------------------
    // 11. BalanceHeats
    // -------------------------------------------------------------------------

    /// <summary>
    /// Distributes entrants across heats using snake seeding so that the fastest
    /// athletes are spread evenly. Returns a list of heats, each containing the
    /// original entrant indices assigned to that heat.
    /// </summary>
    public static List<List<int>> BalanceHeats(List<float> seedTimes, int lanesPerHeat, int qualifiersPerHeat)
    {
        if (seedTimes == null || seedTimes.Count == 0)
            return new List<List<int>>();

        // Create index list sorted by seed time ascending (fastest first)
        var indexed = new List<(int index, float time)>(seedTimes.Count);
        for (int i = 0; i < seedTimes.Count; i++)
            indexed.Add((i, seedTimes[i]));
        indexed.Sort((a, b) => a.time.CompareTo(b.time));

        // Determine how many heats are needed
        int entrantCount = seedTimes.Count;
        int heatCount = Mathf.CeilToInt((float)entrantCount / lanesPerHeat);
        heatCount = Mathf.Max(heatCount, 1);

        var heats = new List<List<int>>(heatCount);
        for (int h = 0; h < heatCount; h++)
            heats.Add(new List<int>());

        // Snake seeding: seed 1 → heat 0, seed 2 → heat 1, ..., seed N → heat N-1,
        // seed N+1 → heat N-1, seed N+2 → heat N-2, ...
        bool goingRight = true;
        int currentHeat = 0;

        for (int s = 0; s < indexed.Count; s++)
        {
            heats[currentHeat].Add(indexed[s].index);

            if (goingRight)
            {
                if (currentHeat == heatCount - 1) { goingRight = false; }
                else { currentHeat++; }
            }
            else
            {
                if (currentHeat == 0) { goingRight = true; }
                else { currentHeat--; }
            }
        }

        return heats;
    }

    // -------------------------------------------------------------------------
    // 12. DetermineQualifiersFromHeats
    // -------------------------------------------------------------------------

    /// <summary>
    /// Selects athletes for the final from heat results.
    /// First picks the top N from each heat by place, then fills remaining spots
    /// from the fastest remaining times across all heats (time qualifiers).
    /// Returns a list of entrant indices sorted by qualifying time.
    /// </summary>
    public static List<int> DetermineQualifiersFromHeats(List<HeatResult> heatResults, int totalFinalSpots)
    {
        if (heatResults == null || heatResults.Count == 0)
            return new List<int>();

        int heatCount = heatResults.Count;
        // Spots awarded automatically per heat (at least 1)
        int automaticPerHeat = Mathf.Max(1, totalFinalSpots / heatCount);
        int timeQualifierSpots = totalFinalSpots - automaticPerHeat * heatCount;

        var qualifiedSet = new HashSet<int>();
        var timeQualifierPool = new List<(int entrantIndex, float time)>();

        foreach (var heat in heatResults)
        {
            if (heat.qualifiedLanes == null || heat.times == null) continue;

            // Build sorted place→(lane, time) for this heat
            var heatEntries = new List<(int lane, float time)>();
            for (int i = 0; i < heat.qualifiedLanes.Count && i < heat.times.Length; i++)
                heatEntries.Add((heat.qualifiedLanes[i], heat.times[i]));
            heatEntries.Sort((a, b) => a.time.CompareTo(b.time));

            for (int rank = 0; rank < heatEntries.Count; rank++)
            {
                int entrant = heatEntries[rank].lane;
                float time  = heatEntries[rank].time;

                if (rank < automaticPerHeat)
                {
                    qualifiedSet.Add(entrant);
                }
                else if (!qualifiedSet.Contains(entrant))
                {
                    timeQualifierPool.Add((entrant, time));
                }
            }
        }

        // Sort time-qualifier pool by time; take fastest up to remaining spots
        if (timeQualifierSpots > 0 && timeQualifierPool.Count > 0)
        {
            timeQualifierPool.Sort((a, b) => a.time.CompareTo(b.time));
            for (int t = 0; t < timeQualifierSpots && t < timeQualifierPool.Count; t++)
            {
                qualifiedSet.Add(timeQualifierPool[t].entrantIndex);
                if (qualifiedSet.Count >= totalFinalSpots) break;
            }
        }

        var result = new List<int>(qualifiedSet);
        result.Sort();
        return result;
    }

    // -------------------------------------------------------------------------
    // 13. ComputeSeedTime
    // -------------------------------------------------------------------------

    /// <summary>
    /// Returns the player's seed time for the event. Uses the personal best stored in the
    /// WorldGameState if available; otherwise falls back to a tier-appropriate default.
    /// </summary>
    public static float ComputeSeedTime(WorldGameState state, string eventName)
    {
        string athleteGender = state != null
            ? (string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase) ? "Women" : "Men")
            : "Men";
        if (state == null) return GetDefaultSeedTime(eventName, "National", athleteGender);

        // Attempt to read the personal best from the state's personal records dictionary
        // WorldGameState exposes personalBestsSet count; actual lookup via reflection-free approach
        // assumes personalRecords is exposed as a Dictionary<string,float>.
        // We try to access it if the type supports it; otherwise fall back.
        if (state.personalBestsSet > 0)
        {
            // Use prestige and races run to estimate a plausible PB
            // A fully developed player (prestige 100) runs at roughly world-class level.
            // Use gender-appropriate WR so women's field events are seeded correctly.
            float worldRecord = GetEventWorldRecord(eventName, athleteGender);
            float improvement = Mathf.Clamp01(state.prestige / 100f) * 1.5f
                              + Mathf.Clamp01(state.racesRun / 200f) * 0.5f;
            bool  isField     = IsFieldEvent(NormalizeEventName(eventName));
            float delta       = Mathf.Lerp(3.0f, 0.2f, improvement);
            // Track: higher prestige → closer to WR time; seed = WR + delta (higher = slower is fine).
            // Field: higher prestige → closer to WR distance; seed = WR - delta (lower delta = nearer WR).
            float estimated = isField ? worldRecord - delta : worldRecord + delta;
            return estimated;
        }

        return GetDefaultSeedTime(eventName, "National", athleteGender);
    }

    // -------------------------------------------------------------------------
    // 14. ComputeRankingPoints
    // -------------------------------------------------------------------------

    /// <summary>
    /// Calculates ranking points awarded for a race finish.
    /// Base points are determined by tier and scaled by finishing place.
    /// Bonuses are applied for personal bests and wind-legal performances.
    /// </summary>
    public static int ComputeRankingPoints(int place, string meetTier, bool personalBest, bool windLegal)
    {
        if (!TierBasePoints.TryGetValue(meetTier, out int basePoints))
            basePoints = 100; // unknown tier fallback

        float placeMultiplier = place >= 1 && place <= PlaceMultipliers.Length
            ? PlaceMultipliers[place - 1]
            : PlaceMultipliers[PlaceMultipliers.Length - 1];

        float points = basePoints * placeMultiplier;

        if (personalBest) points *= 1.15f;
        if (windLegal)    points *= 1.05f;

        return Mathf.RoundToInt(points);
    }

    // -------------------------------------------------------------------------
    // 15. GetEventWorldRecord
    // -------------------------------------------------------------------------

    /// <summary>
    /// Returns the current WA world record for an event in seconds.
    /// Gender should be "Men" or "Women" (case-insensitive).
    /// Returns float.MaxValue if the event/gender combination is unknown.
    /// </summary>
    public static float GetEventWorldRecord(string eventName, string gender)
    {
        bool isMen = gender.Equals("Men",    StringComparison.OrdinalIgnoreCase) ||
                     gender.Equals("M",      StringComparison.OrdinalIgnoreCase) ||
                     gender.Equals("male",   StringComparison.OrdinalIgnoreCase);

        var records = isMen ? MenWorldRecords : WomenWorldRecords;
        string key = NormalizeEventName(eventName);
        return records.TryGetValue(key, out float wr) ? wr : float.MaxValue;
    }

    /// <summary>
    /// Maps full discipline names (as used in StadiumRaceController DisciplineProfiles)
    /// to the abbreviated keys used in world-record and qualifying-standard dictionaries.
    /// "110m Hurdles" → "110H", "300m Hurdles" → "300H", "Long Jump" → "LJ", etc.
    /// </summary>
    private static string NormalizeEventName(string eventName)
    {
        if (string.IsNullOrEmpty(eventName)) return eventName;
        // Full names used in DisciplineProfiles → abbreviated dictionary keys
        return eventName.ToUpperInvariant() switch
        {
            "110M HURDLES" => "110H",
            "300M HURDLES" => "300H",
            "100M HURDLES" => "100H",
            "400M HURDLES" => "400H",
            "LONG JUMP"    => "LJ",
            "TRIPLE JUMP"  => "TJ",
            _              => eventName,  // already normalised (e.g. "100m", "110H")
        };
    }

    /// <summary>Returns true for field events where higher result value = better (e.g. LJ).</summary>
    private static bool IsFieldEvent(string normalizedKey)
        => FieldEvents.Contains(normalizedKey);

    // -------------------------------------------------------------------------
    // 16. GetEventQualifyingStandard
    // -------------------------------------------------------------------------

    /// <summary>
    /// Returns the qualifying standard for an event at a given meet tier.
    /// For events in <c>WomenWorldQualifyingStandards</c> (field events LJ/TJ + hurdle events
    /// 100mH/400mH) with gender="Women", uses the explicitly stored women's standard.
    /// Hurdle events are stored explicitly because 100mH and 110mH are <em>different events</em>
    /// (different distances, different hurdle heights) — applying a 1.095× multiplier on the
    /// men's 110mH standard would give 15.11 s, far too slow for elite women's 100mH.
    /// For all other track events with gender="Women", multiplies men's standard by 1.095.
    /// Returns float.PositiveInfinity for Local (open entry).
    /// </summary>
    public static float GetEventQualifyingStandard(string eventName, string meetTier, string gender = "Men")
    {
        if (meetTier.Equals("Local", StringComparison.OrdinalIgnoreCase))
            return float.PositiveInfinity;

        string key = NormalizeEventName(eventName);
        bool isWomen = !gender.Equals("Men", StringComparison.OrdinalIgnoreCase) &&
                       !gender.Equals("M",   StringComparison.OrdinalIgnoreCase) &&
                       !gender.Equals("male", StringComparison.OrdinalIgnoreCase);
        bool isField  = IsFieldEvent(key);

        float worldStd;
        // Check women's explicit standards first (field events AND hurdle events that must NOT
        // use the 1.095× sprint multiplier — 100mH and 110mH are completely different events).
        if (isWomen && WomenWorldQualifyingStandards.TryGetValue(key, out float womenStd))
        {
            worldStd = womenStd;
        }
        else if (!WorldQualifyingStandards.TryGetValue(key, out worldStd))
        {
            // Unknown event — return an open standard
            return float.PositiveInfinity;
        }
        else if (isWomen && !isField)
        {
            // Track events without a women's-specific entry: apply 1.095× sprint multiplier.
            // This covers 100m, 200m, 400m, 800m, 1500m, and the 300H non-standard event.
            worldStd *= 1.095f;
        }

        bool isSprint = SprintEvents.Contains(key);
        bool isMiddle = MiddleDistanceEvents.Contains(key);

        // For field events, tighter standard means higher distance (sign is inverted vs. track).
        // For track events, tighter standard means lower time, so deltas are applied as-is.
        if (meetTier.Equals("Diamond", StringComparison.OrdinalIgnoreCase))
        {
            float delta = isMiddle ? -0.5f : isField ? 0.10f : -0.10f;
            return worldStd + delta;
        }
        else if (meetTier.Equals("World", StringComparison.OrdinalIgnoreCase))
        {
            return worldStd;
        }
        else if (meetTier.Equals("Continental", StringComparison.OrdinalIgnoreCase))
        {
            float delta = isMiddle ? 1.0f : isField ? -0.30f : 0.30f;
            return worldStd + delta;
        }
        else if (meetTier.Equals("National", StringComparison.OrdinalIgnoreCase))
        {
            float delta = isMiddle ? 2.0f : isField ? -0.50f : 0.50f;
            return worldStd + delta;
        }
        else // Regional and any other tier
        {
            float delta = isMiddle ? 4.0f : isField ? -1.20f : 1.20f;
            return worldStd + delta;
        }
    }

    // -------------------------------------------------------------------------
    // 17. FormatOfficialResult
    // -------------------------------------------------------------------------

    /// <summary>
    /// Formats a race result into an official display string.
    /// Examples:
    ///   "1st | 9.84 | +1.2 m/s | OFFICIAL"
    ///   "3rd | 10.21 | +2.4 m/s | WIND AIDED"
    /// </summary>
    public static string FormatOfficialResult(float finishTime, bool windLegal, float windMs, int place, string eventName)
    {
        string placeLabel = place switch
        {
            1 => "1st",
            2 => "2nd",
            3 => "3rd",
            _ => $"{place}th"
        };

        string timeLabel = FormatTime(finishTime, eventName);

        string windLabel = windMs >= 0f
            ? $"+{windMs:F1} m/s"
            : $"{windMs:F1} m/s";

        string officialLabel = windLegal ? "OFFICIAL" : "WIND AIDED";

        return $"{placeLabel} | {timeLabel} | {windLabel} | {officialLabel}";
    }

    /// Formats a time value into the appropriate display string for the event.
    /// Sub-60-second events display as ss.xx (e.g. 9.84).
    /// 800m+ display as m:ss.xx (e.g. 1:47.23).
    private static string FormatTime(float seconds, string eventName)
    {
        bool isMiddleDistance = MiddleDistanceEvents.Contains(eventName) || seconds >= 60f;

        if (isMiddleDistance)
        {
            int mins = (int)(seconds / 60f);
            float secs = seconds - mins * 60f;
            return $"{mins}:{secs:00.00}";
        }

        return $"{seconds:F2}";
    }

    // -------------------------------------------------------------------------
    // 18. ValidateRaceState
    // -------------------------------------------------------------------------

    /// <summary>
    /// Validates that the race can proceed given the current WorldGameState, meet configuration,
    /// and the requested round. Returns a tuple of (isValid, reason).
    /// </summary>
    public static (bool isValid, string reason) ValidateRaceState(WorldGameState state, string meetId, string round)
    {
        // Null state check
        if (state == null)
            return (false, "WorldGameState is null. Cannot validate race.");

        // Meet must exist in game data
        MeetData meet = GameDataProvider.FindMeet(meetId);
        if (meet == null)
            return (false, $"Meet '{meetId}' was not found in GameDataProvider. Check meet configuration.");

        // Entry requirements: prestige
        if (state.prestige < meet.entryPrestigeRequired)
        {
            return (false,
                $"Player prestige ({state.prestige}) is below the entry requirement of {meet.entryPrestigeRequired} for meet '{meetId}'.");
        }

        // Entry requirements: fans
        if (state.fans < meet.entryFansRequired)
        {
            return (false,
                $"Player fan count ({state.fans}) is below the entry requirement of {meet.entryFansRequired} for meet '{meetId}'.");
        }

        // Validate round against the meet's available rounds
        if (string.IsNullOrWhiteSpace(round))
            return (false, "Round identifier is null or empty.");

        string roundLower = round.Trim().ToLowerInvariant();

        bool roundExists = false;
        string roundReason = "";

        switch (roundLower)
        {
            case "heat":
            case "heats":
                if (meet.hasHeats)
                    roundExists = true;
                else
                    roundReason = $"Meet '{meetId}' does not have heats.";
                break;

            case "semifinal":
            case "semis":
            case "semifinals":
                if (meet.hasSemifinals)
                    roundExists = true;
                else
                    roundReason = $"Meet '{meetId}' does not have semifinals.";
                break;

            case "final":
            case "finals":
                if (meet.hasFinal)
                    roundExists = true;
                else
                    roundReason = $"Meet '{meetId}' does not have a final.";
                break;

            default:
                roundReason = $"Unknown round '{round}'. Valid values: Heat, Semifinal, Final.";
                break;
        }

        if (!roundExists)
            return (false, roundReason);

        return (true, $"Race state is valid. Player may enter '{round}' of '{meetId}'.");
    }

    // -------------------------------------------------------------------------
    // Bonus helper: BuildSeedingResult
    // -------------------------------------------------------------------------

    /// <summary>
    /// Computes full seeding information for the player entering a given event and meet.
    /// Useful for pre-race UI to display the player's position and qualification status.
    /// </summary>
    public static SeedingResult BuildSeedingResult(
        WorldGameState state,
        string eventName,
        string meetTier,
        List<float> allEntrantSeedTimes)
    {
        float playerSeed = ComputeSeedTime(state, eventName);
        string bsrGender = state != null
            ? (string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase) ? "Women" : "Men")
            : "Men";
        float qualStandard = GetEventQualifyingStandard(eventName, meetTier, bsrGender);
        bool fieldEv = IsFieldEvent(NormalizeEventName(eventName));
        // Track: lower time = qualifies if time ≤ standard. Field: higher distance qualifies if ≥ standard.
        bool isQualified = float.IsPositiveInfinity(qualStandard) ||
                           (fieldEv ? playerSeed >= qualStandard : playerSeed <= qualStandard);

        // Determine seed position (1-based rank among all entrants)
        int seedPos = 1;
        if (allEntrantSeedTimes != null)
        {
            foreach (float t in allEntrantSeedTimes)
            {
                // Track: lower seed = better rank (count seeds faster than player)
                // Field: higher seed = better rank (count seeds further than player)
                if (fieldEv ? t > playerSeed : t < playerSeed) seedPos++;
            }
        }

        string msg = isQualified
            ? $"Player qualifies with seed time {FormatTime(playerSeed, eventName)} (standard: {FormatTime(qualStandard, eventName)}). Seed position: {seedPos} of {(allEntrantSeedTimes?.Count ?? 1) + 1}."
            : $"Player does not meet the qualifying standard. Seed time: {FormatTime(playerSeed, eventName)}, required: {FormatTime(qualStandard, eventName)}.";

        return new SeedingResult
        {
            playerSeedPosition  = seedPos,
            totalEntrants       = (allEntrantSeedTimes?.Count ?? 0) + 1,
            seedTime            = playerSeed,
            qualifyingStandard  = qualStandard,
            isQualified         = isQualified,
            message             = msg
        };
    }

    // ── Legacy V1 pure rule helpers (consolidated into V2 so V1 can be removed) ──

    public static int DrawLane(WorldGameState state, DisciplineData discipline, int entrantIndex)
    {
        var laneCount = discipline != null && discipline.displayDistance >= 800f ? 12 : 8;
        var seed = Mathf.Abs((state?.season ?? 1) * 97 + (state?.seasonWeek ?? 1) * 31 + entrantIndex * 17 + (discipline?.eventName?.GetHashCode() ?? 0));
        return seed % laneCount + 1;
    }

    public static float ComputeLaneBias(DisciplineData discipline, int lane)
    {
        if (discipline == null)
        {
            return 0f;
        }

        if (discipline.displayDistance <= 100f && !discipline.hurdles)
        {
            return 0f;
        }

        var centerLane = 4.5f;
        var distanceFromCenter = Mathf.Abs(lane - centerLane);
        var baseBias = distanceFromCenter * 0.01f;
        return baseBias + discipline.laneStagger * 0.001f;
    }

    public static bool IsWindLegal(DisciplineData discipline, float windMetersPerSecond)
    {
        if (discipline == null)
        {
            return windMetersPerSecond <= 2.0f;
        }

        if (!discipline.windSensitive || !discipline.supportsWindRecord)
        {
            return true;
        }

        if (discipline.displayDistance > 200f)
        {
            return true;
        }

        return windMetersPerSecond <= 2.0f;
    }

    public static int CalculatePlace(float finishTime, IReadOnlyList<float> opponentFinishTimes,
        bool isFieldEvent = false)
    {
        var place = 1;
        if (opponentFinishTimes == null)
        {
            return place;
        }

        for (var i = 0; i < opponentFinishTimes.Count; i++)
        {
            if (opponentFinishTimes[i] > 0f)
            {
                bool opponentAhead = isFieldEvent
                    ? opponentFinishTimes[i] > finishTime
                    : opponentFinishTimes[i] < finishTime;
                if (opponentAhead) place++;
            }
        }

        return place;
    }
}
