using System;
using UnityEngine;

/// <summary>
/// Partial class for StadiumRaceController handling:
/// - Single-tap vs Dual-tap (Left/Right alternating footfalls)
/// - Interactive launch angle & power gauge for throwing events and vertical jumps
/// - Touch-screen and keyboard input dispatch
/// </summary>
public partial class StadiumRaceController
{
    [Header("Input Options")]
    [Tooltip("Enable alternating left/right cadence tap mode instead of single tap.")]
    public bool useAlternatingInput = false;

    // ── Field Event Aim Gauge State ──────────────────────────────────────────
    private bool _aimGaugeActive = false;
    private float _aimGaugeTimer = 0f;
    private float _aimGaugeMinAngle = 20f;
    private float _aimGaugeMaxAngle = 55f;
    private float _aimGaugeOptimalAngle = 35f;
    private float _aimGaugeSpeed = 3.8f;
    private float _lockedAimAngle = 35f;
    private float _lockedAimPower = 0.85f;
    private bool _hasLockedAngle = false;

    public bool IsAimGaugeActive => _aimGaugeActive;
    public float CurrentAimAngle => _lockedAimAngle;
    public float CurrentAimPower => _lockedAimPower;
    public float AimGaugeNormalized => Mathf.InverseLerp(_aimGaugeMinAngle, _aimGaugeMaxAngle, _lockedAimAngle);

    /// <summary>
    /// Starts the interactive launch angle gauge for throws (Javelin, Shot Put) or jumps (LJ, HJ).
    /// </summary>
    public void StartAimGauge(float minAngle, float maxAngle, float optimalAngle, float speed = 3.8f)
    {
        _aimGaugeActive = true;
        _aimGaugeMinAngle = minAngle;
        _aimGaugeMaxAngle = maxAngle;
        _aimGaugeOptimalAngle = optimalAngle;
        _aimGaugeSpeed = speed;
        _aimGaugeTimer = 0f;
        _hasLockedAngle = false;
        _lockedAimAngle = (minAngle + maxAngle) * 0.5f;
        _lockedAimPower = 0.85f;
    }

    /// <summary>
    /// Updates the swinging aim needle every frame.
    /// </summary>
    private void UpdateAimGauge(float dt)
    {
        if (!_aimGaugeActive || _hasLockedAngle) return;

        _aimGaugeTimer += dt * _aimGaugeSpeed;
        float pingPong = 0.5f + 0.5f * Mathf.Sin(_aimGaugeTimer);
        _lockedAimAngle = Mathf.Lerp(_aimGaugeMinAngle, _aimGaugeMaxAngle, pingPong);

        // Power oscillates in anti-phase slightly to create a dual-skill sweet spot
        _lockedAimPower = 0.75f + 0.25f * Mathf.Sin(_aimGaugeTimer * 1.35f);

        // Update HUD gauge readout if HUD presenter exists
        UpdateAimGaugeHud(_lockedAimAngle, _aimGaugeOptimalAngle);
    }

    /// <summary>
    /// Locks the current launch angle upon player tap.
    /// </summary>
    public float LockAimGauge()
    {
        _hasLockedAngle = true;
        _aimGaugeActive = false;

        float delta = Mathf.Abs(_lockedAimAngle - _aimGaugeOptimalAngle);
        string feedback;
        if (delta <= 1.5f)
        {
            feedback = $"PERFECT ANGLE! {_lockedAimAngle:0.0}°";
            _tapCombo++;
            _bestTapCombo = Mathf.Max(_bestTapCombo, _tapCombo);
            TriggerHaptic("medium");
            _audioSvc?.Play(AudioEventService.AudioEventType.ButtonTap);
        }
        else if (delta <= 4.0f)
        {
            feedback = $"GOOD RELEASE: {_lockedAimAngle:0.0}°";
            TriggerHaptic("light");
        }
        else if (_lockedAimAngle < _aimGaugeOptimalAngle)
        {
            feedback = $"TOO FLAT: {_lockedAimAngle:0.0}°";
            TriggerHaptic("heavy");
        }
        else
        {
            feedback = $"TOO STEEP: {_lockedAimAngle:0.0}°";
            TriggerHaptic("heavy");
        }

        SetStatus(feedback);
        _raceInput.SetAimResult(_lockedAimAngle, _lockedAimPower);
        return _lockedAimAngle;
    }

    /// <summary>
    /// Evaluates touch and keyboard inputs for alternating cadence vs standard single-button taps.
    /// </summary>
    private void HandleAlternatingOrSingleInput()
    {
        if (_startInputConsumed)
        {
            _startInputConsumed = false;
            return;
        }

        // If aiming gauge is active, tap locks the release angle immediately
        if (_aimGaugeActive && !_hasLockedAngle)
        {
            if (WasRaceInputPressed())
            {
                LockAimGauge();
                return;
            }
        }

        var inputModel = GetActiveInputModel();

        if (useAlternatingInput)
        {
            // Keyboard A/D or Left/Right arrows
            if (Input.GetKeyDown(KeyCode.A) || Input.GetKeyDown(KeyCode.LeftArrow))
            {
                _raceInput.RegisterAlternatingStrideInput(_elapsed, inputModel, isLeftFoot: true);
                SyncInputState();
                return;
            }
            if (Input.GetKeyDown(KeyCode.D) || Input.GetKeyDown(KeyCode.RightArrow))
            {
                _raceInput.RegisterAlternatingStrideInput(_elapsed, inputModel, isLeftFoot: false);
                SyncInputState();
                return;
            }

            // Touch screen: left half vs right half
            for (int i = 0; i < Input.touchCount; i++)
            {
                var touch = Input.GetTouch(i);
                if (touch.phase == TouchPhase.Began)
                {
                    bool isLeft = touch.position.x < Screen.width * 0.5f;
                    _raceInput.RegisterAlternatingStrideInput(_elapsed, inputModel, isLeft);
                    SyncInputState();
                    return;
                }
            }

            // Fallback for single mouse click / space: alternates automatically
            if (Input.GetKeyDown(KeyCode.Space) || Input.GetMouseButtonDown(0))
            {
                bool toggle = _raceInput.LastFootTapped != 1;
                _raceInput.RegisterAlternatingStrideInput(_elapsed, inputModel, toggle);
                SyncInputState();
            }
        }
        else
        {
            // Standard single tap
            if (WasRaceInputPressed())
            {
                RegisterStrideInput();
            }
        }
    }

    private void SyncInputState()
    {
        _tapQuality = _raceInput.TapQuality;
        _boostTimer = _raceInput.BoostTimer;
        _tapCombo = _raceInput.TapCombo;
        _bestTapCombo = _raceInput.BestTapCombo;

        if (_raceInput.PendingHaptic != RaceInputModel.HapticType.None)
        {
            string hapticStyle = _raceInput.PendingHaptic switch
            {
                RaceInputModel.HapticType.Light => "light",
                RaceInputModel.HapticType.Medium => "medium",
                RaceInputModel.HapticType.Heavy => "heavy",
                RaceInputModel.HapticType.Error => "error",
                _ => "light"
            };
            TriggerHaptic(hapticStyle);
        }

        if (_raceInput.PerfectHitSignal)
        {
            _audioSvc?.Play(AudioEventService.AudioEventType.ButtonTap);
        }
        else if (_raceInput.ComboBreakSignal)
        {
            TriggerHaptic("error");
        }

        SetStatus(_tapCombo > 0 ? (_tapQuality >= 0.82f ? "Perfect stride" : "Good rhythm") : "Find rhythm");
        UpdateRhythmHud();
    }
}
