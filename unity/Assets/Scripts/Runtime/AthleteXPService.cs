using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// XP gain calculation and stat level progression system.
///
/// XP sources:
///   Race finish        : base 100–1 000 XP scaled by meet tier and place
///   Personal best      : +300 XP bonus
///   World record       : +1 000 XP bonus
///   Training session   : 50–150 XP per session type
///   Daily challenge    : 100–500 XP from DailyChallengeService rewards
///   Equipment bonus    : xpMult from EquipmentStatService applied on top
///
/// Stat progression (5 stats, 1–100 scale):
///   Speed, Endurance, Strength, Technique, MentalFocus
///   XP per stat level:  level n requires 200 × n XP   (total: 200+400+...+20000 = 1,020,000 for all 5 to 100)
///
/// Stat points auto-distribute each level-up based on discipline focus:
///   Sprint  : 50% Speed, 20% Strength, 20% Technique, 10% Mental
///   Mid-dist: 30% Endurance, 30% Speed, 20% Technique, 20% Mental
///   Hurdles : 30% Speed, 30% Technique, 20% Strength, 20% Mental
///
/// Prestige threshold: total stat sum ≥ 200 → Prestige 1, +50 per prestige level.
/// </summary>
public static class AthleteXPService
{
    // ── Stat definitions ──────────────────────────────────────────────────────
    public enum Stat { Speed, Endurance, Strength, Technique, MentalFocus }

    private static readonly string[] StatKeys = { "speed", "endurance", "strength", "technique", "mental" };

    public const int MaxStatLevel = 100;
    public const int StatsCount   = 5;

    // ── XP constants ──────────────────────────────────────────────────────────
    private const int BaseRaceXP      = 100;
    private const int PBBonus         = 300;
    private const int WRBonus         = 1_000;
    private const int DailyChallXP   = 200;

    // Tier multipliers for XP
    private static readonly Dictionary<string, float> TierXPMult = new()
    {
        { "local",        1.0f },
        { "regional",     1.3f },
        { "national",     1.7f },
        { "continental",  2.2f },
        { "world",        3.0f },
        { "diamond",      4.0f },
    };

    // ── XP per level (level 1 needs 200, level 2 needs 400, …) ───────────────
    public static int XPRequiredForLevel(int level) => 200 * Mathf.Clamp(level, 1, MaxStatLevel);

    public static int TotalXPForStat(WorldGameState state, Stat stat)
        => GetStatXP(state, stat);

    public static int CurrentStatLevel(WorldGameState state, Stat stat)
    {
        int xp = GetStatXP(state, stat);
        int level = 1;
        while (level < MaxStatLevel && xp >= XPRequiredForLevel(level))
        {
            xp -= XPRequiredForLevel(level);
            level++;
        }
        int bonus = GetTalentBonus(state, stat);
        return Mathf.Clamp(level + bonus, 1, MaxStatLevel);
    }

    private static int GetTalentBonus(WorldGameState state, Stat stat)
    {
        if (state == null || state.unlockedTalents == null) return 0;
        int bonus = 0;
        
        if (stat == Stat.Speed)
        {
            // Unity-only IDs (compatibility)
            if (state.unlockedTalents.Contains("sp_2")) bonus += 4;
            if (state.unlockedTalents.Contains("sp_3")) bonus += 6;
            if (state.unlockedTalents.Contains("sp_5")) bonus += 5;
            if (state.unlockedTalents.Contains("sp_8")) bonus += 10;
            if (state.unlockedTalents.Contains("jp_7")) bonus += 8;

            // Flutter-integrated IDs
            if (state.unlockedTalents.Contains("sp_freq")) bonus += 4;
            if (state.unlockedTalents.Contains("sp_active_adrenaline")) bonus += 10;
            if (state.unlockedTalents.Contains("sp_stridelen")) bonus += 8;
            if (state.unlockedTalents.Contains("sp_myelin")) bonus += 6;
            if (state.unlockedTalents.Contains("sp_active_hyperdrive")) bonus += 12;
            if (state.unlockedTalents.Contains("end_aerodynamic")) bonus += 6;
        }
        else if (stat == Stat.Strength)
        {
            // Unity-only IDs (compatibility)
            if (state.unlockedTalents.Contains("sp_4")) bonus += 8;
            if (state.unlockedTalents.Contains("sp_7")) bonus += 8;
            if (state.unlockedTalents.Contains("jp_1")) bonus += 5;
            if (state.unlockedTalents.Contains("jp_4")) bonus += 8;
            if (state.unlockedTalents.Contains("jp_5")) bonus += 5;
            if (state.unlockedTalents.Contains("jp_8")) bonus += 10;

            // Flutter-integrated IDs
            if (state.unlockedTalents.Contains("sp_thrust")) bonus += 6;
            if (state.unlockedTalents.Contains("sp_lift")) bonus += 4;
            if (state.unlockedTalents.Contains("sp_active_kinetic")) bonus += 10;
            if (state.unlockedTalents.Contains("sp_hipflex")) bonus += 8;
        }
        else if (stat == Stat.Technique)
        {
            // Unity-only IDs (compatibility)
            if (state.unlockedTalents.Contains("sp_6")) bonus += 6;
            if (state.unlockedTalents.Contains("jp_2")) bonus += 4;
            if (state.unlockedTalents.Contains("jp_3")) bonus += 6;
            if (state.unlockedTalents.Contains("jp_6")) bonus += 6;

            // Flutter-integrated IDs
            if (state.unlockedTalents.Contains("sp_release")) bonus += 6;
            if (state.unlockedTalents.Contains("sp_neuro")) bonus += 8;
            if (state.unlockedTalents.Contains("end_cadence")) bonus += 6;
            if (state.unlockedTalents.Contains("end_stiffness")) bonus += 4;
            if (state.unlockedTalents.Contains("end_active_wind")) bonus += 10;
            if (state.unlockedTalents.Contains("end_recovery_rate")) bonus += 8;
            if (state.unlockedTalents.Contains("end_vo2max")) bonus += 8;
        }
        else if (stat == Stat.Endurance)
        {
            // Unity-only IDs (compatibility)
            if (state.unlockedTalents.Contains("st_1")) bonus += 5;
            if (state.unlockedTalents.Contains("st_3")) bonus += 6;
            if (state.unlockedTalents.Contains("st_5")) bonus += 5;
            if (state.unlockedTalents.Contains("st_7")) bonus += 8;

            // Flutter-integrated IDs
            if (state.unlockedTalents.Contains("end_lactate")) bonus += 5;
            if (state.unlockedTalents.Contains("end_gluco")) bonus += 4;
            if (state.unlockedTalents.Contains("end_active_matrix")) bonus += 10;
            if (state.unlockedTalents.Contains("end_core_oxygen")) bonus += 8;
            if (state.unlockedTalents.Contains("end_glycogen")) bonus += 8;
            if (state.unlockedTalents.Contains("end_capillaries")) bonus += 6;
            if (state.unlockedTalents.Contains("end_mitochondria")) bonus += 6;
            if (state.unlockedTalents.Contains("end_active_oxygenation")) bonus += 12;
        }
        else if (stat == Stat.MentalFocus)
        {
            // Unity-only IDs (compatibility)
            if (state.unlockedTalents.Contains("st_4")) bonus += 8;
            if (state.unlockedTalents.Contains("st_8")) bonus += 10;

            // Flutter-integrated IDs
            if (state.unlockedTalents.Contains("men_pain")) bonus += 5;
            if (state.unlockedTalents.Contains("men_tactics")) bonus += 7;
            if (state.unlockedTalents.Contains("men_active_zone")) bonus += 10;
            if (state.unlockedTalents.Contains("men_willpower")) bonus += 6;
            if (state.unlockedTalents.Contains("men_active_will")) bonus += 10;
            if (state.unlockedTalents.Contains("men_core_zen")) bonus += 8;
            if (state.unlockedTalents.Contains("men_visual")) bonus += 8;
            if (state.unlockedTalents.Contains("men_grit")) bonus += 8;
            if (state.unlockedTalents.Contains("men_flow")) bonus += 6;
            if (state.unlockedTalents.Contains("men_telepathy")) bonus += 8;
            if (state.unlockedTalents.Contains("men_active_transcendence")) bonus += 12;
        }
        
        return bonus;
    }

    public static int GetReactionTalentBonus(WorldGameState state)
    {
        if (state == null || state.unlockedTalents == null) return 0;
        int bonus = 0;
        // Unity-only ID (compatibility)
        if (state.unlockedTalents.Contains("sp_1")) bonus += 5;

        // Flutter-integrated IDs
        if (state.unlockedTalents.Contains("sp_block")) bonus += 5;
        if (state.unlockedTalents.Contains("sp_core_reflex")) bonus += 8;
        if (state.unlockedTalents.Contains("sp_synapse")) bonus += 6;
        if (state.unlockedTalents.Contains("men_focus")) bonus += 4;
        if (state.unlockedTalents.Contains("men_composure")) bonus += 4;
        if (state.unlockedTalents.Contains("men_resilience")) bonus += 6;
        return bonus;
    }

    public static int GetRecoveryTalentBonus(WorldGameState state)
    {
        if (state == null || state.unlockedTalents == null) return 0;
        int bonus = 0;
        // Unity-only ID (compatibility)
        if (state.unlockedTalents.Contains("st_2")) bonus += 4;
        if (state.unlockedTalents.Contains("st_6")) bonus += 6;

        // Flutter-integrated IDs
        if (state.unlockedTalents.Contains("end_glycogen")) bonus += 5;
        if (state.unlockedTalents.Contains("end_recovery_rate")) bonus += 8;
        return bonus;
    }

    public static float StatLevelProgress01(WorldGameState state, Stat stat)
    {
        int xp = GetStatXP(state, stat);
        int level = 1;
        while (level < MaxStatLevel && xp >= XPRequiredForLevel(level))
        {
            xp -= XPRequiredForLevel(level);
            level++;
        }
        int needed = XPRequiredForLevel(level);
        return needed > 0 ? (float)xp / needed : 1f;
    }

    // ── XP gain ───────────────────────────────────────────────────────────────
    /// <summary>
    /// Compute and apply XP from a race result.
    /// Returns the total XP awarded (after equipment multiplier).
    /// </summary>
    public static int ApplyRaceXP(WorldGameState state, int place, int numOpponents,
                                   string meetTier, bool isPB, bool isWR,
                                   float equipmentXPMult = 1f)
    {
        float tierMult = TierXPMult.TryGetValue((meetTier ?? "local").ToLowerInvariant(), out var m) ? m : 1f;
        float placeMult = Mathf.Lerp(1f, 3f, 1f - (float)(place - 1) / Mathf.Max(numOpponents, 1));

        int baseXP = Mathf.RoundToInt(BaseRaceXP * tierMult * placeMult);
        if (isPB) baseXP += PBBonus;
        if (isWR) baseXP += WRBonus;

        int finalXP = Mathf.RoundToInt(baseXP * equipmentXPMult);
        DistributeXP(state, finalXP, state.focusEvent);
        UpdatePrestige(state);

        // Award genetics resources based on race performance
        int rnaGained = place == 1 ? 3 : (place <= 3 ? 2 : 1);
        int glycogenGained = place == 1 ? 2 : 1;

        state.rnaShards += rnaGained;
        state.glycogenCores += glycogenGained;

        GameLog.Log($"[AthleteXPService] Race finish at place {place}. Awarded +{rnaGained} RNA, +{glycogenGained} Glycogen. Total RNA: {state.rnaShards}, Glycogen: {state.glycogenCores}");

        return finalXP;
    }

    /// <summary>Apply XP from a completed training session.</summary>
    public static int ApplyTrainingXP(WorldGameState state, string trainingType,
                                       float intensity01, float equipmentXPMult = 1f)
    {
        int baseXP = trainingType switch
        {
            "speed"       => 80,
            "endurance"   => 70,
            "strength"    => 65,
            "technique"   => 90,
            "recovery"    => 30,
            "race_sim"    => 100,   // balanced multi-stat stimulus
            "jump_drills" => 95,    // Long Jump / Triple Jump phase drills
            _             => 50,
        };
        int finalXP = Mathf.RoundToInt(baseXP * Mathf.Lerp(0.6f, 1.4f, intensity01) * equipmentXPMult);
        // Use training-type weights (e.g. Tempo Run always builds endurance) rather than
        // pure discipline weights so the training-specific design spec is respected.
        float[] trainingWeights = GetTrainingWeights(trainingType);
        DistributeXP(state, finalXP, state.focusEvent, trainingWeights);
        UpdatePrestige(state);

        // Award genetics resources based on training intensity
        state.rnaShards += 1;
        int glycogenGained = intensity01 > 0.8f ? 1 : 0;
        state.glycogenCores += glycogenGained;

        GameLog.Log($"[AthleteXPService] Completed training {trainingType} (intensity {intensity01}). Awarded +1 RNA, +{glycogenGained} Glycogen. Total RNA: {state.rnaShards}, Glycogen: {state.glycogenCores}");

        return finalXP;
    }

    /// <summary>Apply XP from challenge completion.</summary>
    public static void ApplyDailyChallengeXP(WorldGameState state, int xpAmount, float equipmentXPMult = 1f)
    {
        int finalXP = Mathf.RoundToInt(xpAmount * equipmentXPMult);
        DistributeXP(state, finalXP, state.focusEvent);
        UpdatePrestige(state);
    }

    // ── Stat distribution ─────────────────────────────────────────────────────

    /// <summary>
    /// Per-training-type stat weights. Overrides event-based weights so that a
    /// Tempo Run always builds endurance even if the athlete is a sprinter.
    /// Matches the spec in TrainingMinigameService's header comment.
    ///   Speed, Endurance, Strength, Technique, MentalFocus
    /// </summary>
    private static float[] GetTrainingWeights(string trainingType) => trainingType switch
    {
        "speed"       => new[] { 0.60f, 0.05f, 0.25f, 0.10f, 0.00f },  // Sprint Intervals
        "endurance"   => new[] { 0.20f, 0.70f, 0.00f, 0.00f, 0.10f },  // Tempo Run
        "strength"    => new[] { 0.00f, 0.15f, 0.70f, 0.00f, 0.15f },  // Weights & Gym
        "technique"   => new[] { 0.15f, 0.00f, 0.00f, 0.70f, 0.15f },  // Technique Drills
        "recovery"    => new[] { 0.20f, 0.20f, 0.20f, 0.20f, 0.20f },  // Recovery (equal gain)
        "race_sim"    => new[] { 0.30f, 0.20f, 0.00f, 0.30f, 0.20f },  // Race Simulation
        "jump_drills" => new[] { 0.35f, 0.00f, 0.20f, 0.35f, 0.10f },  // Jump Drills: speed + technique primary, strength secondary
        _             => null,                                            // fall back to discipline weights
    };

    /// <param name="overrideWeights">When non-null, bypasses event-based distribution.</param>
    private static void DistributeXP(WorldGameState state, int xp, string focusEvent,
                                      float[] overrideWeights = null)
    {
        float[] weights = overrideWeights ?? GetDistributionWeights(focusEvent);
        for (int i = 0; i < StatsCount; i++)
        {
            int delta = Mathf.RoundToInt(xp * weights[i]);
            AddStatXP(state, (Stat)i, delta);
        }
    }

    private static float[] GetDistributionWeights(string focusEvent)
    {
        // Normalise to upper-invariant once so the switch below is case-insensitive.
        string ev = (focusEvent ?? string.Empty).ToUpperInvariant();
        return ev switch
        {
            "100M" or "200M" or "60M" or "300M" => new[] { 0.50f, 0.10f, 0.20f, 0.15f, 0.05f },
            "400M"                               => new[] { 0.35f, 0.25f, 0.20f, 0.15f, 0.05f },
            "800M" or "1500M"                    => new[] { 0.20f, 0.40f, 0.10f, 0.20f, 0.10f },
            // Accept canonical names and all short-form hurdle aliases.
            "110H" or "400H" or "100H" or "300H"
            or "110M HURDLES" or "100M HURDLES"
            or "300M HURDLES" or "400M HURDLES"  => new[] { 0.30f, 0.15f, 0.20f, 0.30f, 0.05f },
            // Accept "LJ", "TJ", "LONG JUMP", "TRIPLE JUMP".
            "LJ" or "TJ" or "LONG JUMP"
            or "TRIPLE JUMP"                     => new[] { 0.35f, 0.10f, 0.25f, 0.25f, 0.05f },
            _                                    => new[] { 0.25f, 0.25f, 0.20f, 0.20f, 0.10f },
        };
    }

    // ── Prestige update ───────────────────────────────────────────────────────
    /// <summary>
    /// Computes prestige from total stat level sum and raises state.prestige if the
    /// XP-derived value is higher.  NEVER lowers prestige — race/meet rewards that
    /// directly increment state.prestige are preserved.
    /// Formula: xpPrestige = (sum − 5) / 50  (integer division, min 0)
    ///   sum=5  → 0   sum=55 → 1   sum=105 → 2   sum=505 → 10
    /// </summary>
    private static void UpdatePrestige(WorldGameState state)
    {
        int sum = 0;
        for (int i = 0; i < StatsCount; i++)
            sum += CurrentStatLevel(state, (Stat)i);

        int xpPrestige = Mathf.Max(0, (sum - 5) / 50);
        // Only upgrade — never downgrade prestige earned via race rewards or meets.
        state.prestige = Mathf.Max(state.prestige, xpPrestige);
    }

    // ── Save state accessors ──────────────────────────────────────────────────
    // WorldGameState doesn't have per-stat XP fields yet — store in a naming convention
    // on inventory entries as "xp_speed", "xp_endurance", etc.
    private static int GetStatXP(WorldGameState state, Stat stat)
    {
        var key = "xp_" + StatKeys[(int)stat];
        foreach (var e in state.inventory)
            if (e.itemId == key) return e.quantity;
        return 0;
    }

    private static void AddStatXP(WorldGameState state, Stat stat, int xp)
    {
        if (xp <= 0) return;   // skip zero-gain calls — prevents empty inventory entries
        var key = "xp_" + StatKeys[(int)stat];
        
        int levelBefore = CurrentStatLevel(state, stat);
        
        bool found = false;
        foreach (var e in state.inventory)
        {
            if (e.itemId == key)
            {
                e.quantity += xp;
                found = true;
                break;
            }
        }
        if (!found)
        {
            state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = xp });
        }

        int levelAfter = CurrentStatLevel(state, stat);
        if (levelAfter > levelBefore)
        {
            int levelsGained = levelAfter - levelBefore;
            state.talentPoints += levelsGained;
            GameLog.Log($"[AthleteXPService] {stat} leveled up from {levelBefore} to {levelAfter}! Awarded {levelsGained} Talent Point(s). Total: {state.talentPoints}");
        }
    }

    // ── Public stat value helper (for simulation / HUD) ───────────────────────
    /// <summary>Returns effective stat value 0-1 for simulation engine use.</summary>
    public static float GetStatNormalised(WorldGameState state, Stat stat)
        => Mathf.Clamp01(CurrentStatLevel(state, stat) / (float)MaxStatLevel);

    /// <summary>Sum of all stat levels. Used by prestige gating.</summary>
    public static int TotalStatSum(WorldGameState state)
    {
        int sum = 0;
        for (int i = 0; i < StatsCount; i++) sum += CurrentStatLevel(state, (Stat)i);
        return sum;
    }

    // ── Level-up detection ────────────────────────────────────────────────────
    /// <summary>
    /// Returns which stats levelled up when adding <paramref name="xp"/>.
    ///
    /// ⚠️  WARNING: This method MUTATES <paramref name="state"/> (applies the XP).
    /// If you intend to apply XP separately via ApplyRaceXP/ApplyTrainingXP, use the
    /// snapshot-diff pattern instead (record CurrentStatLevel[] before, apply XP, diff after)
    /// to avoid applying XP twice.  See StadiumRaceController.ApplyRaceProgression for the correct pattern.
    /// </summary>
    public static List<(Stat stat, int newLevel)> DetectLevelUps(
        WorldGameState state, int xp, string focusEvent)
    {
        // Record before
        int[] before = new int[StatsCount];
        for (int i = 0; i < StatsCount; i++) before[i] = CurrentStatLevel(state, (Stat)i);

        DistributeXP(state, xp, focusEvent);

        var result = new List<(Stat, int)>();
        for (int i = 0; i < StatsCount; i++)
        {
            int after = CurrentStatLevel(state, (Stat)i);
            if (after > before[i]) result.Add(((Stat)i, after));
        }
        return result;
    }
}
