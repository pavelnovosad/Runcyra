using System;
using UnityEngine;

/// <summary>
/// Converts a resolved 4×100 m relay outcome into player rewards: coins, fans,
/// athlete XP (via <see cref="AthleteXPService.ApplyRaceXP"/>) and the team's
/// relay personal record. Pure state mutation — the caller persists.
/// </summary>
public static class RelayRewardService
{
    public const string RelayEventName = "4x100m Relay";

    [Serializable]
    public class RelayReward
    {
        public int coins;
        public int fans;
        public int xp;
        public bool isTeamRecord;
        public bool isWorldRecord;   // beat the 4×100 WR baseline (36.84 men / 40.82 women)
        public float previousBest;   // 0 when this was the first recorded relay
    }

    /// <summary>Applies rewards for a resolved relay. A disqualification still
    /// pays a small "lesson learned" consolation but never sets a record.</summary>
    public static RelayReward Apply(WorldGameState state, RelayRaceOutcome outcome)
    {
        if (state == null || outcome == null)
        {
            return null;
        }

        var reward = new RelayReward();

        if (outcome.disqualified)
        {
            reward.coins = 5;
            reward.xp = 10;
            state.coins += reward.coins;
            AthleteXPService.ApplyDailyChallengeXP(state, reward.xp);
            return reward;
        }

        var rivalCount = Mathf.Max(1, outcome.teamCount - 1);

        // Coins scale with placing; sharp exchanges earn a technique bonus.
        reward.coins = outcome.place switch
        {
            1 => 120,
            2 => 70,
            3 => 40,
            _ => 20,
        };
        if (outcome.timeSavedVsFlatSum > 2.55f)
        {
            reward.coins += 15;   // all three passes gained time over a neutral exchange
        }

        reward.fans = Mathf.Max(0, (outcome.teamCount - outcome.place + 1) * 12);

        // Team record bookkeeping on the shared personal-record list.
        var record = FindOrCreateRecord(state);
        reward.previousBest = Mathf.Max(0f, record.bestTime);
        if (record.bestTime <= 0f || outcome.totalTime < record.bestTime)
        {
            record.bestTime = outcome.totalTime;
            reward.isTeamRecord = true;
        }

        // World-record check against the WA 4×100 baseline (gender-aware).
        bool isFemale = string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase);
        var wr = WorldRecordRegistry.CheckAndUpdate(state, "4x100m Relay", outcome.totalTime, isFemale);
        reward.isWorldRecord = wr.isWorldRecord;

        reward.xp = AthleteXPService.ApplyRaceXP(
            state, outcome.place, rivalCount,
            meetTier: "regional", isPB: reward.isTeamRecord, isWR: reward.isWorldRecord);

        state.coins += reward.coins;
        state.fans += reward.fans;
        return reward;
    }

    private static WorldPersonalRecordEntry FindOrCreateRecord(WorldGameState state)
    {
        foreach (var entry in state.personalRecords)
        {
            if (string.Equals(entry.eventName, RelayEventName, StringComparison.OrdinalIgnoreCase))
            {
                return entry;
            }
        }
        var created = new WorldPersonalRecordEntry { eventName = RelayEventName, bestTime = -1f };
        state.personalRecords.Add(created);
        return created;
    }
}
