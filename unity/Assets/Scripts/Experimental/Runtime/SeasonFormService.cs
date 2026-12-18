using UnityEngine;

/// <summary>
/// Models an athlete's <b>form across a season</b> with periodisation: you can't hold peak fitness
/// all year, so training builds a base and a well-executed <b>taper</b> sharpens form to a peak in
/// the target championship week, after which it declines. The returned multiplier scales race
/// performance, so aligning the peak with the big meet — and nailing the taper — is the payoff.
///
/// Pure, deterministic logic → unit-testable; complements <see cref="TrainingStimulusService"/>
/// (which sets the underlying fitness) and the season calendar.
/// </summary>
public static class SeasonFormService
{
    /// <summary>Best-case form lift from a perfectly executed peak (≈12 %).</summary>
    public const float PeakBonus = 0.12f;
    /// <summary>Width (weeks) of the peaking window around the target.</summary>
    public const float PeakWidthWeeks = 4f;
    /// <summary>Form decays faster after the peak than it built (overreach / let-down).</summary>
    public const float PostPeakDecayWeeks = 2.5f;

    public struct SeasonPlan
    {
        public int peakWeek;        // the target championship week
        public float baseFitness;   // 0..1 underlying fitness from training
        public float taperQuality;  // 0..1 how well the pre-peak taper is executed
    }

    /// <summary>Form multiplier at <paramref name="week"/> (≈baseFitness off-peak, up to +12 % at a
    /// perfect peak).</summary>
    public static float FormAtWeek(SeasonPlan plan, int week)
    {
        float baseFitness = Mathf.Clamp01(plan.baseFitness);
        float taper = Mathf.Clamp01(plan.taperQuality);

        float d = week - plan.peakWeek;
        // Asymmetric bell: build up over PeakWidthWeeks, fall off faster after the peak.
        float width = d <= 0f ? PeakWidthWeeks : PostPeakDecayWeeks;
        float shape = Mathf.Exp(-(d * d) / (2f * width * width));

        float form = baseFitness * (1f + PeakBonus * shape * taper);
        return Mathf.Clamp(form, 0f, baseFitness * (1f + PeakBonus));
    }

    /// <summary>Form exactly at the championship — the number that matters most.</summary>
    public static float PeakForm(SeasonPlan plan) => FormAtWeek(plan, plan.peakWeek);

    /// <summary>
    /// How well a plan is aligned to actually peak at <paramref name="championshipWeek"/>:
    /// 1 when the peak lands on it, falling off as the planned peak drifts away.
    /// </summary>
    public static float PeakAlignment(SeasonPlan plan, int championshipWeek)
    {
        float formAtMeet = FormAtWeek(plan, championshipWeek);
        float bestPossible = plan.baseFitness <= 0f ? 1f : plan.baseFitness * (1f + PeakBonus);
        return bestPossible <= 0f ? 0f : Mathf.Clamp01(formAtMeet / bestPossible);
    }
}
