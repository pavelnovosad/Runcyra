using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;
using RunCyra.Career;
using RunCyra.Economy;
using RunCyra.Track;

public partial class StadiumRaceController
{
    private bool IsEngineDriven(int index)
        => _raceEngine != null
        && index >= 0 && index < RivalCount
        && index < _opponentCountsForPlace.Count && _opponentCountsForPlace[index];

    private float GetOpponentFinishTime(int index)
    {
        if (index < 0 || index >= _opponentDurations.Count)
        {
            return 0f;
        }

        // Rivals the engine drives are placed on the track from their simulated
        // distance, so their result has to come from the same race. Scoring them
        // on the pre-race analytic estimate instead let a rival cross the line
        // visibly ahead of the player and still be placed behind them.
        if (IsEngineDriven(index))
        {
            float simulated = _raceEngine.GetOpponentFinishTime(index);
            if (simulated > 0f) return simulated;
        }

        return runDurationSeconds * Mathf.Max(0.7f, _opponentDurations[index]);
    }

    private void AddRecentResult(WorldGameState state, float finishTime, RaceProgressionResult result)
    {
        state.recentResults.Insert(0, new WorldRaceResultEntry
        {
            eventName = _currentDiscipline?.Name ?? state.focusEvent,
            finishTime = finishTime,
            place = result.Place,
            wind = _windMetersPerSecond,
            weather = _weatherLabel,
            personalBest = result.IsPersonalBest,
            windLegal = result.WindLegalForRecord,
            season = state.season,
            week = state.seasonWeek
        });

        while (state.recentResults.Count > 12)
        {
            state.recentResults.RemoveAt(state.recentResults.Count - 1);
        }
    }

    private static void AdvanceSeasonIfNeeded(WorldGameState state)
    {
        if (state.racesRun <= 0 || state.racesRun % 5 != 0)
        {
            return;
        }

        state.seasonWeek++;
        if (state.seasonWeek > 12)
        {
            state.season++;
            state.seasonWeek = 1;
            state.seasonScore = 0;
        }

        state.dailyChallengeEvent = string.Empty;
        state.dailyChallengeCompleted = false;
    }

    private bool CompletesDailyChallenge(float finishTime)
    {
        _state ??= WorldGameStateStore.Load();
        if (_state.dailyChallengeCompleted) return false;
        if (!string.Equals(_state.dailyChallengeEvent, _currentDiscipline?.Name, System.StringComparison.OrdinalIgnoreCase)) return false;

        // Track events: lower time = better → challenge met when finishTime ≤ target.
        // Field events (Long Jump / Triple Jump): higher distance = better → challenge met when finishTime ≥ target.
        string evN = (_currentDiscipline?.Name ?? string.Empty).ToUpperInvariant();
        bool isField = IsFieldDiscipline(evN);
        return isField
            ? finishTime >= _state.dailyChallengeTarget
            : finishTime <= _state.dailyChallengeTarget;
    }

    private static void EnsureDailyChallenge(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        // Choose the challenge event pool based on the player's focusEvent so discipline-
        // specific athletes (jumpers, middle distance) receive relevant daily challenges.
        string focN = (state.focusEvent ?? "100m").ToUpperInvariant();
        bool isFocusField  = IsFieldDiscipline(focN);
        bool isFocusMiddle = focN == "800M" || focN == "1500M";

        // Gender-aware hurdle event: women run 100m hurdles, men run 110m hurdles.
        bool isFemaleChallenge = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        string hurdleEvent = isFemaleChallenge ? "100m Hurdles" : "110m Hurdles";

        string[] events;
        if (isFocusField)
            events = new[] { state.focusEvent, state.focusEvent, state.focusEvent };   // always match focus event
        else if (isFocusMiddle)
            events = new[] { "400m", "800m", "1500m", "800m" };                        // middle-distance pool, 800m weighted 2×
        else
            events = new[] { "60m", "100m", "200m", "400m", hurdleEvent };             // sprint / hurdle default pool

        var index = Mathf.Abs((state.season * 17 + state.seasonWeek * 7) % events.Length);
        var expectedEvent = events[index];
        if (string.Equals(state.dailyChallengeEvent, expectedEvent, System.StringComparison.OrdinalIgnoreCase)
            && state.dailyChallengeTarget > 0f)
        {
            return;
        }

        state.dailyChallengeEvent = expectedEvent;
        // Field events: target is a jump distance in metres (higher = better).
        // Track events: target is a finish time in seconds (lower = better).
        string evN = (expectedEvent ?? string.Empty).ToUpperInvariant();
        bool isFieldChallenge = IsFieldDiscipline(evN);
        state.dailyChallengeTarget = evN switch
        {
            // All sprint targets are gender-differentiated to stay at ~112% of WR (local-level challenge).
            // Men 100m WR 9.58s → 10.75s (1.12×). Women 100m WR 10.49s → 11.75s (1.12×).
            "100M"          => isFemaleChallenge ? 11.75f : 10.75f,
            // Men 60m WR 6.34s → 7.10s (1.12×). Women 60m WR 6.92s → 7.75s (1.12×).
            "60M"           => isFemaleChallenge ?  7.75f :  7.35f,
            // Men 200m WR 19.19s → 21.50s (1.12×). Women 200m WR 21.34s → 23.90s (1.12×).
            "200M"          => isFemaleChallenge ? 23.90f : 21.80f,
            // Men 400m WR 43.03s → 48.20s (1.12×). Women 400m WR 47.60s → 53.30s (1.12×).
            "400M"          => isFemaleChallenge ? 53.30f : 49.80f,
            // Middle distance: ~113 % of WR — accessible local-level standard.
            // Men 800m WR 1:40.91 (100.91s) → 114s. Women 800m WR 1:53.28 (113.28s) → 128s.
            "800M"          => isFemaleChallenge ? 128.0f : 114.0f,
            // Men 1500m WR 3:26.00 (206s) → 234s. Women 1500m WR 3:50.07 (230s) → 260s.
            "1500M"         => isFemaleChallenge ? 260.0f : 234.0f,
            "110M HURDLES"  => 14.20f,
            "100M HURDLES"  => isFemaleChallenge ? 13.30f : 14.20f,   // women aim for 13.30s; men same as 110H
            // Gender-differentiated field targets: women's WR is smaller so targets scale accordingly.
            // Men  LJ WR 8.95m → 6.80m (76 % WR, local level).  Women LJ WR 7.52m → 5.50m (73 % WR).
            // Men  TJ WR 18.29m → 14.50m (79 % WR). Women TJ WR 15.67m → 11.50m (73 % WR).
            "LJ" or "LONG JUMP"   => isFemaleChallenge ? 5.50f : 6.80f,
            "TJ" or "TRIPLE JUMP" => isFemaleChallenge ? 11.50f : 14.50f,
            "HJ" or "HIGH JUMP"   => isFemaleChallenge ? 1.70f : 2.05f,
            "PV" or "POLE VAULT"  => isFemaleChallenge ? 3.90f : 5.00f,
            "JT" or "JAVELIN THROW" or "JAVELIN" => isFemaleChallenge ? 45.0f : 65.0f,
            "SP" or "SHOT PUT"    => isFemaleChallenge ? 13.50f : 16.50f,
            _               => isFemaleChallenge ? 11.75f : 10.75f,   // 100m default
        };
        state.dailyChallengeCompleted = false;
        WorldGameStateStore.Save(state);
    }

    private static void UnlockProgressionTiers(WorldGameState state)
    {
        if (state.prestige >= 6 && state.stadiumTier < 2)
        {
            state.stadiumTier = 2;
            AddInventory(state, "stadium_national_tier", 1);
        }
        if (state.prestige >= 14 && state.stadiumTier < 3)
        {
            state.stadiumTier = 3;
            AddInventory(state, "stadium_world_tier", 1);
        }
        if (state.fans >= 500 && state.sponsorLevel < 2)
        {
            state.sponsorLevel = 2;
            AddInventory(state, "sponsor_national_deal", 1);
        }
    }

    private static WorldPersonalRecordEntry GetOrCreateRecord(WorldGameState state, string eventName)
    {
        for (var i = 0; i < state.personalRecords.Count; i++)
        {
            if (string.Equals(state.personalRecords[i].eventName, eventName, System.StringComparison.OrdinalIgnoreCase))
            {
                return state.personalRecords[i];
            }
        }

        var record = new WorldPersonalRecordEntry
        {
            eventName = eventName,
            bestTime = -1f
        };
        state.personalRecords.Add(record);
        return record;
    }

    private static float GetExistingBestTime(WorldGameState state, string eventName)
    {
        for (var i = 0; i < state.personalRecords.Count; i++)
        {
            var record = state.personalRecords[i];
            if (string.Equals(record.eventName, eventName, System.StringComparison.OrdinalIgnoreCase))
            {
                return record.bestTime;
            }
        }

        return -1f;
    }

    private string UnlockRaceAchievements(WorldGameState state, float finishTime, bool isPersonalBest)
    {
        // ── Use canonical namespaced IDs so they match CareerController.SendAchievementsUpdate
        // and AchievementNotificationService dedup works across all call sites.
        // Each TryUnlockAchievement call also fires the toast via AchievementNotificationService.

        // First race ever
        if (state.racesRun == 1 && TryUnlockAchievement(state, "race.first_race", "First Steps",
            "Complete your first race", "common"))
        {
            return "First official race";
        }

        // First career win
        if (state.raceWins == 1 && TryUnlockAchievement(state, "race.first_win", "Winner",
            "Win your first race", "rare"))
        {
            return "First victory";
        }

        // First podium (place <= 3, podiumFinishes already incremented before this call)
        if (state.podiumFinishes == 1 && TryUnlockAchievement(state, "race.first_podium", "On the Podium",
            "Finish in the top 3", "common"))
        {
            return "First podium finish";
        }

        // First personal best
        if (isPersonalBest && state.personalBestsSet == 1 && TryUnlockAchievement(state, "race.first_pb", "Personal Best",
            "Set your first personal best", "common"))
        {
            return "First personal best";
        }

        // Three PBs
        if (isPersonalBest && state.personalBestsSet >= 3 && TryUnlockAchievement(state, "race.three_pbs", "Consistent Improver",
            "Set three personal bests", "rare"))
        {
            AddInventory(state, "badge_three_prs", 1);
            return "Three personal records";
        }

        // Perfect reaction (< 0.135 s — canonical AchievementId.PerfectReaction threshold)
        if (_reactionTime > 0f && _reactionTime <= 0.135f && TryUnlockAchievement(state, "race.perfect_reaction", "Lightning Start",
            "Reaction time under 0.135 s", "rare"))
        {
            AddInventory(state, "badge_lightning_start", 1);
            return "Lightning reaction";
        }

        // Rhythm master — 12 consecutive on-rhythm strides
        if (_bestTapCombo >= 12 && TryUnlockAchievement(state, "race.rhythm_master", "Rhythm Master",
            "Hit 12 consecutive on-rhythm strides", "rare"))
        {
            AddInventory(state, "badge_rhythm_master", 1);
            return "Rhythm master";
        }

        // Elite finish (track: within 0.05s of base time; field: jumped ≥ 99% of personal best distance)
        string _unchEv    = (_currentDiscipline?.Name ?? string.Empty).ToUpperInvariant();
        bool   _isFieldAch = IsFieldDiscipline(_unchEv);
        bool eliteFinishCondition = _isFieldAch
            ? (_eventPersonalBest > 0f && finishTime >= _eventPersonalBest * 0.99f)
            : finishTime <= _baseRunDurationSeconds + 0.05f;
        if (eliteFinishCondition && TryUnlockAchievement(state, "race.elite_finish", "Elite Finish",
            "Finish within 0.05s of your personal target", "rare"))
        {
            AddInventory(state, "kit_elite_finish", 1);
            return "Elite finish";
        }

        // Headwind PB — ran a personal best against a strong headwind
        if (_windMetersPerSecond < -1.5f && isPersonalBest && TryUnlockAchievement(state, "race.headwind_pb", "Into the Wind",
            "Set a personal best against a headwind > 1.5 m/s", "epic"))
        {
            AddInventory(state, "badge_headwind_pr", 1);
            return "Headwind personal record";
        }

        // National stage — competed in a stadium with tier ≥ 2
        if (state.stadiumTier >= 2 && TryUnlockAchievement(state, "career.national_stage", "National Stage",
            "Compete in a national-tier stadium", "rare"))
        {
            return "National stage unlocked";
        }

        // Training/challenge streak
        if (state.challengeStreak >= 3 && TryUnlockAchievement(state, "training.streak_3", "On a Roll",
            "Complete daily challenges 3 days in a row", "common"))
        {
            AddInventory(state, "badge_daily_streak", 1);
            return "Three day challenge streak";
        }

        // 5 wins
        if (state.raceWins >= 5 && TryUnlockAchievement(state, "race.five_wins", "Five Wins",
            "Win five races in your career", "rare"))
        {
            AddInventory(state, "badge_five_wins", 1);
            return "Five race wins";
        }

        // Three gold medals
        if (state.goldMedals >= 3 && TryUnlockAchievement(state, "race.three_golds", "Hat-Trick",
            "Win three gold medals", "rare"))
        {
            AddInventory(state, "badge_three_golds", 1);
            return "Three gold medals";
        }

        // Fan milestones — check after race because fans are updated before this call
        if (state.fans >= 10_000 && TryUnlockAchievement(state, "career.fans_10000", "World Icon",
            "Grow your fanbase to 10,000", "epic"))
        {
            return "10,000 fans";
        }
        if (state.fans >= 1_000 && TryUnlockAchievement(state, "career.fans_1000", "Fan Favourite",
            "Grow your fanbase to 1,000", "rare"))
        {
            return "1,000 fans";
        }

        // Sub-10 / Sub-10.50 for 100m (gender-differentiated)
        string disciplineName = _currentDiscipline?.Name ?? state.focusEvent ?? "100m";
        bool isFemaleAth = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        if (string.Equals(disciplineName, "100m", System.StringComparison.OrdinalIgnoreCase))
        {
            if (!isFemaleAth && finishTime < 10.0f
                && TryUnlockAchievement(state, "race.sub_10", "Sub-10", "Run 100 m in under 10 seconds", "legendary"))
                return "Sub-10 seconds!";

            // Women's equivalent: sub-10.50s is world-record territory for women
            if (isFemaleAth && finishTime < 10.50f
                && TryUnlockAchievement(state, "race.sub_1050", "Sub-10.50", "Run 100 m in under 10.50 s — world-record territory for women!", "legendary"))
                return "Sub-10.50 seconds!";
        }

        // Sub-44 / Sub-47.60 for 400m (gender-differentiated)
        if (string.Equals(disciplineName, "400m", System.StringComparison.OrdinalIgnoreCase))
        {
            if (!isFemaleAth && finishTime < 44.0f
                && TryUnlockAchievement(state, "race.sub_44", "Sub-44", "Run 400 m in under 44 seconds", "legendary"))
                return "Sub-44 seconds!";

            // Women's equivalent: sub-47.60s equals the women's 400m world record
            if (isFemaleAth && finishTime < 47.60f
                && TryUnlockAchievement(state, "race.sub_4760", "Sub-47.60", "Run 400 m in under 47.60 s — world-record territory for women!", "legendary"))
                return "Sub-47.60 seconds!";
        }

        // Sub-1:50 / Sub-1:58 for 800m (gender-differentiated)
        // Men's 800m WR: 1:40.91 (100.91s). Sub-1:50 = 110s — elite but sub-WR target.
        // Women's 800m WR: 1:53.28 (113.28s). Sub-1:58 = 118s.
        if (string.Equals(disciplineName, "800m", System.StringComparison.OrdinalIgnoreCase))
        {
            if (!isFemaleAth && finishTime < 110.0f
                && TryUnlockAchievement(state, "race.sub_110", "Sub-1:50", "Run 800 m in under 1 min 50 s", "legendary"))
                return "Sub 1:50!";

            if (isFemaleAth && finishTime < 118.0f
                && TryUnlockAchievement(state, "race.sub_118", "Sub-1:58", "Run 800 m in under 1 min 58 s — world-record territory for women!", "legendary"))
                return "Sub 1:58!";
        }

        // Sub-3:40 / Sub-4:00 for 1500m (gender-differentiated)
        // Men's 1500m WR: 3:26.00 (206s). Sub-3:40 = 220s — elite but sub-WR target.
        // Women's 1500m WR: 3:50.07 (230.07s). Sub-4:00 = 240s.
        if (string.Equals(disciplineName, "1500m", System.StringComparison.OrdinalIgnoreCase))
        {
            if (!isFemaleAth && finishTime < 220.0f
                && TryUnlockAchievement(state, "race.sub_220", "Sub-3:40", "Run 1500 m in under 3 min 40 s", "legendary"))
                return "Sub 3:40!";

            if (isFemaleAth && finishTime < 240.0f
                && TryUnlockAchievement(state, "race.sub_240", "Sub-4:00", "Run 1500 m in under 4 min — sub-4-minute mile territory!", "legendary"))
                return "Sub 4:00!";
        }

        return string.Empty;
    }

    /// <summary>
    /// Checks and unlocks field-event distance milestone achievements.
    /// Called once per valid (non-foul) attempt from <see cref="OnFieldAttemptCompleted"/>.
    /// </summary>
    private void CheckFieldEventAchievements(WorldGameState state, float distance)
    {
        string discName = _currentDiscipline?.Name ?? state.focusEvent ?? string.Empty;
        string discN    = discName.ToUpperInvariant();

        bool isLJ = discN == "LJ" || discN == "LONG JUMP";
        bool isTJ = discN == "TJ" || discN == "TRIPLE JUMP";

        // Determine gender once — women use different legendary thresholds (women's WR territory).
        bool isFemaleField = string.Equals(state?.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);

        if (isLJ)
        {
            // Use plain if (not else-if) so all eligible milestones unlock simultaneously
            // (e.g. a first jump of 8.20m grants 6m + 7m + 8m achievements at once).
            if (distance >= 6.00f) TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.LjSixMetres,
                "6 Metres!", "Jump 6.00 m or beyond in the Long Jump.", "rare");
            if (distance >= 7.00f) TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.LjSevenMetres,
                "7 Metres!", "Jump 7.00 m or beyond in the Long Jump.", "epic");
            // Legendary: women → 7.50m (near women's WR 7.52m); men → 8.00m (near men's WR 8.95m).
            if (isFemaleField && distance >= 7.50f) TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.LjSevenFifty,
                "7.50 Metres!", "Jump 7.50 m or beyond — women's world-record territory!", "legendary");
            if (!isFemaleField && distance >= 8.00f) TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.LjEightMetres,
                "8 Metres!", "Jump 8.00 m or beyond in the Long Jump.", "legendary");
        }
        else if (isTJ)
        {
            if (distance >= 12.00f) TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.TjTwelveMetres,
                "12 Metres!", "Jump 12.00 m or beyond in the Triple Jump.", "rare");
            if (distance >= 15.00f) TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.TjFifteenMetres,
                "15 Metres!", "Jump 15.00 m or beyond in the Triple Jump.", "epic");
            // Legendary: women → 15.60m (near women's WR 15.67m); men → 18.00m (near men's WR 18.29m).
            if (isFemaleField && distance >= 15.60f) TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.TjFifteenSixty,
                "15.60 Metres!", "Jump 15.60 m or beyond — women's world-record territory!", "legendary");
            if (!isFemaleField && distance >= 18.00f) TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.TjEighteenMetres,
                "18 Metres!", "Jump 18.00 m in the Triple Jump — world-record territory!", "legendary");
        }

        // Field world record — use same gender flag computed above.
        float wrBaseline = WorldRecordRegistry.GetBaselineWR(discName, isFemaleField);
        if ((isLJ || isTJ) && wrBaseline > 0f && distance > wrBaseline)
        {
            TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.FieldWorldRecord,
                "Field World Record!", $"Break the world record in {discName}!", "legendary");
        }
    }

    /// <summary>
    /// Checks and unlocks the "foul-free session" achievement after a complete field event.
    /// Call at the end of ApplyRaceProgression when focusEvent is LJ/TJ.
    /// </summary>
    private void CheckFieldFoulFreeAchievement(WorldGameState state)
    {
        if (!_hadFoulAttempt && _validJumpAttempts >= 1)
        {
            TryUnlockAchievement(state,
                AchievementNotificationService.AchievementId.FieldFoulFree,
                "Clean Landing Zone",
                "Complete a field event session without a single foul.", "rare");
        }
    }

    /// <summary>
    /// Persists an achievement to state.achievements and fires the
    /// AchievementNotificationService toast + inventory key (for cross-session dedup).
    /// Returns false (and does nothing) if the achievement was already unlocked.
    /// </summary>
    private static bool TryUnlockAchievement(WorldGameState state, string achievementId, string title,
        string description, string rarity = "common")
    {
        // Check state.achievements (persisted across sessions via save)
        for (var i = 0; i < state.achievements.Count; i++)
        {
            if (state.achievements[i].achievementId == achievementId)
                return false;
        }

        // Check AchievementNotificationService's in-session dedup set
        // (catches unlocks from other call sites that share the same namespaced ID)
        var svc = RunCyra.Career.AchievementNotificationService.Instance;
        if (svc != null)
        {
            // TryUnlock handles its own dedup; if it returns without queuing a notification
            // the achievement was already known — but we still want to persist it in state.
            svc.TryUnlock(achievementId, title, description, rarity);
        }

        // Persist to state so achievements survive save/load
        state.achievements.Add(new WorldAchievementEntry
        {
            achievementId  = achievementId,
            label          = title,
            unlockedSeason = state.season,
            unlockedWeek   = state.seasonWeek,
        });

        // Register in 3D Trophy Showcase Room
        TrophyRoomManager.Instance?.RegisterUnlock(achievementId, title, description, rarity);

        return true;
    }

    /// <summary>Converts stat level-up list to a JSON-serialisable List&lt;object&gt;.</summary>
    private static List<object> BuildStatLevelUpsPayload(
        List<(AthleteXPService.Stat stat, int newLevel)> levelUps)
    {
        var result = new List<object>();
        if (levelUps == null) return result;
        foreach (var (stat, lv) in levelUps)
        {
            result.Add(new Dictionary<string, object>
            {
                ["stat"]     = stat.ToString(),
                ["newLevel"] = lv,
            });
        }
        return result;
    }

    private static void AddInventory(WorldGameState state, string itemId, int quantity)
    {
        for (var i = 0; i < state.inventory.Count; i++)
        {
            if (state.inventory[i].itemId == itemId)
            {
                state.inventory[i].quantity += quantity;
                return;
            }
        }

        state.inventory.Add(new WorldInventoryEntry
        {
            itemId = itemId,
            quantity = quantity
        });
    }


}
