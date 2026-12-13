using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Persisted state of a 4×100 m relay race in progress: the player's team
/// (leg order already optimised), the exchange qualities tapped so far, and
/// the pre-simulated rival team times.
/// </summary>
[Serializable]
public class RelayRaceSession
{
    public string[] legRunnerNames = new string[0];   // index 0 = lead-off … 3 = anchor
    public float[] legFlatTimes = new float[0];       // each runner's flat 100 m time, seconds
    public int playerLegIndex;                        // which leg the player runs
    public List<float> exchangeQualities = new List<float>();
    public string[] rivalTeamNames = new string[0];
    public float[] rivalTeamTimes = new float[0];
    public int seed;
}

/// <summary>Outcome of a resolved relay race.</summary>
[Serializable]
public class RelayRaceOutcome
{
    public bool disqualified;
    public string dqReason = string.Empty;
    public float totalTime;
    public int place;            // 1-based; 0 when disqualified
    public int teamCount;        // player team + rivals
    public float[] legTimes = new float[0];
    public float[] exchangeDeltas = new float[0];
    public float timeSavedVsFlatSum;
}

/// <summary>
/// High-level driver that makes the 4×100 m relay playable: composes
/// <see cref="RelayLegOptimizer"/> (best leg order for the squad) and
/// <see cref="RelayExchangeService"/> (baton exchange physics) on a
/// <see cref="WorldGameState"/>, against deterministic AI rival teams.
///
/// <para>Flow: <see cref="Start"/> → 3 × <see cref="SubmitExchange"/> (one per
/// baton pass, quality from the timing minigame) → <see cref="Resolve"/> →
/// <see cref="Finish"/>. Pure state mutation, no file I/O — the caller persists
/// via <c>WorldGameStateStore.Save</c>.</para>
/// </summary>
public static class RelayRaceOrchestrator
{
    public const int ExchangeCount = 3;
    public const int LegCount = 4;

    private static readonly string[] _teammatePool =
    {
        "Okafor", "Lindgren", "Tanaka", "Moreau", "Silva", "Novak",
    };

    private static readonly string[] _rivalTeamPool =
    {
        "Velocity Club", "Thunder TC", "Apex Sprint", "Borealis AC",
    };

    /// <summary>Begins a new relay, replacing any in progress.</summary>
    public static void Start(WorldGameState state, int seed, int rivalTeams = 3)
    {
        if (state == null)
        {
            return;
        }

        var rng = new System.Random(seed);
        var playerName = string.IsNullOrEmpty(state.athleteName) ? "You" : state.athleteName;
        var playerTime = PlayerFlatHundred(state);

        // Squad: the player plus three AI teammates a touch slower on average.
        var runners = new RelayLegOptimizer.RelayRunner[LegCount];
        var flatTimes = new Dictionary<string, float>();
        runners[0] = new RelayLegOptimizer.RelayRunner
        {
            name = playerName,
            speed = SpeedFromTime(playerTime),
            bendAbility = 0.5f + (float)rng.NextDouble() * 0.4f,
            startAbility = 0.5f + (float)rng.NextDouble() * 0.4f,
            anchorNerve = 0.6f + (float)rng.NextDouble() * 0.4f,
        };
        flatTimes[playerName] = playerTime;
        for (var i = 1; i < LegCount; i++)
        {
            var name = _teammatePool[(seed + i * 7) % _teammatePool.Length] + (i == 3 ? " Jr" : string.Empty);
            var time = playerTime + 0.05f + (float)rng.NextDouble() * 0.45f;
            runners[i] = new RelayLegOptimizer.RelayRunner
            {
                name = name,
                speed = SpeedFromTime(time),
                bendAbility = 0.3f + (float)rng.NextDouble() * 0.6f,
                startAbility = 0.3f + (float)rng.NextDouble() * 0.6f,
                anchorNerve = 0.3f + (float)rng.NextDouble() * 0.6f,
            };
            flatTimes[name] = time;
        }

        var lineup = RelayLegOptimizer.Optimize(runners);

        var session = new RelayRaceSession { seed = seed };
        session.legRunnerNames = new string[LegCount];
        session.legFlatTimes = new float[LegCount];
        for (var leg = 0; leg < LegCount; leg++)
        {
            var runner = lineup.byLeg[leg];
            session.legRunnerNames[leg] = runner.name;
            session.legFlatTimes[leg] = flatTimes[runner.name];
            if (runner.name == playerName)
            {
                session.playerLegIndex = leg;
            }
        }

        // Pre-simulate the rival teams with the same exchange physics.
        rivalTeams = Mathf.Clamp(rivalTeams, 1, _rivalTeamPool.Length);
        session.rivalTeamNames = new string[rivalTeams];
        session.rivalTeamTimes = new float[rivalTeams];
        for (var t = 0; t < rivalTeams; t++)
        {
            session.rivalTeamNames[t] = _rivalTeamPool[t];
            var legs = new RelayExchangeService.RelayLeg[LegCount];
            for (var leg = 0; leg < LegCount; leg++)
            {
                legs[leg] = new RelayExchangeService.RelayLeg
                {
                    runnerName = $"{_rivalTeamPool[t]} {leg + 1}",
                    flatHundredTime = playerTime + 0.10f + (float)rng.NextDouble() * 0.55f,
                };
            }
            var qualities = new float[ExchangeCount];
            for (var q = 0; q < ExchangeCount; q++)
            {
                qualities[q] = 0.45f + (float)rng.NextDouble() * 0.50f;
            }
            var rivalResult = RelayExchangeService.Simulate(legs, qualities);
            // A DQ'd rival never beats anyone — sentinel slower than any real time.
            session.rivalTeamTimes[t] = rivalResult.disqualified ? float.MaxValue : rivalResult.totalTime;
        }

        state.relaySession = session;
    }

    // JsonUtility can't round-trip null object fields — a cleared session comes
    // back as an empty instance — so "active" requires a fully built team.
    public static bool IsActive(WorldGameState state)
        => state?.relaySession?.legRunnerNames != null
           && state.relaySession.legRunnerNames.Length == LegCount;

    public static int ExchangesSubmitted(WorldGameState state)
        => IsActive(state) ? state.relaySession.exchangeQualities.Count : 0;

    public static bool IsReadyToResolve(WorldGameState state)
        => ExchangesSubmitted(state) >= ExchangeCount;

    /// <summary>Records one baton-pass quality (0..1). Returns false when no
    /// relay is active or all three exchanges are already in.</summary>
    public static bool SubmitExchange(WorldGameState state, float quality01)
    {
        if (!IsActive(state) || IsReadyToResolve(state))
        {
            return false;
        }
        state.relaySession.exchangeQualities.Add(Mathf.Clamp01(quality01));
        return true;
    }

    /// <summary>Resolves the race once all exchanges are in. The session stays
    /// on the state for result screens until <see cref="Finish"/> clears it.</summary>
    public static RelayRaceOutcome Resolve(WorldGameState state)
    {
        if (!IsActive(state) || !IsReadyToResolve(state))
        {
            return null;
        }

        var session = state.relaySession;
        var legs = new RelayExchangeService.RelayLeg[LegCount];
        for (var leg = 0; leg < LegCount; leg++)
        {
            legs[leg] = new RelayExchangeService.RelayLeg
            {
                runnerName = session.legRunnerNames[leg],
                flatHundredTime = session.legFlatTimes[leg],
            };
        }

        var result = RelayExchangeService.Simulate(legs, session.exchangeQualities.ToArray());
        var outcome = new RelayRaceOutcome
        {
            disqualified = result.disqualified,
            dqReason = result.dqReason ?? string.Empty,
            totalTime = result.totalTime,
            legTimes = result.legTimes ?? new float[0],
            exchangeDeltas = result.exchangeDeltas ?? new float[0],
            timeSavedVsFlatSum = result.timeSavedVsFlatSum,
            teamCount = 1 + session.rivalTeamTimes.Length,
        };

        if (!result.disqualified)
        {
            var place = 1;
            foreach (var rivalTime in session.rivalTeamTimes)
            {
                if (rivalTime < result.totalTime)
                {
                    place++;
                }
            }
            outcome.place = place;
        }

        return outcome;
    }

    /// <summary>Ends the relay and clears it from the save state.</summary>
    public static void Finish(WorldGameState state)
    {
        if (state != null)
        {
            state.relaySession = null;
        }
    }

    /// <summary>The player's flat 100 m ability: their PR when one exists,
    /// otherwise derived from the Speed stat level (Lv0 ≈ 12.4 s, Lv100 ≈ 9.8 s).</summary>
    public static float PlayerFlatHundred(WorldGameState state)
    {
        if (state?.personalRecords != null)
        {
            foreach (var record in state.personalRecords)
            {
                if (string.Equals(record.eventName, "100m", StringComparison.OrdinalIgnoreCase)
                    && record.bestTime > 9.4f && record.bestTime < 14f)
                {
                    return record.bestTime;
                }
            }
        }

        var speedLevel = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed);
        return Mathf.Clamp(12.4f - speedLevel * 0.026f, 9.8f, 12.4f);
    }

    /// <summary>Maps a flat 100 m time to the optimiser's 0..1 speed scale.</summary>
    private static float SpeedFromTime(float seconds)
    {
        return Mathf.Clamp01(Mathf.InverseLerp(12.6f, 9.6f, seconds));
    }
}
