using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// Career Controller — MonoBehaviour that routes Flutter game-mode messages
/// to the appropriate Unity services and returns results.
///
/// Attach to a DontDestroyOnLoad GameObject alongside AppLifecycleManager.
/// Call SetState() once state is loaded (AppLifecycleManager does this).
///
/// Inbound message types handled (Flutter → Unity):
///   start_meet         → MeetProgressionService.StartMeet
///   start_training     → TrainingMinigameService.ResolveOutcome (auto-score)
///   advance_week       → WeeklyProgressionService.AdvanceWeek
///   sign_sponsor       → Sets currentContractId in WorldGameState
///   shop_purchase      → Deducts coins, records owned item, auto-equips, sends shop_result
///   shop_equip         → Records equipped item, sends shop_result with ownedIds/equippedIds
///   shop_unequip       → Removes equipped item, sends shop_result with updated equippedIds
///   request_shop_state → Sends shop_state with coins, prestige, ownedIds, equippedIds
///   claim_challenge    → Marks challenge complete, grants reward XP + coins
///   character_create   → Bootstraps new athlete from character creation choices
///   upgrade_facility   → Upgrades gym/recovery/lab/etc by one level (costs coins)
///   request_state      → Re-sends full state_update to Flutter
/// </summary>
public class CareerController : MonoBehaviour
{
    // ── Serialisable message struct (Unity JsonUtility) ────────────────────────
#pragma warning disable 0649
    [Serializable]
    private struct CareerMessage
    {
        public string type;
        // meet
        public string meetId;
        public string round;
        public int    heat;
        public int    lane;
        // training
        public string trainingType;
        // sponsor
        public string contractId;
        // shop
        public string itemId;
        public string category;
        public int    cost;
        // challenge
        public string challengeId;
        public string challengeType;
        // character creation
        public string athleteName;
        public string gender;
        public string bodyType;
        public string focusEvent;
        public int    skinToneIndex;
        public string hairStyle;
        public string kitColorHex;
        // facility upgrade
        public string facilityId;
        // genetics
        public int    actn3Level;
        public int    pparLevel;
        public int    mct1Level;
        public int    aceLevel;
        public int    mstnLevel;
        public int    rnaShards;
        public int    glycogenCores;
        public int    talentPoints;
    }
#pragma warning restore 0649

    // ── State ──────────────────────────────────────────────────────────────────
    private static WorldGameState _state;
    private System.Random _rng;

    // ── Lifecycle ──────────────────────────────────────────────────────────────
    void Awake()
    {
        _rng = new System.Random();
        RunCyra.Bridge.FlutterBridgeController.OnFlutterRawMessage += HandleRaw;
        RunCyra.Career.AchievementNotificationService.OnAchievementUnlocked += PersistAchievement;
    }

    void OnDestroy()
    {
        RunCyra.Bridge.FlutterBridgeController.OnFlutterRawMessage -= HandleRaw;
        RunCyra.Career.AchievementNotificationService.OnAchievementUnlocked -= PersistAchievement;
    }

    /// <summary>
    /// Persists a freshly-unlocked achievement to inventory so it survives app restart.
    /// Key: "ach_{achievementId}", quantity=1.
    /// SetState() reads these back and feeds them to AchievementNotificationService.LoadUnlockedIds().
    /// </summary>
    private void PersistAchievement(string achievementId)
    {
        if (_state == null) return;
        SetInventory($"ach_{achievementId}", 1);
        WorldGameStateStore.Save(_state);
    }

    /// <summary>Called by AppLifecycleManager once state is loaded and validated.</summary>
    public static void SetState(WorldGameState state)
    {
        _state = state;
        // Restore achievement unlock set so toasts don't re-fire after restart.
        // Collect IDs from BOTH sources:
        //   1. inventory "ach_*" keys — written by PersistAchievement (new path since v5+)
        //   2. state.achievements list — written by old TryUnlockAchievement path (legacy saves)
        var ids = new System.Collections.Generic.HashSet<string>();
        foreach (var e in state.inventory)
            if (e.itemId.StartsWith("ach_") && e.quantity == 1) ids.Add(e.itemId.Substring(4));
        foreach (var a in state.achievements)
            if (!string.IsNullOrEmpty(a.achievementId)) ids.Add(a.achievementId);
        RunCyra.Career.AchievementNotificationService.LoadUnlockedIds(ids);
    }

    // ── Raw message handler ────────────────────────────────────────────────────
    private void HandleRaw(string json)
    {
        if (_state == null) return;

        CareerMessage msg;
        try { msg = JsonUtility.FromJson<CareerMessage>(json); }
        catch (Exception e)
        {
            GameLog.Warn($"[CareerController] JSON parse error: {e.Message}\n{json}");
            return;
        }

        GameLog.Log($"[CareerController] ← {msg.type}");

        switch (msg.type)
        {
            case "start_meet":       HandleStartMeet(msg);       break;
            case "start_training":   HandleStartTraining(msg);   break;
            case "advance_week":     HandleAdvanceWeek();        break;
            case "sign_sponsor":     HandleSignSponsor(msg);     break;
            case "shop_purchase":      HandleShopPurchase(msg);     break;
            case "shop_equip":         HandleShopEquip(msg);        break;
            case "shop_unequip":       HandleShopUnequip(msg);      break;
            case "request_shop_state": HandleRequestShopState();    break;
            case "claim_challenge":  HandleClaimChallenge(msg);  break;
            case "character_create": HandleCharacterCreate(msg); break;
            case "upgrade_facility":  HandleUpgradeFacility(msg); break;
            case "request_state":        SendStateUpdate();          break;
            case "reset_talents":        HandleResetTalents();       break;
            case "request_calendar":     SendCalendarUpdate();       break;
            case "request_stats":        SendStatsUpdate();          break;
            case "request_rivals":       SendRivalsUpdate();         break;
            case "request_achievements": SendAchievementsUpdate();   break;
            case "request_challenges":   SendChallengesUpdate();     break;
            case "request_coach_advice": SendCoachAdvice();          break;
            case "update_genetics":      HandleUpdateGenetics(msg);  break;
            case "request_genetic_profile": SendGeneticProfile();    break;
        }
    }

    // ── start_meet ─────────────────────────────────────────────────────────────
    private void HandleStartMeet(CareerMessage msg)
    {
        var meetId = string.IsNullOrEmpty(msg.meetId) ? _state.activeMeetId : msg.meetId;
        if (string.IsNullOrEmpty(meetId)) return;

        // StartMeet internally sends meet_lobby to Flutter
        MeetProgressionService.StartMeet(_state, meetId, msg.round ?? "final", _rng);
        WorldGameStateStore.Save(_state);
    }

    // ── start_training ─────────────────────────────────────────────────────────
    private void HandleStartTraining(CareerMessage msg)
    {
        var typeStr = msg.trainingType ?? "sprint_intervals";
        var ttype = ParseTrainingType(typeStr);

        // Check if affordable
        if (!TrainingMinigameService.CanAfford(_state, ttype))
        {
            GameLog.Log($"[CareerController] Training {typeStr} not affordable");
            return;
        }

        // Instantiate playable mini-game UI
        var minigameGo = new GameObject("TrainingMinigameUI");
        var controller = minigameGo.AddComponent<RunCyra.Stadium.TrainingMinigameUIController>();
        controller.OnGameFinished = (score) =>
        {
            // Apply equipment XP multiplier (wearables, training shoes, nutrition, etc.)
            float equipXpMult = RunCyra.Career.EquipmentStatService.GetEquipmentStats(_state).xpMult;
            var result = TrainingMinigameService.ResolveOutcome(_state, ttype, score, equipXpMult, _rng);

            // Send result to Flutter.
            // Key names match TrainingOutcome struct fields and the Flutter TrainingScreen listener.
            var dict = new Dictionary<string, object>
            {
                ["type"]              = "training_complete",   // Flutter listens for this type
                ["trainingType"]      = typeStr,
                ["miniGameScore"]     = result.miniGameScore,
                ["xpGained"]          = result.xpGained,
                ["energyAfter"]       = result.energyAfter,
                ["trainingLoadAfter"] = result.trainingLoadAfter,
                ["moraleAfter"]       = result.moraleAfter,
                ["injuryOccurred"]    = result.injuryOccurred,
                ["injuryType"]        = result.injuryType ?? "",
                ["injuryStatus"]      = _state.injuryStatus ?? "healthy",
                ["coachFeedback"]     = result.coachFeedback ?? "",
                ["coins"]             = _state.coins,
            };
            RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
                "training_complete", RunCyra.Core.MiniJSONHelper.Serialize(dict));

            WorldGameStateStore.Save(_state);
            EvaluateChallengesAfterTraining();
            GameLog.Log($"[CareerController] Training {typeStr} → score={score} xp={result.xpGained}");
        };
    }

    // ── Training challenge evaluation ──────────────────────────────────────────
    private void EvaluateChallengesAfterTraining()
    {
        if (_state == null) return;

        long daySeed  = System.DateTime.UtcNow.Ticks / System.TimeSpan.TicksPerDay;
        long weekSeed = daySeed / 7;
        int  todayInt = (int)daySeed;
        int  weekInt  = (int)weekSeed;

        // Validate claimed flags against current day/week seed (mirrors EvaluateChallengesAfterRace fix).
        int storedDailyDay  = GetStaticInventory(_state, "challenge_daily_day");
        int storedWeeklyDay = GetStaticInventory(_state, "challenge_weekly_day");

        // Mark train_session (daily) as completed today — only block if claimed THIS day.
        bool trainDailyClaimed = storedDailyDay == todayInt
                              && GetStaticInventory(_state, "challenge_claimed_train_session") == 1;
        if (!trainDailyClaimed)
            SetStaticInventory(_state, "challenge_progress_train_session", todayInt);

        // Increment weekly training session counter — track via inventory
        string sessKey     = "training_sessions_this_week";
        string weekTracker = "training_sessions_week_seed";
        int    storedSeed  = GetStaticInventory(_state, weekTracker);
        int    sessions    = storedSeed == weekInt ? GetStaticInventory(_state, sessKey) : 0;
        sessions++;
        SetStaticInventory(_state, weekTracker, weekInt);
        SetStaticInventory(_state, sessKey, sessions);

        // train_4_sessions: reached 4 in this calendar week — only block if claimed THIS week.
        bool train4Claimed = storedWeeklyDay == weekInt
                          && GetStaticInventory(_state, "challenge_claimed_train_4_sessions") == 1;
        if (sessions >= 4 && !train4Claimed)
            SetStaticInventory(_state, "challenge_progress_train_4_sessions", weekInt);

        WorldGameStateStore.Save(_state);
        GameLog.Log($"[CareerController] Training challenge eval — session #{sessions} this week");
    }

    // ── advance_week ───────────────────────────────────────────────────────────
    private void HandleAdvanceWeek()
    {
        var result = WeeklyProgressionService.AdvanceWeek(_state, _rng);
        // week_advance bridge message sent inside AdvanceWeek

        if (result.seasonComplete)
        {
            // EndSeason handles promotion/relegation, calendar rebuild, season_end bridge message
            SeasonProgressionService.EndSeason(_state, _rng);
        }

        // Send a full state_update so Flutter gets nationalRank, currentTier,
        // stat levels, and currentContractId which week_advance payload omits.
        SendStateUpdate();

        WorldGameStateStore.Save(_state);
    }

    // ── sign_sponsor ───────────────────────────────────────────────────────────
    private void HandleSignSponsor(CareerMessage msg)
    {
        var contractId = msg.contractId ?? "";
        if (string.IsNullOrEmpty(contractId)) return;

        _state.currentContractId = contractId;
        int duration = contractId switch
        {
            "sponsor_local_deal"    => 8,
            "sponsor_national_deal" => 12,
            "sponsor_world_deal"    => 16,
            _                       => 8,
        };
        SetInventory("contract_weeks_remaining", duration);

        var dict = new Dictionary<string, object>
        {
            ["type"]       = "sponsor_signed",
            ["contractId"] = contractId,
            ["weeksLeft"]  = duration,
            ["coins"]      = _state.coins,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "sponsor_signed", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        WorldGameStateStore.Save(_state);
        GameLog.Log($"[CareerController] Sponsor signed: {contractId}");
    }

    // ── shop_purchase ──────────────────────────────────────────────────────────
    private void HandleShopPurchase(CareerMessage msg)
    {
        if (string.IsNullOrEmpty(msg.itemId)) return;

        var item = RunCyra.Career.EquipmentStatService.FindById(msg.itemId);
        if (item == null)
        {
            SendShopRejected(msg.itemId, "Unknown item");
            return;
        }

        if (GetInventory($"item_owned_{item.id}") > 0)
        {
            SendShopRejected(item.id, "Item already owned");
            return;
        }

        if (_state.prestige < item.unlockPrestige)
        {
            SendShopRejected(item.id, "Insufficient prestige");
            return;
        }

        if (item.cost < 0 || (item.cost == 0 && item.unlockPrestige <= 0))
        {
            SendShopRejected(item.id, "Item not purchasable");
            return;
        }

        int authoritativeCost = item.cost;
        string authoritativeCategory = item.category;

        if (_state.coins < authoritativeCost)
        {
            SendShopRejected(item.id, "Not enough coins");
            return;
        }

        _state.coins -= authoritativeCost;
        SetInventory($"item_owned_{item.id}", 1);

        // Auto-equip on purchase — also set equipped flag.
        SetInventory($"item_equipped_{item.id}", 1);
        // Keep category slot for simulation lookups.
        if (!string.IsNullOrEmpty(authoritativeCategory))
            SetInventory($"equipped_cat_{authoritativeCategory}", item.id.GetHashCode());

        // Send authoritative shop state back to Flutter.
        var dict = BuildShopResultPayload(item.id, "purchased");
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "shop_result", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        // Evaluate 'spend_coins' challenge: any purchase of 100+ coins counts.
        if (authoritativeCost >= 100)
        {
            long daySeed   = System.DateTime.UtcNow.Ticks / System.TimeSpan.TicksPerDay;
            int  todayInt  = (int)daySeed;
            // Only block progress if claimed THIS day (not a stale flag from a previous day).
            int storedDailyDay = GetInventory("challenge_daily_day");
            bool claimedToday  = storedDailyDay == todayInt
                              && GetInventory("challenge_claimed_spend_coins") == 1;
            if (!claimedToday)
                SetInventory("challenge_progress_spend_coins", todayInt);
        }

        WorldGameStateStore.Save(_state);
    }

    private void SendShopRejected(string itemId, string error)
    {
        var reject = BuildShopResultPayload(itemId ?? "", "rejected");
        reject["error"] = error;
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "shop_result", RunCyra.Core.MiniJSONHelper.Serialize(reject));
    }

    // ── shop_equip ─────────────────────────────────────────────────────────────
    private void HandleShopEquip(CareerMessage msg)
    {
        if (string.IsNullOrEmpty(msg.itemId)) return;

        var item = RunCyra.Career.EquipmentStatService.FindById(msg.itemId);
        if (item == null)
        {
            SendShopRejected(msg.itemId, "Unknown item");
            return;
        }

        if (GetInventory($"item_owned_{item.id}") <= 0)
        {
            SendShopRejected(item.id, "Item not owned");
            return;
        }

        SetInventory($"item_equipped_{item.id}", 1);
        // Category-slot lookup for simulation (EquipmentStatService).
        if (!string.IsNullOrEmpty(item.category))
            SetInventory($"equipped_cat_{item.category}", item.id.GetHashCode());

        var dict = BuildShopResultPayload(item.id, "equipped");
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "shop_result", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        WorldGameStateStore.Save(_state);
        WorldRuntimeEnhancer.RefreshAllActiveAthletes(_state);
    }

    // ── shop_unequip ───────────────────────────────────────────────────────────
    private void HandleShopUnequip(CareerMessage msg)
    {
        if (string.IsNullOrEmpty(msg.itemId)) return;

        SetInventory($"item_equipped_{msg.itemId}", 0);
        if (!string.IsNullOrEmpty(msg.category))
            SetInventory($"equipped_cat_{msg.category}", 0);

        var dict = BuildShopResultPayload(msg.itemId, "unequipped");
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "shop_result", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        WorldGameStateStore.Save(_state);
        WorldRuntimeEnhancer.RefreshAllActiveAthletes(_state);
    }

    // ── request_shop_state ─────────────────────────────────────────────────────
    private void HandleRequestShopState()
    {
        var payload = BuildShopStatePayload();
        payload["type"] = "shop_state";
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "shop_state", RunCyra.Core.MiniJSONHelper.Serialize(payload));
    }

    // ── Shop helpers ───────────────────────────────────────────────────────────
    private Dictionary<string, object> BuildShopResultPayload(string itemId, string action)
    {
        var dict = BuildShopStatePayload();
        dict["type"]   = "shop_result";
        dict["itemId"] = itemId;
        dict["action"] = action;
        return dict;
    }

    private Dictionary<string, object> BuildShopStatePayload()
    {
        var ownedIds    = new List<object>();
        var equippedIds = new List<object>();

        if (_state?.inventory != null)
        {
            foreach (var entry in _state.inventory)
            {
                if (entry.quantity <= 0) continue;
                if (entry.itemId.StartsWith("item_owned_"))
                    ownedIds.Add(entry.itemId.Substring("item_owned_".Length));
                else if (entry.itemId.StartsWith("item_equipped_"))
                    equippedIds.Add(entry.itemId.Substring("item_equipped_".Length));
            }
        }

        return new Dictionary<string, object>
        {
            ["type"]      = "shop_state",
            ["coins"]     = _state?.coins ?? 0,
            ["prestige"]  = _state?.prestige ?? 0,
            ["ownedIds"]  = ownedIds,
            ["equippedIds"] = equippedIds,
        };
    }

    // ── claim_challenge ────────────────────────────────────────────────────────
    private void HandleClaimChallenge(CareerMessage msg)
    {
        if (string.IsNullOrEmpty(msg.challengeId))
        {
            GameLog.Warn("[CareerController] Ignoring claim_challenge without challengeId");
            return;
        }

        if (!TryGetChallengeRewards(msg.challengeId, out bool isWeekly, out int xpReward, out int coinReward))
        {
            GameLog.Warn($"[CareerController] Unknown challengeId '{msg.challengeId}' — claim rejected");
            return;
        }

        // Verify challenge completion and prevent replays within the active UTC day/week seed.
        long daySeed  = System.DateTime.UtcNow.Ticks / System.TimeSpan.TicksPerDay;
        long weekSeed = daySeed / 7;
        int  expectedSeed = isWeekly ? (int)weekSeed : (int)daySeed;
        string daySeedKey = isWeekly ? "challenge_weekly_day" : "challenge_daily_day";

        if (GetInventory($"challenge_progress_{msg.challengeId}") != expectedSeed)
        {
            GameLog.Warn($"[CareerController] Challenge '{msg.challengeId}' not completed for seed {expectedSeed} — claim rejected");
            return;
        }

        bool alreadyClaimed =
            GetInventory($"challenge_claimed_seed_{msg.challengeId}") == expectedSeed ||
            (GetInventory(daySeedKey) == expectedSeed && GetInventory($"challenge_claimed_{msg.challengeId}") == 1);
        if (alreadyClaimed)
        {
            GameLog.Warn($"[CareerController] Challenge '{msg.challengeId}' already claimed for seed {expectedSeed} — replay rejected");
            return;
        }

        SetInventory($"challenge_claimed_{msg.challengeId}", 1);
        SetInventory($"challenge_claimed_seed_{msg.challengeId}", expectedSeed);
        SetInventory(daySeedKey, expectedSeed);

        AthleteXPService.ApplyDailyChallengeXP(_state, xpReward);
        _state.coins += coinReward;

        var dict = new Dictionary<string, object>
        {
            ["type"]        = "challenge_claimed",
            ["challengeId"] = msg.challengeId,
            ["xpGained"]    = xpReward,
            ["coinsGained"] = coinReward,
            ["coins"]       = _state.coins,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "challenge_claimed", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        WorldGameStateStore.Save(_state);
    }

    // ── upgrade_facility ───────────────────────────────────────────────────────
    /// <summary>
    /// Upgrades a named facility by one level (max 4) if the player can afford it.
    ///
    /// facilityId values match WorldGameState field names without the "Level" suffix:
    ///   gym, recovery, lab, coachOffice, nutritionCenter, travelOffice, mediaCenter
    ///
    /// Upgrade costs (per level 1→2, 2→3, 3→4): 500 / 1200 / 2500 coins.
    /// </summary>
    private void HandleUpgradeFacility(CareerMessage msg)
    {
        var facilityId = msg.facilityId ?? "";
        if (string.IsNullOrEmpty(facilityId)) return;

        // Resolve current level from state field
        int currentLevel = facilityId switch
        {
            "gym"             => _state.gymLevel,
            "recovery"        => _state.recoveryLevel,
            "lab"             => _state.labLevel,
            "coachOffice"     => _state.coachOfficeLevel,
            "nutritionCenter" => _state.nutritionCenterLevel,
            "travelOffice"    => _state.travelOfficeLevel,
            "mediaCenter"     => _state.mediaCenterLevel,
            _                 => -1,
        };

        if (currentLevel < 0)
        {
            GameLog.Warn($"[CareerController] Unknown facilityId: {facilityId}");
            return;
        }

        if (currentLevel >= 4)
        {
            GameLog.Log($"[CareerController] {facilityId} already at max level");
            return;
        }

        int upgradeCost = currentLevel switch
        {
            1 => 500,
            2 => 1200,
            3 => 2500,
            _ => int.MaxValue,
        };

        if (_state.coins < upgradeCost)
        {
            GameLog.Log($"[CareerController] Upgrade {facilityId} too expensive ({upgradeCost} > {_state.coins})");
            return;
        }

        _state.coins -= upgradeCost;
        int newLevel = currentLevel + 1;

        // Apply upgrade to the matching state field
        switch (facilityId)
        {
            case "gym":             _state.gymLevel             = newLevel; break;
            case "recovery":        _state.recoveryLevel        = newLevel; break;
            case "lab":             _state.labLevel             = newLevel; break;
            case "coachOffice":     _state.coachOfficeLevel     = newLevel; break;
            case "nutritionCenter": _state.nutritionCenterLevel = newLevel; break;
            case "travelOffice":    _state.travelOfficeLevel    = newLevel; break;
            case "mediaCenter":     _state.mediaCenterLevel     = newLevel; break;
        }

        var dict = new Dictionary<string, object>
        {
            ["type"]       = "facility_upgraded",
            ["facilityId"] = facilityId,
            ["newLevel"]   = newLevel,
            ["coins"]      = _state.coins,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "facility_upgraded", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        WorldGameStateStore.Save(_state);
        GameLog.Log($"[CareerController] Facility {facilityId} upgraded to level {newLevel}");
    }

    // ── character_create ───────────────────────────────────────────────────────
    private void HandleCharacterCreate(CareerMessage msg)
    {
        _state.athleteName        = string.IsNullOrEmpty(msg.athleteName) ? "Athlete"  : msg.athleteName;
        _state.runnerGender       = string.IsNullOrEmpty(msg.gender)      ? "male"     : msg.gender;
        _state.runnerBodyType     = string.IsNullOrEmpty(msg.bodyType)    ? "sprinter" : msg.bodyType;
        _state.focusEvent         = string.IsNullOrEmpty(msg.focusEvent)  ? "100m"     : msg.focusEvent;
        _state.runnerSkinToneIndex= msg.skinToneIndex;
        _state.runnerHairStyle    = string.IsNullOrEmpty(msg.hairStyle)   ? "short"    : msg.hairStyle;
        // kitColorHex arrives as "#RRGGBB" — convert to ARGB int
        if (!string.IsNullOrEmpty(msg.kitColorHex) &&
            uint.TryParse(msg.kitColorHex.TrimStart('#'), System.Globalization.NumberStyles.HexNumber, null, out uint rgb))
            _state.runnerKitColorValue = unchecked((int)(0xFF000000 | rgb));
        else
            _state.runnerKitColorValue = unchecked((int)0xFF2ED6FF); // default cyan

        // Initialise career counters
        _state.season       = 1;
        _state.seasonWeek   = 1;
        _state.energy       = 100;
        _state.morale       = 80;
        _state.coins        = 500;
        _state.fans         = 0;
        _state.prestige     = 0;
        _state.injuryStatus = "healthy";
        _state.trainingLoad = 0;
        _state.racesRun     = 0;

        // Ensure stat XP entries exist in inventory (AthleteXPService reads them)
        foreach (var key in new[] { "xp_speed", "xp_endurance", "xp_strength", "xp_technique", "xp_mental" })
        {
            bool exists = false;
            foreach (var e in _state.inventory) if (e.itemId == key) { exists = true; break; }
            if (!exists) _state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = 0 });
        }

        // Build initial season calendar
        SeasonProgressionService.BuildSeasonCalendarInternal(_state);

        // Validate and save
        SaveMigrationService.Validate(_state);
        WorldGameStateStore.Save(_state);
        SendStateUpdate();

        GameLog.Log($"[CareerController] Character created: {_state.athleteName} / {_state.focusEvent}");
    }

    // ── request_state → state_update ──────────────────────────────────────────
    private void SendStateUpdate()
    {
        if (_state == null) return;

        string tier = SeasonProgressionService.GetCurrentTier(_state);

        var dict = new Dictionary<string, object>
        {
            ["type"]          = "state_update",
            ["season"]        = _state.season,
            ["seasonWeek"]    = _state.seasonWeek,
            ["fans"]          = _state.fans,
            ["coins"]         = _state.coins,
            ["prestige"]      = _state.prestige,
            ["energy"]        = _state.energy,
            ["morale"]        = _state.morale,
            ["trainingLoad"]  = _state.trainingLoad,
            ["injuryStatus"]  = _state.injuryStatus ?? "healthy",
            ["currentTier"]   = tier,
            ["athleteName"]   = _state.athleteName ?? "Athlete",
            ["focusEvent"]    = _state.focusEvent ?? "100m",
            ["nextMeetId"]    = _state.nextMeetId ?? "",
            ["activeMeetId"]  = _state.activeMeetId ?? "",
            ["speedLevel"]    = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Speed),
            ["enduranceLevel"]= AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Endurance),
            ["strengthLevel"] = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Strength),
            ["techniqueLevel"]= AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Technique),
            ["mentalLevel"]   = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.MentalFocus),
            ["nationalRank"]  = _state.nationalRank > 0
                                    ? _state.nationalRank
                                    : LeaderboardService.EstimateNationalRank(
                                          _state.focusEvent ?? "100m", GetPlayerPBSeconds(),
                                          string.Equals(_state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase)),
            ["worldRank"]         = _state.worldRank,
            ["raceWins"]          = _state.raceWins,
            ["racesRun"]          = _state.racesRun,
            ["currentContractId"] = _state.currentContractId ?? "",
            ["rnaShards"]         = _state.rnaShards,
            ["glycogenCores"]     = _state.glycogenCores,
            ["talentPoints"]      = _state.talentPoints,
            ["actn3Level"]        = _state.actn3Level,
            ["pparLevel"]         = _state.pparLevel,
            ["mct1Level"]         = _state.mct1Level,
            ["aceLevel"]          = _state.aceLevel,
            ["mstnLevel"]         = _state.mstnLevel,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "state_update", RunCyra.Core.MiniJSONHelper.Serialize(dict));
    }

    // ── request_stats → stats_data ────────────────────────────────────────────
    private void SendStatsUpdate()
    {
        if (_state == null) return;

        string tier = SeasonProgressionService.GetCurrentTier(_state);

        // Compute per-stat XP within the current level (not total XP)
        int StatXPInLevel(AthleteXPService.Stat stat)
        {
            int xp = AthleteXPService.TotalXPForStat(_state, stat);
            int level = 1;
            while (level < AthleteXPService.MaxStatLevel && xp >= AthleteXPService.XPRequiredForLevel(level))
            {
                xp -= AthleteXPService.XPRequiredForLevel(level);
                level++;
            }
            return xp;
        }

        // Build personal bests list
        var pbList = new System.Collections.Generic.List<object>();
        if (_state.personalRecords != null)
        {
            foreach (var pr in _state.personalRecords)
            {
                if (pr.bestTime > 0)
                    pbList.Add(new System.Collections.Generic.Dictionary<string, object>
                    {
                        ["event"]      = pr.eventName ?? "",
                        ["time"]       = pr.bestTime,
                        ["pbSeason"]   = pr.pbSeason > 0 ? pr.pbSeason : _state.season,
                        ["pbWeek"]     = pr.pbWeek,
                        // Season best — value is -1 if no mark set this season yet
                        ["seasonBest"] = (pr.seasonBestIn == _state.season && pr.seasonBest > 0f)
                                            ? pr.seasonBest : -1f,
                    });
            }
        }

        var dict = new System.Collections.Generic.Dictionary<string, object>
        {
            ["type"]           = "stats_data",
            ["currentTier"]    = tier,
            ["speedLevel"]     = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Speed),
            ["speedXP"]        = StatXPInLevel(AthleteXPService.Stat.Speed),
            ["enduranceLevel"] = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Endurance),
            ["enduranceXP"]    = StatXPInLevel(AthleteXPService.Stat.Endurance),
            ["strengthLevel"]  = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Strength),
            ["strengthXP"]     = StatXPInLevel(AthleteXPService.Stat.Strength),
            ["techniqueLevel"] = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Technique),
            ["techniqueXP"]    = StatXPInLevel(AthleteXPService.Stat.Technique),
            ["mentalLevel"]    = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.MentalFocus),
            ["mentalXP"]       = StatXPInLevel(AthleteXPService.Stat.MentalFocus),
            ["prestige"]       = _state.prestige,
            ["fans"]           = _state.fans,
            ["racesRun"]       = _state.racesRun,
            ["raceWins"]       = _state.raceWins,
            ["podiumFinishes"] = _state.podiumFinishes,
            ["goldMedals"]     = _state.goldMedals,
            ["silverMedals"]   = _state.silverMedals,
            ["bronzeMedals"]   = _state.bronzeMedals,
            ["nationalRank"]   = _state.nationalRank > 0
                                     ? _state.nationalRank
                                     : LeaderboardService.EstimateNationalRank(
                                           _state.focusEvent ?? "100m", GetPlayerPBSeconds(),
                                           string.Equals(_state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase)),
            ["worldRank"]      = _state.worldRank,
            ["personalBests"]  = pbList,
            // Career stats snapshot — richer aggregation for career hub UI
            ["careerStats"]    = BuildCareerStatsDict(_state),
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "stats_data", RunCyra.Core.MiniJSONHelper.Serialize(dict));
    }

    /// <summary>Serialises CareerStatsService.CareerSnapshot into a Flutter-readable dict.</summary>
    private static System.Collections.Generic.Dictionary<string, object> BuildCareerStatsDict(WorldGameState state)
    {
        var snap     = CareerStatsService.BuildSnapshot(state);
        var evStats  = CareerStatsService.BuildEventStats(state);
        var evList   = new System.Collections.Generic.List<object>();
        foreach (var ev in evStats)
        {
            evList.Add(new System.Collections.Generic.Dictionary<string, object>
            {
                ["event"]       = ev.eventName,
                ["races"]       = ev.racesRun,
                ["wins"]        = ev.wins,
                ["pb"]          = ev.allTimePB,
                ["pbSeason"]    = ev.pbSeason,
                ["seasonBest"]  = ev.seasonBest,
                ["holdsWR"]     = ev.holdsWorldRecord,
                ["isField"]     = ev.isFieldEvent,
            });
        }
        return new System.Collections.Generic.Dictionary<string, object>
        {
            ["totalRaces"]          = snap.totalRaces,
            ["totalWins"]           = snap.totalWins,
            ["totalPodiums"]        = snap.totalPodiums,
            ["winRate"]             = (double)snap.winRate,
            ["podiumRate"]          = (double)snap.podiumRate,
            ["seasonsCompleted"]    = snap.seasonsCompleted,
            ["pbsSet"]              = snap.pbsSet,
            ["worldRecordsHeld"]    = snap.worldRecordsHeld,
            ["peakFans"]            = snap.peakFans,
            ["currentWinStreak"]    = snap.currentWinStreak,
            ["longestWinStreak"]    = snap.longestWinStreak,
            ["currentPodiumStreak"] = snap.currentPodiumStreak,
            ["rivalWins"]           = snap.rivalWins,
            ["rivalLosses"]         = snap.rivalLosses,
            ["injuryWeeksLost"]     = snap.injuryWeeksLost,
            ["careerHeadline"]      = CareerStatsService.BuildCareerHeadline(state),
            ["seasonRaces"]         = snap.seasonRaces,
            ["seasonWins"]          = snap.seasonWins,
            ["seasonPodiums"]       = snap.seasonPodiums,
            ["seasonPBs"]           = snap.seasonPBs,
            ["eventStats"]          = evList,
        };
    }

    // ── request_calendar → calendar_data ──────────────────────────────────────
    private void SendCalendarUpdate()
    {
        if (_state == null || _state.seasonCalendar == null) return;

        string tier = SeasonProgressionService.GetCurrentTier(_state);

        // Build weeks list — one entry per calendar entry plus REST weeks in between
        var weeksList = new System.Collections.Generic.List<object>();

        // Use SeasonCalendarUIService for richer cell data (includes tier, isActive, isFuture)
        var cells = SeasonCalendarUIService.BuildWeekCellsData(_state);
        // Build a lookup for quick eventName access from calendar entries
        var eventByWeek = new System.Collections.Generic.Dictionary<int, string>();
        if (_state.seasonCalendar != null)
            foreach (var entry in _state.seasonCalendar)
                eventByWeek[entry.week] = entry.eventName ?? (_state.focusEvent ?? "100m");

        foreach (var cell in cells)
        {
            weeksList.Add(new System.Collections.Generic.Dictionary<string, object>
            {
                ["week"]        = cell.week,
                ["hasMeet"]     = !string.IsNullOrEmpty(cell.meetId),
                ["meetId"]      = cell.meetId   ?? "",
                ["eventName"]   = eventByWeek.TryGetValue(cell.week, out var evName) ? evName : "",
                ["round"]       = cell.round    ?? "",
                ["completed"]   = cell.isCompleted,
                ["isActive"]    = cell.isActive,
                ["isFuture"]    = cell.isFuture,
                ["tier"]        = cell.tier     ?? "",
                ["weekLabel"]   = cell.weekLabel ?? $"W{cell.week}",
            });
        }

        var dict = new System.Collections.Generic.Dictionary<string, object>
        {
            ["type"]        = "calendar_data",
            ["season"]      = _state.season,
            ["seasonWeek"]  = _state.seasonWeek,
            ["currentTier"] = tier,
            ["weeks"]       = weeksList,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "calendar_data", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        GameLog.Log($"[CareerController] calendar_data sent — {weeksList.Count} weeks");
    }

    // ── request_rivals → rivals_data ──────────────────────────────────────────
    private void SendRivalsUpdate()
    {
        if (_state == null) return;

        string tier = SeasonProgressionService.GetCurrentTier(_state);

        // Player rank entry
        float playerPBSec = GetPlayerPBSeconds();
        var playerDict = new System.Collections.Generic.Dictionary<string, object>
        {
            ["athleteName"] = _state.athleteName ?? "Athlete",
            ["currentTier"] = tier,
            ["focusEvent"]  = _state.focusEvent ?? "100m",
            ["nationalRank"]= _state.nationalRank > 0
                                  ? _state.nationalRank
                                  : LeaderboardService.EstimateNationalRank(_state.focusEvent ?? "100m", playerPBSec,
                                        string.Equals(_state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase)),
            ["worldRank"]   = _state.worldRank,
            ["personalBest"]= playerPBSec,
            ["seasonWins"]  = _state.raceWins,
        };

        // Rivals list — include rivalry narrative fields for richer Flutter UI
        var rivals = RivalAthleteService.GetRivals(_state);
        var rivalsList = new System.Collections.Generic.List<object>();
        string focEvN = (_state.focusEvent ?? "100m").ToUpperInvariant();
        bool focusIsField = focEvN == "LJ" || focEvN == "LONG JUMP" || focEvN == "TJ" || focEvN == "TRIPLE JUMP";
        foreach (var r in rivals)
        {
            // Track: positive gap = rival has lower time = rival is faster = rival is better.
            // Field: positive gap = rival has higher distance = rival jumped farther = rival is better.
            float pbGap = r.personalBest > 0f ? r.personalBest - playerPBSec : 0f;
            rivalsList.Add(new System.Collections.Generic.Dictionary<string, object>
            {
                ["id"]               = r.id,
                ["name"]             = r.displayName,
                ["nationalRank"]     = r.rank,
                ["pbSeconds"]        = r.personalBest,
                ["pbGap"]            = (double)pbGap,           // unit: seconds (track) or metres (field)
                ["isFieldEvent"]     = focusIsField,            // Flutter uses this to interpret pbGap/pbSeconds correctly
                ["wins"]             = r.wins,
                ["tier"]             = r.tier,
                ["rivalryHeat"]      = (double)r.rivalryHeat,   // 0-1 narrative intensity
                ["comebackMomentum"] = (double)r.comebackMomentum, // 0-1 boost after player beats them
                ["personality"]      = r.personality.ToString(),
            });
        }

        var dict = new System.Collections.Generic.Dictionary<string, object>
        {
            ["type"]   = "rivals_data",
            ["player"] = playerDict,
            ["rivals"] = rivalsList,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "rivals_data", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        GameLog.Log($"[CareerController] rivals_data sent — {rivals.Count} rivals");
    }

    // ── request_achievements → achievements_data ──────────────────────────────
    private void SendAchievementsUpdate()
    {
        if (_state == null) return;

        // Build unlocked set from persisted achievements
        var unlockedIds = new System.Collections.Generic.HashSet<string>();
        if (_state.achievements != null)
            foreach (var a in _state.achievements)
                if (!string.IsNullOrEmpty(a.achievementId))
                    unlockedIds.Add(a.achievementId);

        // Also include session unlocks from AchievementNotificationService (if available)
        foreach (var id in RunCyra.Career.AchievementNotificationService.GetUnlockedIds())
            unlockedIds.Add(id);

        // Build canonical achievement list matching Flutter's AchievementData.fromMap schema:
        // {id, title, description, category, rarity, unlocked, currentValue, targetValue, unlockedDate}
        var list = new System.Collections.Generic.List<object>
        {
            // ── Race — core milestones ─────────────────────────────────────────────
            AchEntry("race.first_race",       "First Steps",         "Complete your first race.",              "racing",     "common",    unlockedIds, 1),
            AchEntry("race.first_win",        "First Victory",       "Win your first race.",                   "racing",     "rare",      unlockedIds, 1),
            AchEntry("race.first_podium",     "On the Podium",       "Finish in the top 3.",                   "racing",     "common",    unlockedIds, 1),
            AchEntry("race.first_pb",         "Personal Best",       "Set your first personal best time.",     "racing",     "common",    unlockedIds, 1),
            AchEntry("race.three_pbs",        "Consistent Improver", "Set three personal bests.",              "racing",     "rare",      unlockedIds, 1),
            AchEntry("race.five_wins",        "Five Wins",           "Win five races in your career.",         "racing",     "rare",      unlockedIds, 1),
            AchEntry("race.three_golds",      "Hat-Trick",           "Win three gold medals.",                 "racing",     "rare",      unlockedIds, 1),
            // ── Race — performance ────────────────────────────────────────────────
            AchEntry("race.perfect_reaction", "Lightning Start",     "Reaction time under 0.135 s.",           "racing",     "rare",      unlockedIds, 1),
            AchEntry("race.world_record",     "World Record",        "Break a world record.",                  "racing",     "legendary", unlockedIds, 1),
            AchEntry("race.sub_10",           "Sub-10",              "Run 100 m in under 10 seconds.",                                  "racing",     "legendary", unlockedIds, 1),
            AchEntry("race.sub_1050",         "Sub-10.50",           "Run 100 m in under 10.50 s — women's world-record territory!",   "racing",     "legendary", unlockedIds, 1),
            AchEntry("race.sub_44",           "Sub-44",              "Run 400 m in under 44 seconds.",                                  "racing",     "legendary", unlockedIds, 1),
            AchEntry("race.sub_4760",         "Sub-47.60",           "Run 400 m in under 47.60 s — women's world-record territory!",   "racing",     "legendary", unlockedIds, 1),
            // ── Middle distance milestones ────────────────────────────────────────
            AchEntry("race.sub_110",          "Sub-1:50",            "Run 800 m in under 1 min 50 s.",                                  "racing",     "legendary", unlockedIds, 1),
            AchEntry("race.sub_118",          "Sub-1:58",            "Run 800 m in under 1 min 58 s — women's world-record territory!", "racing",     "legendary", unlockedIds, 1),
            AchEntry("race.sub_220",          "Sub-3:40",            "Run 1500 m in under 3 min 40 s.",                                 "racing",     "legendary", unlockedIds, 1),
            AchEntry("race.sub_240",          "Sub-4:00",            "Run 1500 m in under 4 min — sub-4-minute mile territory!",        "racing",     "legendary", unlockedIds, 1),
            AchEntry("race.elite_finish",     "Elite Finish",        "Finish within 0.05 s of your target.",  "racing",     "rare",      unlockedIds, 1),
            AchEntry("race.headwind_pb",      "Into the Wind",       "Set a PB against a headwind > 1.5 m/s.","racing",     "epic",      unlockedIds, 1),
            AchEntry("race.rhythm_master",    "Rhythm Master",       "Hit 12 consecutive on-rhythm strides.",  "racing",     "rare",      unlockedIds, 1),
            AchEntry("race.clean_relay",      "Clean Relay",         "Complete a relay without errors.",       "racing",     "epic",      unlockedIds, 1),
            // ── Race — field event milestones (Long Jump / Triple Jump) ──────────
            AchEntry("race.lj_6m",            "6 Metres!",           "Jump 6.00 m or beyond in the Long Jump.",            "racing",  "rare",      unlockedIds, 1),
            AchEntry("race.lj_7m",            "7 Metres!",           "Jump 7.00 m or beyond in the Long Jump.",            "racing",  "epic",      unlockedIds, 1),
            AchEntry("race.lj_8m",            "8 Metres!",           "Jump 8.00 m or beyond in the Long Jump.",            "racing",  "legendary", unlockedIds, 1),
            AchEntry("race.lj_7m50",          "7.50 Metres!",        "Jump 7.50 m or beyond — women's world-record territory!", "racing", "legendary", unlockedIds, 1),
            AchEntry("race.tj_12m",           "12 Metres!",          "Jump 12.00 m or beyond in the Triple Jump.",         "racing",  "rare",      unlockedIds, 1),
            AchEntry("race.tj_15m",           "15 Metres!",          "Jump 15.00 m or beyond in the Triple Jump.",         "racing",  "epic",      unlockedIds, 1),
            AchEntry("race.tj_18m",           "18 Metres!",          "Jump 18.00 m — world-record territory!",             "racing",  "legendary", unlockedIds, 1),
            AchEntry("race.tj_15m60",         "15.60 Metres!",       "Jump 15.60 m or beyond — women's world-record territory!", "racing", "legendary", unlockedIds, 1),
            AchEntry("race.field_foul_free",  "Clean Landing Zone",  "Complete a field event without any fouls.", "racing",  "rare",      unlockedIds, 1),
            AchEntry("race.field_world_record","Field World Record", "Break a world record in a field event.",    "racing",  "legendary", unlockedIds, 1),
            // ── Career ────────────────────────────────────────────────────────────
            AchEntry("career.first_sponsor",  "Signed!",             "Sign your first sponsor deal.",          "milestones", "rare",      unlockedIds, 1),
            AchEntry("career.national_stage", "National Stage",      "Compete in a national-tier stadium.",    "milestones", "rare",      unlockedIds, 1),
            AchEntry("career.prestige_10",    "Prestige 10",         "Reach prestige level 10.",               "milestones", "rare",      unlockedIds, 1),
            AchEntry("career.prestige_50",    "Prestige 50",         "Reach prestige level 50.",               "milestones", "epic",      unlockedIds, 1),
            AchEntry("career.prestige_100",   "Prestige 100",        "Reach prestige level 100.",              "milestones", "legendary", unlockedIds, 1),
            AchEntry("career.fans_1000",        "1 000 Fans",          "Grow your fanbase to 1 000.",                "social",     "rare",      unlockedIds, 1),
            AchEntry("career.fans_10000",       "10 000 Fans",         "Grow your fanbase to 10 000.",               "social",     "epic",      unlockedIds, 1),
            AchEntry("career.diamond_debut",    "Diamond League",      "Compete in the Diamond League.",             "milestones", "legendary", unlockedIds, 1),
            AchEntry("career.promoted",         "Moving Up",           "Get promoted to a higher tier.",             "milestones", "rare",      unlockedIds, 1),
            AchEntry("career.diamond_survivor", "Diamond Survivor",    "Survive a full Diamond League season.",      "milestones", "epic",      unlockedIds, 1),
            AchEntry("career.season_dominator", "Season Dominator",    "Win 5 or more meets in a single season.",   "milestones", "epic",      unlockedIds, 1),
            // ── Training ──────────────────────────────────────────────────────────
            AchEntry("training.streak_3",     "On a Roll",           "Complete daily challenges 3 days running.", "training", "common",   unlockedIds, 1),
            AchEntry("training.streak_7",     "7-Day Streak",        "Train 7 days in a row.",                 "training",   "common",    unlockedIds, 1),
            AchEntry("training.streak_30",    "30-Day Streak",       "Train 30 days in a row.",                "training",   "epic",      unlockedIds, 1),
            AchEntry("training.max_speed",    "Top Speed",           "Max out your Speed stat.",               "training",   "legendary", unlockedIds, 1),
            // ── Rival ─────────────────────────────────────────────────────────────
            AchEntry("rival.first_win",       "Rivalry Won",         "Beat a tracked rival in a race.",        "racing",     "rare",      unlockedIds, 1),
        };

        var dict = new System.Collections.Generic.Dictionary<string, object>
        {
            ["type"]         = "achievements_data",
            ["achievements"] = list,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "achievements_data", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        GameLog.Log($"[CareerController] achievements_data sent — {unlockedIds.Count} unlocked");
    }

    // ── request_challenges → challenges_data ──────────────────────────────────
    /// <summary>
    /// Generates today's 3 daily challenges + 1 weekly challenge using a UTC-day
    /// seed and cross-references with inventory to mark claimed ones.
    /// Claims are day-scoped: if the stored claim-day differs from today the flags
    /// are treated as stale and ignored (they will be overwritten on next claim).
    /// </summary>
    private void SendChallengesUpdate()
    {
        if (_state == null) return;

        long daySeed  = System.DateTime.UtcNow.Ticks / System.TimeSpan.TicksPerDay;
        long weekSeed = daySeed / 7;
        // Days stored in inventory when daily/weekly challenges were last claimed
        int storedDailyDay  = GetInventory("challenge_daily_day");
        int storedWeeklyDay = GetInventory("challenge_weekly_day");
        var rng = new System.Random((int)daySeed);

        // ── Daily challenge pool (id, label, description, xpReward, coinReward) ──
        // Shared pool — available to all athletes
        var dailyPoolBase = new System.Collections.Generic.List<(string, string, string, int, int)>
        {
            ("reaction_sub135",  "Lightning Reflex",    "Get a reaction time under 0.135s",   200, 150),
            ("reaction_sub155",  "Quick Start",         "Get a reaction time under 0.155s",   100,  80),
            ("top3_finish",      "Podium Push",         "Finish in the top 3",                250, 200),
            ("win_race",         "First Or Nothing",    "Win any race today",                 400, 350),
            ("break_pb",         "Better Every Day",    "Beat your personal best",            300, 250),
            ("train_session",    "Work Ethic",          "Complete a training session",        120,  90),
            ("combo_x3",         "Machine",             "Hit 8 consecutive on-rhythm strides",150, 100),
            ("earn_fans",        "Fan Magnet",          "Gain fans from a race",              130, 100),
            ("no_false_start",   "Clean Start",         "Race without a false start",         120,  90),
            ("spend_coins",      "Investor",            "Spend 100 coins on equipment",       100,  50),
            // Speed targets are gender-differentiated: women's peak speed is ~10-11 m/s vs men's ~11-12 m/s.
            // Female: Full Send = 10.5 m/s (elite women's sprint peak); Top Gear = 9.8 m/s (good women's sprint).
            // Male:   Full Send = 11.5 m/s; Top Gear = 10.8 m/s.
            ("speed_full_send",  "Full Send",           _state != null && string.Equals(_state.runnerGender, "female", StringComparison.OrdinalIgnoreCase)
                                                            ? "Reach 10.5 m/s top speed in a race"
                                                            : "Reach 11.5 m/s top speed in a race", 180, 120),
            ("speed_top_gear",   "Top Gear",            _state != null && string.Equals(_state.runnerGender, "female", StringComparison.OrdinalIgnoreCase)
                                                            ? "Reach 9.8 m/s top speed in a race"
                                                            : "Reach 10.8 m/s top speed in a race", 100,  80),
            ("comeback_win",     "From The Back",       "Win a race from behind at 50m",      500, 400),
            ("challenge_solar_run", "Solární Běh",      "Běž s vybaveným solárním setem (Solar skin nebo spikes)", 250, 180),
            ("challenge_frost_run", "Ledový Běh",       "Běž s vybaveným ledovým setem (Frost skin nebo spikes)", 250, 180),
            ("challenge_void_run",  "Temný Běh",        "Běž s vybaveným temným setem (Void skin nebo spikes)", 250, 180),
            ("challenge_emerald_run", "Lesní Běh",      "Běž s vybaveným lesním setem (Emerald skin nebo spikes)", 250, 180),
        };

        // Field-event-specific challenges — appended only for LJ / TJ athletes.
        // These replace speed-only challenges that don't make sense for jumpers.
        bool isJumper  = _state != null &&
            (string.Equals(_state.focusEvent, "Long Jump",   StringComparison.OrdinalIgnoreCase) ||
             string.Equals(_state.focusEvent, "lj",          StringComparison.OrdinalIgnoreCase) ||
             string.Equals(_state.focusEvent, "Triple Jump", StringComparison.OrdinalIgnoreCase) ||
             string.Equals(_state.focusEvent, "tj",          StringComparison.OrdinalIgnoreCase));

        // Middle-distance athletes (800m/1500m) don't sprint so speed challenges are irrelevant.
        // The "comeback_win" at 50m also makes no sense for a multi-lap race.
        bool isMiddleDistAthlete = _state != null &&
            (string.Equals(_state.focusEvent, "800m",  StringComparison.OrdinalIgnoreCase) ||
             string.Equals(_state.focusEvent, "1500m", StringComparison.OrdinalIgnoreCase));
        if (isMiddleDistAthlete)
        {
            // Remove sprint-specific challenges that are irrelevant / unachievable for middle-distance
            dailyPoolBase.RemoveAll(e => e.Item1 == "speed_full_send" || e.Item1 == "speed_top_gear" || e.Item1 == "comeback_win");
            // Note: reaction_sub135 / reaction_sub155 remain in the pool — gun reaction still matters for 800m starts
            bool _isFemMiddle = string.Equals(_state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
            string focEvMid   = _state?.focusEvent ?? "800m";
            float pbMid = GetPlayerPBSeconds();
            bool hasPBMid = pbMid > 80f;   // plausible 800m+ time
            bool is1500   = string.Equals(_state?.focusEvent, "1500m", StringComparison.OrdinalIgnoreCase);
            float fallback800  = _isFemMiddle ? 128.0f : 114.0f;
            float fallback1500 = _isFemMiddle ? 260.0f : 234.0f;
            float fallback     = is1500 ? fallback1500 : fallback800;
            float goalTimeMid  = hasPBMid ? Mathf.Round((pbMid - (is1500 ? 2.0f : 0.8f)) * 100f) / 100f : fallback;
            string goalFmt     = is1500
                ? $"{(int)(goalTimeMid / 60)}:{goalTimeMid % 60:00.00}"
                : $"{(int)(goalTimeMid / 60)}:{goalTimeMid % 60:00.00}";
            dailyPoolBase.Add(("md_time_goal",  "On The Clock",   $"Run {focEvMid} in under {goalFmt}",  280, 220));
            dailyPoolBase.Add(("md_negative_split", "Negative Splits", $"Run the second lap faster than the first", 200, 160));
        }

        if (isJumper)
        {
            // Remove track-only challenges that have no relevance for jumpers
            dailyPoolBase.RemoveAll(e => e.Item1 == "speed_full_send" || e.Item1 == "speed_top_gear"
                                      || e.Item1 == "comeback_win"    || e.Item1 == "reaction_sub135");
            // Compute a sensible distance target (just below the player's PB, or a gender/event-aware baseline)
            bool isTJ       = string.Equals(_state?.focusEvent, "Triple Jump", StringComparison.OrdinalIgnoreCase)
                           || string.Equals(_state?.focusEvent, "tj",          StringComparison.OrdinalIgnoreCase);
            float jumpPB    = GetPlayerPBSeconds();  // reuses PB getter; for field events this is metres
            bool  hasPB     = jumpPB > 5f;           // any plausible jump distance
            bool _isFemPool = string.Equals(_state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
            float poolFallback = isTJ ? (_isFemPool ? 10.50f : 13.00f) : (_isFemPool ? 4.80f : 6.50f);
            float goalDist  = hasPB ? Mathf.Round((jumpPB - 0.15f) * 100f) / 100f : poolFallback; // 15 cm below PB
            string goalStr  = goalDist.ToString("0.00");
            string jumpLabel = isTJ ? "Triple Jump" : "Long Jump";

            dailyPoolBase.Add(("jump_distance_goal",  "Distance Warrior",   $"Jump over {goalStr}m in a {jumpLabel}",   280, 220));
            dailyPoolBase.Add(("jump_foul_free",       "Clean Approach",     $"Complete a {jumpLabel} with no fouls",    180, 140));
            dailyPoolBase.Add(("jump_valid_3",         "Full Six Attempts",  $"Take 3+ valid jumps in one session",      160, 120));
            dailyPoolBase.Add(("jump_break_pb",        "New Limit",          $"Set a new PB in the {jumpLabel}",         350, 280));
        }

        var dailyPool = dailyPoolBase;

        // Pick 3 daily challenges deterministically from seed
        var used    = new System.Collections.Generic.HashSet<int>();
        var dailies = new System.Collections.Generic.List<(string, string, string, int, int)>();
        while (dailies.Count < 3 && dailies.Count < dailyPool.Count)
        {
            int idx = rng.Next(dailyPool.Count);
            if (used.Add(idx)) dailies.Add(dailyPool[idx]);
        }

        // Weekly challenge
        var weeklyPoolBase = new System.Collections.Generic.List<(string, string, string, int, int)>
        {
            ("season_podiums_3",  "Consistent Performer", "Finish top 3 in 3 races this week",   700, 550),
            ("fans_milestone",    "Going Viral",          "Gain 500 fans this week",              600, 500),
            ("pb_margin",         "Season Best",          "Set a new PB this week",               800, 600),
            ("train_4_sessions",  "Iron Routine",         "Complete 4 training sessions",         500, 400),
            ("win_national",      "National Champion",    "Win a National tier meet this week",  1000, 800),
            ("win_world",         "World Beater",         "Win a World tier meet this week",     1500, 1200),
        };
        if (isJumper)
        {
            // Replace wins-on-track weekly targets with jumper-appropriate ones
            weeklyPoolBase.RemoveAll(e => e.Item1 == "win_national" || e.Item1 == "win_world");
            string jumpLabel2 = (string.Equals(_state?.focusEvent, "Triple Jump", StringComparison.OrdinalIgnoreCase)
                              || string.Equals(_state?.focusEvent, "tj",          StringComparison.OrdinalIgnoreCase))
                              ? "Triple Jump" : "Long Jump";
            bool _isFemWeekly = string.Equals(_state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
            bool _isTJWeekly  = string.Equals(_state?.focusEvent, "Triple Jump", StringComparison.OrdinalIgnoreCase)
                             || string.Equals(_state?.focusEvent, "tj", StringComparison.OrdinalIgnoreCase);
            float wkFbDesc = _isTJWeekly ? (_isFemWeekly ? 10.80f : 13.50f) : (_isFemWeekly ? 5.00f : 6.80f);
            float weeklyGoal  = GetPlayerPBSeconds() > 5f ? GetPlayerPBSeconds() - 0.05f : wkFbDesc;
            weeklyPoolBase.Add(("jump_weekly_distance",  "Runway Royalty",   $"Jump {weeklyGoal:0.00}m+ in any {jumpLabel2} this week", 900, 720));
            weeklyPoolBase.Add(("jump_win_field_meet",   "Field Dominator",  $"Win a {jumpLabel2} at any meet tier",                   1000, 800));
        }
        var weeklyPool = weeklyPoolBase;
        var weekly = weeklyPool[new System.Random((int)weekSeed).Next(weeklyPool.Count)];

        // Claims valid only for the current day/week — stale flags are ignored
        bool todayClaimed(string id) =>
            storedDailyDay  == (int)daySeed  && GetInventory($"challenge_claimed_{id}") == 1;
        bool weekClaimed(string id) =>
            storedWeeklyDay == (int)weekSeed && GetInventory($"challenge_claimed_{id}") == 1;

        // Progress completed via race (not yet claimed by player)
        bool todayCompleted(string id) =>
            GetInventory($"challenge_progress_{id}") == (int)daySeed;
        bool weekCompleted(string id) =>
            GetInventory($"challenge_progress_{id}") == (int)weekSeed;

        // Build JSON list
        var list = new System.Collections.Generic.List<object>();
        int rank = 1;
        foreach (var (id, label, desc, xp, coins) in dailies)
        {
            bool claimed   = todayClaimed(id);
            bool completed = claimed || todayCompleted(id);
            list.Add(new System.Collections.Generic.Dictionary<string, object>
            {
                ["id"]          = id,
                ["label"]       = label,
                ["desc"]        = desc,
                ["type"]        = "daily",
                ["xpReward"]    = xp,
                ["coinReward"]  = coins,
                ["completed"]   = completed,
                ["claimable"]   = completed && !claimed,   // done but reward not yet collected
                ["progress"]    = completed ? 1.0f : 0.0f,
                ["target"]      = 1.0f,
                ["rank"]        = rank++,
            });
        }

        {
            bool claimed   = weekClaimed(weekly.Item1);
            bool completed = claimed || weekCompleted(weekly.Item1);
            list.Add(new System.Collections.Generic.Dictionary<string, object>
            {
                ["id"]          = weekly.Item1,
                ["label"]       = weekly.Item2,
                ["desc"]        = weekly.Item3,
                ["type"]        = "weekly",
                ["xpReward"]    = weekly.Item4,
                ["coinReward"]  = weekly.Item5,
                ["completed"]   = completed,
                ["claimable"]   = completed && !claimed,
                ["progress"]    = completed ? 1.0f : 0.0f,
                ["target"]      = 1.0f,
                ["rank"]        = 0,
            });
        }

        var dict = new System.Collections.Generic.Dictionary<string, object>
        {
            ["type"]       = "challenges_data",
            ["challenges"] = list,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "challenges_data", RunCyra.Core.MiniJSONHelper.Serialize(dict));

        GameLog.Log($"[CareerController] challenges_data sent — {list.Count} challenges");
    }

    /// Helper: build a single achievement entry dict.
    private static System.Collections.Generic.Dictionary<string, object> AchEntry(
        string id, string title, string desc, string category, string rarity,
        System.Collections.Generic.HashSet<string> unlockedIds, int target)
    {
        bool unlocked = unlockedIds.Contains(id);
        return new System.Collections.Generic.Dictionary<string, object>
        {
            ["id"]           = id,
            ["title"]        = title,
            ["description"]  = desc,
            ["category"]     = category,
            ["rarity"]       = rarity,
            ["unlocked"]     = unlocked,
            ["currentValue"] = unlocked ? target : 0,
            ["targetValue"]  = target,
            ["unlockedDate"] = "",
        };
    }

    // ── Helpers ────────────────────────────────────────────────────────────────
    /// <summary>
    /// Parse a training type string.  Accepts both PascalCase (sent by Flutter TrainingScreen.id)
    /// and snake_case (legacy / future CLI callers) so neither side breaks on format mismatches.
    /// </summary>
    private static TrainingMinigameService.TrainingType ParseTrainingType(string s) => s switch
    {
        "sprint_intervals" or "SprintIntervals" => TrainingMinigameService.TrainingType.SprintIntervals,
        "tempo_run"        or "TempoRun"        => TrainingMinigameService.TrainingType.TempoRun,
        "weights_gym"      or "WeightsGym"      => TrainingMinigameService.TrainingType.WeightsGym,
        "technique_drills" or "TechniqueDrills" => TrainingMinigameService.TrainingType.TechniqueDrills,
        "recovery_session" or "RecoverySession" => TrainingMinigameService.TrainingType.RecoverySession,
        "race_simulation"  or "RaceSimulation"  => TrainingMinigameService.TrainingType.RaceSimulation,
        "jump_drills"      or "JumpDrills"      => TrainingMinigameService.TrainingType.JumpDrills,
        _                                        => TrainingMinigameService.TrainingType.SprintIntervals,
    };

    private int GetInventory(string key)
    {
        foreach (var e in _state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    private void SetInventory(string key, int value)
    {
        foreach (var e in _state.inventory)
            if (e.itemId == key) { e.quantity = value; return; }
        _state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = value });
    }

    private float GetPlayerPBSeconds()
    {
        var target = _state.focusEvent ?? "100m";
        foreach (var pr in _state.personalRecords)
        {
            if (pr.bestTime > 0 &&
                string.Equals(pr.eventName, target, System.StringComparison.OrdinalIgnoreCase))
                return pr.bestTime;
        }
        // Fallback: event- and gender-specific beginner baseline.
        // Field events return metres (higher is better).
        // Track events return seconds (lower is better).
        // Values are realistic club/beginner-level marks, NOT elite times.
        bool isFemaleCareer = string.Equals(_state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        string evN = target.ToUpperInvariant();
        return evN switch
        {
            "TJ" or "TRIPLE JUMP"           => isFemaleCareer ? 10.80f : 12.80f,
            "LJ" or "LONG JUMP"             => isFemaleCareer ?  5.00f :  6.80f,
            "60M"                           => isFemaleCareer ?  8.50f :  7.80f,
            "100M"                          => isFemaleCareer ? 14.00f : 12.50f,
            "200M"                          => isFemaleCareer ? 29.00f : 26.00f,
            "300M"                          => isFemaleCareer ? 45.00f : 41.00f,
            "400M"                          => isFemaleCareer ? 65.00f : 58.00f,
            "100M HURDLES" or "100H"        => 17.50f,
            "110M HURDLES" or "110H"        => 18.00f,
            "300M HURDLES" or "300H"        => isFemaleCareer ? 52.00f : 46.00f,
            "400M HURDLES" or "400H"        => isFemaleCareer ? 75.00f : 67.00f,
            "800M"                          => isFemaleCareer ? 175.00f : 160.00f,
            "1500M"                         => isFemaleCareer ? 380.00f : 345.00f,
            _                               => isFemaleCareer ? 14.00f : 12.50f,
        };
    }

    // ── Coach advice ──────────────────────────────────────────────────────────
    private void SendCoachAdvice()
    {
        var phase        = CoachAdvisorService.GetCurrentPhase(_state);
        var prescription = CoachAdvisorService.PrescribeNextSession(_state, phase, _rng);
        var adaptation   = CoachAdvisorService.GetAdaptationFeedback(_state);
        var loadWarning  = CoachAdvisorService.GetLoadManagementWarning(_state);

        var dict = new Dictionary<string, object>
        {
            ["type"]              = "coach_advice",
            ["phase"]             = phase.ToString(),
            ["recommendedType"]   = prescription.recommendedType.ToString(),
            ["reasoning"]         = prescription.reasoning ?? string.Empty,
            ["coachQuote"]        = prescription.coachQuote ?? string.Empty,
            ["suggestedDays"]     = prescription.suggestedDays,
            ["expectedGain"]      = prescription.expectedGain,
            ["isRecoveryRequired"]= prescription.isRecoveryRequired,
            ["adaptationHeadline"]= adaptation.headline ?? string.Empty,
            ["adaptationDetail"]  = adaptation.detail ?? string.Empty,
            ["progressPercent"]   = adaptation.progressPercent,
            ["nextMilestone"]     = adaptation.nextMilestone ?? string.Empty,
            ["isOnTrack"]         = adaptation.isOnTrack,
            ["loadWarning"]       = loadWarning ?? string.Empty,
            ["coachPersona"]      = _state.coachPersona ?? "DataNerd",
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "coach_advice", RunCyra.Core.MiniJSONHelper.Serialize(dict));
        GameLog.Log($"[CareerController] coach_advice → phase={phase} recommended={prescription.recommendedType} persona={_state.coachPersona}");
    }

    // ── Post-race challenge evaluation ────────────────────────────────────────
    /// <summary>
    /// Called by StadiumRaceController after race data is committed to WorldGameState.
    /// Evaluates today's active challenges against the race outcome and marks
    /// completed ones so they appear as claimable on DailyChallengesScreen.
    ///
    /// Uses the same UTC day-seed logic as SendChallengesUpdate so challenges
    /// are always consistent with what the screen shows.
    /// </summary>
    public static void EvaluateChallengesAfterRace(
        float  reactionTime,
        float  peakSpeed,
        int    place,
        bool   isPB,
        bool   hadFalseStart,
        int    fansGained,
        string meetTier,
        int    bestCombo       = 0,
        bool   wasBehindAt50m  = false,
        float  finishTime      = 0f,   // metres for field events; seconds for track
        bool   isFieldEvent    = false,
        int    validJumps      = 0,    // number of non-foul jump attempts (field only)
        bool   hadFoulAttempt  = false // any foul recorded (field only)
        )
    {
        if (_state == null) return;

        long daySeed  = System.DateTime.UtcNow.Ticks / System.TimeSpan.TicksPerDay;
        long weekSeed = daySeed / 7;

        // Challenge IDs must match the pool in SendChallengesUpdate.
        // We evaluate all possible IDs — only active ones (those seeded for today) matter because
        // the Flutter challenges screen only shows today's 3 + 1 weekly selection.
        var completed = new System.Collections.Generic.HashSet<string>();

        // ── Daily challenges ──────────────────────────────────────────────────────
        if (!isFieldEvent)
        {
            // Track-only challenges
            if (reactionTime > 0 && reactionTime < 0.135f) completed.Add("reaction_sub135");
            if (reactionTime > 0 && reactionTime < 0.155f) completed.Add("reaction_sub155");

            // Middle-distance athletes (800m/1500m) get endurance-specific challenges
            bool _isMiddleAth = string.Equals(_state?.focusEvent, "800m",  System.StringComparison.OrdinalIgnoreCase)
                             || string.Equals(_state?.focusEvent, "1500m", System.StringComparison.OrdinalIgnoreCase);
            if (_isMiddleAth)
            {
                // md_time_goal: finish under the seeded target time AND the current race event matches the challenge.
                // Guard against false completion when the daily challenge is "1500m" but the athlete races "800m".
                bool chalEventMatchesFocus = string.Equals(_state.dailyChallengeEvent, _state.focusEvent,
                                                           System.StringComparison.OrdinalIgnoreCase);
                if (finishTime > 0f && _state.dailyChallengeTarget > 0f
                    && finishTime <= _state.dailyChallengeTarget && chalEventMatchesFocus)
                    completed.Add("md_time_goal");
                // md_negative_split: simple heuristic — if the player improved their position in the last 1/3 of the race
                // We use wasBehindAt50m as a proxy for "came through the field" in a middle-distance context
                if (wasBehindAt50m && place <= 3)
                    completed.Add("md_negative_split");
            }
            else
            {
                // Gender-differentiated speed thresholds (must match descriptions in SendChallengesUpdate)
                bool _isFemaleSpeed = string.Equals(_state?.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
                if (peakSpeed >= (_isFemaleSpeed ? 10.5f : 11.5f)) completed.Add("speed_full_send");
                if (peakSpeed >= (_isFemaleSpeed ?  9.8f : 10.8f)) completed.Add("speed_top_gear");
                if (place == 1 && wasBehindAt50m)               completed.Add("comeback_win");
            }
        }
        else
        {
            // Field-event-specific daily challenges
            // "jump_distance_goal": jumped over the seeded distance target for today
            // Target is (PB − 0.15m) but we store it against today's seed; just check if PB improved or
            // if the raw mark is above a threshold we can derive from the state.
            float jumpPB = GetStaticPersonalBest(_state);
            // Fallback when no PB yet: use a gender- and event-aware baseline.
            // Men LJ ≈ 6.50m (local), Women LJ ≈ 4.80m (local); Men TJ ≈ 13.00m, Women TJ ≈ 10.50m.
            bool _isFemJump = string.Equals(_state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
            bool _isTJGoal  = string.Equals(_state?.focusEvent, "Triple Jump", StringComparison.OrdinalIgnoreCase)
                           || string.Equals(_state?.focusEvent, "tj", StringComparison.OrdinalIgnoreCase);
            float jumpFallback = _isTJGoal
                ? (_isFemJump ? 10.50f : 13.00f)
                : (_isFemJump ?  4.80f :  6.50f);
            float goalDist = jumpPB > 5f ? jumpPB - 0.15f : jumpFallback;
            if (finishTime > 0f && finishTime >= goalDist)  completed.Add("jump_distance_goal");
            if (isPB)                                        completed.Add("jump_break_pb");
            if (!hadFoulAttempt)                             completed.Add("jump_foul_free");
            if (validJumps >= 3)                             completed.Add("jump_valid_3");
        }

        // Shared challenges (both track and field)
        if (place <= 3)         completed.Add("top3_finish");
        if (place == 1)         completed.Add("win_race");
        if (isPB)               completed.Add("break_pb");
        if (!hadFalseStart && !isFieldEvent) completed.Add("no_false_start"); // false start is track-only
        if (fansGained > 0)     completed.Add("earn_fans");
        if (bestCombo >= 8)     completed.Add("combo_x3");     // "Machine" — 8 on-rhythm strides

        // Themed legendary sets checks
        bool hasSolarEquipped = false;
        bool hasFrostEquipped = false;
        bool hasVoidEquipped = false;
        bool hasEmeraldEquipped = false;
        if (_state != null)
        {
            if (_state.inventory != null)
            {
                foreach (var entry in _state.inventory)
                {
                    if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                    {
                        var id = entry.itemId.Substring("item_equipped_".Length);
                        if (id == "avatar_solar" || id == "spikes_solar") hasSolarEquipped = true;
                        if (id == "avatar_frost" || id == "spikes_frost") hasFrostEquipped = true;
                        if (id == "avatar_void" || id == "spikes_void") hasVoidEquipped = true;
                        if (id == "avatar_emerald" || id == "spikes_emerald") hasEmeraldEquipped = true;
                    }
                }
            }
            if (_state.runnerKitKey == "avatar_solar" || _state.runnerKitKey == "spikes_solar") hasSolarEquipped = true;
            if (_state.runnerKitKey == "avatar_frost" || _state.runnerKitKey == "spikes_frost") hasFrostEquipped = true;
            if (_state.runnerKitKey == "avatar_void" || _state.runnerKitKey == "spikes_void") hasVoidEquipped = true;
            if (_state.runnerKitKey == "avatar_emerald" || _state.runnerKitKey == "spikes_emerald") hasEmeraldEquipped = true;
        }
        if (hasSolarEquipped) completed.Add("challenge_solar_run");
        if (hasFrostEquipped) completed.Add("challenge_frost_run");
        if (hasVoidEquipped) completed.Add("challenge_void_run");
        if (hasEmeraldEquipped) completed.Add("challenge_emerald_run");

        // ── Weekly challenges ─────────────────────────────────────────────────────
        // Tier win: win a national or world meet
        if (place == 1 && string.Equals(meetTier, "national", StringComparison.OrdinalIgnoreCase))
            completed.Add("win_national");
        if (place == 1 && (string.Equals(meetTier, "world",   StringComparison.OrdinalIgnoreCase) ||
                           string.Equals(meetTier, "diamond", StringComparison.OrdinalIgnoreCase)))
            completed.Add("win_world");
        // Field-event weekly: win any field meet
        if (isFieldEvent && place == 1)
            completed.Add("jump_win_field_meet");
        // Field-event weekly distance goal
        if (isFieldEvent && finishTime > 0f)
        {
            float wkJumpPB = GetStaticPersonalBest(_state);
            bool _isFemWk = string.Equals(_state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
            bool _isTJWk  = string.Equals(_state?.focusEvent, "Triple Jump", StringComparison.OrdinalIgnoreCase)
                         || string.Equals(_state?.focusEvent, "tj", StringComparison.OrdinalIgnoreCase);
            float wkFallback = _isTJWk ? (_isFemWk ? 10.80f : 13.50f) : (_isFemWk ? 5.00f : 6.80f);
            float wkGoal   = wkJumpPB > 5f ? wkJumpPB - 0.05f : wkFallback;
            if (finishTime >= wkGoal) completed.Add("jump_weekly_distance");
        }
        // Season podium streak: top-3 finish contributes
        if (place <= 3)
        {
            string podiumCountKey = "podium_count_this_week";
            int wkInt  = (int)weekSeed;
            int wkStored = GetStaticInventory(_state, "podium_week_seed");
            int prevPodiums = (wkStored == wkInt) ? GetStaticInventory(_state, podiumCountKey) : 0;
            int newPodiums  = prevPodiums + 1;
            SetStaticInventory(_state, "podium_week_seed",  wkInt);
            SetStaticInventory(_state, podiumCountKey,      newPodiums);
            if (newPodiums >= 3) completed.Add("season_podiums_3");
        }
        if (isPB) completed.Add("pb_margin");

        // ── Fan milestone tracking (weekly cumulative) ────────────────────────────
        if (fansGained > 0)
        {
            int    weekInt2     = (int)weekSeed;
            int    storedWeek   = GetStaticInventory(_state, "fans_gained_week_seed");
            int    prevFans     = storedWeek == weekInt2 ? GetStaticInventory(_state, "fans_gained_this_week") : 0;
            int    newFans      = prevFans + fansGained;
            SetStaticInventory(_state, "fans_gained_week_seed",  weekInt2);
            SetStaticInventory(_state, "fans_gained_this_week",  newFans);
            if (newFans >= 500) completed.Add("fans_milestone");
        }

        // ── Persist completion flags ──────────────────────────────────────────────
        int todayInt = (int)daySeed;
        int weekInt  = (int)weekSeed;

        // Validate claimed flags against the current day/week seed so that a challenge
        // claimed on a previous day does NOT block progress writes today.
        // Mirrors the same seed-check used in SendChallengesUpdate.
        int storedDailyDay  = GetStaticInventory(_state, "challenge_daily_day");
        int storedWeeklyDay = GetStaticInventory(_state, "challenge_weekly_day");

        // All daily pool IDs (must match pool in SendChallengesUpdate — both track and field variants)
        string[] dailyIds = {
            "reaction_sub135", "reaction_sub155", "top3_finish", "win_race",
            "break_pb", "train_session", "combo_x3", "earn_fans", "no_false_start",
            "spend_coins", "speed_full_send", "speed_top_gear", "comeback_win",
            // Field-event daily IDs
            "jump_distance_goal", "jump_foul_free", "jump_valid_3", "jump_break_pb",
            // Middle-distance daily IDs
            "md_time_goal", "md_negative_split",
            // Themed daily IDs
            "challenge_solar_run", "challenge_frost_run", "challenge_void_run", "challenge_emerald_run",
        };
        // All weekly pool IDs (both track and field variants)
        string[] weeklyIds = {
            "season_podiums_3", "fans_milestone", "pb_margin", "train_4_sessions",
            "win_national", "win_world",
            // Field-event weekly IDs
            "jump_weekly_distance", "jump_win_field_meet",
        };

        foreach (var id in dailyIds)
        {
            if (!completed.Contains(id)) continue;
            // Skip only if already claimed THIS day (not a stale flag from a previous day).
            bool claimedToday = storedDailyDay == todayInt
                             && GetStaticInventory(_state, $"challenge_claimed_{id}") == 1;
            if (claimedToday) continue;
            SetStaticInventory(_state, $"challenge_progress_{id}", todayInt);
        }
        foreach (var id in weeklyIds)
        {
            if (!completed.Contains(id)) continue;
            // Skip only if already claimed THIS week.
            bool claimedThisWeek = storedWeeklyDay == weekInt
                                && GetStaticInventory(_state, $"challenge_claimed_{id}") == 1;
            if (claimedThisWeek) continue;
            SetStaticInventory(_state, $"challenge_progress_{id}", weekInt);
        }

        if (completed.Count > 0)
        {
            WorldGameStateStore.Save(_state);
            GameLog.Log($"[CareerController] Challenge progress after race: {string.Join(", ", completed)}");
        }

        // ── Field event distance milestone achievements ────────────────────────
        var achieveSvc = RunCyra.Career.AchievementNotificationService.Instance;
        if (achieveSvc != null && isFieldEvent && finishTime > 0f)
        {
            string focEvN = (_state?.focusEvent ?? string.Empty).ToUpperInvariant();
            bool isTJ = focEvN == "TJ" || focEvN == "TRIPLE JUMP";

            bool isFemaleAthlete = string.Equals(_state?.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
            if (isTJ) achieveSvc.CheckTripleJumpMilestone(finishTime, isFemaleAthlete);
            else      achieveSvc.CheckLongJumpMilestone(finishTime, isFemaleAthlete);

            // Foul-free session achievement
            if (!hadFoulAttempt && validJumps >= 3)
                achieveSvc.CheckFieldFoulFree();
        }
    }

    // ── Challenge reward lookup ────────────────────────────────────────────────
    /// Returns false if challengeId is not part of the authoritative challenge catalog.
    private static bool TryGetChallengeRewards(string challengeId, out bool isWeekly, out int xp, out int coins)
    {
        switch (challengeId)
        {
            // Daily rewards
            case "reaction_sub135":       isWeekly = false; xp = 200;  coins = 150;  return true;
            case "reaction_sub155":       isWeekly = false; xp = 100;  coins = 80;   return true;
            case "top3_finish":           isWeekly = false; xp = 250;  coins = 200;  return true;
            case "win_race":              isWeekly = false; xp = 400;  coins = 350;  return true;
            case "break_pb":              isWeekly = false; xp = 300;  coins = 250;  return true;
            case "train_session":         isWeekly = false; xp = 120;  coins = 90;   return true;
            case "combo_x3":              isWeekly = false; xp = 150;  coins = 100;  return true;
            case "earn_fans":             isWeekly = false; xp = 130;  coins = 100;  return true;
            case "no_false_start":        isWeekly = false; xp = 120;  coins = 90;   return true;
            case "spend_coins":           isWeekly = false; xp = 100;  coins = 50;   return true;
            case "speed_full_send":       isWeekly = false; xp = 180;  coins = 120;  return true;
            case "speed_top_gear":        isWeekly = false; xp = 100;  coins = 80;   return true;
            case "comeback_win":          isWeekly = false; xp = 500;  coins = 400;  return true;
            case "challenge_solar_run":   isWeekly = false; xp = 250;  coins = 180;  return true;
            case "challenge_frost_run":   isWeekly = false; xp = 250;  coins = 180;  return true;
            case "challenge_void_run":    isWeekly = false; xp = 250;  coins = 180;  return true;
            case "challenge_emerald_run": isWeekly = false; xp = 250;  coins = 180;  return true;
            // Field-event daily rewards
            case "jump_distance_goal":    isWeekly = false; xp = 280;  coins = 220;  return true;
            case "jump_foul_free":        isWeekly = false; xp = 180;  coins = 140;  return true;
            case "jump_valid_3":          isWeekly = false; xp = 160;  coins = 120;  return true;
            case "jump_break_pb":         isWeekly = false; xp = 350;  coins = 280;  return true;
            // Middle-distance daily rewards
            case "md_time_goal":          isWeekly = false; xp = 280;  coins = 220;  return true;
            case "md_negative_split":     isWeekly = false; xp = 200;  coins = 160;  return true;
            // Weekly rewards
            case "season_podiums_3":      isWeekly = true;  xp = 700;  coins = 550;  return true;
            case "fans_milestone":        isWeekly = true;  xp = 600;  coins = 500;  return true;
            case "pb_margin":             isWeekly = true;  xp = 800;  coins = 600;  return true;
            case "train_4_sessions":      isWeekly = true;  xp = 500;  coins = 400;  return true;
            case "win_national":          isWeekly = true;  xp = 1000; coins = 800;  return true;
            case "win_world":             isWeekly = true;  xp = 1500; coins = 1200; return true;
            // Field-event weekly rewards
            case "jump_weekly_distance":  isWeekly = true;  xp = 900;  coins = 720;  return true;
            case "jump_win_field_meet":   isWeekly = true;  xp = 1000; coins = 800;  return true;
            default:                      isWeekly = false; xp = 0;    coins = 0;    return false;
        }
    }

    /// <summary>
    /// Returns the player's best stored mark for their focusEvent.
    /// For field events returns metres; for track returns seconds.
    /// Used internally by EvaluateChallengesAfterRace (static context).
    /// </summary>
    private static float GetStaticPersonalBest(WorldGameState state)
    {
        if (state?.personalRecords == null) return 0f;
        string target = state.focusEvent ?? "100m";
        foreach (var pr in state.personalRecords)
        {
            if (pr.bestTime > 0f &&
                string.Equals(pr.eventName, target, StringComparison.OrdinalIgnoreCase))
                return pr.bestTime;
        }
        return 0f;
    }

    private const int MaxGeneLevel = 5;

    private void HandleUpdateGenetics(CareerMessage msg)
    {
        if (_state == null) return;

        // Enforce monotonic progression within [currentLevel, MaxGeneLevel] and authoritative costs
        // matching GeneLocusData in Flutter (lib/models/gene_locus.dart).
        if (msg.actn3Level < _state.actn3Level || msg.actn3Level > MaxGeneLevel ||
            msg.pparLevel  < _state.pparLevel  || msg.pparLevel  > MaxGeneLevel ||
            msg.mct1Level  < _state.mct1Level  || msg.mct1Level  > MaxGeneLevel ||
            msg.aceLevel   < _state.aceLevel   || msg.aceLevel   > MaxGeneLevel ||
            msg.mstnLevel  < _state.mstnLevel  || msg.mstnLevel  > MaxGeneLevel)
        {
            GameLog.Warn("[CareerController] Rejected out-of-bounds genetics level update.");
            SendGeneticProfile();
            return;
        }

        if (msg.rnaShards < 0 || msg.glycogenCores < 0 || msg.talentPoints < 0 ||
            msg.talentPoints > _state.talentPoints)
        {
            GameLog.Warn("[CareerController] Rejected invalid genetics/talent currency values.");
            SendGeneticProfile();
            return;
        }

        int dActn3 = msg.actn3Level - _state.actn3Level;
        int dPpar  = msg.pparLevel  - _state.pparLevel;
        int dMct1  = msg.mct1Level  - _state.mct1Level;
        int dAce   = msg.aceLevel   - _state.aceLevel;
        int dMstn  = msg.mstnLevel  - _state.mstnLevel;

        int requiredRna = dActn3 * 3 + dPpar * 2 + dMct1 * 4 + dAce * 3 + dMstn * 4;
        int requiredGly = dActn3 * 1 + dPpar * 2 + dMct1 * 1 + dAce * 2 + dMstn * 2;

        if (_state.rnaShards < requiredRna || _state.glycogenCores < requiredGly ||
            msg.rnaShards > _state.rnaShards - requiredRna ||
            msg.glycogenCores > _state.glycogenCores - requiredGly)
        {
            GameLog.Warn("[CareerController] Rejected unaffordable or forged genetics currency update.");
            SendGeneticProfile();
            return;
        }

        _state.actn3Level = msg.actn3Level;
        _state.pparLevel  = msg.pparLevel;
        _state.mct1Level  = msg.mct1Level;
        _state.aceLevel   = msg.aceLevel;
        _state.mstnLevel  = msg.mstnLevel;
        _state.rnaShards     -= requiredRna;
        _state.glycogenCores -= requiredGly;
        _state.talentPoints   = msg.talentPoints;

        WorldGameStateStore.Save(_state);
        SendGeneticProfile();
    }

    private void SendGeneticProfile()
    {
        if (_state == null) return;
        var dict = new Dictionary<string, object>
        {
            ["type"]          = "genetic_profile",
            ["actn3Level"]    = _state.actn3Level,
            ["pparLevel"]     = _state.pparLevel,
            ["mct1Level"]     = _state.mct1Level,
            ["aceLevel"]      = _state.aceLevel,
            ["mstnLevel"]     = _state.mstnLevel,
            ["rnaShards"]     = _state.rnaShards,
            ["glycogenCores"] = _state.glycogenCores,
            ["talentPoints"]  = _state.talentPoints,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "genetic_profile", RunCyra.Core.MiniJSONHelper.Serialize(dict));
    }

    private void HandleResetTalents()
    {
        if (_state == null) return;

        int cost = 100;
        if (_state.coins >= cost)
        {
            _state.coins -= cost;
        }
        else
        {
            _state.coins = 0;
        }

        WorldGameStateStore.Save(_state);
        SendStateUpdate();
        GameLog.Log($"[CareerController] Talents reset requested. Coins deducted: {_state.coins}");
    }

    // Static versions for use by EvaluateChallengesAfterRace (called from StadiumRaceController)
    private static int GetStaticInventory(WorldGameState state, string key)
    {
        foreach (var e in state.inventory) if (e.itemId == key) return e.quantity;
        return 0;
    }
    private static void SetStaticInventory(WorldGameState state, string key, int value)
    {
        foreach (var e in state.inventory) { if (e.itemId == key) { e.quantity = value; return; } }
        state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = value });
    }
}
