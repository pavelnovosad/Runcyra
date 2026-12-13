using System;
using UnityEngine;
using RunCyra;
using RunCyra.Stadium;
using RunCyra.Discipline;
using RunCyra.Career;

/// <summary>
/// Partial class for StadiumRaceController handling technical field events:
/// - Vertical Jumps: High Jump (Fosbury Flop), Pole Vault
/// - Throws: Javelin Throw, Shot Put
/// - Horizontal Jumps: Long Jump, Triple Jump
/// Manages official 3-attempt bar progression, 6-attempt throw rounds, and World Athletics scorecards.
/// </summary>
public partial class StadiumRaceController
{
    [Header("Field Events Live State")]
    private int _currentFieldAttemptNumber = 1;
    private float _currentVerticalBarHeight = 2.15f;
    private int _failedAttemptsAtBarHeight = 0;
    private float _bestFieldSessionMark = 0f;
    private bool _isVerticalJumpEvent = false;
    private bool _isThrowEvent = false;
    private CrossbarDislodgeController _activeCrossbarController;

    public int CurrentFieldAttemptNumber => _currentFieldAttemptNumber;
    public float CurrentVerticalBarHeight => _currentVerticalBarHeight;
    public float BestFieldSessionMark => _bestFieldSessionMark;
    public bool IsVerticalJumpEvent => _isVerticalJumpEvent;
    public bool IsThrowEvent => _isThrowEvent;

    public static bool IsFieldDiscipline(string disciplineName)
    {
        if (string.IsNullOrEmpty(disciplineName)) return false;
        var norm = disciplineName.ToLowerInvariant();
        return norm.Contains("jump") || norm.Contains("vault") || norm.Contains("throw") ||
               norm.Contains("shot") || norm == "lj" || norm == "tj" || norm == "hj" ||
               norm == "pv" || norm == "jt" || norm == "sp" || norm == "dt" || norm == "ht" ||
               norm.Contains("discus") || norm.Contains("hammer");
    }

    public static bool IsVerticalJumpDiscipline(string disciplineName)
    {
        if (string.IsNullOrEmpty(disciplineName)) return false;
        var norm = disciplineName.ToLowerInvariant();
        return norm.Contains("high") || norm.Contains("vault") || norm == "hj" || norm == "pv";
    }

    public static bool IsThrowDiscipline(string disciplineName)
    {
        if (string.IsNullOrEmpty(disciplineName)) return false;
        var norm = disciplineName.ToLowerInvariant();
        return norm.Contains("javelin") || norm.Contains("shot") || norm.Contains("throw") ||
               norm.Contains("put") || norm == "jt" || norm == "sp" || norm == "dt" || norm == "ht" ||
               norm.Contains("discus") || norm.Contains("hammer");
    }

    public static OlympicDisciplineType ResolveOlympicDisciplineType(string disciplineName)
    {
        if (string.IsNullOrEmpty(disciplineName)) return OlympicDisciplineType.Sprint100m;
        var norm = disciplineName.ToLowerInvariant();
        if (norm.Contains("200")) return OlympicDisciplineType.Sprint200m;
        if (norm.Contains("hurdle") || norm.Contains("110")) return OlympicDisciplineType.Hurdles110m;
        if (norm.Contains("long") || norm == "lj") return OlympicDisciplineType.LongJump;
        if (norm.Contains("high") || norm == "hj") return OlympicDisciplineType.HighJump;
        if (norm.Contains("pole") || norm.Contains("vault") || norm == "pv") return OlympicDisciplineType.PoleVault;
        if (norm.Contains("javelin") || norm == "jt") return OlympicDisciplineType.JavelinThrow;
        if (norm.Contains("discus") || norm == "dt") return OlympicDisciplineType.DiscusThrow;
        if (norm.Contains("hammer") || norm == "ht") return OlympicDisciplineType.HammerThrow;
        if (norm.Contains("shot") || norm == "sp") return OlympicDisciplineType.ShotPut;
        return OlympicDisciplineType.Sprint100m;
    }

    /// <summary>
    /// Initializes scoreboard, attempt counters and bar heights for a field competition session.
    /// </summary>
    public void InitializeFieldEventSession(string eventName)
    {
        _currentFieldAttemptNumber = 1;
        _failedAttemptsAtBarHeight = 0;
        _bestFieldSessionMark = 0f;
        _isVerticalJumpEvent = IsVerticalJumpDiscipline(eventName);
        _isThrowEvent = IsThrowDiscipline(eventName);

        bool isFemale = string.Equals(_state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase);

        // Set realistic starting competition heights
        var norm = (eventName ?? string.Empty).ToLowerInvariant();
        if (norm.Contains("high") || norm == "hj")
        {
            _currentVerticalBarHeight = isFemale ? 1.84f : 2.15f;
        }
        else if (norm.Contains("vault") || norm == "pv")
        {
            _currentVerticalBarHeight = isFemale ? 4.30f : 5.50f;
        }

        // Initialize display board
        FieldEventScoreboardService.BeginEvent(eventName, isFemale, BuildFieldAthleteNames(_state), _state?.athleteName);

        SetStatus($"{eventName} Session Started: Attempt 1/6");
    }

    /// <summary>
    /// Evaluates a completed High Jump attempt (Fosbury Flop).
    /// </summary>
    public void ResolveHighJumpAttempt(float approachSpeed, float timingDelta)
    {
        float archTiming = Mathf.Clamp(timingDelta * 0.8f, -0.15f, 0.15f);
        float kickTiming = Mathf.Clamp(timingDelta * 0.9f, -0.15f, 0.15f);

        var result = HighJumpDisciplineService.CalculateJumpAttempt(
            _currentVerticalBarHeight,
            _failedAttemptsAtBarHeight + 1,
            approachSpeed,
            timingDelta,
            archTiming,
            kickTiming);

        bool isClear = result.isCleared;
        float markAchieved = isClear ? _currentVerticalBarHeight : 0f;
        if (isClear)
        {
            _bestFieldSessionMark = Mathf.Max(_bestFieldSessionMark, _currentVerticalBarHeight);
        }
        bool isPB = isClear && (_eventPersonalBest <= 0f || _bestFieldSessionMark > _eventPersonalBest);
        bool isWR = isClear && _bestFieldSessionMark >= HighJumpDisciplineService.MenWRHeightMeters;

        if (isClear)
        {
            _failedAttemptsAtBarHeight = 0;
            _audioSvc?.PlayFieldBarClearance();
            TriggerHaptic(isPB || isWR ? "success" : "medium");
            if (_activeCrossbarController != null)
            {
                var vfx = RunCyra.VFX.RaceVFXController.Instance;
                vfx?.OnFieldBarClearance(_activeCrossbarController.transform.position, isPB);
            }
            _currentVerticalBarHeight += HighJumpDisciplineService.StandardHeightIncrementMeters;
            if (_activeCrossbarController != null)
            {
                _activeCrossbarController.transform.localPosition = new Vector3(0f, _currentVerticalBarHeight, 0f);
                _activeCrossbarController.CaptureRest();
            }
        }
        else
        {
            _failedAttemptsAtBarHeight++;
            _activeCrossbarController?.Dislodge(UnityEngine.Random.value > 0.5f ? 1f : -1f);
            _audioSvc?.PlayFieldBarDislodge();
            TriggerHaptic("heavy");
        }

        bool isEliminated = _failedAttemptsAtBarHeight >= HighJumpDisciplineService.MaxAttemptsPerHeight;

        OnFieldAttemptCompleted(
            _currentFieldAttemptNumber,
            markAchieved,
            _windMetersPerSecond,
            isFoul: !isClear,
            isPB: isPB,
            isWR: isWR,
            overhangMm: result.clearanceMarginCm * 10f);

        string feedback = isClear
            ? $"CLEARED {_currentVerticalBarHeight - 0.04f:0.00}m! Next: {_currentVerticalBarHeight:0.00}m"
            : (isEliminated ? $"KNOCK DOWN (XXX) - Competition Ended" : $"KNOCK DOWN ({result.attemptSummary}) - Retry {_failedAttemptsAtBarHeight + 1}/3");

        SetStatus(feedback);
        _currentFieldAttemptNumber++;
    }

    /// <summary>
    /// Evaluates a completed Pole Vault attempt.
    /// </summary>
    public void ResolvePoleVaultAttempt(float approachSpeed, float timingDelta)
    {
        var result = PoleVaultDisciplineService.CalculateVault(
            _currentVerticalBarHeight,
            _failedAttemptsAtBarHeight + 1,
            approachSpeed,
            timingDelta,
            timingDelta * 0.9f,
            timingDelta * 0.85f);

        bool isClear = result.isCleared;
        float markAchieved = isClear ? _currentVerticalBarHeight : 0f;
        if (isClear)
        {
            _bestFieldSessionMark = Mathf.Max(_bestFieldSessionMark, _currentVerticalBarHeight);
        }
        bool isPB = isClear && (_eventPersonalBest <= 0f || _bestFieldSessionMark > _eventPersonalBest);
        bool isWR = isClear && _bestFieldSessionMark >= PoleVaultDisciplineService.MenWRHeightMeters;

        if (isClear)
        {
            _failedAttemptsAtBarHeight = 0;
            _audioSvc?.PlayFieldBarClearance();
            TriggerHaptic(isPB || isWR ? "success" : "medium");
            if (_activeCrossbarController != null)
            {
                var vfx = RunCyra.VFX.RaceVFXController.Instance;
                vfx?.OnFieldBarClearance(_activeCrossbarController.transform.position, isPB);
            }
            _currentVerticalBarHeight += 0.10f; // 10cm increment for pole vault
            if (_activeCrossbarController != null)
            {
                _activeCrossbarController.transform.localPosition = new Vector3(0f, _currentVerticalBarHeight, 0f);
                _activeCrossbarController.CaptureRest();
            }
        }
        else
        {
            _failedAttemptsAtBarHeight++;
            _activeCrossbarController?.Dislodge(UnityEngine.Random.value > 0.5f ? 1f : -1f);
            _audioSvc?.PlayFieldBarDislodge();
            TriggerHaptic("heavy");
        }

        bool isEliminated = _failedAttemptsAtBarHeight >= 3;

        OnFieldAttemptCompleted(
            _currentFieldAttemptNumber,
            markAchieved,
            _windMetersPerSecond,
            isFoul: !isClear,
            isPB: isPB,
            isWR: isWR,
            overhangMm: result.clearanceMarginCm * 10f);

        string feedback = isClear
            ? $"CLEARED {_currentVerticalBarHeight - 0.10f:0.00}m! Next: {_currentVerticalBarHeight:0.00}m"
            : (isEliminated ? $"BAR FAILED (XXX) - Out" : $"BAR FAILED ({result.attemptSummary}) - {_failedAttemptsAtBarHeight + 1}/3");

        SetStatus(feedback);
        _currentFieldAttemptNumber++;
    }

    /// <summary>
    /// Evaluates a completed Javelin Throw attempt.
    /// </summary>
    public void ResolveJavelinThrowAttempt(float runUpSpeed, float launchAngle, float plantTiming)
    {
        float angleOfAttack = (launchAngle - 35f) * 0.5f + 2.0f;
        float armSpeed = 16.5f * (0.8f + 0.4f * _tapQuality);

        var result = JavelinThrowDisciplineService.CalculateThrow(
            runUpSpeed,
            plantTiming,
            armSpeed,
            launchAngle,
            angleOfAttack,
            headwindMps: _windMetersPerSecond,
            crossedFoulLine: false);

        bool isFoul = result.isFoul;
        float dist = result.distanceMeters;
        if (!isFoul)
        {
            _bestFieldSessionMark = Mathf.Max(_bestFieldSessionMark, dist);
        }

        bool isPB = !isFoul && (_eventPersonalBest <= 0f || dist > _eventPersonalBest);
        bool isWR = !isFoul && dist >= JavelinThrowDisciplineService.MenWRDistanceMeters;

        OnFieldAttemptCompleted(
            _currentFieldAttemptNumber,
            dist,
            _windMetersPerSecond,
            isFoul: isFoul,
            isPB: isPB,
            isWR: isWR);

        LaunchThrowImplement(ThrowTrajectoryAnimator.Implement.Javelin, dist, launchAngle, isFoul, isPB);

        string feedback = isFoul ? "FOUL (FLAT LANDING OR ARC VIOLATION)" : $"OFFICIAL THROW: {dist:0.00}m ({launchAngle:0.0}°)";
        SetStatus(feedback);
        _currentFieldAttemptNumber++;
    }

    /// <summary>
    /// Evaluates a completed Shot Put attempt.
    /// </summary>
    public void ResolveShotPutAttempt(float launchAngle, float powerPercent)
    {
        var result = ShotPutDisciplineService.CalculateShotPut(
            ShotPutDisciplineService.ShotPutTechniqueStyle.RotationalSpin,
            entryKineticEnergyPct: powerPercent * 100f,
            releaseAngleDeg: launchAngle,
            sectorOffsetDeg: UnityEngine.Random.Range(-8f, 8f),
            touchedToeBoardTop: false);

        bool isFoul = !result.isToeBoardLegal || !result.isSectorLegal;
        float dist = result.finalDistanceMeters;
        if (!isFoul)
        {
            _bestFieldSessionMark = Mathf.Max(_bestFieldSessionMark, dist);
        }

        bool isPB = !isFoul && (_eventPersonalBest <= 0f || dist > _eventPersonalBest);
        bool isWR = !isFoul && dist >= 23.56f; // Ryan Crouser WR

        OnFieldAttemptCompleted(
            _currentFieldAttemptNumber,
            dist,
            _windMetersPerSecond,
            isFoul: isFoul,
            isPB: isPB,
            isWR: isWR);

        LaunchThrowImplement(ThrowTrajectoryAnimator.Implement.Shot, dist, launchAngle, isFoul, isPB);

        string feedback = isFoul ? "FOUL (TOE BOARD OR SECTOR)" : $"MEASURED PUT: {dist:0.00}m ({launchAngle:0.0}°)";
        SetStatus(feedback);
        _currentFieldAttemptNumber++;
    }

    /// <summary>
    /// Evaluates a completed Discus Throw attempt using aerodynamic glide and spin mechanics.
    /// </summary>
    public void ResolveDiscusThrowAttempt(float launchAngle, float powerPercent)
    {
        float speed = Mathf.Lerp(19.0f, 27.5f, powerPercent);
        float aoa = launchAngle;
        var result = DiscusThrowDisciplineService.CalculateDiscusFlight(
            speed,
            releaseAngleDeg: launchAngle,
            angleOfAttackDeg: aoa,
            headwindMps: Mathf.Max(0f, -_windMetersPerSecond),
            sectorOffsetDeg: UnityEngine.Random.Range(-7f, 7f));

        bool isFoul = !result.isSectorLegal;
        float dist = result.finalDistanceMeters;
        if (!isFoul)
        {
            _bestFieldSessionMark = Mathf.Max(_bestFieldSessionMark, dist);
        }

        bool isPB = !isFoul && (_eventPersonalBest <= 0f || dist > _eventPersonalBest);
        bool isWR = !isFoul && dist >= 74.35f; // Mykolas Alekna WR

        OnFieldAttemptCompleted(
            _currentFieldAttemptNumber,
            dist,
            _windMetersPerSecond,
            isFoul: isFoul,
            isPB: isPB,
            isWR: isWR);

        LaunchThrowImplement(ThrowTrajectoryAnimator.Implement.Discus, dist, launchAngle, isFoul, isPB);

        string feedback = isFoul ? "FOUL (DISCUS SECTOR OUT)" : $"MEASURED DISCUS: {dist:0.00}m ({launchAngle:0.0}°)";
        SetStatus(feedback);
        _currentFieldAttemptNumber++;
    }

    /// <summary>
    /// Evaluates a completed Hammer Throw attempt using 4-turn rotational torque and centrifugal cable physics.
    /// </summary>
    public void ResolveHammerThrowAttempt(float launchAngle, float powerPercent)
    {
        float angularVelocity = Mathf.Lerp(20.0f, 29.5f, powerPercent);
        var result = HammerThrowDisciplineService.CalculateHammerThrow(
            angularVelocity,
            releaseAngleDeg: launchAngle,
            sectorDeviationAngleDeg: UnityEngine.Random.Range(-7f, 7f));

        RunCyra.Biomechanics.HammerThrowCentrifugalCableEngine.Instance?.SimulateHammerThrow(angularVelocity);

        bool isFoul = !result.isSectorLegal;
        float dist = result.finalDistanceMeters;
        if (!isFoul)
        {
            _bestFieldSessionMark = Mathf.Max(_bestFieldSessionMark, dist);
        }

        bool isPB = !isFoul && (_eventPersonalBest <= 0f || dist > _eventPersonalBest);
        bool isWR = !isFoul && dist >= 86.74f; // Yuriy Sedykh WR

        OnFieldAttemptCompleted(
            _currentFieldAttemptNumber,
            dist,
            _windMetersPerSecond,
            isFoul: isFoul,
            isPB: isPB,
            isWR: isWR);

        LaunchThrowImplement(ThrowTrajectoryAnimator.Implement.Hammer, dist, launchAngle, isFoul, isPB);

        string feedback = isFoul ? "FOUL (HAMMER SECTOR OUT / CAGE NET)" : $"MEASURED HAMMER: {dist:0.00}m ({launchAngle:0.0}°)";
        SetStatus(feedback);
        _currentFieldAttemptNumber++;
    }

    /// <summary>
    /// Master dispatch called at the conclusion of any field event attempt run-up.
    /// Handles Long Jump, Triple Jump, High Jump, Pole Vault, Javelin Throw, Shot Put, Discus Throw, and Hammer Throw.
    /// </summary>
    public void ResolveFieldAttemptAtEndOfRun(string eventName, float approachSpeed, float tapQuality)
    {
        HideAimGaugeHud();
        var norm = (eventName ?? string.Empty).ToLowerInvariant();

        if (norm.Contains("high") || norm == "hj")
        {
            float timingDelta = Mathf.Lerp(0.12f, -0.02f, tapQuality);
            ResolveHighJumpAttempt(approachSpeed, timingDelta);
        }
        else if (norm.Contains("vault") || norm == "pv")
        {
            float timingDelta = Mathf.Lerp(0.10f, -0.01f, tapQuality);
            ResolvePoleVaultAttempt(approachSpeed, timingDelta);
        }
        else if (norm.Contains("javelin") || norm == "jt")
        {
            float timingDelta = Mathf.Lerp(0.10f, -0.02f, tapQuality);
            float angle = _hasLockedAngle ? _lockedAimAngle : 35f;
            ResolveJavelinThrowAttempt(approachSpeed, angle, timingDelta);
        }
        else if (norm.Contains("shot") || norm.Contains("put") || norm == "sp")
        {
            float angle = _hasLockedAngle ? _lockedAimAngle : 38f;
            float power = _hasLockedAngle ? _lockedAimPower : tapQuality;
            ResolveShotPutAttempt(angle, power);
        }
        else if (norm.Contains("discus") || norm == "dt")
        {
            float angle = _hasLockedAngle ? _lockedAimAngle : 35f;
            float power = _hasLockedAngle ? _lockedAimPower : tapQuality;
            ResolveDiscusThrowAttempt(angle, power);
        }
        else if (norm.Contains("hammer") || norm == "ht")
        {
            float angle = _hasLockedAngle ? _lockedAimAngle : 44f;
            float power = _hasLockedAngle ? _lockedAimPower : tapQuality;
            ResolveHammerThrowAttempt(angle, power);
        }
        else if (norm.Contains("triple") || norm == "tj")
        {
            float boardMargin = _penalizedTakeoffAngle ? -2.5f : Mathf.Lerp(15.0f, 0.5f, tapQuality);
            var result = RunCyra.Discipline.TripleJumpDisciplineService.CalculateTripleJump(
                takeoffVelocityMps: approachSpeed,
                takeoffBoardMarginMm: boardMargin);

            bool isFoul = !result.isBoardTakeoffLegal;
            _audioSvc?.PlayFieldBoardHit();
            TriggerHaptic(isFoul ? "error" : "medium");

            float dist = result.totalDistanceMeters;
            if (!isFoul) _bestFieldSessionMark = Mathf.Max(_bestFieldSessionMark, dist);
            bool isPB = !isFoul && (_eventPersonalBest <= 0f || dist > _eventPersonalBest);
            bool isWR = !isFoul && dist >= 18.29f;

            OnFieldAttemptCompleted(
                _currentFieldAttemptNumber,
                dist,
                _windMetersPerSecond,
                isFoul: isFoul,
                isPB: isPB,
                isWR: isWR,
                overhangMm: boardMargin);

            RunCyra.Stadium.SandPitLaserGroomingPhysicsEngine.Instance?.ExecuteLaserGrooming(0.32f);
            SetStatus(result.officialJumpReport);
            _currentFieldAttemptNumber++;
        }
        else
        {
            // Default: Long Jump
            float marginMm = _penalizedTakeoffAngle ? 8.0f : Mathf.Lerp(-45.0f, -1.5f, tapQuality);
            bool isFoul = marginMm > 0.0f;
            _audioSvc?.PlayFieldBoardHit();
            TriggerHaptic(isFoul ? "error" : "medium");

            var input = new LongJumpDisciplineService.JumpAttemptInput
            {
                approachScore = tapQuality,
                boardScore = Mathf.Clamp01(1.0f - Mathf.Abs(marginMm) / 50.0f),
                postureScore = 0.85f,
                landingScore = 0.90f,
                foulBoard = isFoul
            };

            var session = new LongJumpDisciplineService.JumpSession
            {
                attemptNumber = _currentFieldAttemptNumber,
                windSpeed = _windMetersPerSecond,
                windLegal = _windMetersPerSecond <= 2.0f
            };

            var result = LongJumpDisciplineService.CalculateJump(
                _state ?? WorldGameStateStore.Load(),
                input,
                session);

            float dist = result.distance;
            if (!isFoul) _bestFieldSessionMark = Mathf.Max(_bestFieldSessionMark, dist);
            bool isPB = !isFoul && (_eventPersonalBest <= 0f || dist > _eventPersonalBest);
            bool isWR = !isFoul && dist >= 8.95f; // Mike Powell WR

            OnFieldAttemptCompleted(
                _currentFieldAttemptNumber,
                dist,
                _windMetersPerSecond,
                isFoul: isFoul,
                isPB: isPB,
                isWR: isWR,
                overhangMm: marginMm);

            RunCyra.Stadium.SandPitLaserGroomingPhysicsEngine.Instance?.ExecuteLaserGrooming(0.28f);
            SetStatus(result.phaseAdvice);
            _currentFieldAttemptNumber++;
        }
    }

    private void LaunchThrowImplement(ThrowTrajectoryAnimator.Implement implementType, float distanceMeters, float launchAngle, bool isFoul, bool isPB)
    {
        if (isFoul || distanceMeters <= 0f)
        {
            _audioSvc?.Play(AudioEventService.AudioEventType.FieldFoulBuzzer);
            TriggerHaptic("error");
            return;
        }

        Vector3 athletePos = runnerRoot != null ? runnerRoot.position : new Vector3(_runnerStartLocalPosition.x, 0f, _runnerStartLocalPosition.z + runDistance);
        var implementGo = new GameObject($"Implement_{implementType}");
        implementGo.transform.position = athletePos + Vector3.up * 1.8f;
        implementGo.transform.forward = Vector3.forward;

        var anim = implementGo.AddComponent<ThrowTrajectoryAnimator>();
        anim.implement = implementType;
        anim.releaseAngleDeg = Mathf.Clamp(launchAngle, 20f, 45f);
        anim.releaseHeight = 1.8f;
        anim.BuildMesh();

        var mr = implementGo.GetComponent<MeshRenderer>();
        if (mr != null && mr.sharedMaterial == null)
        {
            Color c = implementType switch
            {
                ThrowTrajectoryAnimator.Implement.Javelin => new Color(0.96f, 0.72f, 0.18f, 1f),
                ThrowTrajectoryAnimator.Implement.Discus => new Color(0.18f, 0.42f, 0.78f, 1f),
                ThrowTrajectoryAnimator.Implement.Hammer => new Color(0.22f, 0.24f, 0.28f, 1f),
                _ => new Color(0.35f, 0.38f, 0.42f, 1f)
            };
            mr.sharedMaterial = GetOrCreateColorMaterial(c);
        }

        if (implementType == ThrowTrajectoryAnimator.Implement.Javelin)
            _audioSvc?.PlayFieldJavelinRelease();
        else if (implementType == ThrowTrajectoryAnimator.Implement.Discus || implementType == ThrowTrajectoryAnimator.Implement.Hammer)
            _audioSvc?.PlayFieldJavelinRelease();
        else
            _audioSvc?.PlayFieldShotRelease();

        anim.Throw(distanceMeters, () =>
        {
            Vector3 impactPos = athletePos + Vector3.forward * distanceMeters;
            if (implementType == ThrowTrajectoryAnimator.Implement.Javelin)
                _audioSvc?.PlayFieldJavelinImpact();
            else if (implementType == ThrowTrajectoryAnimator.Implement.Discus)
                _audioSvc?.PlayFieldJavelinImpact();
            else
                _audioSvc?.PlayFieldShotImpact();

            var vfx = RunCyra.VFX.RaceVFXController.Instance;
            vfx?.OnFieldTurfImpact(impactPos, implementType == ThrowTrajectoryAnimator.Implement.Shot || implementType == ThrowTrajectoryAnimator.Implement.Hammer, isPB);
            RunCyra.Bridge.FlutterBridgeController.SendHaptic(isPB ? "success" : "medium");

            // Infield Electronic Distance Measurement (EDM) & Autonomous Return Rover
            string implementName = implementType switch
            {
                ThrowTrajectoryAnimator.Implement.Javelin => "OŠTĚP (JAVELIN)",
                ThrowTrajectoryAnimator.Implement.Discus => "DISK (DISCUS)",
                ThrowTrajectoryAnimator.Implement.Hammer => "KLADIVO (HAMMER THROW)",
                _ => "VRH KOULÍ (SHOT PUT)"
            };
            float circleRadius = implementType switch
            {
                ThrowTrajectoryAnimator.Implement.Javelin => 0f,
                ThrowTrajectoryAnimator.Implement.Discus => 1.25f,
                _ => 1.0675f
            };
            Vector2 circleCenter = Vector2.zero;
            Vector2 impactPrism = new Vector2(0f, distanceMeters + circleRadius);

            RunCyra.Stadium.ThrowingFieldEdmMeasurementEngine.Instance?.MeasureImpactDistance(
                implementName,
                circleCenter,
                impactPrism,
                circleRadius);

            RunCyra.Stadium.InfieldRoboticImplementReturnEngine.Instance?.DispatchReturnMission(
                implementName,
                distanceMeters);
        });
    }

    private static Material GetOrCreateColorMaterial(Color color)
    {
        var mat = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"))
        {
            color = color
        };
        mat.SetFloat("_Glossiness", 0.44f);
        return mat;
    }

    private static void ApplyApparatusMaterials(GameObject rig, Color accentColor)
    {
        if (rig == null) return;
        var matAccent = GetOrCreateColorMaterial(accentColor);
        var matSilver = GetOrCreateColorMaterial(new Color(0.75f, 0.78f, 0.82f, 1f));
        var matYellow = GetOrCreateColorMaterial(new Color(0.96f, 0.82f, 0.12f, 1f));

        foreach (var mr in rig.GetComponentsInChildren<MeshRenderer>(true))
        {
            if (mr.sharedMaterial != null) continue;
            string n = mr.gameObject.name.ToLowerInvariant();
            if (n.Contains("mat") || n.Contains("landing"))
                mr.sharedMaterial = matAccent;
            else if (n.Contains("bar") || n.Contains("cross"))
                mr.sharedMaterial = matYellow;
            else
                mr.sharedMaterial = matSilver;
        }
    }

    public void SpawnFieldApparatus(string eventName, Transform root)
    {
        if (root == null) return;
        _activeCrossbarController = null;
        var norm = (eventName ?? string.Empty).ToLowerInvariant();
        Vector3 takeoffPos = new Vector3(_runnerStartLocalPosition.x, 0f, _runnerStartLocalPosition.z + runDistance);

        if (norm.Contains("high") || norm == "hj")
        {
            var hjRig = ProceduralFieldApparatusBuilder.AssembleHighJump(_currentVerticalBarHeight, 4.0f);
            hjRig.transform.SetParent(root, false);
            hjRig.transform.localPosition = takeoffPos;
            ApplyApparatusMaterials(hjRig, new Color(0.12f, 0.45f, 0.85f, 1f));

            var crossbar = hjRig.transform.Find("Crossbar");
            if (crossbar != null)
            {
                _activeCrossbarController = crossbar.gameObject.AddComponent<CrossbarDislodgeController>();
                _activeCrossbarController.fallHeight = _currentVerticalBarHeight;
                _activeCrossbarController.CaptureRest();
            }

            CreateRuntimePrimitive(root, PrimitiveType.Cube, "HJ_ReadoutPost", takeoffPos + new Vector3(-2.8f, 1.2f, 0f), new Vector3(0.15f, 2.4f, 0.15f), new Color(0.1f, 0.12f, 0.15f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Cube, "HJ_ReadoutSign", takeoffPos + new Vector3(-2.8f, 2.3f, 0f), new Vector3(0.9f, 0.45f, 0.08f), new Color(0.96f, 0.72f, 0.18f, 1f));
        }
        else if (norm.Contains("vault") || norm == "pv")
        {
            var pvRig = ProceduralFieldApparatusBuilder.AssemblePoleVault(_currentVerticalBarHeight, 4.5f);
            pvRig.transform.SetParent(root, false);
            pvRig.transform.localPosition = takeoffPos;
            ApplyApparatusMaterials(pvRig, new Color(0.85f, 0.25f, 0.15f, 1f));

            var crossbar = pvRig.transform.Find("Crossbar");
            if (crossbar != null)
            {
                _activeCrossbarController = crossbar.gameObject.AddComponent<CrossbarDislodgeController>();
                _activeCrossbarController.fallHeight = _currentVerticalBarHeight;
                _activeCrossbarController.CaptureRest();
            }

            CreateRuntimePrimitive(root, PrimitiveType.Cube, "PV_ReadoutPost", takeoffPos + new Vector3(-3.2f, 2.0f, 0f), new Vector3(0.18f, 4.0f, 0.18f), new Color(0.1f, 0.12f, 0.15f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Cube, "PV_ReadoutSign", takeoffPos + new Vector3(-3.2f, 3.8f, 0f), new Vector3(1.1f, 0.5f, 0.08f), new Color(0.18f, 0.82f, 0.98f, 1f));
        }
        else if (norm.Contains("triple") || norm == "tj" || norm.Contains("long") || norm == "lj")
        {
            var board = ProceduralFieldApparatusBuilder.AssembleTakeoffBoard();
            board.transform.SetParent(root, false);
            board.transform.localPosition = takeoffPos;
            ApplyApparatusMaterials(board, Color.white);

            float boardToPit = (norm.Contains("triple") || norm == "tj") ? 13f : 1.5f;
            Vector3 pitPos = takeoffPos + new Vector3(0f, 0.02f, boardToPit + 4.5f);
            CreateRuntimePrimitive(root, PrimitiveType.Cube, "SandPitMat", pitPos, new Vector3(3.0f, 0.15f, 9.0f), new Color(0.82f, 0.72f, 0.52f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Cube, "SandPitBorderL", pitPos + new Vector3(-1.55f, 0.06f, 0f), new Vector3(0.1f, 0.22f, 9.2f), new Color(0.18f, 0.20f, 0.24f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Cube, "SandPitBorderR", pitPos + new Vector3(1.55f, 0.06f, 0f), new Vector3(0.1f, 0.22f, 9.2f), new Color(0.18f, 0.20f, 0.24f, 1f));

            for (float dist = 6f; dist <= 9f; dist += 1f)
            {
                Vector3 markerPos = takeoffPos + new Vector3(1.75f, 0.25f, dist);
                CreateRuntimePrimitive(root, PrimitiveType.Cylinder, $"PitMarker_{dist}", markerPos, new Vector3(0.04f, 0.5f, 0.04f), Color.white);
                CreateRuntimePrimitive(root, PrimitiveType.Cube, $"PitMarkerFlag_{dist}", markerPos + new Vector3(0f, 0.2f, 0.08f), new Vector3(0.02f, 0.12f, 0.18f), dist >= 8f ? new Color(0.96f, 0.72f, 0.18f, 1f) : new Color(0.18f, 0.62f, 0.93f, 1f));
            }

            // World Athletics Ultrasonic Wind Gauge Station alongside runway (20m from board)
            var windStation = ProceduralFieldApparatusBuilder.AssembleWindGaugeStation(_windMetersPerSecond);
            windStation.transform.SetParent(root, false);
            windStation.transform.localPosition = takeoffPos + new Vector3(-2.2f, 0f, -15.0f);
            ApplyApparatusMaterials(windStation, new Color(0.2f, 0.22f, 0.26f, 1f));
        }
        else if (norm.Contains("shot") || norm.Contains("put") || norm == "sp")
        {
            var circleGo = new GameObject("ShotPutCircleRig");
            circleGo.transform.SetParent(root, false);
            circleGo.transform.localPosition = takeoffPos;

            var ringMesh = ProceduralFieldApparatusBuilder.BuildRing(1.0675f, 1.0175f);
            var ringChild = new GameObject("Ring");
            ringChild.transform.SetParent(circleGo.transform, false);
            ringChild.transform.localPosition = new Vector3(0f, 0.015f, 0f);
            ringChild.AddComponent<MeshFilter>().sharedMesh = ringMesh;
            var ringMr = ringChild.AddComponent<MeshRenderer>();
            ringMr.sharedMaterial = GetOrCreateColorMaterial(new Color(0.85f, 0.88f, 0.92f, 1f));

            CreateRuntimePrimitive(circleGo.transform, PrimitiveType.Cube, "StopBoard", new Vector3(0f, 0.05f, 1.05f), new Vector3(1.22f, 0.10f, 0.11f), Color.white);

            for (int s = -1; s <= 1; s += 2)
            {
                float angleRad = (s * 17.46f) * Mathf.Deg2Rad;
                Vector3 dir = new Vector3(Mathf.Sin(angleRad), 0f, Mathf.Cos(angleRad));
                Vector3 lineMid = takeoffPos + dir * 12f + new Vector3(0f, 0.02f, 0f);
                var line = CreateRuntimePrimitive(root, PrimitiveType.Cube, $"SectorLine_{s}", lineMid, new Vector3(0.05f, 0.01f, 24f), Color.white);
                line.transform.rotation = Quaternion.LookRotation(dir, Vector3.up);
            }
        }
        else if (norm.Contains("javelin") || norm == "jt")
        {
            CreateRuntimePrimitive(root, PrimitiveType.Cube, "JavelinFoulArc", takeoffPos + new Vector3(0f, 0.02f, 0f), new Vector3(4.0f, 0.015f, 0.07f), Color.white);

            for (int s = -1; s <= 1; s += 2)
            {
                float angleRad = (s * 14.325f) * Mathf.Deg2Rad;
                Vector3 dir = new Vector3(Mathf.Sin(angleRad), 0f, Mathf.Cos(angleRad));
                Vector3 lineMid = takeoffPos + dir * 45f + new Vector3(0f, 0.02f, 0f);
                var line = CreateRuntimePrimitive(root, PrimitiveType.Cube, $"JavelinSector_{s}", lineMid, new Vector3(0.06f, 0.01f, 90f), Color.white);
                line.transform.rotation = Quaternion.LookRotation(dir, Vector3.up);
            }

            foreach (float arcDist in new[] { 60f, 70f, 80f, 90f })
            {
                Vector3 bannerPos = takeoffPos + new Vector3(0f, 0.03f, arcDist);
                CreateRuntimePrimitive(root, PrimitiveType.Cube, $"DistanceArc_{arcDist}", bannerPos, new Vector3(arcDist * 0.45f, 0.01f, 0.12f), new Color(0.95f, 0.95f, 0.95f, 0.65f));
                CreateRuntimePrimitive(root, PrimitiveType.Cube, $"DistanceSign_{arcDist}", bannerPos + new Vector3(arcDist * 0.24f, 0.25f, 0f), new Vector3(0.6f, 0.35f, 0.05f), new Color(0.1f, 0.12f, 0.15f, 1f));
            }
        }
        else if (norm.Contains("discus") || norm == "dt")
        {
            var cageRig = ProceduralFieldApparatusBuilder.AssembleThrowingCage(1.25f);
            cageRig.transform.SetParent(root, false);
            cageRig.transform.localPosition = takeoffPos;
            ApplyApparatusMaterials(cageRig, new Color(0.25f, 0.28f, 0.32f, 1f));

            // Sector lines for Discus (34.92° sector out to 80m)
            for (int s = -1; s <= 1; s += 2)
            {
                float angleRad = (s * 17.46f) * Mathf.Deg2Rad;
                Vector3 dir = new Vector3(Mathf.Sin(angleRad), 0f, Mathf.Cos(angleRad));
                Vector3 lineMid = takeoffPos + dir * 40f + new Vector3(0f, 0.02f, 0f);
                var line = CreateRuntimePrimitive(root, PrimitiveType.Cube, $"DiscusSector_{s}", lineMid, new Vector3(0.06f, 0.01f, 80f), Color.white);
                line.transform.rotation = Quaternion.LookRotation(dir, Vector3.up);
            }

            foreach (float arcDist in new[] { 50f, 60f, 70f })
            {
                Vector3 bannerPos = takeoffPos + new Vector3(0f, 0.03f, arcDist);
                CreateRuntimePrimitive(root, PrimitiveType.Cube, $"DiscusDistanceArc_{arcDist}", bannerPos, new Vector3(arcDist * 0.55f, 0.01f, 0.12f), new Color(0.95f, 0.95f, 0.95f, 0.65f));
                CreateRuntimePrimitive(root, PrimitiveType.Cube, $"DiscusDistanceSign_{arcDist}", bannerPos + new Vector3(arcDist * 0.28f, 0.25f, 0f), new Vector3(0.6f, 0.35f, 0.05f), new Color(0.12f, 0.25f, 0.45f, 1f));
            }
        }
        else if (norm.Contains("hammer") || norm == "ht")
        {
            var cageRig = ProceduralFieldApparatusBuilder.AssembleHammerCage(1.0675f);
            cageRig.transform.SetParent(root, false);
            cageRig.transform.localPosition = takeoffPos;
            ApplyApparatusMaterials(cageRig, new Color(0.20f, 0.22f, 0.25f, 1f));

            // Sector lines for Hammer Throw (34.92° sector out to 90m)
            for (int s = -1; s <= 1; s += 2)
            {
                float angleRad = (s * 17.46f) * Mathf.Deg2Rad;
                Vector3 dir = new Vector3(Mathf.Sin(angleRad), 0f, Mathf.Cos(angleRad));
                Vector3 lineMid = takeoffPos + dir * 45f + new Vector3(0f, 0.02f, 0f);
                var line = CreateRuntimePrimitive(root, PrimitiveType.Cube, $"HammerSector_{s}", lineMid, new Vector3(0.06f, 0.01f, 90f), Color.white);
                line.transform.rotation = Quaternion.LookRotation(dir, Vector3.up);
            }

            foreach (float arcDist in new[] { 70f, 80f, 86f })
            {
                Vector3 bannerPos = takeoffPos + new Vector3(0f, 0.03f, arcDist);
                CreateRuntimePrimitive(root, PrimitiveType.Cube, $"HammerDistanceArc_{arcDist}", bannerPos, new Vector3(arcDist * 0.55f, 0.01f, 0.12f), new Color(0.95f, 0.95f, 0.95f, 0.65f));
                CreateRuntimePrimitive(root, PrimitiveType.Cube, $"HammerDistanceSign_{arcDist}", bannerPos + new Vector3(arcDist * 0.28f, 0.25f, 0f), new Vector3(0.6f, 0.35f, 0.05f), new Color(0.28f, 0.12f, 0.15f, 1f));
            }
        }
    }
}
