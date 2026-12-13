using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Fan economy service — models fan growth, viral events, decay, and milestones.
///
/// Growth mechanics:
///   Base race gain    : fans gained from race results (place × tier × prestige)
///   Viral moment      : world record or dramatic comeback → ×10 fan spike, once per race
///   Social momentum   : consecutive podiums compound growth by 1.2× per streak (cap 5×)
///   Sponsor boost     : active sponsor tier adds 10–50% fan multiplier
///   Daily decay       : if no race or activity in 7+ days, fans drop by 0.5% per day
///   Milestone bonuses : hitting 100/500/1k/2.5k/5k/10k fans awards coin bonuses
///
/// Fan tiers (display label):
///   0–99      : Unknown
///   100–499   : Local Hero
///   500–2 499 : Rising Star
///   2 500–9 999: National Contender
///   10 000+   : World Icon
/// </summary>
public static class FanGrowthService
{
    // ── Constants ─────────────────────────────────────────────────────────────
    private static readonly int[] MilestoneFans   = { 100, 500, 1_000, 2_500, 5_000, 10_000 };
    private static readonly int[] MilestoneCoins  = { 200, 500,  1_000, 2_000, 5_000, 10_000 };

    private const float DecayStartDays    = 7f;    // no activity for 7d triggers decay
    private const float DecayRatePerDay   = 0.005f; // 0.5% per day
    private const float MaxSponsorBoost   = 0.50f;
    private const int   ViralFanSpike     = 5_000;  // world record spike
    private const float PBSpikeMult       = 2.0f;   // personal best doubles the gain
    private const float ComboCapMult      = 5.0f;   // max streak multiplier
    private const float ComboStepMult     = 1.20f;  // per podium streak step

    // ── Main race gain ─────────────────────────────────────────────────────────
    public struct RaceFanResult
    {
        public int   fansGained;
        public bool  triggeredMilestone;
        public int   milestoneCoins;
        public int   newMilestoneFans;
        public bool  viralMoment;
        public string viralReason;
    }

    public static RaceFanResult CalculateRaceFanGain(WorldGameState state,
        int place, int numOpponents, string meetTier,
        bool isPB, bool isWR, bool isDramaticComeback)
    {
        float baseFans = GetBaseFanGain(place, numOpponents, meetTier, state.prestige);

        // PB / WR multiplier
        if (isWR)       baseFans *= 6f;
        else if (isPB)  baseFans *= PBSpikeMult;

        // Social momentum streak
        float streakMult = Mathf.Min(ComboCapMult, Mathf.Pow(ComboStepMult, GetPodiumStreak(state)));
        baseFans *= streakMult;

        // Sponsor boost
        float sponsorMult = 1f + Mathf.Min(MaxSponsorBoost, state.sponsorLevel * 0.10f);
        baseFans *= sponsorMult;

        int gained = Mathf.RoundToInt(baseFans);

        // Viral event (WR or dramatic comeback)
        bool viral = false;
        string viralReason = "";
        if (isWR)
        {
            gained += ViralFanSpike;
            viral = true;
            viralReason = "World Record! Viral spike: +" + ViralFanSpike.ToString("N0") + " fans";
        }
        else if (isDramaticComeback && place == 1)
        {
            gained += Mathf.RoundToInt(ViralFanSpike * 0.3f);
            viral = true;
            viralReason = "Dramatic comeback win!";
        }

        int oldFans  = state.fans;
        state.fans   = Mathf.Max(0, state.fans + gained);

        // Check milestones
        var (milestone, mCoins) = CheckMilestones(oldFans, state.fans);
        if (milestone > 0)
        {
            state.coins += mCoins;
        }

        // Update streak
        if (place <= 3) IncrementPodiumStreak(state);
        else ResetPodiumStreak(state);

        return new RaceFanResult
        {
            fansGained          = gained,
            triggeredMilestone  = milestone > 0,
            milestoneCoins      = mCoins,
            newMilestoneFans    = milestone,
            viralMoment         = viral,
            viralReason         = viralReason,
        };
    }

    // ── Daily decay ───────────────────────────────────────────────────────────
    /// <summary>
    /// Call once per day on app open. Applies fan decay if inactive.
    /// Returns fans lost (0 if no decay).
    /// </summary>
    public static int ApplyDailyDecay(WorldGameState state, DateTime lastActiveDate)
    {
        double daysSinceActive = (DateTime.UtcNow - lastActiveDate).TotalDays;
        if (daysSinceActive < DecayStartDays) return 0;

        double decayDays = daysSinceActive - DecayStartDays;
        float  decayFrac = (float)(decayDays * DecayRatePerDay);
        int    lost      = Mathf.RoundToInt(state.fans * decayFrac);
        state.fans = Mathf.Max(0, state.fans - lost);
        return lost;
    }

    // ── Tier label ────────────────────────────────────────────────────────────
    public static string GetFanTierLabel(int fans) => fans switch
    {
        >= 10_000 => "World Icon",
        >= 2_500  => "National Contender",
        >= 500    => "Rising Star",
        >= 100    => "Local Hero",
        _         => "Unknown",
    };

    public static string GetFanTierColor(int fans) => fans switch
    {
        >= 10_000 => "#FFD700",
        >= 2_500  => "#CC44FF",
        >= 500    => "#2ED6FA",
        >= 100    => "#44CC88",
        _         => "#888888",
    };

    // ── Next milestone ─────────────────────────────────────────────────────────
    public static (int milestone, int coins, float progress01) GetNextMilestone(int fans)
    {
        for (int i = 0; i < MilestoneFans.Length; i++)
        {
            if (fans < MilestoneFans[i])
            {
                int prev = i > 0 ? MilestoneFans[i - 1] : 0;
                float prog = (float)(fans - prev) / (MilestoneFans[i] - prev);
                return (MilestoneFans[i], MilestoneCoins[i], Mathf.Clamp01(prog));
            }
        }
        return (0, 0, 1f);
    }

    // ── Helpers ───────────────────────────────────────────────────────────────
    private static float GetBaseFanGain(int place, int opponents, string tier, int prestige)
    {
        float tierBase = (tier ?? "local").ToLowerInvariant() switch
        {
            "local"       => 2f,
            "regional"    => 5f,
            "national"    => 12f,
            "continental" => 30f,
            "world"       => 80f,
            "diamond"     => 200f,
            _             => 2f,
        };
        float placeMult = Mathf.Lerp(3f, 0.3f, (float)(place - 1) / Mathf.Max(opponents, 1));
        float prestigeBonus = 1f + prestige * 0.04f;
        return tierBase * placeMult * prestigeBonus;
    }

    private static (int milestone, int coins) CheckMilestones(int before, int after)
    {
        for (int i = 0; i < MilestoneFans.Length; i++)
        {
            if (before < MilestoneFans[i] && after >= MilestoneFans[i])
                return (MilestoneFans[i], MilestoneCoins[i]);
        }
        return (0, 0);
    }

    // Podium streak stored in inventory as "podium_streak"
    private static int GetPodiumStreak(WorldGameState state)
    {
        foreach (var e in state.inventory)
            if (e.itemId == "podium_streak") return e.quantity;
        return 0;
    }

    private static void IncrementPodiumStreak(WorldGameState state)
    {
        foreach (var e in state.inventory)
        {
            if (e.itemId == "podium_streak") { e.quantity = Mathf.Min(20, e.quantity + 1); return; }
        }
        state.inventory.Add(new WorldInventoryEntry { itemId = "podium_streak", quantity = 1 });
    }

    private static void ResetPodiumStreak(WorldGameState state)
    {
        foreach (var e in state.inventory)
            if (e.itemId == "podium_streak") { e.quantity = 0; return; }
    }
}
