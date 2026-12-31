using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Per-frame race simulation data returned by RaceSimulationEngine.Step().
/// </summary>
public readonly struct RaceSimulationFrame
{
    public readonly float Elapsed;           // seconds since gun
    public readonly float Progress;          // 0..1 race completion
    public readonly float ForwardDistance;   // metres covered along track
    public readonly float DisplayDistance;   // discipline-adjusted display metres
    public readonly float InstantSpeed;      // m/s at this instant
    public readonly float FatigueMultiplier; // < 1 when tired
    public readonly float TapMultiplier;     // > 1 with good taps
    public readonly float ReactionTime;      // seconds from gun to first move
    public readonly bool  IsInBlocks;        // before reaction time has elapsed

    public RaceSimulationFrame(float elapsed, float progress, float forwardDistance,
        float displayDistance, float instantSpeed, float fatigueMultiplier,
        float tapMultiplier, float reactionTime, bool isInBlocks)
    {
        Elapsed           = elapsed;
        Progress          = progress;
        ForwardDistance   = forwardDistance;
        DisplayDistance   = displayDistance;
        InstantSpeed      = instantSpeed;
        FatigueMultiplier = fatigueMultiplier;
        TapMultiplier     = tapMultiplier;
        ReactionTime      = reactionTime;
        IsInBlocks        = isInBlocks;
    }
}

/// <summary>
/// Biomechanics-based sprint race simulation engine.
///
/// Based on the Margaria–Katch model of human running with:
///   • Reaction time phase (blocks → first stride)
///   • Drive phase: alactic ATP-CP power, explosive acceleration (0-30 m)
///   • Maximal velocity phase: anaerobic capacity plateau (~30-60 m for 100 m)
///   • Speed endurance phase: velocity decay from lactate accumulation
///   • Finish surge: 3% boost if player executes final-60 m strategy
///
/// AI opponents are simulated frame-by-frame with the same model so their
/// visual position on the track reflects true race dynamics rather than a
/// single offset applied at start.
///
/// Parameters tuned against:
///   Bolt  100 m: 9.58 s → peak 12.4 m/s at ~70 m
///   Felix 400 m: 49.26 s → even-split strategy, 200 m split ~22.5 s
///   Kipchoge 1500 m: ~3:30 pace strategy
/// </summary>
public sealed class RaceSimulationEngine
{
    // ── Constants ──────────────────────────────────────────────────────────────
    private const float AirDensity      = 1.225f;   // kg/m³ sea level
    private const float DragCoeff       = 0.80f;    // for sprinter Cd * A ≈ 0.25 m²
    private const float DragArea        = 0.25f;    // frontal area m²
    private const float AthleteBodyMass = 75f;      // kg (normalised)

    /// <summary>
    /// Horizontal speed as the athlete clears the blocks, as a fraction of their
    /// peak — about 3.4 m/s for an elite sprinter peaking at 11.6.
    ///
    /// The block push is a shove against a fixed surface, so it is not something
    /// the running model can produce: the drive curve is peak x (d/25)^0.4, which
    /// is exactly zero at zero metres. That made (d = 0, v = 0) a fixed point.
    /// The athlete could never leave the start line, the race coroutine spun on
    /// `while (_raceProgress < 1f)` forever, and every opponent stood in their
    /// blocks beside them. Flooring the drive target at block-exit speed is what
    /// gets the race moving, and it stops mattering after the first metre and a
    /// half — from there the drive curve is already above it.
    /// </summary>
    private const float BlockExitSpeedFraction = 0.30f;

    /// <summary>
    /// The fastest reaction the rules allow. A start under 0.100 s from the gun is
    /// a false start under WA TR 16.5 — the threshold is a claim about human
    /// hearing and response, not a difficulty setting.
    /// </summary>
    public const float MinLegalReactionSec = 0.100f;

    // ── Inputs ─────────────────────────────────────────────────────────────────
    private readonly WorldGameState    _state;
    private readonly DisciplineData    _discipline;
    private readonly string            _weatherLabel;
    private readonly float             _windMS;         // + = tail, - = head
    private readonly float             _runDistance;
    private readonly float             _runDurationSec;
    private readonly RaceInputModel    _input;

    // ── Per-run derived constants ──────────────────────────────────────────────
    private readonly float _peakSpeedMS;     // m/s at maximal velocity phase
    private readonly float _reactionTimeSec; // blocks reaction time
    private readonly float _maxVelPhaseEnd;  // metres where max velocity phase ends
    private readonly float _weatherPenalty;  // additive seconds to finish time
    private readonly float _energyFactor;    // 0.8..1.0 from WorldGameState.energy

    // ── Biomechanics state (updated each Step) ─────────────────────────────────
    private float _velocity;         // current m/s
    private float _distance;         // metres covered
    private float _fatigueLactate;   // 0..1 accumulated lactate proxy
    private float _reactionRemaining;
    private bool  _hasGunFired;
    private bool  _falseStartFlag;

    // ── AI opponent simulation state ───────────────────────────────────────────
    private OpponentState[] _opponents;
    private struct OpponentState
    {
        public float velocity;
        public float distance;
        public float lactate;
        public float peakSpeed;
        public float reactionTime;
        public float finishTime;        // filled when crosses line
        public bool  finished;
        public string behaviorType;     // drives GetPaceMultiplierForBehavior
        public float  weatherSens;      // 0-1; how much weather slows this opponent
    }

    // ── Constructor ────────────────────────────────────────────────────────────
    public RaceSimulationEngine(WorldGameState state, DisciplineData discipline,
        string weatherLabel, float windMetersPerSecond,
        float runDistance, float runDurationSeconds, RaceInputModel inputModel)
    {
        _state          = state ?? new WorldGameState();
        _discipline     = discipline;
        _weatherLabel   = weatherLabel ?? "clear";
        _windMS         = Mathf.Clamp(windMetersPerSecond, -5f, 5f);
        _runDistance    = Mathf.Max(1f, runDistance);
        _runDurationSec = Mathf.Max(1f, runDurationSeconds);
        _input          = inputModel;

        // Derive peak speed from athlete stats and discipline target time
        // World-class 100 m: peak ~12.2 m/s, average speed = 10.44 m/s
        float avgSpeed   = _runDistance / _runDurationSec;
        _peakSpeedMS     = avgSpeed * PlateauToMeanRatio(_runDistance);

        // Reaction time: blend prestige (legacy) with Technique + MentalFocus XP stat levels
        // and the reaction stat (improved by talent tree nodes).
        float prestigeFrac = Mathf.Clamp01(_state.prestige / 20f);
        float maxLvRx = Mathf.Max(1f, AthleteXPService.MaxStatLevel);
        float techLv  = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Technique);
        float mentalLv= AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.MentalFocus);
        float statFrac = (techLv * 0.6f + mentalLv * 0.4f) / maxLvRx;
        float reactionFrac = Mathf.Clamp01((_state.reaction + AthleteXPService.GetReactionTalentBonus(_state)) / 100f);
        float rxSkill  = prestigeFrac * 0.3f + statFrac * 0.4f + reactionFrac * 0.3f;
        _reactionTimeSec  = Mathf.Lerp(0.22f, 0.115f, rxSkill);
        // Add some deterministic per-race jitter
        float rxSeed = Mathf.Sin(_state.season * 17.3f + _state.seasonWeek * 3.7f);
        _reactionTimeSec  += rxSeed * 0.018f;
        _reactionTimeSec   = Mathf.Clamp(_reactionTimeSec, MinLegalReactionSec, 0.250f);

        // Where the plateau ends and speed endurance begins. Calibrated across all
        // 26 disciplines from 60m sprint to 42km marathon.
        _maxVelPhaseEnd  = ComputeMaxVelPhaseEnd(_runDistance);

        // Weather penalty
        _weatherPenalty = _weatherLabel switch
        {
            "rain"     => 0.022f,
            "hot"      => 0.018f,
            "cold"     => 0.012f,
            "overcast" => 0.005f,
            _          => 0f
        };

        // Energy from game state (low energy = worse performance)
        _energyFactor = Mathf.Lerp(0.82f, 1.00f, Mathf.Clamp01(_state.energy / 100f));

        // Equipment: all-round gear (spikes/blocks/kit) plus gear specialised for the
        // event being contested. This is where purchased gear actually pays off —
        // faster peak speed, quicker reaction, and (for longer events) endurance that
        // softens the fatigue fade.
        var equip = RunCyra.Career.EquipmentStatService.GetEquipmentStats(_state, _discipline != null ? _discipline.eventName : _state.focusEvent);
        _peakSpeedMS     *= equip.speedMult;
        _reactionTimeSec += equip.reactionBonus;                      // negative = faster
        // 0.100 s is the rule, not a tuning value: a start faster than that is a
        // false start, because nobody can hear the gun and move in less. Gear used
        // to be able to buy a 0.090 s reaction, which is a disqualification the
        // race never called. Opponents have always been floored here.
        _reactionTimeSec  = Mathf.Clamp(_reactionTimeSec, MinLegalReactionSec, 0.250f);
        // Endurance gear lifts the sustainable fraction on 400 m+ where lactate bites.
        if (_runDistance >= 400f)
        {
            _energyFactor *= Mathf.Lerp(1f, equip.enduranceMult, Mathf.InverseLerp(400f, 1500f, _runDistance));
        }

        // Initial state — engine is created once per race, caller must invoke FireGun()
        _velocity          = 0f;
        _distance          = 0f;
        _fatigueLactate    = 0f;
        _reactionRemaining = _reactionTimeSec;
        _hasGunFired       = false;
        _falseStartFlag    = false;
    }

    // ── Public: fire gun (call when race starts) ───────────────────────────────
    public void FireGun() => _hasGunFired = true;

    public void RestoreEnergy(float amount)
    {
        _fatigueLactate = Mathf.Max(0f, _fatigueLactate - amount);
    }

    public bool IsFalseStart => _falseStartFlag;

    // ── Public: initialise AI opponents ───────────────────────────────────────
    public void InitialiseOpponents(IReadOnlyList<OpponentProfileData> profiles)
    {
        int n = profiles?.Count ?? 0;
        _opponents = new OpponentState[n];
        for (int i = 0; i < n; i++)
        {
            var p = profiles[i];
            if (p == null) { _opponents[i] = new OpponentState(); continue; }

            // Build a full AI profile so we capture behaviorType and weatherSensitivity
            var aiProfile  = RaceAIBehaviorService.BuildProfileFromOpponentData(p);
            RaceAIBehaviorService.ApplyWeatherResponse(ref aiProfile, _weatherLabel);

            float oppReact = Mathf.Lerp(0.21f, 0.12f, aiProfile.reactionSkill);
            float rxSeed   = Mathf.Sin((i + 1) * 13.7f + _state.season * 5.3f);
            oppReact      += rxSeed * 0.020f;

            // Scale peak speed from profile skills
            // Their own ability, and only that. This used to be multiplied by the
            // PLAYER's energy factor — and again on their target speed every frame
            // — so a tired player faced a field 13 % slower at the default energy
            // of 62, and won by default. The player's own condition is already
            // priced into the time they are rated to run: runDurationSeconds is
            // the base time plus ComputeConditionOffset, which reads their form
            // and energy. Charging it a second time, to other athletes, is not a
            // handicap system; it is the player's fatigue making everyone else
            // slow down.
            float skillAvg   = (aiProfile.maxSpeedSkill + aiProfile.accelerationSkill * 0.5f + aiProfile.enduranceSkill * 0.5f) / 2f;
            float peakScalar = Mathf.Lerp(0.90f, 1.05f, skillAvg);

            _opponents[i] = new OpponentState
            {
                velocity     = 0f,
                distance     = 0f,
                lactate      = 0f,
                peakSpeed    = _peakSpeedMS * peakScalar,
                reactionTime = Mathf.Clamp(oppReact, MinLegalReactionSec, 0.250f),
                finished     = false,
                finishTime   = float.MaxValue,
                behaviorType = aiProfile.behaviorType,
                weatherSens  = aiProfile.weatherSensitivity,
            };
        }
    }

    // ── Public: advance one physics step ──────────────────────────────────────
    public RaceSimulationFrame Step(float elapsed, float dt, float currentProgress)
    {
        _input?.Tick(dt);

        if (RunCyra.Athlete.AthleteProceduralAnimation.IsZenTranscendenceActive)
        {
            _reactionRemaining = 0f;
        }

        // ── Reaction time phase ────────────────────────────────────────────────
        if (!_hasGunFired)
        {
            // Detect false start: player input before gun
            if ((_input?.TapQuality ?? 0.55f) > 0.65f) _falseStartFlag = true; // high tap quality = player already tapping
            float progress0 = Mathf.Clamp01(_distance / _runDistance);
            return new RaceSimulationFrame(elapsed, progress0, _distance,
                _distance, 0f, 1f, 1f, _reactionTimeSec, true);
        }

        // Countdown reaction time after gun
        if (_reactionRemaining > 0f)
        {
            _reactionRemaining -= dt;
            float progress = Mathf.Clamp01(_distance / _runDistance);
            return new RaceSimulationFrame(elapsed, progress, _distance,
                _distance, 0f, 1f, 1f, _reactionTimeSec - _reactionRemaining, true);
        }

        // ── Tap input quality → propulsive force multiplier ────────────────────
        float tapQ     = _input?.TapQuality ?? 0.55f;
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsZenTranscendenceActive)
        {
            tapQ = 1.0f;
        }
        float tapMult  = Mathf.Lerp(0.88f, 1.14f, tapQ);
        bool  boosting = (_input?.BoostTimer ?? 0f) > 0f;
        if (boosting) tapMult += 0.08f;
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsZenTranscendenceActive)
        {
            tapMult *= 1.15f;
        }

        // ── Strategy: pacing factor ────────────────────────────────────────────
        float distFrac  = Mathf.Clamp01(_distance / _runDistance);
        float strategy  = RaceSimulationService.EvaluatePaceCurve(distFrac, _state.raceStrategy);

        // ── Biomechanics: propulsive force model ───────────────────────────────
        float propForce = ComputePropulsiveForce(_distance, tapMult, strategy);

        // ── Air resistance (Cd * 0.5 * rho * A * v²) + wind & drafting ─────────
        float draftingReduction = 1.0f;
        if (_opponents != null)
        {
            for (int i = 0; i < _opponents.Length; i++)
            {
                float distAhead = _opponents[i].distance - _distance;
                // If drafting within 2.8 meters directly behind another runner
                if (distAhead > 0.2f && distAhead < 2.8f)
                {
                    draftingReduction = 0.70f; // 30% drag reduction in slipstream
                    break;
                }
            }
        }

        // Posture-aware frontal area: acceleration lean reduces frontal drag profile (0.28m² down to 0.18m²)
        float currentDragArea = Mathf.Lerp(0.26f, 0.18f, Mathf.Clamp01(_velocity / (_peakSpeedMS * 0.5f)));
        float effectiveDragArea = currentDragArea * draftingReduction;

        float windMSForDrag = _windMS;
        if (_windMS < 0f && RunCyra.Athlete.AthleteProceduralAnimation.IsWindRiderActive)
        {
            windMSForDrag *= 0.5f;
        }
        float effectiveV = _velocity - windMSForDrag;  // positive wind = tailwind helps
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsWindShieldActive)
        {
            effectiveV = Mathf.Min(_velocity, effectiveV);
        }
        float dragForce  = 0.5f * AirDensity * DragCoeff * effectiveDragArea * effectiveV * Mathf.Abs(effectiveV);
        if (RunCyra.Athlete.GearSynergySolver.Instance != null)
        {
            dragForce *= RunCyra.Athlete.GearSynergySolver.Instance.airDragMultiplier;
        }

        // ── Track surface penalty ──────────────────────────────────────────────
        float surfaceDrag = _weatherLabel == "rain" ? 12f : 0f;   // N extra

        // ── Net acceleration ───────────────────────────────────────────────────
        float netForce = propForce - dragForce - surfaceDrag;
        float accel    = netForce / AthleteBodyMass;
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsHyperdriveActive)
        {
            accel *= 1.25f;
        }

        // ── Fatigue / lactate accumulation ─────────────────────────────────────
        float lactateProd = Mathf.Max(0f, (_velocity - _peakSpeedMS * 0.72f) / _peakSpeedMS);
        float fatigueRate = dt * 0.18f;
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsOxygenationSurgeActive)
        {
            fatigueRate *= 0.85f;
        }
        _fatigueLactate   = Mathf.Clamp01(_fatigueLactate + lactateProd * fatigueRate);
        float fatigueMult = Mathf.Lerp(1.00f, Mathf.Lerp(0.94f, 0.86f,
            (_discipline?.phaseTuning.fatigueIntensity ?? 1f)), _fatigueLactate);

        // Apply fatigue to acceleration
        accel *= fatigueMult * _energyFactor;

        // ── Integrate velocity / position ──────────────────────────────────────
        _velocity  = Mathf.Max(0f, _velocity + accel * dt);
        
        float maxSpeedCap = _peakSpeedMS * 1.06f;
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsHyperdriveActive)
        {
            maxSpeedCap = _peakSpeedMS * 1.325f;
        }
        _velocity  = Mathf.Min(_velocity, maxSpeedCap); // hard cap
        _distance += _velocity * dt;
        _distance  = Mathf.Min(_distance, _runDistance);

        // ── Step AI opponents ──────────────────────────────────────────────────
        if (_opponents != null) _StepOpponents(elapsed, dt);

        // ── Output frame ──────────────────────────────────────────────────────
        float prog = Mathf.Clamp01(_distance / _runDistance);
        float dispDist = Mathf.Lerp(0f, _discipline?.displayDistance ?? _runDistance, prog);

        return new RaceSimulationFrame(
            elapsed, prog, _distance, dispDist,
            _velocity, fatigueMult, tapMult,
            _reactionTimeSec, false);
    }

    // ── Public: get opponent distance at this frame (for visual placement) ────
    public float GetOpponentDistance(int idx)
    {
        if (_opponents == null || idx < 0 || idx >= _opponents.Length) return 0f;
        return _opponents[idx].distance;
    }

    /// <summary>
    /// The time this opponent actually crossed the line in, or -1 if they are
    /// still running. The controller places rivals on the track from
    /// <see cref="GetOpponentDistance"/>, so scoring them on anything else lets a
    /// rival finish visibly ahead of the player and still be placed behind.
    /// </summary>
    public float GetOpponentFinishTime(int idx)
    {
        if (_opponents == null || idx < 0 || idx >= _opponents.Length) return -1f;
        return _opponents[idx].finished ? _opponents[idx].finishTime : -1f;
    }

    public float GetOpponentSpeed(int idx)
    {
        if (_opponents == null || idx < 0 || idx >= _opponents.Length) return 0f;
        return _opponents[idx].velocity;
    }

    // ── Legacy compatibility: pre-compute finish times ─────────────────────────
    /// <summary>
    /// Pre-compute finish times for visual sorting at end of race.
    /// Falls back to analytic model (fast path, no frame-by-frame simulation).
    /// </summary>
    public List<float> BuildOpponentFinishTimes(IReadOnlyList<OpponentProfileData> profiles, int playerLane)
    {
        var finishTimes = new List<float>();
        if (profiles == null) return finishTimes;

        for (int i = 0; i < profiles.Count; i++)
        {
            var profile = profiles[i];
            if (profile == null) { finishTimes.Add(_runDurationSec + 0.5f); continue; }

            // Use per-opponent accumulated simulation data if available
            if (_opponents != null && i < _opponents.Length && _opponents[i].finished)
            {
                finishTimes.Add(_opponents[i].finishTime);
                continue;
            }

            // Analytic fallback (used when InitialiseOpponents was not called)
            int   lane        = RaceResultRulesServiceV2.DrawLane(_state, _discipline, i + 1);
            if (lane == playerLane)
                lane = Mathf.Clamp(lane == 8 ? lane - 1 : lane + 1, 1, 9);

            float laneBias        = RaceResultRulesServiceV2.ComputeLaneBias(_discipline, lane);
            var   aiTuning        = _discipline?.aiTuning ?? new DisciplineAiTuning();
            float reactionDelta   = Mathf.Lerp(0.18f, -0.10f, profile.reactionSkill);
            float accelDelta      = Mathf.Lerp(0.15f, -0.08f, profile.accelerationSkill);
            
            // Adjust analytic finish times based on player's MSTN gene level to scale race competitiveness
            accelDelta -= (_state.mstnLevel - 1) * 0.04f;

            float speedDelta      = Mathf.Lerp(0.13f, -0.06f, profile.maxSpeedSkill);
            float enduranceDelta  = Mathf.Lerp(0.17f, -0.09f, profile.enduranceSkill);
            float pressureDelta   = _state.activeRound == "final"
                ? Mathf.Lerp(0.09f, -0.05f, profile.pressureSkill + aiTuning.pressureAmplifier) : 0f;

            // Deterministic variance — same seed = same race result every replay
            float varianceSeed = Mathf.Sin((_state.season + 1) * 17.3f + (_state.seasonWeek + i) * 3.7f);
            float varianceDelta = varianceSeed * aiTuning.variance * 0.5f;

            float windDelta    = Mathf.Clamp(_windMS * -0.022f, -0.10f, 0.08f);

            float finishTime = _runDurationSec
                + reactionDelta + accelDelta + speedDelta + enduranceDelta
                + pressureDelta + laneBias + varianceDelta + windDelta + _weatherPenalty;

            finishTimes.Add(Mathf.Max(_runDurationSec * 0.80f, finishTime));
        }
        return finishTimes;
    }

    // ── Private: propulsive force model ───────────────────────────────────────
    /// <summary>
    /// How much speed the athlete loses between the plateau and the finish line,
    /// as a fraction, before pacing and fatigue tuning are applied.
    ///
    /// This is the shape of each event. A 60 m is still accelerating at the line
    /// and loses nothing. A 100 m gives up two or three per cent after 70 m. The
    /// 400 m is the event that falls apart — the last hundred is run several
    /// tenths slower than the second, which is why it looks the way it does — and
    /// past that the losses shrink again as the pace drops to something aerobic.
    ///
    /// The ladder this replaces gave one number to everything from 100 m to
    /// 200 m and another to everything from 200 m to 800 m, so a 200 m decayed
    /// like a 100 m: three per cent, where the real event loses ten.
    /// </summary>
    private static float BaseEnduranceDecay(float distance)
    {
        float[] marks   = {  60f,   100f,   200f,  400f,   800f,  1500f, 5000f };
        float[] decays  = { 0.00f, 0.035f, 0.118f, 0.21f, 0.118f, 0.07f, 0.05f };

        if (distance <= marks[0]) return decays[0];
        for (int i = 1; i < marks.Length; i++)
        {
            if (distance <= marks[i])
            {
                float t = Mathf.InverseLerp(marks[i - 1], marks[i], distance);
                return Mathf.Lerp(decays[i - 1], decays[i], t);
            }
        }
        return decays[decays.Length - 1];
    }

    /// <summary>
    /// Characteristic acceleration length L = vmax² / (2A): the distance scale
    /// over which an athlete closes on their top speed. The MSTN gene raises the
    /// propulsive acceleration A — more force into the ground — which shortens L
    /// and sharpens the start, which is what that gene is for.
    /// </summary>
    private static float AccelLength(float peakSpeed, int mstnLevel)
    {
        const float MeanPropulsiveAccel = 4.3f;   // m/s², elite sprinter
        float a = MeanPropulsiveAccel * (1f + Mathf.Max(0, mstnLevel - 1) * 0.06f);
        return Mathf.Max(1f, peakSpeed * peakSpeed / (2f * a));
    }

    /// <summary>
    /// Computes where maximal velocity plateau ends and speed endurance begins.
    /// Sprint events peak and decelerate in the closing meters; endurance events
    /// pace smoothly until the final kick or the late race phase.
    /// </summary>
    public static float ComputeMaxVelPhaseEnd(float distance)
    {
        if (distance <= 60f) return distance;
        if (distance <= 100f) return 65f;
        if (distance <= 200f) return 120f;
        if (distance <= 300f) return 180f;
        if (distance <= 400f) return 220f;
        if (distance <= 800f) return 520f;
        if (distance <= 1500f) return 1100f;
        if (distance <= 3000f) return 2300f;
        return distance * 0.80f;
    }

    /// <summary>
    /// How much faster the velocity profile's plateau is than the race's average
    /// speed, by race distance.
    ///
    /// This is a property of the profile in <see cref="ComputePropulsiveForce"/>,
    /// not of the athlete: it is the number that makes integrating that profile
    /// over the distance come out at the athlete's rated time. For the sprints it
    /// coincides with the real peak-to-mean ratio — a 60 m is nearly all
    /// acceleration so its mean sits far below its top speed, a 100 m less so —
    /// while for the longer events the plateau is the sustained racing speed
    /// rather than a finishing kick, so the ratio is smaller than an athlete's
    /// true peak over the same race.
    ///
    /// The single ladder this replaces gave 1.18 to everything from 60 m to
    /// 400 m, which is a 15 % error at one end of that range and 6 % at the other.
    /// </summary>
    private static float PlateauToMeanRatio(float distance)
    {
        // metres → plateau / mean, measured by running this model at each distance
        // and checking the finish against the time the event is contested in.
        float[] marks  = {   60f,  100f,  200f,  400f,  800f, 1500f, 5000f };
        float[] ratios = { 1.38f, 1.24f, 1.105f, 1.08f, 1.03f, 1.00f, 1.00f };

        if (distance <= marks[0]) return ratios[0];
        for (int i = 1; i < marks.Length; i++)
        {
            if (distance <= marks[i])
            {
                float t = Mathf.InverseLerp(marks[i - 1], marks[i], distance);
                return Mathf.Lerp(ratios[i - 1], ratios[i], t);
            }
        }
        return ratios[ratios.Length - 1];
    }

    private float ComputePropulsiveForce(float dist, float tapMult, float strategy)
    {
        var phaseTuning = _discipline?.phaseTuning ?? new DisciplinePhaseTuning();

        // Three-phase force profile (based on A.V. Hill muscle mechanics):
        // fatigueIntensity drives how aggressive the speed endurance decay is
        float fatigueI = phaseTuning.fatigueIntensity;

        float peakSpeed = _peakSpeedMS;
        if (RunCyra.Athlete.AthleteProceduralAnimation.IsHyperdriveActive)
        {
            peakSpeed *= 1.25f;
        }

        // Velocity profile: an acceleration envelope that rises to the plateau,
        // multiplied by the endurance the athlete has left.
        //
        // Sprint acceleration has a closed form. With a roughly constant
        // propulsive force and resistance that grows with the square of speed,
        // v·dv/dx = A(1 - v²/vmax²), whose solution is
        //
        //     v(x) = vmax · sqrt(1 - e^(-x/L)),      L = vmax² / (2A)
        //
        // A ≈ 4.3 m/s² is the mean propulsive acceleration measured for elite
        // sprinters, which puts L near 17 m for a 12 m/s athlete: 53 % of top
        // speed at 5 m, 67 % at 10, 84 % at 20, 92 % at 30 and 99 % by 60 — which
        // is where sprinters actually reach maximum velocity.
        //
        // What this replaces was peak · (x/25)^0.4, a curve with no derivation
        // behind it that hit full speed at 25 m. The athlete finished
        // accelerating a quarter of the way into a 100 m and then ran flat, and
        // because the gait reads instantaneous speed, the legs did the same.
        // The envelope also scales itself: a distance runner's lower vmax gives a
        // shorter L, so they reach race pace in the first thirty metres, which is
        // what they do.
        float accelEnvelope = Mathf.Sqrt(1f - Mathf.Exp(-dist / AccelLength(peakSpeed, _state.mstnLevel)));

        float endurance = 1f;
        if (dist >= _maxVelPhaseEnd)
        {
            // Speed endurance: deceleration curve, scaled by fatigueIntensity.
            float t = (dist - _maxVelPhaseEnd) / Mathf.Max(1f, _runDistance - _maxVelPhaseEnd);
            float decayRate = BaseEnduranceDecay(_runDistance) * (0.5f + fatigueI);
            // Strategy: pacing buys back some of the decay — at most about half of
            // it. It cannot turn the end of a race into a fresh acceleration.
            // Balanced pacing used to add +5 % at the finish, which cancelled the
            // decay outright and sent the athlete across the line at their fastest
            // of the day, legs animating to match. Every race ends slower than its
            // plateau: a 100 m loses 2-3 % from 60 m to the tape, a 400 m far
            // more, and an 800 m kick is faster than the middle laps but never
            // faster than the first 200.
            float strategyBoost = Mathf.Lerp(-0.03f, 0.05f, strategy);
            float enduranceEnd  = Mathf.Min(1f - decayRate + strategyBoost,
                                            1f - decayRate * 0.4f);
            endurance = Mathf.Lerp(1f, enduranceEnd, t);
        }

        // The block push is a shove against a fixed surface, so the running model
        // cannot produce it — and the envelope is zero at zero metres, which made
        // a standing athlete a fixed point of the whole simulation.
        float targetV = Mathf.Max(peakSpeed * BlockExitSpeedFraction,
                                  peakSpeed * accelEnvelope * endurance);

        // PD controller: force drives velocity toward target.
        //
        // The gain is the athlete's responsiveness: kp = mass / time constant, so
        // 75 kg over the 0.18 s a sprinter needs to change speed — about one
        // ground contact — is 420 N per m/s of error. At the old 85 N per m/s the
        // time constant was 0.9 s, and the athlete could not follow their own
        // velocity profile: they reached 10 m in 3.4 s where the profile asks for
        // 1.8, and a rated 10.20 s hundred came in at 12.10. The profile above is
        // the physiology; the controller's job is to track it, not to lag it.
        //
        // The clamp is the horizontal force a sprinter can actually put into the
        // ground: about 900 N net at the block push, which is 12 m/s² for a 75 kg
        // athlete. It binds only for the first few frames out of the blocks.
        float velocityError = (targetV * tapMult) - _velocity;
        float kp = 420f;  // proportional gain  (N per m/s error)
        float kd = 12f;   // derivative damping (prevents overshoot)
        float force = Mathf.Clamp(kp * velocityError - kd * _velocity * 0.1f,
                                   -200f, 900f);
        return force;
    }

    // ── Private: step all AI opponents ────────────────────────────────────────
    private void _StepOpponents(float elapsed, float dt)
    {
        float fatigueI = _discipline?.phaseTuning.fatigueIntensity ?? 1f;

        for (int i = 0; i < _opponents.Length; i++)
        {
            ref var opp = ref _opponents[i];
            if (opp.finished) continue;

            // Reaction time
            if (elapsed < opp.reactionTime) continue;

            float oppDist = opp.distance;
            float peakV   = opp.peakSpeed;

            // ── Behavior-aware pacing multiplier ──────────────────────────────
            // Converts the behavior type (e.g. "fast-starter", "strong-finisher")
            // into a per-progress pace bias, so opponents genuinely race differently.
            float progress  = Mathf.Clamp01(oppDist / _runDistance);
            float paceMult  = RaceAIBehaviorService.GetPaceMultiplierForBehavior(
                                  opp.behaviorType, progress);

            // ── Target velocity (the same model the player runs) ──────────────
            float oppEnvelope = Mathf.Sqrt(1f - Mathf.Exp(-oppDist / AccelLength(peakV, _state.mstnLevel)));
            float oppEndurance = 1f;
            if (oppDist >= _maxVelPhaseEnd)
            {
                float t = (oppDist - _maxVelPhaseEnd)
                        / Mathf.Max(1f, _runDistance - _maxVelPhaseEnd);
                float decayRate = BaseEnduranceDecay(_runDistance) * (0.5f + fatigueI);
                oppEndurance = Mathf.Lerp(1f, 1f - decayRate, t);
            }
            float targetV = Mathf.Max(peakV * BlockExitSpeedFraction,
                                      peakV * oppEnvelope * oppEndurance);

            // Apply behavior bias
            targetV *= paceMult;

            // ── Lactate / fatigue ─────────────────────────────────────────────
            float lacProd = Mathf.Max(0f, (opp.velocity - peakV * 0.72f) / peakV);
            opp.lactate   = Mathf.Clamp01(opp.lactate + lacProd * dt * 0.16f);
            float fatigue = Mathf.Lerp(1f, Mathf.Lerp(0.89f, 0.84f, fatigueI), opp.lactate);

            // ── Weather sensitivity ───────────────────────────────────────────
            // Opponents with high weatherSensitivity run slower in adverse conditions.
            float weatherPenalty = _weatherPenalty * opp.weatherSens;
            float weatherSpeedPenalty = (weatherPenalty / Mathf.Max(0.01f, _runDurationSec))
                                       * _peakSpeedMS * 0.35f;  // convert time delta to m/s reduction

            // ── Aerodynamics & Drafting ──────────────────────────────────────
            float oppDraftingReduction = 1.0f;
            float playerDistAhead = _distance - oppDist;
            if (playerDistAhead > 0.2f && playerDistAhead < 2.8f)
            {
                oppDraftingReduction = 0.70f;
            }
            else if (_opponents != null)
            {
                for (int j = 0; j < _opponents.Length; j++)
                {
                    if (j == i) continue;
                    float distAhead = _opponents[j].distance - oppDist;
                    if (distAhead > 0.2f && distAhead < 2.8f)
                    {
                        oppDraftingReduction = 0.70f;
                        break;
                    }
                }
            }

            float oppDragArea = Mathf.Lerp(0.26f, 0.18f, Mathf.Clamp01(opp.velocity / (opp.peakSpeed * 0.5f)));
            float effectiveOppDragArea = oppDragArea * oppDraftingReduction;

            float effV  = opp.velocity - _windMS;
            float drag  = 0.5f * AirDensity * DragCoeff * effectiveOppDragArea * effV * Mathf.Abs(effV);

            // ── Net force & integrate ─────────────────────────────────────────
            // Same responsiveness as the player: mass over one ground contact.
            float effTarget = targetV * fatigue - weatherSpeedPenalty;
            float force   = Mathf.Clamp(420f * (effTarget - opp.velocity), -200f, 900f);
            float accel   = (force - drag) / AthleteBodyMass;

            opp.velocity  = Mathf.Max(0f, opp.velocity + accel * dt);
            opp.velocity  = Mathf.Min(opp.velocity, peakV * 1.06f);
            opp.distance += opp.velocity * dt;

            if (opp.distance >= _runDistance)
            {
                opp.distance   = _runDistance;
                opp.finished   = true;
                opp.finishTime = elapsed;
            }
        }
    }

    public void ApplyHurdleStumble(float penaltyFactor)
    {
        _velocity *= penaltyFactor;
    }

    public void ApplyOpponentHurdleStumble(int index, float penaltyFactor)
    {
        if (_opponents != null && index >= 0 && index < _opponents.Length)
        {
            _opponents[index].velocity *= penaltyFactor;
        }
    }
}

