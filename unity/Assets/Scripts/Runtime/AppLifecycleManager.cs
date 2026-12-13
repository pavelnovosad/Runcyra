using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Core
{
    /// <summary>
    /// Central app-lifecycle MonoBehaviour.
    ///
    /// Attach to a persistent root GameObject in the first scene (Bootstrap).
    /// Handles:
    ///   OnApplicationPause(true)  → record quit timestamp, save state, cancel heavy systems
    ///   OnApplicationPause(false) → load state, run offline progression, reschedule notifications
    ///   OnApplicationQuit         → final save
    ///   Awake                     → first-run init (SaveMigration + Validate + Offline check)
    ///
    /// Order of operations on resume:
    ///   1. Load WorldGameState via WorldGameStateStore.Load()
    ///   2. Run SaveMigrationService.Migrate() + Validate()
    ///   3. Compute offline elapsed time from PlayerPrefs "quit_timestamp"
    ///   4. Run OfflineProgressionService.Compute()
    ///   5. Advance rivals via RivalAthleteService.SimulateOfflineProgress()
    ///   6. Apply fan decay via FanGrowthService.ApplyDailyDecay()
    ///   7. Advance injury recovery via InjuryRecoveryService
    ///   8. Schedule push notifications
    ///   9. Send state_update to Flutter bridge
    ///   10. Save state
    /// </summary>
    public sealed class AppLifecycleManager : MonoBehaviour
    {
        // ── Singleton ─────────────────────────────────────────────────────────────
        public static AppLifecycleManager Instance { get; private set; }

        private const string QuitTimestampKey = "runcyra_quit_utc";
        private const double MaxOfflineHours  = 72.0;

        private WorldGameState _state;
        private bool _initialised;

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            DontDestroyOnLoad(gameObject);
            Initialise();
        }

        private void OnApplicationPause(bool pausing)
        {
            if (pausing)
                OnAppBackground();
            else
                OnAppForeground();
        }

        private void OnApplicationQuit()
        {
            RecordQuitTimestamp();
            if (_state != null) WorldGameStateStore.Save(_state);
        }

        // ── Init (called once at Awake) ───────────────────────────────────────────
        private void Initialise()
        {
            if (_initialised) return;
            _initialised = true;

            // 1. Load + migrate + validate
            _state = WorldGameStateStore.Load();
            bool migrated = SaveMigrationService.Migrate(_state);  // must run BEFORE Validate
            if (migrated)
                GameLog.Log($"[AppLifecycle] Save migrated to v{SaveMigrationService.CurrentVersion}");
            var issues = SaveMigrationService.Validate(_state);
            if (issues.Count > 0)
                GameLog.Log($"[AppLifecycle] Validation fixed: {string.Join(", ", issues)}");

            // 2. Offline progression (first launch might have no quit timestamp)
            string quitStr = PlayerPrefs.GetString(QuitTimestampKey, string.Empty);
            if (!string.IsNullOrEmpty(quitStr) && DateTime.TryParse(quitStr, null,
                    System.Globalization.DateTimeStyles.RoundtripKind, out DateTime quitTime))
            {
                double elapsed = (DateTime.UtcNow - quitTime).TotalHours;
                RunOfflineProgression(elapsed);
            }

            // 3. First-run tutorial check.
            // Guard with both flags: _state.tutorialSeen (persisted in save file) AND
            // TutorialSequenceService.IsComplete (PlayerPrefs) so a corrupted save can't
            // retrigger the tutorial for a player who already completed it.
            if (!_state.tutorialSeen && !TutorialSequenceService.IsComplete)
            {
                if (TutorialSequenceService.Instance != null)
                {
                    // Subscribe so we can mark the save-file flag when the tutorial ends.
                    TutorialSequenceService.Instance.OnTutorialComplete += OnTutorialFinished;
                    TutorialSequenceService.Instance.StartTutorial();
                }
            }
            else if (!_state.tutorialSeen && TutorialSequenceService.IsComplete)
            {
                // PlayerPrefs says done but save file doesn't — reconcile.
                _state.tutorialSeen = true;
            }

            // 4. Ensure rivals are seeded for the current tier.
            // Safe to call even if already initialised — skips existing profiles.
            RivalAthleteService.InitialiseRivals(_state, SeasonProgressionService.GetCurrentTier(_state));

            // 5. Schedule daily push notifications
            ScheduleNotifications();

            // 7. Performance preset (put governor into idle mode until user interacts)
            MobilePerformanceGovernor.SetHighActivityMode(false);

            // 8. Register state with CareerController so it can handle Flutter messages
            CareerController.SetState(_state);

            // 9. Send initial state to Flutter
            SendStateToFlutter();

            WorldGameStateStore.Save(_state);
            GameLog.Log($"[AppLifecycle] Initialised — {_state.athleteName}, S{_state.season}W{_state.seasonWeek}");
        }

        // ── Foreground ────────────────────────────────────────────────────────────
        private void OnAppForeground()
        {
            if (_state == null) { Initialise(); return; }

            string quitStr = PlayerPrefs.GetString(QuitTimestampKey, string.Empty);
            if (!string.IsNullOrEmpty(quitStr) && DateTime.TryParse(quitStr, null,
                    System.Globalization.DateTimeStyles.RoundtripKind, out DateTime quitTime))
            {
                double elapsed = (DateTime.UtcNow - quitTime).TotalHours;
                if (elapsed >= 0.1)   // at least 6 minutes away
                    RunOfflineProgression(elapsed);
            }

            ScheduleNotifications();
            SendStateToFlutter();
            WorldGameStateStore.Save(_state);
            GameLog.Log("[AppLifecycle] Returned to foreground");
        }

        // ── Background ────────────────────────────────────────────────────────────
        private void OnAppBackground()
        {
            RecordQuitTimestamp();
            if (_state != null) WorldGameStateStore.Save(_state);

            // Cancel stale notifications then schedule fresh ones so the player
            // receives reminders while the app is in the background.
            RunCyra.Core.PushNotificationService.CancelAll();
            ScheduleNotifications();
            GameLog.Log("[AppLifecycle] App backgrounded, state saved, notifications scheduled");
        }

        // ── Offline progression ───────────────────────────────────────────────────
        private void RunOfflineProgression(double elapsedHours)
        {
            elapsedHours = Math.Min(elapsedHours, MaxOfflineHours);
            if (elapsedHours < 0.1) return;

            var rng = new System.Random();

            // Stat/energy/fan/coin gains
            var quitDt = DateTime.UtcNow - TimeSpan.FromHours(elapsedHours);
            // activeContract: weekly coin payment for active sponsor contract
            int contractWeeks = 0;
            foreach (var e in _state.inventory)
                if (e.itemId == "contract_weeks_remaining") { contractWeeks = e.quantity; break; }

            // Map contractId → weekly rate (mirrors WeeklyProgressionService.CreditSponsorCoins)
            int weeklyContractRate = (_state.currentContractId ?? "") switch
            {
                "sponsor_local_deal"    => contractWeeks > 0 ? 50  : 0,
                "sponsor_national_deal" => contractWeeks > 0 ? 150 : 0,
                "sponsor_world_deal"    => contractWeeks > 0 ? 400 : 0,
                _                       => 0,
            };

            var offlineResult = RunCyra.Career.OfflineProgressionService.Calculate(
                quitDt, DateTime.UtcNow,
                currentFatigue:  100f - _state.energy,   // fatigue = inverse of energy
                isInjured:       !string.Equals(_state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase),
                prestige:        _state.prestige,
                activeContract:  weeklyContractRate);

            // Apply offline gains to state (Calculate only computes; we must apply here)
            int energyRestored = Mathf.RoundToInt(offlineResult.fatigueRecovered);
            _state.energy  = Mathf.Clamp(_state.energy + energyRestored, 0, 100);
            _state.fans   += Mathf.Max(0, offlineResult.fansGained);
            _state.coins  += Mathf.Max(0, offlineResult.coinsGained);

            // Stat XP from background training while away.
            // Scale: 2500 → 24h offline ≈ 40 XP, 72h offline ≈ 120 XP (≈ 1–2 light sessions).
            // Distributed evenly across all stats (recovery-session weights).
            int offlineXP = Mathf.RoundToInt(offlineResult.statGainPercent * 2500f);
            if (offlineXP > 0)
                AthleteXPService.ApplyDailyChallengeXP(_state, offlineXP);

            // Rival advancement
            RivalAthleteService.SimulateOfflineProgress(_state, elapsedHours, rng);

            // Fan decay — uses last-active date
            FanGrowthService.ApplyDailyDecay(_state, DateTime.UtcNow - TimeSpan.FromHours(elapsedHours));

            // Injury recovery — InjuryRecoveryService operates on InjuryState not WorldGameState directly;
            // we advance injury status string based on elapsed weeks
            bool injuryHealed = AdvanceInjuryStatus(elapsedHours);

            // Daily challenge refresh — instance method on per-state service
            // (DailyChallengeService is not static; calendar refresh handled by save migration)

            // Send welcome-back to Flutter
            SendOfflineResultToFlutter(offlineResult, elapsedHours, injuryHealed, offlineXP);

            GameLog.Log($"[AppLifecycle] Offline {elapsedHours:F1}h — fans+{offlineResult.fansGained} coins+{offlineResult.coinsGained} xp+{offlineXP}");
        }

        // ── Push notification scheduling ──────────────────────────────────────────
        private void ScheduleNotifications()
        {
            if (_state == null) return;

            PushNotificationService.ScheduleDailyChallenge();

            if (_state.energy < 80)
                PushNotificationService.ScheduleEnergyRecovery(_state.energy);

            if (!string.Equals(_state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase))
            {
                int injuryWeeks = GetInjuryWeeksRemaining();
                if (injuryWeeks > 0)
                    PushNotificationService.ScheduleInjuryHealed(injuryWeeks);
            }

            // Meet reminder: find next uncompleted meet
            foreach (var entry in _state.seasonCalendar)
            {
                if (!entry.completed && entry.week > _state.seasonWeek)
                {
                    int weeksAway = entry.week - _state.seasonWeek;
                    var meetDate = DateTime.UtcNow.AddDays(weeksAway * 7);
                    PushNotificationService.ScheduleMeetReminder(entry.meetId, meetDate);
                    break;
                }
            }

            // Fan milestone
            var (nextMilestone, _, _) = FanGrowthService.GetNextMilestone(_state.fans);
            if (nextMilestone > 0)
                PushNotificationService.ScheduleFanMilestone(_state.fans, nextMilestone);

            // Sponsor contract expiry — remind 1 week before it ends
            if (!string.IsNullOrEmpty(_state.currentContractId))
            {
                int contractWeeksLeft = 0;
                foreach (var e in _state.inventory)
                    if (e.itemId == "contract_weeks_remaining") { contractWeeksLeft = e.quantity; break; }
                if (contractWeeksLeft > 0 && contractWeeksLeft <= 4)
                {
                    string sponsorLabel = _state.currentContractId switch
                    {
                        "sponsor_local_deal"    => "Local Sponsor",
                        "sponsor_national_deal" => "National Sponsor",
                        "sponsor_world_deal"    => "World Sponsor",
                        _                       => "Sponsor",
                    };
                    var expiryDate = DateTime.UtcNow.AddDays(contractWeeksLeft * 7.0);
                    PushNotificationService.ScheduleSponsorRenewal(sponsorLabel, expiryDate);
                }
            }

            // Offline progress summary — nudge the player after 8h away
            PushNotificationService.ScheduleOfflineProgressSummary(8.0);

            // Weekly challenge reminder — fire next Monday UTC
            PushNotificationService.ScheduleWeeklyChallenge();

            // Discipline-specific re-engagement: LJ/TJ nudge back to runway;
            // 800m/1500m nudge to the track for their aerobic session.
            if (_state != null)
            {
                string focEvN = (_state.focusEvent ?? string.Empty).ToUpperInvariant();
                bool isFocusField  = focEvN == "LJ" || focEvN == "LONG JUMP" ||
                                     focEvN == "TJ" || focEvN == "TRIPLE JUMP";
                bool isFocusMiddle = focEvN == "800M" || focEvN == "1500M";
                bool hasRecentResult = _state.recentResults != null && _state.recentResults.Count > 0;

                if (isFocusField && (!hasRecentResult || _state.racesRun == 0))
                {
                    float pb = 0f;
                    if (_state.personalRecords != null)
                        foreach (var pr in _state.personalRecords)
                            if (string.Equals(pr.eventName, _state.focusEvent, StringComparison.OrdinalIgnoreCase))
                            { pb = pr.bestTime; break; }
                    PushNotificationService.ScheduleFieldSessionOpen(_state.focusEvent, pb);
                }
                else if (isFocusMiddle && (!hasRecentResult || _state.racesRun == 0))
                {
                    // Middle-distance athletes: nudge back to the track with their target event.
                    float pb = 0f;
                    if (_state.personalRecords != null)
                        foreach (var pr in _state.personalRecords)
                            if (string.Equals(pr.eventName, _state.focusEvent, StringComparison.OrdinalIgnoreCase))
                            { pb = pr.bestTime; break; }
                    // Reuse the field-session open notification with middle-distance event name
                    PushNotificationService.ScheduleFieldSessionOpen(_state.focusEvent, pb);
                }
            }
        }

        // ── Flutter bridge ────────────────────────────────────────────────────────
        private void SendStateToFlutter()
        {
            if (_state == null) return;
            var payload = new System.Collections.Generic.Dictionary<string, object>
            {
                ["type"]          = "state_update",
                ["athleteName"]   = _state.athleteName,
                ["season"]        = _state.season,
                ["seasonWeek"]    = _state.seasonWeek,
                ["energy"]        = _state.energy,
                ["morale"]        = _state.morale,
                ["fans"]          = _state.fans,
                ["coins"]         = _state.coins,
                ["prestige"]      = _state.prestige,
                ["nationalRank"]  = _state.nationalRank,
                ["worldRank"]     = _state.worldRank,
                ["injuryStatus"]  = _state.injuryStatus ?? "healthy",
                ["racesRun"]      = _state.racesRun,
                ["raceWins"]      = _state.raceWins,
                ["trainingLoad"]  = _state.trainingLoad,
                ["focusEvent"]    = _state.focusEvent ?? "100m",
                ["currentTier"]   = SeasonProgressionService.GetCurrentTier(_state),
                ["nextMeetId"]    = _state.nextMeetId  ?? "",
                ["activeMeetId"]  = _state.activeMeetId ?? "",
                // Stat levels so CareerHubScreen can render the stats panel on first load
                ["speedLevel"]        = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Speed),
                ["enduranceLevel"]    = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Endurance),
                ["strengthLevel"]     = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Strength),
                ["techniqueLevel"]    = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Technique),
                ["mentalLevel"]       = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.MentalFocus),
                ["currentContractId"] = _state.currentContractId ?? "",
                // Race history — last 8 entries for Flutter history view
                ["raceHistory"]       = BuildRaceHistoryPayload(8),
            };
            RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
                "state_update", MiniJSONHelper.Serialize(payload));
        }

        /// Serialises the most recent N entries of raceHistoryV2 as a list of dicts
        /// matching GameRaceResult.fromJson's expected keys.
        private System.Collections.Generic.List<object> BuildRaceHistoryPayload(int maxEntries)
        {
            var list = new System.Collections.Generic.List<object>();
            if (_state?.raceHistoryV2 == null) return list;

            int count = 0;
            foreach (var entry in _state.raceHistoryV2)
            {
                if (count++ >= maxEntries) break;

                // Format result: field events (LJ/TJ) show metres; track events show time.
                float t = entry.finishTime;
                string evKey = (entry.eventName ?? string.Empty).ToUpperInvariant();
                bool entryIsField = evKey == "LJ" || evKey == "LONG JUMP" || evKey == "TJ" || evKey == "TRIPLE JUMP";
                string perf;
                if (entryIsField)
                {
                    perf = $"{t:0.00}m";
                }
                else
                {
                    perf = t >= 60f
                        ? $"{(int)(t / 60)}:{t % 60:00.00}"
                        : $"{t:0.000}s";
                }
                if (!entry.windLegal) perf += " w";
                if (entry.personalBest) perf += " PB";

                string meetName = entry.meetId;
                var meetData = GameDataProvider.FindMeet(entry.meetId);
                if (meetData != null) meetName = meetData.displayName ?? meetName;

                list.Add(new System.Collections.Generic.Dictionary<string, object>
                {
                    ["meetName"]      = meetName,
                    ["event"]         = entry.eventName ?? "100m",
                    ["place"]         = entry.place,
                    ["performance"]   = perf,
                    ["summary"]       = entry.personalBest ? "Personal Best" : $"P{entry.place}",
                    ["prestigeChange"]= entry.rankingPoints,
                    ["fansChange"]    = entry.fansGained,
                    ["xpGained"]      = entry.xpGained,
                    ["coinsGained"]   = entry.coinsGained,
                    ["season"]        = entry.season,
                    ["week"]          = entry.week,
                    ["timestamp"]     = entry.timestampUtcMs > 0
                        ? System.DateTimeOffset.FromUnixTimeMilliseconds(entry.timestampUtcMs)
                                         .UtcDateTime.ToString("O")
                        : System.DateTime.UtcNow.ToString("O"),
                });
            }
            return list;
        }

        private void SendOfflineResultToFlutter(
            RunCyra.Career.OfflineProgressionService.OfflineResult r, double elapsedHours,
            bool injuryHealed = false, int xpGained = 0)
        {
            int energyGained   = Mathf.RoundToInt(r.fatigueRecovered); // fatigueRecovered maps to energy restored
            int weeksAdvanced  = Mathf.FloorToInt((float)(elapsedHours / (24.0 * 7.0)));

            var payload = new System.Collections.Generic.Dictionary<string, object>
            {
                ["type"]              = "offline_progress",
                ["elapsedHours"]      = elapsedHours,
                // Fan fields — Flutter expects both 'fans' (total) and 'fanDelta' (change)
                ["fans"]              = _state.fans,
                ["fanDelta"]          = r.fansGained,
                ["fansGained"]        = r.fansGained,   // alias for compatibility
                // Coins
                ["coinsGained"]       = r.coinsGained,
                ["coins"]             = _state.coins,
                // Energy
                ["energyGained"]      = energyGained,
                ["energyAfter"]       = _state.energy,
                ["fatigueRecovered"]  = r.fatigueRecovered,
                // Weeks
                ["weeksAdvanced"]     = weeksAdvanced,
                ["seasonWeek"]        = _state.seasonWeek,
                // Injury — injuryProgress is a bool (true = fully healed offline)
                ["injuryProgress"]    = injuryHealed,
                ["injuryStatus"]      = _state.injuryStatus ?? "healthy",
                // XP
                ["xpGained"]          = xpGained,
                // Narrative
                ["statGainPercent"]   = r.statGainPercent,
                ["welcomeMessage"]    = r.welcomeMessage ?? "",
                ["rivalNotes"]        = BuildRivalNotes(elapsedHours),
            };
            RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
                "offline_progress", MiniJSONHelper.Serialize(payload));
        }

        // ── Helpers ───────────────────────────────────────────────────────────────
        private void RecordQuitTimestamp()
        {
            PlayerPrefs.SetString(QuitTimestampKey,
                DateTime.UtcNow.ToString("O")); // ISO-8601 round-trip
            PlayerPrefs.Save();
        }

        private int GetInjuryWeeksRemaining()
        {
            return _state.injuryStatus switch
            {
                "minor"             => 1,
                "moderate"          => 3,
                "major"             => 6,
                "career_threatening"=> 12,
                _                   => 0,
            };
        }

        /// <summary>
        /// Advances injury status based on elapsed real time.
        /// Minor: heals after 1 week. Moderate: 3 weeks. Major: 6 weeks.
        /// Returns true if the injury fully healed during this offline period.
        /// </summary>
        private bool AdvanceInjuryStatus(double elapsedHours)
        {
            if (string.Equals(_state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase)) return false;
            float weeksElapsed = (float)(elapsedHours / (24.0 * 7.0));
            int recoveryWeeks = GetInjuryWeeksRemaining();

            // High endurance XP improves offline healing rate (mirrors WeeklyProgressionService logic).
            float enduranceFrac  = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Endurance)
                                   / (float)AthleteXPService.MaxStatLevel;
            float recoveryRate   = 1f + enduranceFrac * 0.30f;  // 1.0–1.30×

            // Track weeks-in-recovery in inventory
            float currentWeeks = GetInventoryFloat(_state, "injury_weeks_recovered");
            currentWeeks += weeksElapsed * recoveryRate;
            SetInventoryFloat(_state, "injury_weeks_recovered", currentWeeks);

            if (currentWeeks >= recoveryWeeks)
            {
                // Heal
                _state.injuryStatus = "healthy";
                // Reset risk so DetermineInjuryStatus cannot immediately re-derive the injury.
                _state.injuryRisk = Mathf.Clamp(_state.injuryRisk / 3, 0, 25);
                SetInventoryFloat(_state, "injury_weeks_recovered", 0);
                GameLog.Log($"[AppLifecycle] Injury healed during offline period — risk reset to {_state.injuryRisk}");
                return true;
            }
            return false;
        }

        private static float GetInventoryFloat(WorldGameState state, string key)
        {
            foreach (var e in state.inventory)
                if (e.itemId == key) return e.quantity / 1000f;
            return 0f;
        }

        private static void SetInventoryFloat(WorldGameState state, string key, float value)
        {
            int encoded = Mathf.RoundToInt(value * 1000);
            foreach (var e in state.inventory)
            {
                if (e.itemId == key) { e.quantity = encoded; return; }
            }
            state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = encoded });
        }

        /// <summary>
        /// Builds a list of rival advancement notes for the offline progress screen.
        /// Each entry is a Dictionary with `name`, `note`, and `severity` keys.
        /// Called after SimulateOfflineProgress has already updated rival PBs in state.
        /// </summary>
        private System.Collections.Generic.List<object> BuildRivalNotes(double elapsedHours)
        {
            var notes = new System.Collections.Generic.List<object>();
            if (_state == null) return notes;

            var rivals = RivalAthleteService.GetRivals(_state);
            foreach (var r in rivals)
            {
                if (r.personalBest <= 0f) continue;

                // Summarise what happened to this rival while the player was offline.
                // SimulateOfflineProgress already moved pbMs; compare to player's own PB.
                // Fallback depends on event type: track = slow time, field = short distance.
                string focEvN = (_state.focusEvent ?? "100m").ToUpperInvariant();
                bool isFieldFocEv = focEvN == "LJ" || focEvN == "LONG JUMP" || focEvN == "TJ" || focEvN == "TRIPLE JUMP";
                bool isFemaleOffline = string.Equals(_state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
                // Fallback PB is event- and gender-specific so rival gap comparisons are meaningful.
                // Using a single track fallback (e.g. 10.60 s) would make all 400m/800m rivals
                // appear slower than the player, suppressing every offline rival note.
                float playerPB = focEvN switch
                {
                    "TJ" or "TRIPLE JUMP"      => isFemaleOffline ? 10.80f : 12.80f,
                    "LJ" or "LONG JUMP"        => isFemaleOffline ?  5.00f :  6.80f,
                    "60M"                      => isFemaleOffline ?  8.50f :  7.80f,
                    "100M"                     => isFemaleOffline ? 14.00f : 12.50f,
                    "200M"                     => isFemaleOffline ? 29.00f : 26.00f,
                    "300M"                     => isFemaleOffline ? 45.00f : 41.00f,
                    "400M"                     => isFemaleOffline ? 65.00f : 58.00f,
                    "100M HURDLES" or "100H"   => 17.50f,
                    "110M HURDLES" or "110H"   => 18.00f,
                    "300M HURDLES" or "300H"   => isFemaleOffline ? 52.00f : 46.00f,
                    "400M HURDLES" or "400H"   => isFemaleOffline ? 75.00f : 67.00f,
                    "800M"                     => isFemaleOffline ? 175.00f : 160.00f,
                    "1500M"                    => isFemaleOffline ? 380.00f : 345.00f,
                    _                          => isFemaleOffline ? 14.00f  : 12.50f,
                };
                foreach (var pr in _state.personalRecords)
                {
                    if (pr.bestTime > 0f &&
                        string.Equals(pr.eventName, _state.focusEvent, System.StringComparison.OrdinalIgnoreCase))
                    { playerPB = pr.bestTime; break; }
                }

                // For track: gap < 0 = rival faster = warning. For field: gap > 0 = rival further = warning.
                float gap = r.personalBest - playerPB;
                string note;
                string severity;

                // Track: rival faster → gap < 0 → show note when gap < 0.05 (i.e. within 0.05s or ahead).
                // Field: rival farther → gap > 0 → show note when gap > -0.05 (i.e. within 0.05m or ahead).
                bool rivalIsNoteworthy = isFieldFocEv ? gap > -0.05f : gap < 0.05f;
                if (elapsedHours >= 8 && rivalIsNoteworthy)
                {
                    bool isMidFocEv = !isFieldFocEv && (focEvN == "800M" || focEvN == "1500M");
                    // Format rival PB: "1:47.50" for middle-distance, "8.05m" for field, "10.234s" for sprints.
                    string rivalPbStr;
                    if (isFieldFocEv)
                        rivalPbStr = $"{r.personalBest:0.000}m";
                    else if (isMidFocEv && r.personalBest >= 60f)
                    { int rm = UnityEngine.Mathf.FloorToInt(r.personalBest / 60f); float rs = r.personalBest - rm * 60f; rivalPbStr = $"{rm}:{rs:00.00}"; }
                    else
                        rivalPbStr = $"{r.personalBest:0.000}s";
                    string gapStr = isFieldFocEv ? $"{gap:+0.000;-0.000}m" : $"{gap:+0.000;-0.000}s";
                    note     = $"{r.displayName} ({r.nationCode}) has been training hard. PB: {rivalPbStr} — gap to you: {gapStr}";
                    // Track: gap < 0 = rival faster = warning. Field: gap > 0 = rival farther = warning.
                    severity = (isFieldFocEv ? gap > 0f : gap < 0f) ? "warning" : "info";
                }
                else if (r.comebackMomentum > 0.5f)
                {
                    note     = $"{r.displayName} is in comeback form — watch out this season.";
                    severity = "warning";
                }
                else
                {
                    continue; // Nothing noteworthy — skip this rival
                }

                notes.Add(new System.Collections.Generic.Dictionary<string, object>
                {
                    ["name"]     = r.displayName,
                    ["note"]     = note,
                    ["severity"] = severity,
                });
            }

            return notes;
        }

        // ── Tutorial callbacks ─────────────────────────────────────────────────────
        private void OnTutorialFinished()
        {
            if (_state != null)
            {
                _state.tutorialSeen = true;
                WorldGameStateStore.Save(_state);
                GameLog.Log("[AppLifecycle] Tutorial complete — tutorialSeen persisted");
            }
        }

        // ── Public API (called by other MonoBehaviours) ───────────────────────────
        public WorldGameState State => _state;

        public void SaveNow()
        {
            if (_state != null) WorldGameStateStore.Save(_state);
        }

        public void ForceOfflineProgression(double hours)
        {
            RunOfflineProgression(hours);
            SaveNow();
        }

        /// <summary>
        /// Reload state from disk (written by another controller) and immediately
        /// broadcast a state_update to Flutter. Safe to call from any MonoBehaviour
        /// after it has persisted changes via WorldGameStateStore.Save().
        /// </summary>
        public void ReloadAndBroadcastState()
        {
            _state = WorldGameStateStore.Load();
            CareerController.SetState(_state);
            SendStateToFlutter();
        }
    }
}
