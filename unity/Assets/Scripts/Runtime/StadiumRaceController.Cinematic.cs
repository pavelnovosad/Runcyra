using System;
using System.Collections.Generic;
using UnityEngine;

public partial class StadiumRaceController
{
    [Header("Cinematic & Broadcast Integration")]
    [SerializeField] private bool _enableCinematicDirector = true;

    public bool EnableCinematicDirector
    {
        get => _enableCinematicDirector;
        set => _enableCinematicDirector = value;
    }

    /// <summary>
    /// Initializes or ensures Cinematic Camera Director and Broadcast Overlay instances,
    /// and presents the athlete intro lower-third banner before the race start.
    /// </summary>
    private void InitCinematicAndOverlay()
    {
        if (CinematicCameraDirector.Instance == null)
        {
            var directorGo = new GameObject("CinematicCameraDirector");
            directorGo.AddComponent<CinematicCameraDirector>();
        }

        if (BroadcastOverlay.Instance == null)
        {
            var overlayGo = new GameObject("BroadcastOverlay");
            overlayGo.AddComponent<BroadcastOverlay>();
        }

        string discName = _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m";
        string athleteName = string.IsNullOrEmpty(_state?.athleteName) ? "Athlete" : _state.athleteName;
        bool ghostActive = _activeGhostSession != null;
        float ghostDelta = _lastGhostDeltaSeconds;
        var record = _state != null ? GetOrCreateRecord(_state, discName) : null;
        float sb = record != null ? record.seasonBest : 0f;

        BroadcastOverlay.Instance?.ShowAthleteLowerThird(
            athleteName,
            "CZE",
            discName,
            _eventPersonalBest,
            sb,
            1,
            ghostActive,
            ghostDelta
        );

        CinematicCameraDirector.Instance?.EvaluateAndCut(
            inBlocks: true,
            isRunning: false,
            progress: 0f,
            isFinished: false,
            isReplay: false,
            isPhotoFinish: false
        );
    }

    /// <summary>
    /// Invoked when the starter gun fires and the athlete breaks into sprint.
    /// Transitions from lower third intro to live stopwatch HUD.
    /// </summary>
    private void OnRaceStartedCinematic()
    {
        if (BroadcastOverlay.Instance != null)
        {
            BroadcastOverlay.Instance.HideLowerThird();
            BroadcastOverlay.Instance.StartLiveTimer(_windMetersPerSecond, _reactionTime);
        }

        if (CinematicCameraDirector.Instance != null)
        {
            CinematicCameraDirector.Instance.ResetSlowMo();
            CinematicCameraDirector.Instance.EvaluateAndCut(
                inBlocks: false,
                isRunning: true,
                progress: 0f,
                isFinished: false,
                isReplay: false,
                isPhotoFinish: false
            );
        }
    }

    /// <summary>
    /// Tries to compute cinematic camera target position, focus, and FOV.
    /// Returns true if cinematic director drove the pose, false if falling back.
    /// </summary>
    private bool TryApplyCinematicDirectorPose(
        bool snap,
        Vector3 camFwd,
        Vector3 camRight,
        ref Vector3 targetPosition,
        ref Vector3 focus,
        ref float targetFov)
    {
        if (!_enableCinematicDirector || CinematicCameraDirector.Instance == null)
        {
            return false;
        }

        float progress = Mathf.Clamp01(_raceProgress);
        bool inBlocks = _raceSequenceActive && !_running && !_raceFinished && !_replayPlaying;

        // Evaluate camera cut phase
        var phase = CinematicCameraDirector.Instance.EvaluateAndCut(
            inBlocks: inBlocks,
            isRunning: _running,
            progress: progress,
            isFinished: _raceFinished,
            isReplay: _replayPlaying,
            isPhotoFinish: _isLastRacePhotoFinish
        );

        // Update live broadcast timer if running
        if (_running && BroadcastOverlay.Instance != null)
        {
            BroadcastOverlay.Instance.UpdateLiveTimer(_elapsed, _lastGhostDeltaSeconds, AdaptiveQualityScaler.ActiveTier);
        }

        // Check if ghost training mode duel framing should be applied
        bool isGhostActive = _activeGhostSession != null && _trainingGhostRoot != null && _trainingGhostRoot.gameObject.activeSelf;
        if (isGhostActive && _running && phase != CinematicPhase.PhotoFinishSlowMo)
        {
            CinematicCameraDirector.CalculateGhostFramingPose(
                runnerRoot.position,
                _trainingGhostRoot.position,
                camFwd,
                camRight,
                progress,
                out targetPosition,
                out focus,
                out targetFov
            );
            return true;
        }

        // If in standard replay mode and not photo finish, let user replay angles take precedence
        if (_replayPlaying && !_isLastRacePhotoFinish)
        {
            return false;
        }

        // Standard cinematic phase framing
        CinematicCameraDirector.CalculateTargetPose(
            phase,
            runnerRoot.position,
            camFwd,
            camRight,
            progress,
            _peakSpeed,
            AdaptiveQualityScaler.ActiveTier,
            out targetPosition,
            out focus,
            out targetFov
        );

        return true;
    }

    /// <summary>
    /// Called when the athlete crosses the finish line.
    /// Triggers slow-motion photo finish if margin <= 0.08s and builds TV scoreboard.
    /// </summary>
    private void OnRaceFinishedCinematic(float finishTime, RaceProgressionResult result, List<float> opponentFinishTimes)
    {
        if (BroadcastOverlay.Instance != null)
        {
            BroadcastOverlay.Instance.StopLiveTimer();
        }

        if (_isLastRacePhotoFinish && CinematicCameraDirector.Instance != null)
        {
            CinematicCameraDirector.Instance.ActivatePhotoFinishSlowMo(_photoFinishMarginSeconds, 0.20f);
        }

        // Build TV Broadcast Results Scoreboard
        if (BroadcastOverlay.Instance != null)
        {
            var rows = new List<ScoreboardRow>();
            string discName = _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m";
            string athleteName = string.IsNullOrEmpty(_state?.athleteName) ? "Player" : _state.athleteName;

            int playerPlace = result != null ? result.Place : 1;
            string playerBadge = result != null && result.IsPersonalBest ? "PB" : (playerPlace == 1 ? "GOLD" : string.Empty);

            rows.Add(new ScoreboardRow
            {
                place = playerPlace,
                athleteName = athleteName,
                countryCode = "CZE",
                officialTime = finishTime,
                deltaToLeader = playerPlace == 1 ? 0f : (result != null ? Mathf.Abs(finishTime - (result.RivalLeftTime > 0 ? result.RivalLeftTime : finishTime)) : 0f),
                badge = playerBadge,
                isPlayer = true
            });

            if (opponentFinishTimes != null)
            {
                for (int i = 0; i < opponentFinishTimes.Count; i++)
                {
                    int oppPlace = (i + 1) >= playerPlace ? (i + 2) : (i + 1);
                    float oppTime = opponentFinishTimes[i];
                    float delta = Mathf.Abs(oppTime - finishTime);
                    string oppName = $"Rival {i + 1}";
                    string oppCountry = i % 2 == 0 ? "USA" : "JAM";

                    rows.Add(new ScoreboardRow
                    {
                        place = oppPlace,
                        athleteName = oppName,
                        countryCode = oppCountry,
                        officialTime = oppTime,
                        deltaToLeader = delta,
                        badge = oppPlace == 1 ? "GOLD" : string.Empty,
                        isPlayer = false
                    });
                }
            }

            rows.Sort((a, b) => a.place.CompareTo(b.place));

            BroadcastOverlay.Instance.ShowScoreboard(
                discName,
                "WORLD ATHLETICS TOUR",
                _windMetersPerSecond,
                rows,
                _isLastRacePhotoFinish,
                _photoFinishMarginSeconds
            );
        }
    }

    /// <summary>
    /// Resets cinematic cameras and broadcast HUD to clean pre-race state.
    /// </summary>
    private void OnRaceResetCinematic()
    {
        if (CinematicCameraDirector.Instance != null)
        {
            CinematicCameraDirector.Instance.ResetSlowMo();
        }

        if (BroadcastOverlay.Instance != null)
        {
            BroadcastOverlay.Instance.HideScoreboard();
            BroadcastOverlay.Instance.StopLiveTimer();
        }
    }
}
