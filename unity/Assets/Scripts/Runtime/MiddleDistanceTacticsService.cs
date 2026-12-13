using UnityEngine;

/// <summary>
/// Deterministic pacing/tactics model for the middle-distance events (800 m / 1500 m), where the
/// skill is <b>distributing effort</b> rather than raw top speed.
///
/// <para>The athlete has an anaerobic <b>reserve</b>. Running a segment above even race pace
/// (effort &gt; 1.0) draws from it quadratically; running below recovers a little. Spend the
/// reserve too early and you "blow up" — forced into a fading crawl for the rest of the race that
/// costs far more than the early surge saved. The fastest plans are an even or slightly
/// <b>negative split</b> with a finishing kick that empties the reserve exactly at the line.</para>
///
/// Pure logic over the inputs → identical for player and AI, fully unit-testable. The gameplay
/// layer turns swipe/tap pacing input into the per-segment <c>pacePlan</c> and reads back the
/// splits and the "blew up" flag for commentary.
/// </summary>
public static class MiddleDistanceTacticsService
{
    private const float SurgeCostPerM = 3.0f;   // anaerobic cost of running above race pace
    private const float RecoverPerM = 0.5f;     // reserve regained by easing below race pace
    private const float BlownStartCeil = 0.85f; // effort ceiling the moment you blow up
    private const float BlownFade = 0.05f;      // the ceiling keeps dropping as you fade
    private const float BlownMin = 0.70f;       // floor of the death-march
    private const float MinEffort = 0.5f;       // numeric safety

    public struct Athlete
    {
        public float enduranceAbility01;   // sets sustainable race pace
        public float speedAbility01;       // sets the size of the anaerobic reserve
    }

    public struct RaceResult
    {
        public float totalTime;
        public bool blewUp;                // reserve hit zero and forced a slowdown
        public float reserveRemaining;
        public float[] segmentTimes;
        public float[] effectiveEfforts;   // actual effort run per segment (may be below requested)
    }

    /// <summary>
    /// Simulates the race. <paramref name="pacePlan"/> is the requested effort per equal-length
    /// segment, relative to even race pace (1.0 = even, &gt;1 = surge, &lt;1 = ease).
    /// </summary>
    public static RaceResult Simulate(Athlete a, int distanceMetres, float[] pacePlan)
    {
        if (pacePlan == null || pacePlan.Length == 0 || distanceMetres <= 0)
        {
            return new RaceResult { segmentTimes = new float[0], effectiveEfforts = new float[0] };
        }

        float endurance = Mathf.Clamp01(a.enduranceAbility01);
        float speed = Mathf.Clamp01(a.speedAbility01);

        float basePace = Mathf.Lerp(5.5f, 7.0f, endurance);     // m/s at even race effort
        float reserveMax = Mathf.Lerp(30f, 70f, speed);         // anaerobic budget (abstract units)
        float segLen = distanceMetres / (float)pacePlan.Length;

        float reserve = reserveMax;
        bool blew = false;
        float fatigueCeil = 1.0f;

        var segTimes = new float[pacePlan.Length];
        var efforts = new float[pacePlan.Length];
        float total = 0f;

        for (int i = 0; i < pacePlan.Length; i++)
        {
            float req = pacePlan[i];
            float eff;

            if (!blew)
            {
                if (req > 1.0f)
                {
                    float cost = (req - 1.0f) * (req - 1.0f) * segLen * SurgeCostPerM;
                    if (cost <= reserve)
                    {
                        eff = req;
                        reserve -= cost;
                    }
                    else
                    {
                        // Can only partially afford the surge → empties the reserve, then blow up.
                        eff = 1.0f + Mathf.Sqrt(reserve / (segLen * SurgeCostPerM));
                        eff = Mathf.Min(eff, req);
                        reserve = 0f;
                        blew = true;
                        fatigueCeil = BlownStartCeil;
                    }
                }
                else
                {
                    eff = req;
                    reserve = Mathf.Min(reserveMax, reserve + (1.0f - req) * segLen * RecoverPerM);
                }
            }
            else
            {
                // Death-march: capped, fading effort for the remainder of the race.
                eff = Mathf.Min(req, fatigueCeil);
                fatigueCeil = Mathf.Max(BlownMin, fatigueCeil - BlownFade);
            }

            eff = Mathf.Max(eff, MinEffort);
            segTimes[i] = segLen / (basePace * eff);
            efforts[i] = eff;
            total += segTimes[i];
        }

        return new RaceResult
        {
            totalTime = total,
            blewUp = blew,
            reserveRemaining = reserve,
            segmentTimes = segTimes,
            effectiveEfforts = efforts,
        };
    }
}
