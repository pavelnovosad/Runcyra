using UnityEngine;

/// <summary>
/// Credits the coins and stamina earned from real-world training exactly once
/// per sync day.
///
/// The Flutter bridge sends <c>pendingSponsorCoins</c> as a running total for
/// the sync day, not as a delta. Adding it to the wallet on every bootstrap
/// therefore paid the same workouts again and again — and the bridge
/// bootstraps several times per world entry (a 700 ms retry loop) as well as on
/// every app resume, so one 600 kcal run was worth roughly five times its
/// intended reward per entry and more on each backgrounding.
///
/// This mirrors <see cref="WorldGameState.trainingProcessedWeeklyKm"/>, which
/// already solved the same problem for training XP.
/// </summary>
public static class SponsorRewardCredit
{
    /// <summary>What a single bootstrap actually granted.</summary>
    public struct Result
    {
        public int Coins;
        public int Energy;
    }

    /// <summary>
    /// Applies the un-credited portion of today's reward to <paramref name="state"/>.
    /// </summary>
    /// <param name="state">Persisted world state; its watermarks are advanced.</param>
    /// <param name="pendingCoins">Running coin total for the sync day.</param>
    /// <param name="pendingEnergy">Running stamina total for the sync day.</param>
    /// <param name="syncDayKey">Day the totals belong to (yyyy-MM-dd).</param>
    /// <returns>The amounts newly granted, which is what the HUD should show.</returns>
    public static Result Apply(
        WorldGameState state,
        int pendingCoins,
        int pendingEnergy,
        string syncDayKey)
    {
        if (state == null)
        {
            return new Result { Coins = 0, Energy = 0 };
        }

        // A new day resets the watermark; the totals restart from zero too.
        if (state.sponsorCreditedDayKey != syncDayKey)
        {
            state.sponsorCreditedDayKey = syncDayKey;
            state.sponsorCreditedCoins = 0;
            state.sponsorCreditedEnergy = 0;
        }

        int newCoins = Mathf.Max(0, pendingCoins - state.sponsorCreditedCoins);
        int newEnergy = Mathf.Max(0, pendingEnergy - state.sponsorCreditedEnergy);

        state.coins += newCoins;

        // Watermarks track the totals seen, never decreasing within a day, so a
        // stale or out-of-order bootstrap cannot claw back a paid reward.
        state.sponsorCreditedCoins = Mathf.Max(state.sponsorCreditedCoins, pendingCoins);
        state.sponsorCreditedEnergy = Mathf.Max(state.sponsorCreditedEnergy, pendingEnergy);

        return new Result { Coins = newCoins, Energy = newEnergy };
    }

    /// <summary>Day key from an ISO-8601 timestamp, or empty when absent.</summary>
    public static string DayKeyOf(string isoTimestamp)
    {
        if (string.IsNullOrEmpty(isoTimestamp))
        {
            return string.Empty;
        }
        return isoTimestamp.Substring(0, Mathf.Min(10, isoTimestamp.Length));
    }
}
