using UnityEngine;

/// <summary>
/// Deterministic, stat-driven performance generator for the throwing and jumping field events
/// (Shot Put, Discus, Javelin, High Jump, Pole Vault). These are the combined-event disciplines
/// the game had no gameplay model for; the result it returns is fed straight into
/// <see cref="CombinedEventScoringService"/> / <see cref="CombinedEventService.RecordResult"/>.
///
/// <para>The model blends the athlete's relevant attributes with the quality of the player's
/// minigame execution (0..1), then maps that onto a realistic performance band per event:</para>
/// <code>performanceFactor = statFactor·0.6 + inputQuality·0.4
/// result = lerp(min, max, performanceFactor) · conditionMultiplier</code>
///
/// Pure and deterministic (no RNG) → identical for player and AI and fully unit-testable. The
/// existing aerodynamic solver (<c>FieldDisciplinePhysicsSolver</c>) handles the cosmetic flight
/// arc; this service decides the mark.
/// </summary>
public static class FieldEventPerformanceService
{
    public enum FieldEvent { ShotPut, Discus, Javelin, HighJump, PoleVault }

    /// <summary>A throw/jump below this execution quality is a foul / no-mark (result 0).</summary>
    public const float FoulInputThreshold = 0.08f;

    public struct FieldResult
    {
        public FieldEvent ev;
        public float result;   // metres (throw distance or bar height)
        public bool foul;      // true → no valid mark (0)
        public float inputQuality;
    }

    private readonly struct Band
    {
        public readonly float Min;       // ~zero-skill, valid-but-poor mark
        public readonly float Max;       // world-class mark
        public readonly float WStrength; // attribute weights (sum ≈ 1)
        public readonly float WTechnique;
        public readonly float WSpeed;

        public Band(float min, float max, float wStrength, float wTechnique, float wSpeed)
        {
            Min = min; Max = max; WStrength = wStrength; WTechnique = wTechnique; WSpeed = wSpeed;
        }
    }

    private static Band BandFor(FieldEvent ev) => ev switch
    {
        //                               min     max   str   tech  speed
        FieldEvent.ShotPut   => new Band(8.0f,  23.0f, 0.70f, 0.30f, 0.00f),
        FieldEvent.Discus    => new Band(25.0f, 72.0f, 0.60f, 0.40f, 0.00f),
        FieldEvent.Javelin   => new Band(35.0f, 95.0f, 0.50f, 0.30f, 0.20f),
        FieldEvent.HighJump  => new Band(1.50f,  2.45f, 0.35f, 0.40f, 0.25f),
        FieldEvent.PoleVault => new Band(3.30f,  6.20f, 0.30f, 0.30f, 0.40f),
        _                    => new Band(0f, 1f, 0.34f, 0.33f, 0.33f),
    };

    /// <summary>
    /// Computes a field-event mark for <paramref name="state"/>'s athlete given the minigame
    /// execution quality. <paramref name="wind"/> (m/s, +tail) nudges the aerodynamic events;
    /// <paramref name="altitudeMetres"/> gives thin-air throws a small boost.
    /// </summary>
    public static FieldResult Compute(FieldEvent ev, WorldGameState state, float inputQuality,
                                      float wind = 0f, float altitudeMetres = 0f)
    {
        inputQuality = Mathf.Clamp01(inputQuality);
        if (state == null || inputQuality < FoulInputThreshold)
        {
            return new FieldResult { ev = ev, result = 0f, foul = true, inputQuality = inputQuality };
        }

        var band = BandFor(ev);

        float strength01 = Norm(state.strength);
        float technique01 = Norm(state.technique);
        // "speed" for jumps/javelin uses the explosive blend of sprint speed + acceleration.
        float speed01 = Mathf.Clamp01((Norm(state.speed) + Norm(state.acceleration)) * 0.5f);

        float statFactor = Mathf.Clamp01(
            band.WStrength * strength01 +
            band.WTechnique * technique01 +
            band.WSpeed * speed01);

        float performanceFactor = Mathf.Clamp01(statFactor * 0.6f + inputQuality * 0.4f);
        float result = Mathf.Lerp(band.Min, band.Max, performanceFactor);

        result *= ConditionMultiplier(ev, wind, altitudeMetres);

        // Discipline-specialised gear from the store (javelin grip, throw boots, HJ
        // spike, vault pole…) genuinely improves the mark for its own event.
        var equip = RunCyra.Career.EquipmentStatService.GetEquipmentStats(state, DisciplineName(ev));
        result *= Mathf.Min(equip.strengthMult * equip.speedMult, 1.10f);

        if (RunCyra.Athlete.AthleteProceduralAnimation.IsKineticSurgeActive)
        {
            result *= 1.20f;
        }

        // Round to the realistic precision of each event (throws to cm, bars to 1 cm).
        result = Mathf.Round(result * 100f) / 100f;

        return new FieldResult { ev = ev, result = result, foul = false, inputQuality = inputQuality };
    }

    /// <summary>Store-catalog discipline string for an event (matches EquipmentItem.discipline).</summary>
    private static string DisciplineName(FieldEvent ev) => ev switch
    {
        FieldEvent.ShotPut   => "Shot Put",
        FieldEvent.Discus    => "Discus",
        FieldEvent.Javelin   => "Javelin",
        FieldEvent.HighJump  => "High Jump",
        FieldEvent.PoleVault => "Pole Vault",
        _ => "",
    };

    private static float ConditionMultiplier(FieldEvent ev, float wind, float altitudeMetres)
    {
        float mult = 1f;

        // Thin air at altitude: throws travel slightly farther (less drag); ~0.5% per 1000 m,
        // capped. Affects the aerodynamic throwing events most.
        if (ev == FieldEvent.Discus || ev == FieldEvent.Javelin || ev == FieldEvent.ShotPut)
        {
            mult += Mathf.Clamp(altitudeMetres / 1000f * 0.005f, 0f, 0.02f);
        }

        // Wind: a headwind genuinely helps the javelin (more lift) and slightly hurts the discus.
        if (ev == FieldEvent.Javelin)
        {
            float w = wind;
            if (w > 0f && RunCyra.Athlete.AthleteProceduralAnimation.IsWindRiderActive)
            {
                w *= 0.5f;
            }
            if (RunCyra.Athlete.AthleteProceduralAnimation.IsWindShieldActive)
            {
                w = Mathf.Min(0f, w); // only allow negative wind (headwind, which helps: -w is positive)
            }
            mult += Mathf.Clamp(-w, -2f, 2f) * 0.004f;   // headwind (negative wind) → +
        }
        else if (ev == FieldEvent.Discus)
        {
            float w = wind;
            if (w < 0f && RunCyra.Athlete.AthleteProceduralAnimation.IsWindRiderActive)
            {
                w *= 0.5f;
            }
            if (RunCyra.Athlete.AthleteProceduralAnimation.IsWindShieldActive)
            {
                w = Mathf.Max(0f, w); // only allow positive wind (tailwind, which helps)
            }
            mult += Mathf.Clamp(w, -2f, 2f) * 0.003f;    // tailwind helps discus a little
        }

        return mult;
    }

    private static float Norm(int stat) => Mathf.Clamp01(stat / 100f);

    /// <summary>
    /// Converts a metre result into the unit <see cref="CombinedEventScoringService"/> expects:
    /// centimetres for the bar events (High Jump / Pole Vault), metres for the throws. Use this
    /// when feeding a <see cref="FieldResult"/> into the scoring tables to avoid a unit mismatch.
    /// </summary>
    public static float ToScoringUnit(FieldEvent ev, float metres)
        => (ev == FieldEvent.HighJump || ev == FieldEvent.PoleVault) ? metres * 100f : metres;

    /// <summary>Maps a decathlon field event to this service's enum (null for track events).</summary>
    public static FieldEvent? FromDecathlon(CombinedEventScoringService.DecathlonEvent ev) => ev switch
    {
        CombinedEventScoringService.DecathlonEvent.ShotPut   => FieldEvent.ShotPut,
        CombinedEventScoringService.DecathlonEvent.Discus    => FieldEvent.Discus,
        CombinedEventScoringService.DecathlonEvent.Javelin   => FieldEvent.Javelin,
        CombinedEventScoringService.DecathlonEvent.HighJump  => FieldEvent.HighJump,
        CombinedEventScoringService.DecathlonEvent.PoleVault => FieldEvent.PoleVault,
        _ => (FieldEvent?)null,
    };

    /// <summary>Maps a heptathlon field event to this service's enum (null for track events).</summary>
    public static FieldEvent? FromHeptathlon(CombinedEventScoringService.HeptathlonEvent ev) => ev switch
    {
        CombinedEventScoringService.HeptathlonEvent.ShotPut  => FieldEvent.ShotPut,
        CombinedEventScoringService.HeptathlonEvent.Javelin  => FieldEvent.Javelin,
        CombinedEventScoringService.HeptathlonEvent.HighJump => FieldEvent.HighJump,
        CombinedEventScoringService.HeptathlonEvent.LongJump => (FieldEvent?)null, // handled by LongJumpDisciplineService
        _ => (FieldEvent?)null,
    };
}
