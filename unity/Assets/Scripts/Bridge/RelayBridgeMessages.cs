using System;

namespace RunCyra.Bridge
{
    // ── Inbound (Flutter → Unity) ────────────────────────────────────────────────────────────

    [Serializable]
    public class RelayStartRequest
    {
        public int seed;
        public int rivalTeams = 3;
    }

    [Serializable]
    public class RelayExchangeRequest
    {
        public float quality;   // 0..1 baton-pass minigame execution
    }

    // ── Outbound (Unity → Flutter) ───────────────────────────────────────────────────────────

    [Serializable]
    public class RelayUpdate
    {
        public string type = "relay_race_update";
        public bool active;
        public int exchangesSubmitted;
        public int exchangeCount;
        public int playerLeg;             // 0 = lead-off … 3 = anchor
        public string[] legRunnerNames;
        public bool resolved;
        public bool disqualified;
        public string dqReason;
        public float totalTime;
        public int place;
        public int teamCount;
        public float timeSaved;           // seconds gained over the sum of flat 100 m times
        public float[] exchangeDeltas;

        // Rewards (populated when resolved)
        public int rewardCoins;
        public int rewardFans;
        public int rewardXp;
        public bool teamRecord;
        public bool worldRecord;
    }
}
