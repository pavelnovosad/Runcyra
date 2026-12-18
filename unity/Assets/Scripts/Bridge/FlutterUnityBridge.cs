using System;
using System.Security.Cryptography;
using System.Text;
using UnityEngine;
using FlutterUnityIntegration;
using UnityEngine.SceneManagement;
using RunCyra;
using RunCyra.Bridge;

public class FlutterUnityBridge : MonoBehaviour
{
    [Serializable]
    public class SyncDataBootstrap
    {
        public string lastSyncTimestamp;
        public float todayCalories;
        public float todayDistanceKm;
        public int pendingSponsorCoins;
        public int pendingEnergyRestored;
        public string activeSponsorshipId;
        public float weeklyAccumulatedKm;
    }

    [Serializable]
    public class WorldBootstrap
    {
        public string athleteName;
        public string focusEvent;
        public string raceStrategy;
        public string runnerGender;
        public string runnerKitKey;
        public int runnerKitColorValue;
        public int season;
        public int seasonWeek;
        public int energy;
        public int morale;
        public int form;
        public int prestige;
        public int fans;
        public string dailyMeetDate;
        public string initialAtmosphere;
        public bool isPro;
        public SyncDataBootstrap syncData;
        public System.Collections.Generic.List<string> activeSkills;
        public System.Collections.Generic.List<string> unlockedTalents;
        public int rnaShards;
        public int glycogenCores;
        public int talentPoints;
        public int actn3Level;
        public int pparLevel;
        public int mct1Level;
        public int aceLevel;
        public int mstnLevel;
        public int reaction;
        public string signature;
    }

    private UnityMessageManager _messageManager;
    private WorldBootstrap _lastBootstrap;

    // Energy earned from training in this bootstrap, carried across the block
    // that assigns the bootstrap's own energy value so the restore is applied
    // on top of it rather than being overwritten by it.
    private int _pendingEnergyCredit;

    /// <summary>True only if the most recent InitializeWorld payload passed HMAC-SHA256 verification.</summary>
    public bool LastBootstrapVerified { get; private set; }

    private void Awake()
    {
        _messageManager = GetComponent<UnityMessageManager>();
        if (_messageManager == null)
        {
            _messageManager = FindAnyObjectByType<UnityMessageManager>();
        }
    }

    // Runtime HMAC key injected via environment or one-time bootstrap initializer; never hardcode secrets.
    private static string _bridgeHmacKey =
        Environment.GetEnvironmentVariable("RUNCYRA_UNITY_HMAC_KEY") ?? string.Empty;

    internal static void SetBridgeHmacKey(string key)
    {
        if (!string.IsNullOrEmpty(key) && string.IsNullOrEmpty(_bridgeHmacKey))
        {
            _bridgeHmacKey = key;
        }
    }

    private static string ResolveBridgeHmacKey()
    {
        if (string.IsNullOrEmpty(_bridgeHmacKey))
        {
            var envKey = Environment.GetEnvironmentVariable("RUNCYRA_UNITY_HMAC_KEY");
            if (!string.IsNullOrEmpty(envKey))
            {
                _bridgeHmacKey = envKey;
            }
        }
        return _bridgeHmacKey;
    }

    private static bool FixedTimeEquals(string a, string b)
    {
        if (a == null || b == null || a.Length != b.Length)
        {
            return false;
        }

        int diff = 0;
        for (int i = 0; i < a.Length; i++)
        {
            diff |= char.ToLowerInvariant(a[i]) ^ char.ToLowerInvariant(b[i]);
        }
        return diff == 0;
    }

    private static bool IsHexSha256(string signature)
    {
        if (string.IsNullOrEmpty(signature) || signature.Length != 64)
        {
            return false;
        }

        for (int i = 0; i < signature.Length; i++)
        {
            char c = signature[i];
            bool isHex = (c >= '0' && c <= '9') ||
                         (c >= 'a' && c <= 'f') ||
                         (c >= 'A' && c <= 'F');
            if (!isHex)
            {
                return false;
            }
        }
        return true;
    }

    private static bool TryExtractTrailingSignature(string rawJson, out string signedPart, out string signatureToVerify)
    {
        signedPart = null;
        signatureToVerify = null;
        if (string.IsNullOrEmpty(rawJson))
        {
            return false;
        }

        string trimmed = rawJson.Trim();
        if (!trimmed.StartsWith("{", StringComparison.Ordinal) || !trimmed.EndsWith("}", StringComparison.Ordinal))
        {
            return false;
        }

        const string emptyPrefix = "{\"signature\":\"";
        const string propPrefix = ",\"signature\":\"";

        int quoteStart;
        if (trimmed.StartsWith(emptyPrefix, StringComparison.Ordinal))
        {
            signedPart = "{}";
            quoteStart = emptyPrefix.Length;
        }
        else
        {
            int sigIndex = trimmed.LastIndexOf(propPrefix, StringComparison.Ordinal);
            if (sigIndex <= 0)
            {
                return false;
            }
            signedPart = trimmed.Substring(0, sigIndex) + "}";
            quoteStart = sigIndex + propPrefix.Length;
        }

        int quoteEnd = trimmed.IndexOf('"', quoteStart);
        if (quoteEnd < 0)
        {
            return false;
        }

        // Reject trailing extra tokens after the closing quote except optional whitespace before '}'.
        for (int i = quoteEnd + 1; i < trimmed.Length - 1; i++)
        {
            if (!char.IsWhiteSpace(trimmed[i]))
            {
                return false;
            }
        }

        signatureToVerify = trimmed.Substring(quoteStart, quoteEnd - quoteStart);
        return IsHexSha256(signatureToVerify);
    }

    /// <summary>Verifies an HMAC-SHA256 signed JSON envelope produced by Flutter's UnityBridge / UnitySyncManager.</summary>
    public static bool VerifySignedPayload(string rawJson)
    {
        var key = ResolveBridgeHmacKey();
        if (string.IsNullOrEmpty(key) || !TryExtractTrailingSignature(rawJson, out var signedPart, out var signatureToVerify))
        {
            return false;
        }

        return VerifySignedContent(signedPart, signatureToVerify);
    }

    private static bool VerifySignedContent(string signedPart, string signatureToVerify)
    {
        var key = ResolveBridgeHmacKey();
        if (string.IsNullOrEmpty(key) || !IsHexSha256(signatureToVerify) || string.IsNullOrEmpty(signedPart))
        {
            return false;
        }

        try
        {
            byte[] keyBytes = Encoding.UTF8.GetBytes(key);
            byte[] payloadBytes = Encoding.UTF8.GetBytes(signedPart);

            using (var hmac = new HMACSHA256(keyBytes))
            {
                byte[] hashBytes = hmac.ComputeHash(payloadBytes);
                string computedSignature = BitConverter.ToString(hashBytes).Replace("-", "").ToLowerInvariant();
                return FixedTimeEquals(computedSignature, signatureToVerify);
            }
        }
        catch (Exception e)
        {
            // A malformed payload is a legitimate "not verified" result, but log it so a broken
            // bridge contract is diagnosable rather than silently rejecting every message.
            GameLog.Warn($"[FlutterUnityBridge] Signature verification threw, treating as invalid: {e.Message}");
            return false;
        }
    }

    /// <summary>Parses and HMAC-verifies a bootstrap JSON payload. Returns false on any parse or signature error.</summary>
    public static bool VerifyBootstrapPayload(string rawJson, out WorldBootstrap bootstrap)
    {
        bootstrap = null;
        if (!VerifySignedPayload(rawJson))
        {
            return false;
        }

        try
        {
            var parsed = JsonUtility.FromJson<WorldBootstrap>(rawJson);
            if (parsed == null)
            {
                return false;
            }

            bootstrap = parsed;
            return true;
        }
        catch (Exception e)
        {
            GameLog.Error($"[FlutterUnityBridge] Could not parse bootstrap payload: {e.Message}");
            return false;
        }
    }

    public void InitializeWorld(string jsonPayload)
    {
        LastBootstrapVerified = false;
        _pendingEnergyCredit = 0;

        if (!VerifyBootstrapPayload(jsonPayload, out var parsedBootstrap))
        {
            GameLog.Error("[Unity] Sync signature verification failed! SafeMode triggered — rejecting unverified bootstrap payload.");
            _lastBootstrap = null;
            SendToFlutter(RunCyra.Core.MiniJSONHelper.Serialize(
                new System.Collections.Generic.Dictionary<string, object>
                {
                    ["type"] = "world_ready",
                    ["scene"] = SceneManager.GetActiveScene().name,
                    ["verified"] = false,
                    ["safeMode"] = true
                }));
            return;
        }

        LastBootstrapVerified = true;
        _lastBootstrap = parsedBootstrap;

        var state = WorldGameStateStore.Load();
        state.isPro = _lastBootstrap.isPro;
        if (_lastBootstrap.syncData != null)
        {
            state.todayCalories = _lastBootstrap.syncData.todayCalories;
            state.todayDistanceKm = _lastBootstrap.syncData.todayDistanceKm;
            state.weeklyAccumulatedKm = _lastBootstrap.syncData.weeklyAccumulatedKm;
            state.activeSponsorshipId = _lastBootstrap.syncData.activeSponsorshipId;

            // Credited exactly once per sync day; see
            // SponsorRewardCredit for why the totals cannot simply
            // be added on every bootstrap.
            var credit = SponsorRewardCredit.Apply(
                state,
                _lastBootstrap.syncData.pendingSponsorCoins,
                _lastBootstrap.syncData.pendingEnergyRestored,
                SponsorRewardCredit.DayKeyOf(_lastBootstrap.syncData.lastSyncTimestamp));

            // Held until after the bootstrap's own energy value is
            // applied below, otherwise the restore is overwritten
            // before it is ever saved.
            _pendingEnergyCredit = credit.Energy;

            state.pendingSponsorCoins = credit.Coins;
            state.pendingEnergyRestored = credit.Energy;

            EvaluateSponsorshipContract(state);
        }
        GameLog.Log("[Unity] Sync signature verified. Today: " + state.todayDistanceKm + "km, coins gained: " + state.pendingSponsorCoins);

        state.athleteName = _lastBootstrap.athleteName;
        state.focusEvent = _lastBootstrap.focusEvent;
        state.raceStrategy = _lastBootstrap.raceStrategy;
        state.runnerGender = _lastBootstrap.runnerGender;
        state.runnerKitKey = _lastBootstrap.runnerKitKey;
        state.runnerKitColorValue = _lastBootstrap.runnerKitColorValue;
        state.season = _lastBootstrap.season;
        state.seasonWeek = _lastBootstrap.seasonWeek;
        // The bootstrap's energy is the authoritative baseline; the
        // training restore is added on top of it. Doing this the other
        // way round meant the restore was computed, logged, and then
        // silently discarded 54 lines before the state was saved.
        state.energy = Mathf.Clamp(_lastBootstrap.energy + _pendingEnergyCredit, 0, 100);
        _pendingEnergyCredit = 0;
        state.morale = _lastBootstrap.morale;
        state.form = _lastBootstrap.form;
        state.prestige = _lastBootstrap.prestige;
        state.fans = _lastBootstrap.fans;
        state.initialAtmosphere = _lastBootstrap.initialAtmosphere;

        state.rnaShards = _lastBootstrap.rnaShards;
        state.glycogenCores = _lastBootstrap.glycogenCores;
        state.talentPoints = _lastBootstrap.talentPoints;
        state.actn3Level = _lastBootstrap.actn3Level;
        state.pparLevel = _lastBootstrap.pparLevel;
        state.mct1Level = _lastBootstrap.mct1Level;
        state.aceLevel = _lastBootstrap.aceLevel;
        state.mstnLevel = _lastBootstrap.mstnLevel;
        state.reaction = _lastBootstrap.reaction;

        state.activeSkills.Clear();
        if (_lastBootstrap.activeSkills != null)
        {
            foreach (var s in _lastBootstrap.activeSkills)
            {
                state.activeSkills.Add(new WorldActiveSkillEntry { skillId = s });
            }
        }

        state.unlockedTalents.Clear();
        if (_lastBootstrap.unlockedTalents != null)
        {
            foreach (var t in _lastBootstrap.unlockedTalents)
            {
                state.unlockedTalents.Add(t);
            }
        }

        // Real-world training → athlete development. Gated on a verified signature so a
        // spoofed distance can't drive progression, and placed after energy/form are set
        // from the bootstrap so the load-model adjustments below aren't overwritten.
        if (_lastBootstrap.syncData != null)
        {
            var training = TrainingStimulusService.ApplyRealWorldTraining(state);
            if (training.applied)
            {
                SendToFlutter(RunCyra.Core.MiniJSONHelper.Serialize(
                    new System.Collections.Generic.Dictionary<string, object>
                    {
                        ["type"] = "training_applied",
                        ["xp"] = training.xpAwarded,
                        ["km"] = Mathf.RoundToInt(training.processedKm),
                        ["trainingType"] = training.trainingType?.ToString() ?? string.Empty,
                        ["overReached"] = training.overReached
                    }));
            }
        }

        WorldGameStateStore.Save(state);

        MainMapSceneController.Instance?.ApplyBootstrap(_lastBootstrap);
        StadiumRaceController.Instance?.ApplyBootstrap(_lastBootstrap);
        SendToFlutter(RunCyra.Core.MiniJSONHelper.Serialize(
            new System.Collections.Generic.Dictionary<string, object>
            {
                ["type"] = "world_ready",
                ["scene"] = SceneManager.GetActiveScene().name,
                ["verified"] = true
            }));
    }

    public void SelectZone(string zoneId)
    {
        SendToFlutter(RunCyra.Core.MiniJSONHelper.Serialize(
            new System.Collections.Generic.Dictionary<string, object>
            {
                ["type"] = "zone_selected",
                ["zone"] = zoneId ?? string.Empty
            }));
    }

    public void RequestZoneOpen(string zoneId)
    {
        if (MainMapSceneController.Instance != null)
        {
            MainMapSceneController.Instance.OpenZone(zoneId);
            return;
        }

        SendToFlutter(RunCyra.Core.MiniJSONHelper.Serialize(
            new System.Collections.Generic.Dictionary<string, object>
            {
                ["type"] = "open_zone",
                ["zone"] = zoneId ?? string.Empty
            }));
    }

    public void RequestStadiumOpen()
    {
        if (MainMapSceneController.Instance != null)
        {
            MainMapSceneController.Instance.OpenZone("stadium");
            return;
        }

        SendToFlutter("{\"type\":\"open_stadium\"}");
    }

    public void RequestCloseWorld()
    {
        SendToFlutter("{\"type\":\"close_world\"}");
    }

    public void SendToFlutterRaw(string message)
    {
        SendToFlutter(message);
    }

    // ── Combined events (decathlon / heptathlon) ─────────────────────────────────────────────

    /// <summary>Flutter → Unity: begin a decathlon/heptathlon. Payload = CombinedEventStartRequest.</summary>
    public void StartCombinedEvent(string jsonPayload)
    {
        if (!VerifySignedPayload(jsonPayload))
        {
            GameLog.Warn("[FlutterUnityBridge] Dropping unverified StartCombinedEvent payload.");
            return;
        }
        var req = SafeParse<CombinedEventStartRequest>(jsonPayload);
        if (req == null) return;
        var state = WorldGameStateStore.Load();
        CombinedEventOrchestrator.Start(state, req.heptathlon, req.seed,
            Mathf.Max(0, req.rivalCount), Mathf.Max(1000, req.targetScore));
        WorldGameStateStore.Save(state);
        SendCombinedEventUpdate(state, 0, 0f);
    }

    /// <summary>Flutter → Unity: submit a track-event time. Payload = CombinedEventTrackRequest.</summary>
    public void SubmitCombinedTrackResult(string jsonPayload)
    {
        if (!VerifySignedPayload(jsonPayload))
        {
            GameLog.Warn("[FlutterUnityBridge] Dropping unverified SubmitCombinedTrackResult payload.");
            return;
        }
        var req = SafeParse<CombinedEventTrackRequest>(jsonPayload);
        if (req == null) return;
        var state = WorldGameStateStore.Load();
        int pts = CombinedEventOrchestrator.SubmitScoringPerformance(state, req.seconds);
        WorldGameStateStore.Save(state);
        SendCombinedEventUpdate(state, pts, 0f);
    }

    /// <summary>Flutter → Unity: submit a field-event attempt. Payload = CombinedEventFieldRequest.</summary>
    public void SubmitCombinedFieldResult(string jsonPayload)
    {
        if (!VerifySignedPayload(jsonPayload))
        {
            GameLog.Warn("[FlutterUnityBridge] Dropping unverified SubmitCombinedFieldResult payload.");
            return;
        }
        var req = SafeParse<CombinedEventFieldRequest>(jsonPayload);
        if (req == null) return;
        if (!Enum.TryParse<FieldEventPerformanceService.FieldEvent>(req.fieldEvent, true, out var ev))
        {
            GameLog.Warn($"[CombinedEvent] unknown field event '{req.fieldEvent}'");
            return;
        }
        var state = WorldGameStateStore.Load();
        int before = CombinedEventOrchestrator.TotalPoints(state);
        var mark = CombinedEventOrchestrator.SubmitFieldAttempt(state, ev, req.inputQuality, req.wind, req.altitude);
        int pts = CombinedEventOrchestrator.TotalPoints(state) - before;
        WorldGameStateStore.Save(state);
        SendCombinedEventUpdate(state, pts, mark.foul ? 0f : mark.result);
    }

    /// <summary>Flutter → Unity: dismiss the combined event and clear the session.</summary>
    public void FinishCombinedEvent(string jsonPayload)
    {
        if (!VerifySignedPayload(jsonPayload))
        {
            GameLog.Warn("[FlutterUnityBridge] Dropping unverified FinishCombinedEvent payload.");
            return;
        }
        var state = WorldGameStateStore.Load();
        CombinedEventOrchestrator.Finish(state);
        WorldGameStateStore.Save(state);
        SendCombinedEventUpdate(state, 0, 0f);
    }

    private static T SafeParse<T>(string json) where T : class
    {
        try
        {
            return string.IsNullOrEmpty(json) ? null : JsonUtility.FromJson<T>(json);
        }
        catch (Exception e)
        {
            GameLog.Warn($"[CombinedEvent] could not parse payload: {e.Message}");
            return null;
        }
    }

    private void SendCombinedEventUpdate(WorldGameState state, int lastPoints, float lastMark)
    {
        if (state == null) return;

        string playerName = string.IsNullOrEmpty(state.athleteName) ? "You" : state.athleteName;
        var standings = CombinedEventOrchestrator.Standings(state, playerName);
        var dtos = new CombinedStandingDto[standings.Count];
        for (int i = 0; i < standings.Count; i++)
        {
            dtos[i] = new CombinedStandingDto
            {
                name = standings[i].name,
                isPlayer = standings[i].isPlayer,
                points = standings[i].points,
                rank = standings[i].rank,
            };
        }

        var session = state.combinedEventSession;
        var update = new CombinedEventUpdate
        {
            active = CombinedEventOrchestrator.IsActive(state),
            complete = CombinedEventOrchestrator.IsComplete(state),
            heptathlon = CombinedEventOrchestrator.IsHeptathlon(state),
            eventLabel = CombinedEventOrchestrator.CurrentEventLabel(state),
            measure = CombinedEventOrchestrator.CurrentMeasure(state).ToString(),
            eventIndex = session != null ? session.currentIndex : 0,
            eventCount = session != null ? CombinedEventService.EventCount(session) : 0,
            total = CombinedEventOrchestrator.TotalPoints(state),
            projected = CombinedEventOrchestrator.ProjectedFinalScore(state),
            rank = CombinedEventOrchestrator.PlayerRank(state, playerName),
            lastPoints = lastPoints,
            lastMark = lastMark,
            standings = dtos,
        };
        SendToFlutter(JsonUtility.ToJson(update));
    }

    // ── 4×100 m relay ────────────────────────────────────────────────────────────────────────

    /// <summary>Flutter → Unity: begin a 4×100 relay. Payload = RelayStartRequest.</summary>
    public void StartRelayRace(string jsonPayload)
    {
        if (!VerifySignedPayload(jsonPayload))
        {
            GameLog.Warn("[FlutterUnityBridge] Dropping unverified StartRelayRace payload.");
            return;
        }
        var req = SafeParse<RelayStartRequest>(jsonPayload) ?? new RelayStartRequest();
        var state = WorldGameStateStore.Load();
        RelayRaceOrchestrator.Start(state, req.seed, Mathf.Clamp(req.rivalTeams, 1, 4));
        WorldGameStateStore.Save(state);
        SendRelayUpdate(state, null, null);
    }

    /// <summary>Flutter → Unity: submit one baton-pass quality (0..1).
    /// Payload = RelayExchangeRequest. Resolves automatically after the third pass.</summary>
    public void SubmitRelayExchange(string jsonPayload)
    {
        if (!VerifySignedPayload(jsonPayload))
        {
            GameLog.Warn("[FlutterUnityBridge] Dropping unverified SubmitRelayExchange payload.");
            return;
        }
        var req = SafeParse<RelayExchangeRequest>(jsonPayload);
        if (req == null) return;
        var state = WorldGameStateStore.Load();
        RelayRaceOrchestrator.SubmitExchange(state, req.quality);

        RelayRaceOutcome outcome = null;
        RelayRewardService.RelayReward reward = null;
        if (RelayRaceOrchestrator.IsReadyToResolve(state))
        {
            outcome = RelayRaceOrchestrator.Resolve(state);
            if (outcome != null)
            {
                reward = RelayRewardService.Apply(state, outcome);
            }
        }
        WorldGameStateStore.Save(state);
        SendRelayUpdate(state, outcome, reward);
    }

    /// <summary>Flutter → Unity: dismiss the relay result and clear the session.</summary>
    public void FinishRelayRace(string jsonPayload)
    {
        if (!VerifySignedPayload(jsonPayload))
        {
            GameLog.Warn("[FlutterUnityBridge] Dropping unverified FinishRelayRace payload.");
            return;
        }
        var state = WorldGameStateStore.Load();
        RelayRaceOrchestrator.Finish(state);
        WorldGameStateStore.Save(state);
        SendRelayUpdate(state, null, null);
    }

    private void SendRelayUpdate(WorldGameState state, RelayRaceOutcome outcome, RelayRewardService.RelayReward reward)
    {
        var session = state?.relaySession;
        var update = new RelayUpdate
        {
            active = RelayRaceOrchestrator.IsActive(state),
            exchangesSubmitted = RelayRaceOrchestrator.ExchangesSubmitted(state),
            exchangeCount = RelayRaceOrchestrator.ExchangeCount,
            playerLeg = session?.playerLegIndex ?? 0,
            legRunnerNames = session?.legRunnerNames ?? new string[0],
            resolved = outcome != null,
            disqualified = outcome?.disqualified ?? false,
            dqReason = outcome?.dqReason ?? string.Empty,
            totalTime = outcome?.totalTime ?? 0f,
            place = outcome?.place ?? 0,
            teamCount = outcome?.teamCount ?? 0,
            timeSaved = outcome?.timeSavedVsFlatSum ?? 0f,
            exchangeDeltas = outcome?.exchangeDeltas ?? new float[0],
            rewardCoins = reward?.coins ?? 0,
            rewardFans = reward?.fans ?? 0,
            rewardXp = reward?.xp ?? 0,
            teamRecord = reward?.isTeamRecord ?? false,
            worldRecord = reward?.isWorldRecord ?? false,
        };
        SendToFlutter(JsonUtility.ToJson(update));
    }

    private void SendToFlutter(string message)
    {
        if (_messageManager == null)
        {
            _messageManager = FindAnyObjectByType<UnityMessageManager>();
        }

        if (_messageManager != null)
        {
            _messageManager.SendMessageToFlutter(message);
        }
    }

    private void EvaluateSponsorshipContract(WorldGameState state)
    {
        if (string.IsNullOrEmpty(state.activeSponsorshipId)) return;

        float targetKm = 0f;
        string kitToUnlock = "";
        int bonusCoins = 0;
        string sponsorName = "";

        if (state.activeSponsorshipId == "aura_gold_30k")
        {
            targetKm = 30.0f;
            kitToUnlock = "kit_gold_standard";
            bonusCoins = 500;
            sponsorName = "Aura Running Gold";
        }
        else if (state.activeSponsorshipId == "aura_bronze_8k")
        {
            targetKm = 8.0f;
            kitToUnlock = "kit_volt";
            bonusCoins = 50;
            sponsorName = "Aura Running Bronze";
        }

        if (targetKm > 0f && state.weeklyAccumulatedKm >= targetKm)
        {
            // Check if already claimed to prevent infinite farming of the same contract week
            string claimedKey = "claimed_" + state.activeSponsorshipId + "_" + state.season + "_" + state.seasonWeek;
            bool alreadyClaimed = false;
            foreach (var e in state.inventory)
            {
                if (e.itemId == claimedKey)
                {
                    alreadyClaimed = true;
                    break;
                }
            }

            if (!alreadyClaimed)
            {
                // Mark as claimed
                state.inventory.Add(new WorldInventoryEntry { itemId = claimedKey, quantity = 1 });

                // Credit rewards
                state.coins += bonusCoins;
                state.morale = Mathf.Clamp(state.morale + 30, 0, 100);

                // Unlock the kit
                bool hasKit = false;
                foreach (var e in state.inventory)
                {
                    if (e.itemId == kitToUnlock)
                    {
                        hasKit = true;
                        break;
                    }
                }
                if (!hasKit)
                {
                    state.inventory.Add(new WorldInventoryEntry { itemId = kitToUnlock, quantity = 1 });
                    // Auto equip the new elite kit!
                    if (kitToUnlock == "kit_gold_standard")
                    {
                        state.runnerKitKey = "gold_standard";
                        state.runnerKitColorValue = unchecked((int)0xFFF6C20C); // Gold Color
                    }
                    else if (kitToUnlock == "kit_volt")
                    {
                        state.runnerKitKey = "volt";
                        state.runnerKitColorValue = unchecked((int)0xFFC7F708); // Volt Color
                    }
                }

                GameLog.Log("[Sponsorship] Contract " + sponsorName + " COMPLETED! Rewarded " + bonusCoins + " coins and unlocked " + kitToUnlock);

                // Dispatch notification back to Flutter
                var claimDict = new System.Collections.Generic.Dictionary<string, object>
                {
                    ["type"] = "sponsorship_claimed",
                    ["sponsorId"] = state.activeSponsorshipId,
                    ["bonusCoins"] = bonusCoins,
                    ["unlockedKit"] = kitToUnlock,
                    ["coins"] = state.coins
                };
                SendToFlutter(RunCyra.Core.MiniJSONHelper.Serialize(claimDict));
            }
        }
    }
}
