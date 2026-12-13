using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// Daily and weekly challenge system.
    ///
    /// Challenge types:
    ///   Reaction     — achieve reaction time under X seconds
    ///   Speed        — reach X m/s during a race
    ///   Finish       — finish in the top N
    ///   PB           — beat your personal best
    ///   Consistency  — tap rhythm within ±0.02s window for N consecutive strides
    ///   Comeback     — win after being last at the halfway point
    ///   NoFalseStart — complete a race without any false start
    ///   WinTier      — win a specific tier meet (e.g. National)
    ///   FanGrowth    — gain X new fans in one day
    ///   Sponsored    — complete a race while wearing a specific sponsor's kit
    ///
    /// Rewards:
    ///   XP, coins, equipment tokens, prestige points
    ///
    /// Challenges refresh:
    ///   Daily: 3 challenges reset at midnight UTC
    ///   Weekly: 1 challenge resets Monday midnight UTC
    ///
    /// Connects to FlutterBridgeController for push notification reminders.
    /// </summary>
    /// [SUPERSEDED] Challenge logic is now implemented inline in CareerController
    /// (SendChallengesUpdate, EvaluateChallengesAfterRace, HandleClaimChallenge).
    /// Do NOT instantiate — kept for reference only.
    [System.Obsolete("Use CareerController challenge methods instead.")]
    public class DailyChallengeService
    {
        public enum ChallengeType
        {
            Reaction, Speed, Finish, PB, Consistency, Comeback,
            NoFalseStart, WinTier, FanGrowth, Sponsored
        }

        [Serializable]
        public class Challenge
        {
            public string        id;
            public string        title;
            public string        description;
            public ChallengeType type;
            public float         targetValue;    // depends on type
            public string        targetString;   // for WinTier etc
            public int           xpReward;
            public int           coinReward;
            public int           tokenReward;
            public bool          isWeekly;
            public bool          isCompleted;
            public float         progressValue;  // current progress toward target
        }

        // ── Seeded generation ─────────────────────────────────────────────────────
        private static readonly ChallengeDefinition[] DailyPool = new[]
        {
            new ChallengeDefinition(ChallengeType.Reaction,     "Lightning Reflex",  "Get a reaction time under {0}s",    0.140f, xp:200, coins:150),
            new ChallengeDefinition(ChallengeType.Reaction,     "Quick Off the Mark","Get a reaction time under {0}s",    0.155f, xp:100, coins:80),
            new ChallengeDefinition(ChallengeType.Speed,        "Full Send",         "Reach {0} m/s during a race",       11.5f,  xp:180, coins:120),
            new ChallengeDefinition(ChallengeType.Speed,        "Top Gear",          "Reach {0} m/s during a race",       10.8f,  xp:100, coins:80),
            new ChallengeDefinition(ChallengeType.Finish,       "Podium Push",       "Finish in the top {0}",             3f,     xp:250, coins:200),
            new ChallengeDefinition(ChallengeType.Finish,       "First Or Nothing",  "Win any race today",                1f,     xp:400, coins:350),
            new ChallengeDefinition(ChallengeType.PB,           "Better Every Day",  "Beat your personal best",           0f,     xp:300, coins:250, tokens:1),
            new ChallengeDefinition(ChallengeType.Consistency,  "Machine",           "Hit {0} consecutive on-rhythm strides",8f,  xp:150, coins:100),
            new ChallengeDefinition(ChallengeType.NoFalseStart, "Clean Start",       "Complete a race with no false start",0f,    xp:120, coins:90),
            new ChallengeDefinition(ChallengeType.Comeback,     "From The Back",     "Win from last place at 50m",         0f,    xp:500, coins:400, tokens:1),
        };

        private static readonly ChallengeDefinition[] WeeklyPool = new[]
        {
            new ChallengeDefinition(ChallengeType.WinTier,   "National Champion",    "Win a National tier meet",         0f, xp:1000, coins:800, tokens:3, targetString:"national"),
            new ChallengeDefinition(ChallengeType.FanGrowth, "Going Viral",          "Gain {0} fans in one week",      500f, xp:600,  coins:500, tokens:2),
            new ChallengeDefinition(ChallengeType.PB,        "Season Best",          "Set a new PB this week",           0f, xp:800,  coins:600, tokens:2),
            new ChallengeDefinition(ChallengeType.Finish,    "Consistent Performer", "Finish top 3 in {0} races",       3f, xp:700,  coins:550, tokens:2),
        };

        // ── Active challenges state ────────────────────────────────────────────────
        private List<Challenge>  _activeChallenges = new();
        private Challenge        _weeklyChallenge;
        private long             _dailySeedDay;   // days since epoch
        private long             _weeklySeedWeek; // weeks since epoch

        public IReadOnlyList<Challenge>  ActiveChallenges  => _activeChallenges;
        public Challenge                 WeeklyChallenge   => _weeklyChallenge;

        // ── Public API ────────────────────────────────────────────────────────────
        public void RefreshIfNeeded()
        {
            long today = GetDaySeed();
            long week  = GetWeekSeed();

            if (today  != _dailySeedDay)  { GenerateDailyChallenges(today);  _dailySeedDay  = today;  }
            if (week   != _weeklySeedWeek){ GenerateWeeklyChallenge(week);   _weeklySeedWeek = week;  }
        }

        public void LoadFrom(List<Challenge> challenges, Challenge weekly, long daySeed, long weekSeed)
        {
            _activeChallenges = challenges ?? new List<Challenge>();
            _weeklyChallenge  = weekly;
            _dailySeedDay     = daySeed;
            _weeklySeedWeek   = weekSeed;
        }

        /// <summary>Update progress on a specific challenge type. Returns completed challenges.</summary>
        public List<Challenge> ReportProgress(ChallengeType type, float value, string targetStr = "")
        {
            var completed = new List<Challenge>();

            void Check(Challenge c)
            {
                if (c == null || c.isCompleted || c.type != type) return;
                bool done = EvaluateProgress(c, value, targetStr);
                if (done)
                {
                    c.isCompleted    = true;
                    c.progressValue  = c.targetValue;
                    completed.Add(c);
                }
                else
                {
                    c.progressValue = Mathf.Max(c.progressValue, value);
                }
            }

            foreach (var ch in _activeChallenges) Check(ch);
            Check(_weeklyChallenge);

            return completed;
        }

        public (int xp, int coins, int tokens) CollectReward(string challengeId)
        {
            Challenge c = FindById(challengeId);
            if (c == null || !c.isCompleted) return (0, 0, 0);
            return (c.xpReward, c.coinReward, c.tokenReward);
        }

        public float GetProgress01(Challenge c)
        {
            if (c.isCompleted) return 1f;
            if (c.targetValue <= 0) return 0f;
            return Mathf.Clamp01(c.progressValue / c.targetValue);
        }

        public string GetTimeUntilRefresh()
        {
            var nextMidnight = DateTime.UtcNow.Date.AddDays(1);
            var remaining    = nextMidnight - DateTime.UtcNow;
            return $"{remaining.Hours:00}h {remaining.Minutes:00}m";
        }

        // ── Generation ────────────────────────────────────────────────────────────
        private void GenerateDailyChallenges(long seed)
        {
            var rng = new System.Random((int)seed);
            _activeChallenges.Clear();

            // Pick 3 from daily pool (no duplicates)
            var pool = new List<ChallengeDefinition>(DailyPool);
            for (int i = 0; i < 3 && pool.Count > 0; i++)
            {
                int idx = rng.Next(pool.Count);
                _activeChallenges.Add(pool[idx].Build($"daily_{seed}_{i}", false));
                pool.RemoveAt(idx);
            }
        }

        private void GenerateWeeklyChallenge(long weekSeed)
        {
            var rng = new System.Random((int)weekSeed);
            int idx = rng.Next(WeeklyPool.Length);
            _weeklyChallenge = WeeklyPool[idx].Build($"weekly_{weekSeed}", true);
        }

        // ── Evaluation ────────────────────────────────────────────────────────────
        private static bool EvaluateProgress(Challenge c, float value, string str)
        {
            return c.type switch
            {
                ChallengeType.Reaction     => value <= c.targetValue,    // lower is better
                ChallengeType.Speed        => value >= c.targetValue,
                ChallengeType.Finish       => value <= c.targetValue,    // place ≤ target
                ChallengeType.PB           => value > 0,                 // any PB
                ChallengeType.Consistency  => value >= c.targetValue,
                ChallengeType.Comeback     => value > 0,
                ChallengeType.NoFalseStart => value > 0,
                // WinTier: caller passes the actual meet tier; accept the target tier OR any higher tier.
                // Tier ordering: local < regional < national < continental < world < diamond
                ChallengeType.WinTier      => !string.IsNullOrEmpty(str) &&
                                              (string.Equals(str, c.targetString, StringComparison.OrdinalIgnoreCase) ||
                                               TierRank(str) > TierRank(c.targetString)),
                ChallengeType.FanGrowth    => value >= c.targetValue,
                ChallengeType.Sponsored    => string.Equals(str, c.targetString, StringComparison.OrdinalIgnoreCase),
                _                          => false,
            };
        }

        // ── Helpers ───────────────────────────────────────────────────────────────

        /// <summary>Returns a numeric rank for tier comparison (higher = more prestigious).</summary>
        private static int TierRank(string tier) => (tier ?? string.Empty).ToLowerInvariant() switch
        {
            "local"       => 1,
            "regional"    => 2,
            "national"    => 3,
            "continental" => 4,
            "world"       => 5,
            "diamond"     => 6,
            _             => 0,
        };

        private static long GetDaySeed()  => (long)(DateTime.UtcNow - DateTime.UnixEpoch).TotalDays;

        /// <summary>
        /// Returns the ISO week seed: days since the Monday of the Unix epoch week.
        /// The Unix epoch (1970-01-01) was a Thursday, so Monday offset = -3 days.
        /// Dividing by 7 gives a value that increments every Monday at midnight UTC.
        /// </summary>
        private static long GetWeekSeed()
        {
            // Shift so that day 0 aligns with a Monday (epoch Thursday → -3 → Monday)
            const int epochThursdayOffset = 3; // days to subtract so weeks start Monday
            long daysSinceEpoch = GetDaySeed();
            return (daysSinceEpoch + epochThursdayOffset) / 7;
        }

        private Challenge FindById(string id)
        {
            foreach (var c in _activeChallenges) if (c.id == id) return c;
            if (_weeklyChallenge?.id == id) return _weeklyChallenge;
            return null;
        }

        // ── Definition helper ─────────────────────────────────────────────────────
        private class ChallengeDefinition
        {
            readonly ChallengeType t; readonly string title, desc;
            readonly float val; readonly int xp, coins, tokens; readonly string targetStr;

            public ChallengeDefinition(ChallengeType type, string title, string desc,
                float targetValue, int xp, int coins, int tokens = 0, string targetString = "")
            {
                t = type; this.title = title; this.desc = desc;
                val = targetValue; this.xp = xp; this.coins = coins;
                this.tokens = tokens; targetStr = targetString;
            }

            public Challenge Build(string id, bool weekly) => new()
            {
                id           = id,
                title        = title,
                description  = string.Format(desc, val > 0 ? val.ToString("0.###") : ""),
                type         = t,
                targetValue  = val,
                targetString = targetStr,
                xpReward     = xp,
                coinReward   = coins,
                tokenReward  = tokens,
                isWeekly     = weekly,
            };
        }
    }
}
