using UnityEngine;

/// <summary>
/// Race tap-input model with per-discipline tuning, haptic feedback signals,
/// misfire penalty curves, combo-break animation events, and lane-change support.
///
/// Each discipline has different timing windows: 100m requires precise,
/// tight windows; 1500m tolerates wider timing for sustained rhythm.
/// </summary>
public sealed class RaceInputModel
{
    // ── Public state ───────────────────────────────────────────────────────────
    public float TapQuality    { get; private set; } = 0.55f;
    public float BoostTimer    { get; private set; }
    public int   TapCombo      { get; private set; }
    public int   BestTapCombo  { get; private set; }
    public int   MisfireCount  { get; private set; }
    public float RhythmLock    { get; private set; }  // 0-1: how locked-in the rhythm is
    public bool  IsFlowStateActive => RhythmLock >= 0.85f && TapCombo >= 5;
    public float FlowStateMultiplier => IsFlowStateActive ? 1.25f : 1.0f;

    // ── Events (consumed each frame by StadiumRaceController) ─────────────────
    public HapticType  PendingHaptic     { get; private set; } = HapticType.None;
    public bool        ComboBreakSignal  { get; private set; }
    public bool        PerfectHitSignal  { get; private set; }
    public bool        LaneChangeSignal  { get; private set; }
    public LaneDir     LaneChangePending { get; private set; } = LaneDir.None;

    public enum HapticType { None, Light, Medium, Heavy, Error }
    public enum LaneDir    { None, Left, Right }

    // ── Per-discipline config (All 26 Olympic & Championship Events) ───────────
    public static DisciplineInputModel GetDisciplineConfig(string eventName)
    {
        var norm = (eventName ?? string.Empty).ToLowerInvariant().Trim();
        return norm switch
        {
            // ── Sprints ─────────────────────────────────────────────────────────────
            "60m" or "60" =>
                new DisciplineInputModel { perfectWindow = 0.045f, goodWindow = 0.085f, penaltyBlend = 0.60f, comboBoostSeconds = 0.55f, requiresFinishLean = true },
            "100m" or "100" =>
                new DisciplineInputModel { perfectWindow = 0.050f, goodWindow = 0.095f, penaltyBlend = 0.55f, comboBoostSeconds = 0.55f, requiresFinishLean = true },
            "200m" or "200" =>
                new DisciplineInputModel { perfectWindow = 0.058f, goodWindow = 0.110f, penaltyBlend = 0.50f, comboBoostSeconds = 0.60f, requiresFinishLean = true },
            "300m" or "300" =>
                new DisciplineInputModel { perfectWindow = 0.062f, goodWindow = 0.118f, penaltyBlend = 0.48f, comboBoostSeconds = 0.62f, requiresFinishLean = true },
            "400m" or "400" =>
                new DisciplineInputModel { perfectWindow = 0.068f, goodWindow = 0.130f, penaltyBlend = 0.45f, comboBoostSeconds = 0.65f, requiresFinishLean = true },
            "4x100m relay" or "4x100m" or "4x100" or "4x100 relay" =>
                new DisciplineInputModel { perfectWindow = 0.052f, goodWindow = 0.098f, penaltyBlend = 0.52f, comboBoostSeconds = 0.55f, hasRelayExchange = true, requiresFinishLean = true },

            // ── Distance ────────────────────────────────────────────────────────────
            "800m" or "800" =>
                new DisciplineInputModel { perfectWindow = 0.080f, goodWindow = 0.150f, penaltyBlend = 0.38f, comboBoostSeconds = 0.70f, hasLaneChange = true },
            "1500m" or "1500" =>
                new DisciplineInputModel { perfectWindow = 0.095f, goodWindow = 0.175f, penaltyBlend = 0.30f, comboBoostSeconds = 0.75f, hasLaneChange = true },
            "3000m steeplechase" or "3000sc" or "steeplechase" =>
                new DisciplineInputModel { perfectWindow = 0.088f, goodWindow = 0.165f, penaltyBlend = 0.35f, comboBoostSeconds = 0.70f, hasHurdleInput = true, hasLaneChange = true },
            "4x400m relay" or "4x400m" or "4x400" or "4x400 relay" =>
                new DisciplineInputModel { perfectWindow = 0.075f, goodWindow = 0.140f, penaltyBlend = 0.40f, comboBoostSeconds = 0.68f, hasLaneChange = true, hasRelayExchange = true },
            "mixed 4x400m relay" or "mixed 4x400m" or "4x400m mixed" or "4x400x" =>
                new DisciplineInputModel { perfectWindow = 0.075f, goodWindow = 0.140f, penaltyBlend = 0.40f, comboBoostSeconds = 0.68f, hasLaneChange = true, hasRelayExchange = true },
            "20km race walk" or "20km walk" or "20kw" =>
                new DisciplineInputModel { perfectWindow = 0.082f, goodWindow = 0.155f, penaltyBlend = 0.50f, comboBoostSeconds = 0.75f },
            "half marathon" or "half-marathon" or "halfmarathon" or "21k" =>
                new DisciplineInputModel { perfectWindow = 0.100f, goodWindow = 0.190f, penaltyBlend = 0.28f, comboBoostSeconds = 0.85f, hasLaneChange = true },
            "marathon" or "42k" =>
                new DisciplineInputModel { perfectWindow = 0.105f, goodWindow = 0.200f, penaltyBlend = 0.25f, comboBoostSeconds = 0.90f, hasLaneChange = true },

            // ── Hurdles ─────────────────────────────────────────────────────────────
            "110m hurdles" or "110mh" or "110h" =>
                new DisciplineInputModel { perfectWindow = 0.055f, goodWindow = 0.100f, penaltyBlend = 0.55f, comboBoostSeconds = 0.55f, hasHurdleInput = true },
            "100m hurdles" or "100mh" or "100h" =>
                new DisciplineInputModel { perfectWindow = 0.055f, goodWindow = 0.100f, penaltyBlend = 0.55f, comboBoostSeconds = 0.55f, hasHurdleInput = true },
            "300m hurdles" or "300mh" or "300h" =>
                new DisciplineInputModel { perfectWindow = 0.062f, goodWindow = 0.118f, penaltyBlend = 0.50f, comboBoostSeconds = 0.60f, hasHurdleInput = true },
            "400m hurdles" or "400mh" or "400h" =>
                new DisciplineInputModel { perfectWindow = 0.065f, goodWindow = 0.125f, penaltyBlend = 0.48f, comboBoostSeconds = 0.62f, hasHurdleInput = true },

            // ── Horizontal & Vertical Jumps ─────────────────────────────────────────
            "long jump" or "longjump" or "lj" =>
                new DisciplineInputModel { perfectWindow = 0.048f, goodWindow = 0.090f, penaltyBlend = 0.58f, comboBoostSeconds = 0.50f, hasApproachPhase = true },
            "triple jump" or "triplejump" or "tj" =>
                new DisciplineInputModel { perfectWindow = 0.055f, goodWindow = 0.100f, penaltyBlend = 0.52f, comboBoostSeconds = 0.52f, hasApproachPhase = true, hasTriplePhases = true },
            "high jump" or "highjump" or "hj" =>
                new DisciplineInputModel { perfectWindow = 0.052f, goodWindow = 0.098f, penaltyBlend = 0.50f, comboBoostSeconds = 0.52f, hasApproachPhase = true, hasVerticalJumpPhase = true },
            "pole vault" or "polevault" or "pv" =>
                new DisciplineInputModel { perfectWindow = 0.050f, goodWindow = 0.092f, penaltyBlend = 0.54f, comboBoostSeconds = 0.52f, hasApproachPhase = true, hasVerticalJumpPhase = true },

            // ── Throws ──────────────────────────────────────────────────────────────
            "javelin throw" or "javelin" or "jt" =>
                new DisciplineInputModel { perfectWindow = 0.048f, goodWindow = 0.095f, penaltyBlend = 0.52f, comboBoostSeconds = 0.50f, hasApproachPhase = true, hasThrowAimPhase = true },
            "shot put" or "shotput" or "sp" =>
                new DisciplineInputModel { perfectWindow = 0.054f, goodWindow = 0.105f, penaltyBlend = 0.50f, comboBoostSeconds = 0.50f, hasApproachPhase = false, hasThrowAimPhase = true },
            "discus throw" or "discus" or "dt" =>
                new DisciplineInputModel { perfectWindow = 0.052f, goodWindow = 0.100f, penaltyBlend = 0.50f, comboBoostSeconds = 0.50f, hasApproachPhase = false, hasThrowAimPhase = true },
            "hammer throw" or "hammer" or "ht" =>
                new DisciplineInputModel { perfectWindow = 0.050f, goodWindow = 0.098f, penaltyBlend = 0.52f, comboBoostSeconds = 0.50f, hasApproachPhase = false, hasThrowAimPhase = true },

            _ => new DisciplineInputModel { perfectWindow = 0.065f, goodWindow = 0.120f, penaltyBlend = 0.48f, comboBoostSeconds = 0.60f }
        };
    }

    // ── Lifecycle ─────────────────────────────────────────────────────────────
    public void Reset(float baseTapQuality = 0.55f)
    {
        TapQuality       = baseTapQuality;
        BoostTimer       = 0f;
        TapCombo         = 0;
        BestTapCombo     = 0;
        MisfireCount     = 0;
        RhythmLock       = 0f;
        ClearSignals();
    }

    public void Tick(float dt)
    {
        BoostTimer = Mathf.Max(0f, BoostTimer - dt);

        // Rhythm lock decays slowly when no recent input
        RhythmLock = Mathf.Lerp(RhythmLock, 0f, dt * 0.4f);

        // Clear one-frame signals
        ClearSignals();
    }

    // ── Stride tap ────────────────────────────────────────────────────────────
    public void RegisterStrideInput(float elapsed, DisciplineInputModel inputModel)
    {
        inputModel ??= new DisciplineInputModel();

        // Debounce: ignore taps too close together (prevents double-tap spam)
        if (elapsed - _lastTapTime < 0.075f) return;

        _lastTapTime = elapsed;
        var phase       = Mathf.Repeat(elapsed * _beatFrequency, 1f);
        var beatDist    = Mathf.Min(phase, 1f - phase);

        float flowBonus = IsFlowStateActive ? 1.15f : 1.0f;
        float effectivePerfect = inputModel.perfectWindow * flowBonus;
        float effectiveGood    = inputModel.goodWindow * flowBonus;

        if (beatDist <= effectivePerfect)
        {
            TapQuality  = Mathf.Lerp(TapQuality, 1f, 0.55f);
            TapCombo++;
            BoostTimer  = inputModel.comboBoostSeconds;
            RhythmLock  = Mathf.Min(1f, RhythmLock + 0.18f);

            PendingHaptic   = TapCombo >= 5 ? HapticType.Medium : HapticType.Light;
            PerfectHitSignal = true;
        }
        else if (beatDist <= effectiveGood)
        {
            TapQuality  = Mathf.Lerp(TapQuality, 0.78f, 0.45f);
            TapCombo++;
            BoostTimer  = inputModel.comboBoostSeconds * 0.55f;
            RhythmLock  = Mathf.Min(1f, RhythmLock + 0.08f);

            PendingHaptic = HapticType.Light;
        }
        else
        {
            // Misfire — penalty scales with how far outside window the tap was
            float missRatio   = Mathf.InverseLerp(effectiveGood, 0.5f, beatDist);
            float penaltyStr  = Mathf.Lerp(inputModel.penaltyBlend * 0.5f, inputModel.penaltyBlend, missRatio);

            TapQuality   = Mathf.Lerp(TapQuality, 0.32f, penaltyStr);
            RhythmLock   = Mathf.Max(0f, RhythmLock - 0.20f);
            MisfireCount++;

            bool comboWasBroken = TapCombo >= 3;
            TapCombo = 0;

            PendingHaptic  = HapticType.Error;
            ComboBreakSignal = comboWasBroken;
        }

        BestTapCombo = Mathf.Max(BestTapCombo, TapCombo);
    }

    // ── Hurdle input (110mH / 400mH): press-hold clearance mechanic ───────────
    private float _hurdleHoldStart = -1f;
    private bool  _hurdleClearing;

    public void BeginHurdleClearance(float elapsed)
    {
        if (_hurdleClearing) return;
        _hurdleClearing  = true;
        _hurdleHoldStart = elapsed;
    }

    /// <summary>
    /// Returns clearance quality (0-1). Call when releasing the hurdle button.
    /// Optimal hold is 0.22–0.32s.
    /// </summary>
    public float EndHurdleClearance(float elapsed)
    {
        if (!_hurdleClearing) return 0f;
        _hurdleClearing = false;
        float holdDur = elapsed - _hurdleHoldStart;
        float quality = 1f - Mathf.Clamp01(Mathf.Abs(holdDur - 0.27f) / 0.12f);

        PendingHaptic = quality > 0.75f ? HapticType.Medium : HapticType.Light;
        if (quality > 0.85f) TapQuality = Mathf.Lerp(TapQuality, 0.92f, 0.4f);

        return quality;
    }

    // ── Lane change (800m / 1500m) ─────────────────────────────────────────────
    public void RequestLaneChange(LaneDir dir, bool isLegal)
    {
        if (!isLegal)
        {
            PendingHaptic = HapticType.Heavy;
            TapQuality    = Mathf.Lerp(TapQuality, 0.25f, 0.35f);
            return;
        }
        LaneChangeSignal  = true;
        LaneChangePending = dir;
        PendingHaptic     = HapticType.Medium;
    }

    // ── Beat frequency tuning for different disciplines ───────────────────────
    private float _beatFrequency = 3.25f;

    public void SetBeatFrequency(float bpm) => _beatFrequency = bpm / 60f;

    // ── Alternating Left/Right cadence (Sprint Dual-Tap) ──────────────────────
    public int LastFootTapped { get; private set; } = 0; // 0=none, 1=Left, 2=Right

    public void RegisterAlternatingStrideInput(float elapsed, DisciplineInputModel inputModel, bool isLeftFoot)
    {
        inputModel ??= new DisciplineInputModel();
        int foot = isLeftFoot ? 1 : 2;

        if (LastFootTapped != 0 && LastFootTapped == foot)
        {
            // Double-tapped same foot: cadence stutter penalty
            TapQuality = Mathf.Lerp(TapQuality, 0.40f, 0.50f);
            RhythmLock = Mathf.Max(0f, RhythmLock - 0.15f);
            PendingHaptic = HapticType.Error;
            if (TapCombo >= 3) ComboBreakSignal = true;
            TapCombo = 0;
            return;
        }

        LastFootTapped = foot;
        RegisterStrideInput(elapsed, inputModel);

        // Cadence rhythm bonus for clean alternating footfalls
        if (PerfectHitSignal)
        {
            RhythmLock = Mathf.Min(1f, RhythmLock + 0.12f);
        }
    }

    // ── Field Event Aim & Gauge ───────────────────────────────────────────────
    public float AimAngle { get; private set; } = 35f;
    public float AimPower { get; private set; } = 0.85f;

    public void SetAimResult(float angleDeg, float power01)
    {
        AimAngle = angleDeg;
        AimPower = Mathf.Clamp01(power01);
    }

    // ── Helpers ────────────────────────────────────────────────────────────────
    private float _lastTapTime = -999f;

    private void ClearSignals()
    {
        PendingHaptic     = HapticType.None;
        ComboBreakSignal  = false;
        PerfectHitSignal  = false;
        LaneChangeSignal  = false;
        LaneChangePending = LaneDir.None;
    }
}
