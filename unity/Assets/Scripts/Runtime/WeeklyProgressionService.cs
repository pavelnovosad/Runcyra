using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// Week-advance service — the game clock tick.
///
/// Called once after the player completes or skips a week.
/// Orchestrates all per-week state changes in a defined order:
///
///   1. Advance seasonWeek counter
///   2. Energy recovery (base 15 pts/week + recovery level bonus)
///   3. Morale drift (+5 if rested, -3 if overloaded)
///   4. Training load decay (-8 pts/week natural recovery)
///   5. Injury healing (advances weeks-recovered counter)
///   6. Fan decay check (delegates to FanGrowthService)
///   7. Sponsor coin credit (weekly contract payment)
///   8. Daily challenge refresh flag
///   9. Meet calendar: mark any completed meets for the week
///  10. Detect season completion → trigger SeasonProgressionService
///  11. Build WeekResult summary for UI/Flutter bridge
///
/// Energy caps: max 100. Training load floor: 0. Morale 0–100.
///
/// Recovery level bonuses (from state.recoveryLevel 1-4):
///   1: +0 energy   2: +5 energy   3: +10 energy   4: +15 energy
/// </summary>
public static class WeeklyProgressionService
{
    public struct WeekResult
    {
        public int  newWeek;
        public int  energyGained;
        public int  energyAfter;
        public int  moraleAfter;
        public int  trainingLoadAfter;
        public int  coinsGained;         // from sponsor
        public bool injuryProgress;      // true if injury healed this week
        public bool seasonComplete;
        public string summary;           // short UI string
    }

    // ── Weekly energy recovery table (base + recovery level) ─────────────────
    private static readonly int[] RecoveryBonus = { 0, 0, 5, 10, 15 }; // index = recoveryLevel 1-4

    // ── Entry point ──────────────────────────────────────────────────────────────
    public static WeekResult AdvanceWeek(WorldGameState state, System.Random rng = null)
    {
        rng ??= new System.Random();
        var result = new WeekResult();

        // ── 1. Advance week ───────────────────────────────────────────────────
        state.seasonWeek++;
        result.newWeek = state.seasonWeek;

        // ── 2. Energy recovery ────────────────────────────────────────────────
        int recovBonus  = RecoveryBonus[Mathf.Clamp(state.recoveryLevel, 1, 4)];
        int recoveryStatBonus = Mathf.RoundToInt((state.recovery - 50) * 0.15f);
        int energyGain  = 15 + recovBonus + recoveryStatBonus;
        if (!string.Equals(state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase)) energyGain = Mathf.RoundToInt(energyGain * 0.5f);
        int energyBefore = state.energy;
        state.energy    = Mathf.Clamp(state.energy + energyGain, 0, 100);
        result.energyGained = state.energy - energyBefore;
        result.energyAfter  = state.energy;

        // ── 3. Morale drift ───────────────────────────────────────────────────
        int moraleDelta = 0;
        if (state.trainingLoad < 40)      moraleDelta = +5;   // rested
        else if (state.trainingLoad > 75) moraleDelta = -3;   // overloaded
        if (!string.Equals(state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase)) moraleDelta -= 5;
        state.morale = Mathf.Clamp(state.morale + moraleDelta, 0, 100);
        result.moraleAfter = state.morale;

        // ── 4. Training load decay ────────────────────────────────────────────
        state.trainingLoad = Mathf.Clamp(state.trainingLoad - 8, 0, 100);
        result.trainingLoadAfter = state.trainingLoad;

        // ── 5. Injury healing (1 week per severity level) ─────────────────────
        result.injuryProgress = AdvanceInjuryHealing(state);

        // ── 6. Fan decay ──────────────────────────────────────────────────────
        // Only runs if player has been inactive >7 days; here we treat each week as active
        // so no decay applies (player is playing the game).

        // ── 7. Sponsor coin credit ────────────────────────────────────────────
        result.coinsGained = CreditSponsorCoins(state);

        // ── 7.5. Research resource grant ──────────────────────────────────────
        state.rnaShards += 3;
        state.glycogenCores += 1;
        state.talentPoints += 1;

        // ── 8. Refresh daily/weekly challenges ───────────────────────────────
        // Clearing the event forces EnsureDailyChallenge to pick a new event/target
        // based on the updated seasonWeek — includes LJ/TJ rotation for jumpers.
        state.dailyChallengeCompleted = false;
        state.dailyChallengeEvent     = string.Empty;   // force re-seed next map load
        state.dailyChallengeTarget    = 0f;

        // ── 9. Mark calendar meets this week as available ─────────────────────
        UpdateCalendarForWeek(state);

        // ── 10. Season completion check ───────────────────────────────────────
        result.seasonComplete = MeetProgressionService.IsSeasonComplete(state);
        if (!result.seasonComplete && state.seasonWeek > 52)
        {
            // Force season end at week 52 max
            result.seasonComplete = true;
        }

        // ── 11. Summary string ────────────────────────────────────────────────
        result.summary = BuildSummary(result, state);

        // Send to Flutter
        SendWeekResultToFlutter(result, state);

        GameLog.Log($"[WeeklyProgression] S{state.season}W{result.newWeek}: " +
                  $"energy+{result.energyGained} coins+{result.coinsGained} " +
                  $"load={result.trainingLoadAfter} seasonDone={result.seasonComplete}");

        return result;
    }

    // ── Injury healing ────────────────────────────────────────────────────────────
    private static bool AdvanceInjuryHealing(WorldGameState state)
    {
        if (string.Equals(state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase)) return false;

        // Record this injury week in career stats (lifetime counter for museum / achievements)
        CareerStatsService.RecordInjuryWeek(state);

        int requiredWeeks = state.injuryStatus switch
        {
            "minor"              => 1,
            "moderate"           => 3,
            "major"              => 6,
            "career_threatening" => 12,
            _                    => 0,
        };

        const string key = "injury_weeks_recovered";
        int storedMs = 0;
        foreach (var e in state.inventory)
            if (e.itemId == key) { storedMs = e.quantity; break; }

        // High endurance XP improves injury recovery rate (better base fitness = faster healing).
        // Max bonus: +20% recovery rate at Endurance level 100.
        float enduranceFrac   = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance)
                                / (float)AthleteXPService.MaxStatLevel;

        // Incorporate state.recovery stat (1-100 scale, default 50) improved by talent tree nodes.
        float recoveryStatFrac = Mathf.Clamp01((state.recovery + AthleteXPService.GetRecoveryTalentBonus(state)) / 100f);
        
        // Multipliers from genetic upgrades (pparLevel 1-5) and recovery facility (recoveryLevel 1-4)
        float pparMult        = 1.0f + (state.pparLevel - 1) * 0.125f; // Up to 1.5x at level 5
        float facilityMult    = 1.0f + (state.recoveryLevel - 1) * 0.15f; // Up to 1.45x at level 4

        // recoveryRate now blends both endurance and the recovery stat.
        float recoveryRate    = (1f + enduranceFrac * 0.20f + recoveryStatFrac * 0.20f) * pparMult * facilityMult; // scaled by gene + facility multipliers
        float weeksRecovered  = storedMs / 1000f + recoveryRate; // recovery rate replaces flat +1
        int   newMs           = Mathf.RoundToInt(weeksRecovered * 1000);

        bool healed = weeksRecovered >= requiredWeeks;
        if (healed)
        {
            state.injuryStatus = "healthy";
            // Reset injuryRisk to a safe level so DetermineInjuryStatus does not
            // immediately re-derive the injury grade at the next race.
            state.injuryRisk = Mathf.Clamp(state.injuryRisk / 3, 0, 25);
            SetInventoryInt(state, key, 0);
            GameLog.Log("[WeeklyProgression] Injury healed! Risk reset to " + state.injuryRisk);
            return true;
        }
        else
        {
            SetInventoryInt(state, key, newMs);
            return false;
        }
    }

    // ── Sponsor coin credit ───────────────────────────────────────────────────────
    private static int CreditSponsorCoins(WorldGameState state)
    {
        if (string.IsNullOrEmpty(state.currentContractId)) return 0;

        // Decrement weeks remaining; expire contract when exhausted.
        int weeksLeft = GetInventoryInt(state, "contract_weeks_remaining");
        if (weeksLeft <= 0)
        {
            // Contract already expired — clear it so we stop trying to pay
            state.currentContractId = string.Empty;
            return 0;
        }

        SetInventoryInt(state, "contract_weeks_remaining", weeksLeft - 1);

        int weekly = state.currentContractId switch
        {
            "sponsor_local_deal"    => 50,
            "sponsor_national_deal" => 150,
            "sponsor_world_deal"    => 400,
            _                       => 0,
        };
        state.coins += weekly;

        // Expire contract on the final week's payment
        if (weeksLeft - 1 <= 0)
        {
            state.currentContractId = string.Empty;
            GameLog.Log("[WeeklyProgression] Sponsor contract expired.");

            // Notify Flutter so the SponsorScreen and CareerHub can refresh
            var expireDict = new System.Collections.Generic.Dictionary<string, object>
            {
                ["type"]  = "sponsor_expired",
                ["coins"] = state.coins,
            };
            RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
                "sponsor_expired", RunCyra.Core.MiniJSONHelper.Serialize(expireDict));
        }

        return weekly;
    }

    // ── Calendar update ───────────────────────────────────────────────────────────
    private static void UpdateCalendarForWeek(WorldGameState state)
    {
        if (state.seasonCalendar == null) return;
        foreach (var entry in state.seasonCalendar)
        {
            if (!entry.completed && entry.week == state.seasonWeek)
            {
                // This week has a meet — ensure activeMeetId is set
                if (string.IsNullOrEmpty(state.activeMeetId) ||
                    state.activeMeetId != entry.meetId)
                {
                    state.activeMeetId = entry.meetId;
                    state.nextMeetId   = entry.meetId;
                }
                break;
            }
        }
    }

    // ── Summary builder ───────────────────────────────────────────────────────────
    private static string BuildSummary(WeekResult r, WorldGameState state)
    {
        var parts = new List<string>();

        if (r.energyGained > 0) parts.Add($"Energy +{r.energyGained}");
        if (r.coinsGained > 0)  parts.Add($"Sponsor +{r.coinsGained} coins");
        parts.Add("Weekly Research: +3 RNA, +1 Core, +1 Talent Point");
        if (r.injuryProgress)   parts.Add("Injury healed!");
        if (state.trainingLoad < 30) parts.Add("Well rested");
        if (state.trainingLoad > 75) parts.Add("Overtraining risk!");

        // Find this week's meet
        if (state.seasonCalendar != null)
        {
            foreach (var e in state.seasonCalendar)
            {
                if (e.week == r.newWeek && !e.completed)
                {
                    parts.Add($"Meet: {e.meetId.Replace('_', ' ')}");
                    break;
                }
            }
        }

        return string.Join(" · ", parts);
    }

    // ── Flutter bridge ────────────────────────────────────────────────────────────
    private static void SendWeekResultToFlutter(WeekResult r, WorldGameState state)
    {
        var dict = new System.Collections.Generic.Dictionary<string, object>
        {
            ["type"]             = "week_advance",
            ["newWeek"]          = r.newWeek,
            ["season"]           = state.season,
            ["energyGained"]     = r.energyGained,
            ["energyAfter"]      = r.energyAfter,
            ["moraleAfter"]      = r.moraleAfter,
            ["trainingLoadAfter"]= r.trainingLoadAfter,
            ["coinsGained"]      = r.coinsGained,
            ["injuryProgress"]   = r.injuryProgress,
            ["injuryStatus"]     = state.injuryStatus ?? "healthy",
            ["seasonComplete"]   = r.seasonComplete,
            ["summary"]          = r.summary,
            ["fans"]             = state.fans,
            ["coins"]            = state.coins,
            ["nextMeetId"]       = state.nextMeetId  ?? "",
            ["activeMeetId"]     = state.activeMeetId ?? "",
            ["prestige"]         = state.prestige,
            ["rnaShards"]        = state.rnaShards,
            ["glycogenCores"]    = state.glycogenCores,
            ["talentPoints"]     = state.talentPoints,
        };
        RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
            "week_advance", RunCyra.Core.MiniJSONHelper.Serialize(dict));
    }

    // ── Inventory helpers ─────────────────────────────────────────────────────────
    private static int GetInventoryInt(WorldGameState state, string key)
    {
        foreach (var e in state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    private static void SetInventoryInt(WorldGameState state, string key, int value)
    {
        foreach (var e in state.inventory)
        {
            if (e.itemId == key) { e.quantity = value; return; }
        }
        state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = value });
    }
}
