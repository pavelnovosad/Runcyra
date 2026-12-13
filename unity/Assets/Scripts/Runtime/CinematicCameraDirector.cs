using System;
using UnityEngine;

/// <summary>
/// Cinematic camera phases across the stages of a stadium race.
/// </summary>
public enum CinematicPhase
{
    StartingBlocks = 0,     // Low-angle tension close-up on athlete face and starting blocks
    DrivePhase = 1,         // Initial acceleration burst (0-18% progress), dynamic low chase cam
    MidRace = 2,            // Main track progression (18-75% progress), broadcast tracking rail & tower
    FinishStraight = 3,     // Climax straight (75-100% progress), ultra-low gantry approach looking up
    PhotoFinishSlowMo = 4,  // Slow-motion side-on camera along finish line for tight finishes (< 0.08s)
    VictoryCelebration = 5  // Post-race exultation, hero orbit, and podium celebration
}

/// <summary>
/// Autonomous race camera director for Olympic sprint events.
/// 
/// Coordinates:
/// 1. Dynamic cuts between camera angles matching race progression:
///    Starting Blocks -> Drive Acceleration -> Mid-Race Tracking -> Finish Straight -> Photo Finish.
/// 2. Smooth, jitter-free transitions with horizon preservation.
/// 3. Specialized slow-motion photo finish replay camera.
/// 4. Framing for ghost training mode duels (athlete vs ghost runner).
/// 5. Adaptive quality scaling compliance (BatterySaver / Balanced / Ultra) via AdaptiveQualityScaler.
/// </summary>
public sealed class CinematicCameraDirector : MonoBehaviour
{
    public static CinematicCameraDirector Instance { get; private set; }

    // ── Current State ──────────────────────────────────────────────────────────
    public CinematicPhase CurrentPhase { get; private set; } = CinematicPhase.StartingBlocks;
    public bool IsSlowMoActive { get; private set; } = false;
    public float CurrentTimeScale { get; private set; } = 1.0f;
    public float PhotoFinishMarginSeconds { get; private set; } = 0.0f;
    public Vector3 CurrentVelocity { get; set; } = Vector3.zero;

    // Events
    public event Action<CinematicPhase> OnPhaseCut;
    public event Action<bool, float> OnSlowMoToggled;

    private void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(gameObject);
            return;
        }

        Instance = this;
        DontDestroyOnLoad(gameObject);
    }

    private void OnDestroy()
    {
        if (Instance == this)
        {
            ResetSlowMo();
            Instance = null;
        }
    }

    // ── Phase Cut Logic ────────────────────────────────────────────────────────
    /// <summary>
    /// Pure function determining the appropriate camera phase given current race conditions.
    /// </summary>
    public static CinematicPhase DeterminePhase(
        bool inBlocks,
        bool isRunning,
        float progress,
        bool isFinished,
        bool isReplay,
        bool isPhotoFinish)
    {
        if (isReplay)
        {
            return isPhotoFinish ? CinematicPhase.PhotoFinishSlowMo : CinematicPhase.FinishStraight;
        }

        if (isFinished)
        {
            return isPhotoFinish ? CinematicPhase.PhotoFinishSlowMo : CinematicPhase.VictoryCelebration;
        }

        if (inBlocks || !isRunning)
        {
            return CinematicPhase.StartingBlocks;
        }

        float t = Mathf.Clamp01(progress);

        if (t < 0.18f)
        {
            return CinematicPhase.DrivePhase;
        }
        else if (t < 0.75f)
        {
            return CinematicPhase.MidRace;
        }
        else
        {
            return CinematicPhase.FinishStraight;
        }
    }

    /// <summary>
    /// Evaluates and transitions the current camera phase if a change is detected.
    /// </summary>
    public CinematicPhase EvaluateAndCut(
        bool inBlocks,
        bool isRunning,
        float progress,
        bool isFinished,
        bool isReplay,
        bool isPhotoFinish)
    {
        var targetPhase = DeterminePhase(inBlocks, isRunning, progress, isFinished, isReplay, isPhotoFinish);
        if (targetPhase != CurrentPhase)
        {
            CurrentPhase = targetPhase;
            OnPhaseCut?.Invoke(CurrentPhase);
        }
        return CurrentPhase;
    }

    // ── Camera Geometry Calculation ────────────────────────────────────────────
    /// <summary>
    /// Pure calculation of target position, look-at focus point, and FOV for a given phase and runner transform.
    /// Operates headlessly without requiring an active scene camera.
    /// </summary>
    public static void CalculateTargetPose(
        CinematicPhase phase,
        Vector3 runnerPos,
        Vector3 forward,
        Vector3 right,
        float progress,
        float runnerSpeed,
        QualityTier qualityTier,
        out Vector3 targetPos,
        out Vector3 lookAtPos,
        out float targetFov)
    {
        if (forward.sqrMagnitude < 1e-4f) forward = Vector3.forward;
        if (right.sqrMagnitude < 1e-4f) right = Vector3.right;
        forward = forward.normalized;
        right = right.normalized;

        float speedNorm = Mathf.Clamp01(runnerSpeed / 12.0f);
        lookAtPos = runnerPos + Vector3.up * 1.25f + forward * 0.8f;

        switch (phase)
        {
            case CinematicPhase.StartingBlocks:
                // Low-angle dramatic profile on athlete and starting block footplates
                targetPos = runnerPos - right * 2.8f - forward * 3.4f + Vector3.up * 0.85f;
                lookAtPos = runnerPos + Vector3.up * 1.05f + forward * 0.4f;
                targetFov = 34.0f;
                break;

            case CinematicPhase.DrivePhase:
                // Tight chase cam following the explosion out of the blocks
                targetPos = runnerPos - forward * 4.8f - right * 1.6f + Vector3.up * 1.4f;
                lookAtPos = runnerPos + forward * 1.5f + Vector3.up * 1.15f;
                targetFov = 42.0f;
                break;

            case CinematicPhase.MidRace:
                // Elevated broadcast rail / tower perspective tracking leader and pack
                float lateralOffset = Mathf.Lerp(4.5f, 6.2f, progress);
                float cameraHeight = Mathf.Lerp(2.2f, 3.8f, progress);
                targetPos = runnerPos - right * lateralOffset - forward * 6.0f + Vector3.up * cameraHeight;
                lookAtPos = runnerPos + forward * 2.2f + Vector3.up * 1.20f;
                targetFov = Mathf.Lerp(44.0f, 48.0f, speedNorm);
                break;

            case CinematicPhase.FinishStraight:
                // Low ground-level angle aiming up towards gantry and oncoming runners
                targetPos = runnerPos - right * 2.0f - forward * 8.5f + Vector3.up * 1.8f;
                lookAtPos = runnerPos + forward * 0.5f + Vector3.up * 1.30f;
                targetFov = 43.0f;
                break;

            case CinematicPhase.PhotoFinishSlowMo:
                // Specialized slit-scan transverse camera directly sideways along finish line
                targetPos = runnerPos - right * 5.2f + forward * 0.2f + Vector3.up * 0.95f;
                lookAtPos = runnerPos + Vector3.up * 1.10f;
                targetFov = 32.0f;
                break;

            case CinematicPhase.VictoryCelebration:
            default:
                // Hero wide angle settling around the winner
                targetPos = runnerPos - right * 4.2f - forward * 5.5f + Vector3.up * 2.6f;
                lookAtPos = runnerPos + Vector3.up * 1.35f;
                targetFov = 40.0f;
                break;
        }

        // Apply quality tier subtle modulation
        if (qualityTier == QualityTier.Ultra && phase == CinematicPhase.DrivePhase)
        {
            // Dynamic speed kick on Ultra
            targetFov += speedNorm * 3.0f;
        }
        else if (qualityTier == QualityTier.BatterySaver)
        {
            // Fixed round numbers on BatterySaver to reduce interpolation work
            targetFov = Mathf.Round(targetFov);
        }
    }

    // ── Ghost Training Mode Dual Framing ───────────────────────────────────────
    /// <summary>
    /// Calculates broadcast camera framing that dynamically encapsulates both the live player
    /// and the training ghost runner in a shared TV broadcast view.
    /// </summary>
    public static void CalculateGhostFramingPose(
        Vector3 playerPos,
        Vector3 ghostPos,
        Vector3 forward,
        Vector3 right,
        float progress,
        out Vector3 targetPos,
        out Vector3 lookAtPos,
        out float targetFov)
    {
        if (forward.sqrMagnitude < 1e-4f) forward = Vector3.forward;
        if (right.sqrMagnitude < 1e-4f) right = Vector3.right;
        forward = forward.normalized;
        right = right.normalized;

        Vector3 midpoint = (playerPos + ghostPos) * 0.5f;
        float distanceDelta = Vector3.Distance(playerPos, ghostPos);

        lookAtPos = midpoint + Vector3.up * 1.25f + forward * 0.5f;

        // Pull back camera laterally and upward proportional to lead/lag gap
        float pullBack = Mathf.Clamp(5.5f + distanceDelta * 0.75f, 5.5f, 12.0f);
        float elevation = Mathf.Clamp(2.5f + distanceDelta * 0.35f, 2.5f, 5.0f);

        targetPos = midpoint - right * pullBack - forward * 5.0f + Vector3.up * elevation;
        targetFov = Mathf.Clamp(42.0f + distanceDelta * 1.8f, 42.0f, 58.0f);
    }

    // ── Photo Finish Slow Motion ───────────────────────────────────────────────
    /// <summary>
    /// Activates slow-motion photo finish camera playback with custom time scale.
    /// </summary>
    public void ActivatePhotoFinishSlowMo(float marginSeconds, float timeScale = 0.20f)
    {
        IsSlowMoActive = true;
        PhotoFinishMarginSeconds = marginSeconds;
        CurrentTimeScale = Mathf.Clamp(timeScale, 0.05f, 1.0f);
        CurrentPhase = CinematicPhase.PhotoFinishSlowMo;

        if (Application.isPlaying)
        {
            Time.timeScale = CurrentTimeScale;
        }

        OnSlowMoToggled?.Invoke(true, CurrentTimeScale);
        OnPhaseCut?.Invoke(CinematicPhase.PhotoFinishSlowMo);
    }

    /// <summary>
    /// Resets slow-motion time dilation to standard 1.0x playback.
    /// </summary>
    public void ResetSlowMo()
    {
        if (!IsSlowMoActive) return;

        IsSlowMoActive = false;
        CurrentTimeScale = 1.0f;

        if (Application.isPlaying)
        {
            Time.timeScale = 1.0f;
        }

        OnSlowMoToggled?.Invoke(false, 1.0f);
    }

    // ── Adaptive Quality Integration ───────────────────────────────────────────
    /// <summary>
    /// Resolves camera smooth damp duration according to the active Adaptive Quality tier.
    /// Lower tiers utilize snappier damping to minimize CPU per-frame overhead.
    /// </summary>
    public static float GetSmoothingTime(QualityTier tier, bool isRunning)
    {
        return tier switch
        {
            QualityTier.BatterySaver => isRunning ? 0.08f : 0.14f,
            QualityTier.Balanced => isRunning ? 0.12f : 0.20f,
            QualityTier.Ultra => isRunning ? 0.15f : 0.24f,
            _ => 0.12f
        };
    }

    /// <summary>
    /// Determines whether micro-shake / breathing camera perturbation is enabled for current tier.
    /// Disabled on BatterySaver to preserve GPU fillrate and CPU frame budget.
    /// </summary>
    public static bool IsMicroShakeEnabled(QualityTier tier)
    {
        return tier == QualityTier.Ultra;
    }

    // ── Scene Camera Update Routine ────────────────────────────────────────────
    /// <summary>
    /// Updates the target Unity Camera using smooth damping and slerp rotation.
    /// </summary>
    public void UpdateCameraTransform(
        Camera cam,
        Vector3 targetPos,
        Vector3 lookAtPos,
        float targetFov,
        QualityTier tier,
        bool isRunning,
        float dt,
        bool snap)
    {
        if (cam == null) return;

        Transform t = cam.transform;

        if (snap)
        {
            t.position = targetPos;
            t.rotation = Quaternion.LookRotation(lookAtPos - targetPos, Vector3.up);
            cam.fieldOfView = targetFov;
            CurrentVelocity = Vector3.zero;
        }
        else
        {
            float smoothTime = GetSmoothingTime(tier, isRunning);
            var vel = CurrentVelocity;
            t.position = Vector3.SmoothDamp(t.position, targetPos, ref vel, smoothTime, Mathf.Infinity, dt);
            CurrentVelocity = vel;

            Vector3 lookDir = lookAtPos - t.position;
            if (lookDir.sqrMagnitude > 1e-4f)
            {
                float rotSpeed = isRunning ? 12.0f : 8.0f;
                Quaternion targetRot = Quaternion.LookRotation(lookDir, Vector3.up);
                t.rotation = Quaternion.Slerp(t.rotation, targetRot, Mathf.Clamp01(dt * rotSpeed));
            }

            cam.fieldOfView = Mathf.Lerp(cam.fieldOfView, targetFov, Mathf.Clamp01(dt * 9.0f));
        }
    }
}
