using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using TMPro;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.UI;
using RunCyra.Career;
using RunCyra.Economy;
using RunCyra.Analytics;
using RunCyra.Biomechanics;
using RunCyra.Stadium;
using RunCyra.Track;
using RunCyra;

// Split across multiple files via `partial`. The discipline data table lives in
// StadiumRaceController.DisciplineProfiles.cs. This is the first step of decomposing a
// ~5k-line god class; see the file header there and the project notes for the planned seams.
public partial class StadiumRaceController : MonoBehaviour
{
    public static StadiumRaceController Instance { get; private set; }

    // Cached "StadiumRoot" lookup. GameObject.Find walks the whole scene graph and was being
    // called from many places (race setup, lighting, actor spawning, weather…). The cache is
    // re-resolved automatically if the object is destroyed (Unity null) e.g. on scene reload.
    private Transform _stadiumRootCache;
    private Transform StadiumRoot
    {
        get
        {
            if (_stadiumRootCache == null)
            {
                var go = GameObject.Find("StadiumRoot");
                _stadiumRootCache = go != null ? go.transform : null;
            }
            return _stadiumRootCache;
        }
    }

    public StadiumPresentationAssets presentationAssets;
    public Transform runnerRoot;
    public Animator runnerAnimator;
    public float countdownSeconds = 3f;
    public float runDistance = 100f;
    public float runDurationSeconds = 10.2f;
    public string runningStateName = "Run";
    public string startStateName = "Start";
    public string finishStateName = "Finish";
    [Tooltip("Use the phone's live weather instead of the deterministic meet forecast. Disabled by default so lobby, race and replay always agree.")]
    public bool useLiveWeatherOverride;

    private FlutterUnityBridge _bridge;
    private bool _running;
    private float _elapsed;
    private Vector3 _runnerStartLocalPosition;
    private Quaternion _runnerStartLocalRotation;
    private TMP_Text _statusText;
    private TMP_Text _eventText;
    private TMP_Text _metricsText;
    private TMP_Text _splitsText;
    private TMP_Text _timerText;
    private TMP_Text _finishText;
    private TMP_Text _rhythmText;
    private TMP_Text _broadcastText;
    private TMP_Text _rivalText;
    private TMP_Text _lineupText;
    private Image _progressFill;
    private Image _speedFill;
    private Image _fatigueFill;
    private Image _rhythmFill;
    private Image _finishPanel;
    private Image _finishHeaderGlow;
    private Image _finishMedalStripe;
    private RaceHudController _hudController;
    private RaceBroadcastHudService.BroadcastHudLayout _broadcastHudLayout;
    private Button _primaryButton;
    private Button _backButton;
    private Button _pauseButton;
    private Button _replayButton;
    private WorldGameState _state;
    private float _strideFrequency = 12f;
    private float _strideLength = 1f;
    private float _leanDegrees = 13f;
    private float _baseRunDurationSeconds = 10.2f;
    private Vector3 _cameraVelocity;
    private Camera _raceCamera;
    private bool _raceSequenceActive;
    private bool _paused;
    private float _hudRefreshTimer;
    private float _lastHudElapsed = -1f;
    private float _lastHudDistance = -1f;
    private string _lastHudCue = string.Empty;
    private float _raceProgress;
    private float _tapQuality = 0.55f;
    private float _boostTimer;
    private int _tapCombo;
    private int _bestTapCombo;
    private float _reactionTime;
    private int _falseStarts;
    private bool _startInputConsumed;
    private float _peakSpeed;
    private bool _wasBehindAt50m;   // true when player was behind ≥1 opponent at the 50m split
    private int  _validJumpAttempts; // field events: number of non-foul attempts recorded this session
    private bool _hadFoulAttempt;    // field events: at least one foul attempt recorded
    private bool _penalizedTakeoffAngle = false;
    private float _lastMilestoneSpeed;    // highest speed-milestone already triggered this race
    private float _windMetersPerSecond;
    private string _weatherLabel = "clear";
    private float _eventPersonalBest = -1f;
    private RaceProgressionResult _lastRaceReward;
    private readonly float[] _splitFractions = { 0.25f, 0.50f, 0.75f, 1.0f };
    private readonly float[] _splitTimes = { -1f, -1f, -1f, -1f };
    private Material _runnerKitMaterial;
    private readonly Dictionary<string, Transform> _runnerParts = new Dictionary<string, Transform>();
    private readonly Dictionary<string, Vector3> _runnerPartBaseScales = new Dictionary<string, Vector3>();
    private readonly List<Button> _disciplineButtons = new List<Button>();
    private readonly List<Transform> _opponentRoots = new List<Transform>();
    private readonly List<float> _opponentDurations = new List<float>();
    private readonly List<Vector3> _opponentStartPositions = new List<Vector3>();
    /// <summary>Lane each rival is drawn in, so they follow their own measure line.</summary>
    private readonly List<int> _opponentLanes = new List<int>();
    private readonly List<bool> _opponentCountsForPlace = new List<bool>();

    /// <summary>
    /// How far each rival has run this frame, in metres. Filled by
    /// <see cref="UpdateRaceActors"/> from whichever model is drawing them, so
    /// the place on the HUD is the place on the track.
    /// </summary>
    private readonly List<float> _opponentLiveDistances = new List<float>();

    /// <summary>Last frame's speed, per rival and for the player, so the forward
    /// lean can be taken from acceleration rather than guessed from speed.</summary>
    private readonly List<float> _opponentPreviousSpeeds = new List<float>();
    private float _previousInstantSpeed;
    private float _forwardLeanDeg = UprightPostureDeg;
    private readonly List<Dictionary<string, Transform>> _opponentParts = new List<Dictionary<string, Transform>>();
    private readonly List<RunCyra.Athlete.AthleteProceduralAnimation> _opponentAnims = new List<RunCyra.Athlete.AthleteProceduralAnimation>();
    private readonly List<string> _opponentDisplayNames = new List<string>();
    private readonly List<Color> _opponentKitColors = new List<Color>();
    private float _lastInstantSpeed;
    private DisciplineProfile _currentDiscipline;
    private Transform _dynamicDisciplineRoot;
    private Transform _dynamicRaceActorsRoot;
    private Transform _runnerVisualEffectsRoot;
    private Transform _runnerShadow;
    private Transform _leftFootStrike;
    private Transform _rightFootStrike;
    private Transform _leftDustPuff;
    private Transform _rightDustPuff;
    private Transform _finishFlash;
    private Transform _replayGhostRoot;
    private Transform _weatherEffectsRoot;
    private readonly List<Transform> _speedLines = new List<Transform>();
    private readonly List<Transform> _streamlines = new List<Transform>();
    private readonly List<Transform> _sweatGlints = new List<Transform>();
    private readonly List<Transform> _splitBeacons = new List<Transform>();
    private readonly Dictionary<Transform, Renderer> _beaconRendererCache = new Dictionary<Transform, Renderer>();
    private MaterialPropertyBlock _beaconPropertyBlock;
    private static readonly int BeaconBaseColorId = Shader.PropertyToID("_BaseColor");
    private static readonly int BeaconColorId = Shader.PropertyToID("_Color");
    private readonly List<Renderer> _startSignalLights = new List<Renderer>();
    private readonly RaceReplayRecorder _replayRecorder = new RaceReplayRecorder();
    private readonly RaceInputModel _raceInput = new RaceInputModel();
    private AudioSource _audioSource;
    private AudioClip _countdownClip;
    private AudioClip _startClip;
    private AudioClip _finishClip;
    private RaceAudioService _raceAudio;
    private AudioEventService _audioSvc;
    private RacePostProcessingService _postProcessing;
    private float[] _hurdlePositions = new float[0];

    /// <summary>
    /// Barrier height for the event being run. The arc over a hurdle scales with
    /// it, so a 400 m hurdler does not clear their 0.914 m barriers the way a
    /// 110 m hurdler clears 1.067 m ones.
    /// </summary>
    private float _hurdleHeight = 0.914f;
    private bool _isHurdleEvent;
    private Transform[,] _hurdleTransforms;
    private bool[] _playerHurdleJumped;
    private bool[] _playerHurdleKnocked;
    private bool[,] _opponentHurdleKnocked;
    private bool[,] _opponentHurdleRollDone;
    private float _playerDistance = 0f;
    private bool _replayPlaying;
    private float _replayTime;
    private RaceReplayPlaybackService _replayPlayback;
    private readonly RaceReplayRecorder _pbRecorder = new RaceReplayRecorder();
    private RaceReplayPlaybackService _currentPlayback;
    private float _countdownPresentationTime;
    private float _finishPresentationTime;
    private bool _raceFinished;
    // Persistent simulation engine — created once per race, NOT per frame
    private RaceSimulationEngine _raceEngine;
    // Optional biomechanics-driven procedural rig — preferred over ApplyProceduralPose
    // when the runner prefab has AthleteProceduralAnimation attached to it or a child.
    private RunCyra.Athlete.AthleteProceduralAnimation _proceduralAnimation;

    public RunCyra.Athlete.AthleteProceduralAnimation ProceduralAnimation => _proceduralAnimation;
    public RaceSimulationEngine RaceEngine => _raceEngine;
    public float WindMetersPerSecond => _windMetersPerSecond;
    public float Elapsed => _elapsed;
    public string CurrentDisciplineName => _currentDiscipline != null ? _currentDiscipline.Name : (_state != null ? _state.focusEvent : "100m");
    public string WeatherLabel => _weatherLabel;

    public bool IsRaceSequenceActive => _raceSequenceActive;
    public bool IsRunning => _running;
    public bool IsRaceFinished => _raceFinished;
    public int FalseStartsCount => _falseStarts;
    public float ReactionTime => _reactionTime;
    public float PeakSpeed => _peakSpeed;
    public int BestTapCombo => _bestTapCombo;
    public float RaceElapsed => _elapsed;
    public float RaceProgress => _raceProgress;
    public float RunDistance => runDistance;
    public bool IsHurdleEvent => _isHurdleEvent;
    public bool IsClearingHurdle => _proceduralAnimation != null && _proceduralAnimation.isClearingHurdle;
    public int GetCurrentPlace()
        => _opponentLiveDistances.Count > 0
            ? RaceSimulationService.CalculateLivePlace(
                  _playerDistance, _opponentLiveDistances, _opponentCountsForPlace)
            : RaceSimulationService.CalculateRacePlace(
                  _elapsed, runDurationSeconds, _opponentDurations, _opponentCountsForPlace);

    private int _placeAtStartOfFinal30m = -1;
    private bool _enteredFinal30m = false;

    // Broadcast camera director — optional; field-event shots are wired here.
    private RunCyra.Camera.BroadcastCameraController _broadcastCam;
    // Stadium LED scoreboard — optional; updated on every field attempt.
    private RunCyra.Stadium.LEDScoreboardAnimator _ledBoard;

    private void Awake()
    {
        Instance = this;
        _bridge = FindAnyObjectByType<FlutterUnityBridge>();
        _raceCamera = Camera.main;
        var stadiumRoot = StadiumRoot;
        runnerRoot = WorldRuntimeEnhancer.EnsureRunner(stadiumRoot, runnerRoot);
        if (runnerRoot != null)
        {
            runnerRoot.gameObject.AddComponent<FloatingDistanceMarker>();
        }
        // Discover APA component — present when the runner prefab ships with a full rig.
        // Falls back to ApplyProceduralPose (name-based) when the component is absent.
        _proceduralAnimation = runnerRoot != null
            ? runnerRoot.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true)
            : null;
        if (_proceduralAnimation != null)
        {
            var go = _proceduralAnimation.gameObject;
            if (go.GetComponent<RunCyra.Athlete.KitMaterialApplicator>() == null)
            {
                go.AddComponent<RunCyra.Athlete.KitMaterialApplicator>();
            }
            if (go.GetComponent<RunCyra.Athlete.AthleteSkinShaderManager>() == null)
            {
                go.AddComponent<RunCyra.Athlete.AthleteSkinShaderManager>();
            }
            if (go.GetComponent<RunCyra.Stadium.ClothFlutterSolver>() == null)
            {
                go.AddComponent<RunCyra.Stadium.ClothFlutterSolver>();
            }
            if (go.GetComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>() == null)
            {
                go.AddComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>();
            }
            if (go.GetComponent<RunCyra.Athlete.BiometricHapticService>() == null)
            {
                go.AddComponent<RunCyra.Athlete.BiometricHapticService>();
            }
            if (go.GetComponent<RunCyra.Athlete.AthleteSplatterController>() == null)
            {
                go.AddComponent<RunCyra.Athlete.AthleteSplatterController>();
            }
        }
        if (runnerRoot != null && runnerRoot.GetComponent<GrassDisplacementTrail>() == null)
        {
            runnerRoot.gameObject.AddComponent<GrassDisplacementTrail>();
        }
        if (gameObject.GetComponent<RunCyra.Stadium.StadiumLightingDirector>() == null)
        {
            gameObject.AddComponent<RunCyra.Stadium.StadiumLightingDirector>();
        }
        if (gameObject.GetComponent<RunCyra.Stadium.CrowdLifeAI>() == null)
        {
            gameObject.AddComponent<RunCyra.Stadium.CrowdLifeAI>();
        }
        if (gameObject.GetComponent<RunCyra.Camera.CineDroneCameraTrack>() == null)
        {
            gameObject.AddComponent<RunCyra.Camera.CineDroneCameraTrack>();
        }
        if (gameObject.GetComponent<RunCyra.Stadium.ArenaHeatShimmerSolver>() == null)
        {
            gameObject.AddComponent<RunCyra.Stadium.ArenaHeatShimmerSolver>();
        }
        if (gameObject.GetComponent<RunCyra.Stadium.PhotoFinishCameraSystem>() == null)
        {
            gameObject.AddComponent<RunCyra.Stadium.PhotoFinishCameraSystem>();
        }
        // Broadcast camera director — not required; degrades gracefully if absent.
        _broadcastCam = RunCyra.Camera.BroadcastCameraController.Instance
                        ?? FindAnyObjectByType<RunCyra.Camera.BroadcastCameraController>();
        // LED scoreboard animator — optional; shows field event attempt results.
        _ledBoard = RunCyra.Stadium.LEDScoreboardAnimator.Instance
                    ?? FindAnyObjectByType<RunCyra.Stadium.LEDScoreboardAnimator>();
        _audioSource = gameObject.AddComponent<AudioSource>();
        _audioSource.playOnAwake = false;
        _raceAudio = gameObject.AddComponent<RaceAudioService>();
        _audioSvc  = gameObject.AddComponent<AudioEventService>();
        _audioSvc.Initialize(QualitySettings.GetQualityLevel(), "clear");
        _postProcessing = gameObject.AddComponent<RacePostProcessingService>();
        if (runnerRoot != null)
        {
            // Seat the athlete on the track before recording the spawn height:
            // everything downstream (rivals, ghosts, podium, VFX) inherits this Y.
            RunCyra.Athlete.AthleteRigBuilder.SeatOnGround(runnerRoot, WorldRuntimeEnhancer.TrackSurfaceY);
            _runnerStartLocalPosition = runnerRoot.localPosition;
            _runnerStartLocalRotation = runnerRoot.localRotation;
        }
    }

    private void Start()
    {
        _state = WorldGameStateStore.Load();
        EnsureDailyChallenge(_state);
        CareerProgressionService.EnsureSeasonCalendar(_state);
        SponsorContractService.EnsureBestAvailableContract(_state);
        WorldGameStateStore.Save(_state);
        UnityPerformanceBootstrap.Apply();
        // Tělo i oblečení podle herního stavu (šatník + případný starý avatar).
        RunCyra.Athlete.AthleteRigBuilder.ApplyStateAppearance(_state);
        bool _isFemaleAthlete = string.Equals(_state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        WorldRuntimeEnhancer.EnhanceStadium(StadiumRoot, _state.focusEvent, _isFemaleAthlete);
        WireFieldVFXAnchors(_state.focusEvent);
        ApplyStadiumVisuals();
        // Bake environment reflections now the bowl geometry exists. Component Start
        // order is undefined, so the lighting director may have baked an empty bowl
        // first; this guarantees the final probe captures the built stadium.
        {
            var lightingDirector = GetComponent<RunCyra.Stadium.StadiumLightingDirector>();
            if (lightingDirector != null) lightingDirector.RefreshReflectionProbe();
        }
        // Spin up the GPU-instanced crowd (up to tens of thousands of billboard
        // spectators with live cheer/waves). It was only ever created by the editor
        // RaceSceneBuilder, never at runtime — so the shipped game showed only the
        // sparse primitive decoration crowd. Wire it here, centred on the bowl.
        if (RunCyra.Stadium.CrowdSimulator.Instance == null)
        {
            var crowdGo = new GameObject("CrowdSimulator");
            crowdGo.transform.SetParent(transform, false);
            // The bowl is centred on the track's centre, which is the midpoint of
            // the oval — not the midpoint of the home straight.
            crowdGo.transform.position = new Vector3(
                TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ);
            var crowdSim = crowdGo.AddComponent<RunCyra.Stadium.CrowdSimulator>();
            crowdSim.stadiumTier = Mathf.Clamp(_state != null ? _state.stadiumTier : 2, 1, 5);
            // Same bowl the terraces are built from, so the spectators sit on the
            // rows rather than hovering in front of or behind them.
            crowdSim.bowlSpec = StadiumBowlSpec.ForTier(crowdSim.stadiumTier);
        }
        ApplyDisciplineProfile(_state);
        PrepareMeetConditions();
        _raceAudio?.Initialize(_weatherLabel, presentationAssets != null ? presentationAssets.audioBank : null);
        _audioSvc?.SetWeatherLoop(_weatherLabel);
        _postProcessing?.Initialize(_weatherLabel, _state?.qualityPreset ?? 1);
        PrimeRunnerParts();
        BuildHud();
        ApplyRunnerStyle(_state);
        BuildRaceActors();
        BuildRunnerVisualEffects();
        ApplyPresentationAssets();
        UpdateHudMetrics(0f, 0f, "Ready lane");
        UpdatePerformanceBars(0f, 0f, 1f);
        UpdateRaceCamera(true);

        // Initialize player rig solvers with loaded genetic profile
        if (_proceduralAnimation != null)
        {
            var go = _proceduralAnimation.gameObject;
            var bioSolver = go.GetComponent<RunCyra.Athlete.MetabolicBioSolver>();
            if (bioSolver == null)
            {
                bioSolver = go.AddComponent<RunCyra.Athlete.MetabolicBioSolver>();
            }
            bioSolver.LoadGeneticProfile(_state);

            var muscleSolver = go.GetComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>();
            if (muscleSolver == null)
            {
                muscleSolver = go.AddComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>();
            }
            muscleSolver.LoadGeneticProfile(_state);

            var synergySolver = go.GetComponent<RunCyra.Athlete.GearSynergySolver>();
            if (synergySolver == null)
            {
                synergySolver = go.AddComponent<RunCyra.Athlete.GearSynergySolver>();
            }
            synergySolver.EvaluateSynergies(_state);

            var dragSolver = go.GetComponent<RunCyra.Stadium.WindTunnelDragSolver>();
            if (dragSolver == null)
            {
                dragSolver = go.AddComponent<RunCyra.Stadium.WindTunnelDragSolver>();
            }
        }

        if (_bridge != null)
        {
            _bridge.SendToFlutterRaw("{\"type\":\"stadium_ready\"}");
        }
    }

    private void OnDestroy()
    {
        if (Instance == this)
        {
            Instance = null;
        }

        Time.timeScale = 1f;
    }

    private void Update()
    {
        if (Input.GetKeyDown(KeyCode.Escape) && _raceSequenceActive)
        {
            TogglePause();
        }

        if (_running)
        {
            HandleRaceInput();
        }

        if (_replayPlaying)
        {
            UpdateReplayPlayback();
        }

        if (!_replayPlaying && (!_running || _raceFinished))
        {
            _finishPresentationTime += _raceFinished ? Time.unscaledDeltaTime : 0f;
            UpdateRaceCamera(false);
        }
    }

    public void ApplyBootstrap(FlutterUnityBridge.WorldBootstrap bootstrap)
    {
        if (bootstrap == null)
        {
            return;
        }

        _state = WorldGameStateStore.Load();
        _state.athleteName = bootstrap.athleteName;
        _state.focusEvent = bootstrap.focusEvent;
        _state.raceStrategy = bootstrap.raceStrategy;
        _state.runnerGender = bootstrap.runnerGender;
        _state.runnerKitKey = bootstrap.runnerKitKey;
        _state.runnerKitColorValue = bootstrap.runnerKitColorValue;
        _state.energy = bootstrap.energy;
        _state.morale = bootstrap.morale;
        _state.form = bootstrap.form;
        CareerProgressionService.EnsureSeasonCalendar(_state);
        SponsorContractService.EnsureBestAvailableContract(_state);
        WorldGameStateStore.Save(_state);
        ApplyRunnerStyle(_state);
        ApplyDisciplineProfile(_state);
        PrimeRunnerParts();
        UpdateHudLabels();
        UpdateHudMetrics(0f, 0f, "Ready lane");
        SetStatus($"{_state.athleteName} ready for {_currentDiscipline?.Name ?? _state.focusEvent}");
        InitCinematicAndOverlay();
        UpdateRaceCamera(true);
    }

    public void StartRace()
    {
        if (_raceSequenceActive)
        {
            return;
        }

        if (RunCyra.Athlete.AthleteSplatterController.Instance != null)
        {
            RunCyra.Athlete.AthleteSplatterController.Instance.ResetMud();
        }

        StartCoroutine(RaceRoutine());
    }

    /// <summary>
    /// Called by LongJumpDisciplineService / TripleJumpDisciplineService after each attempt.
    /// Tracks valid/foul counts for the end-of-race challenge evaluation.
    /// </summary>
    public void RecordJumpAttempt(bool isFoul)
    {
        if (isFoul) _hadFoulAttempt = true;
        else        _validJumpAttempts++;
    }

    /// <summary>
    /// Full wiring point for a completed Long Jump or Triple Jump attempt.
    /// Call this after evaluating the jump with LongJumpDisciplineService.CalculateJump()
    /// or TripleJumpDisciplineService.CalculateJump().
    ///
    /// Handles:
    ///   – Tracking valid/foul counts for challenge evaluation
    ///   – Recording on FieldEventScoreboardService (6-attempt display board)
    ///   – Triggering jump animation sequence on the runner rig
    ///   – Driving crowd reaction (CrowdSimulator)
    ///   – Updating the race HUD (attempt label + session best)
    ///   – Sending a "field_attempt_result" Flutter bridge event with the full scoreboard
    ///
    /// <paramref name="attemptNumber"/> is 1-based (1–6).
    /// <paramref name="distance"/> is metres; 0 if foul.
    /// </summary>
    public void OnFieldAttemptCompleted(int attemptNumber, float distance, float wind,
        bool isFoul, bool isPB = false, bool isWR = false, float overhangMm = 0f)
    {
        // Apply stride adjustment penalty (stretch penalty reducing final distance)
        if (_penalizedTakeoffAngle && !isFoul && distance > 0f)
        {
            distance = Mathf.Round(distance * 0.95f * 100f) / 100f;
            _penalizedTakeoffAngle = false;
        }

        // Track valid/foul counts for challenge evaluation
        RecordJumpAttempt(isFoul);

        // Record on the 6-attempt display board
        FieldEventScoreboardService.RecordPlayerAttempt(attemptNumber, distance, wind, isFoul, _state);

        // Record Olympic tournament round attempt
        OlympicDisciplineTournamentEngine.Instance?.RecordAttempt(distance, isFoul);

        // Trigger jump animation sequence on the runner rig (Long Jump vs Triple Jump)
        if (_proceduralAnimation != null)
        {
            var eventName = _currentDiscipline?.Name ?? (_state != null ? _state.focusEvent : string.Empty);
            var norm = (eventName ?? string.Empty).ToLowerInvariant();
            if (norm.Contains("high") || norm == "hj")
            {
                _proceduralAnimation.TriggerHighJumpSequence();
            }
            else if (norm.Contains("vault") || norm == "pv")
            {
                _proceduralAnimation.TriggerPoleVaultSequence();
            }
            else if (norm.Contains("javelin") || norm == "jt")
            {
                _proceduralAnimation.TriggerJavelinThrowSequence();
            }
            else if (norm.Contains("shot") || norm.Contains("put") || norm == "sp")
            {
                _proceduralAnimation.TriggerShotPutSequence();
            }
            else if (norm.Contains("triple") || norm == "tj")
            {
                _proceduralAnimation.isTripleJumper = true;
                _proceduralAnimation.TriggerTripleJumpSequence();
            }
            else
            {
                _proceduralAnimation.isTripleJumper = false;
                _proceduralAnimation.TriggerJumpSequence();
            }
        }

        // Advance the broadcast camera director to the landing phase so the
        // FlightArcWide hold ends and cuts to LandingPitClose.
        _broadcastCam?.OnFieldAttemptLanded(isFoul, isPB, distance);

        // Audio: landing thud / foul buzzer / PB fanfare
        _audioSvc?.PlayFieldAttemptResult(isFoul, isPB, isWR);
        RunCyra.Bridge.FlutterBridgeController.SendHaptic(isFoul ? "error" : (isPB || isWR ? "success" : "medium"));

        // VFX: sand explosion (pit landing) or foul plasticine mark at board
        var vfx = RunCyra.VFX.RaceVFXController.Instance;
        if (vfx != null)
        {
            if (isFoul) vfx.OnFieldFoul();
            else        vfx.OnFieldSandLanding(isPB, isWR);
        }

        // Realism: sand footprint deformation or foul blinking red line
        var disciplineName = _currentDiscipline?.Name ?? (_state != null ? _state.focusEvent : string.Empty);
        bool isTJEvent = string.Equals(disciplineName, "TJ", System.StringComparison.OrdinalIgnoreCase) ||
                         string.Equals(disciplineName, "Triple Jump", System.StringComparison.OrdinalIgnoreCase);

        if (isFoul)
        {
            WorldRuntimeEnhancer.SpawnFoulWarningIndicator(isTJEvent);
        }
        else if (distance > 0f)
        {
            WorldRuntimeEnhancer.SpawnSandLandingImprint(distance, isTJEvent);
        }

        // Achievement milestone checks for field event distances
        if (!isFoul && distance > 0f && _state != null)
            CheckFieldEventAchievements(_state, distance);

        // Crowd reacts to the jump outcome
        float sessionBest = FieldEventScoreboardService.GetPlayerBoard().bestMark;
        RunCyra.Stadium.CrowdSimulator.Instance?.TriggerFieldEventAttemptReaction(
            distance, isFoul, isPB, isWR, sessionBest);

        // HUD: attempt result overlay + session-best readout
        _hudController?.ShowFieldEventAttempt(
            _currentDiscipline?.Cue ?? "Jump",
            distance, attemptNumber,
            FieldEventScoreboardService.MaxAttempts, isFoul);

        if (isFoul)
        {
            _hudController?.SetSplits($"FOUL | +{overhangMm:0.1}mm over");
        }
        else if (overhangMm < 0f)
        {
            _hudController?.SetSplits($"VALID | {-overhangMm:0.1}mm board clearance");
        }
        _hudController?.SetFieldSessionBest(sessionBest,
            _eventPersonalBest > 0f && sessionBest > _eventPersonalBest);

        if (_broadcastHudLayout.rootPanel != null)
        {
            RaceBroadcastHudService.UpdateFieldAttemptPanel(ref _broadcastHudLayout, attemptNumber, FieldEventScoreboardService.MaxAttempts, sessionBest, isFoul);
            if (isFoul)
            {
                _broadcastHudLayout.pbDeltaText.text = $"FOUL | +{overhangMm:0.1}mm over";
                _broadcastHudLayout.pbDeltaText.color = RunCyraDesignSystem.UrgencyHigh;
            }
            else
            {
                _broadcastHudLayout.pbDeltaText.text = $"VALID | {-overhangMm:0.1}mm board clearance";
                _broadcastHudLayout.pbDeltaText.color = RunCyraDesignSystem.PrestigeGold;
                
                if (_eventPersonalBest > 0f)
                {
                    RaceBroadcastHudService.UpdatePBDelta(ref _broadcastHudLayout, distance, _eventPersonalBest, true);
                }
            }
        }

        // LED scoreboard: show this attempt, then refresh session-best readout
        string athleteDisplayName = _state?.athleteName ?? "Athlete";
        _ledBoard?.ShowFieldAttempt(athleteDisplayName, attemptNumber,
            FieldEventScoreboardService.MaxAttempts, distance, wind, isFoul, isPB);
        _ledBoard?.ShowFieldSessionBest(sessionBest, attemptNumber,
            FieldEventScoreboardService.MaxAttempts,
            isBelowPersonalBest: _eventPersonalBest > 0f && sessionBest <= _eventPersonalBest);

        // Flutter bridge: per-attempt event with live scoreboard snapshot
        if (_bridge != null)
        {
            var fp = new Dictionary<string, object>
            {
                ["type"]          = "field_attempt_result",
                ["discipline"]    = _currentDiscipline?.Name ?? _state?.focusEvent ?? "Long Jump",
                ["attemptNumber"] = attemptNumber,
                ["distance"]      = distance,
                ["wind"]          = wind,
                ["windLegal"]     = wind <= 2.0f,
                ["isFoul"]        = isFoul,
                ["isPB"]          = isPB,
                ["isWR"]          = isWR,
                ["sessionBest"]   = sessionBest,
                ["attemptsLeft"]  = FieldEventScoreboardService.MaxAttempts - attemptNumber,
                ["scoreboard"]    = FieldEventScoreboardService.BuildFlutterDict(),
            };
            RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
                "field_attempt_result",
                RunCyra.Core.MiniJSONHelper.Serialize(fp));
        }

        GameLog.Log($"[StadiumRace] Field attempt {attemptNumber}: " +
                  $"{(isFoul ? "FOUL" : $"{distance:0.00}m")} wind={wind:+0.0;-0.0} " +
                  $"PB={isPB} WR={isWR} SessionBest={sessionBest:0.00}m");
    }

    public bool IsRaceActive() => _running;

    public List<Transform> GetAllRunners()
    {
        var list = new List<Transform>();
        if (runnerRoot != null) list.Add(runnerRoot);
        list.AddRange(_opponentRoots);
        return list;
    }

    private void TogglePause()
    {
        if (!_raceSequenceActive)
        {
            return;
        }

        _paused = !_paused;
        Time.timeScale = _paused ? 0f : 1f;
        SetStatus(_paused ? "Paused" : "Sprint");
        var label = _pauseButton?.transform.Find("Label")?.GetComponent<TMP_Text>();
        if (label != null)
        {
            label.text = _paused ? "Resume" : "Pause";
        }

        MobilePerformanceGovernor.SetHighActivityMode(!_paused);
    }

    private IEnumerator RaceRoutine()
    {
        _raceSequenceActive = true;
        _hudRefreshTimer = 0f;
        _lastHudElapsed = -1f;
        _lastHudDistance = -1f;
        _lastHudCue = string.Empty;
        _raceProgress = 0f;
        _tapQuality = 0.55f;
        _boostTimer = 0f;
        _tapCombo = 0;
        _bestTapCombo = 0;
        _raceInput.Reset();
        _reactionTime = 0f;
        _startInputConsumed = false;
        _peakSpeed = 0f;
        _lastMilestoneSpeed = 0f;
        _wasBehindAt50m    = false;
        _enteredFinal30m   = false;
        _placeAtStartOfFinal30m = -1;
        _validJumpAttempts = 0;
        _hadFoulAttempt    = false;
        _lastRaceReward    = null;
        _paused = false;
        _replayPlaying = false;
        _raceFinished = false;
        _countdownPresentationTime = 0f;
        _finishPresentationTime = 0f;
        _replayRecorder.Reset();
        // Playback needs the distance to place the finish dip in metres.
        _replayRecorder.RaceDistanceMetres = runDistance;
        if (_replayGhostRoot != null)
        {
            _replayGhostRoot.gameObject.SetActive(false);
        }
        _replayPlayback ??= new RaceReplayPlaybackService(_replayRecorder, _replayGhostRoot);
        _replayPlayback.Stop();
        Time.timeScale = 1f;
        OnRaceResetCinematic();
        ResetSplitTimes();
        ResetRaceActors();
        UpdateProgressFill(0f);
        UpdatePerformanceBars(0f, 0f, 1f);
        HideFinishPanel();

        if (runnerRoot != null)
        {
            ResetPlayerToStartLine();
        }
        InitGhostTrainingMode();
        InitCinematicAndOverlay();

        if (_primaryButton != null)
        {
            _primaryButton.interactable = false;
        }
        if (_backButton != null)
        {
            _backButton.interactable = false;
        }
        if (_pauseButton != null)
        {
            _pauseButton.interactable = true;
        }
        UpdateDisciplineButtons();

        runDurationSeconds = Mathf.Max(4.4f, _baseRunDurationSeconds + ComputeConditionOffset());
        _state.laneAssignment = RaceResultRulesServiceV2.DrawLane(_state, GetCurrentDisciplineData(), 0);
        _state.activeMeetId = string.IsNullOrEmpty(_state.activeMeetId) ? _state.nextMeetId : _state.activeMeetId;
        WorldGameStateStore.Save(_state);

        // Activate crowd favourite bonus when player has ≥10k fans (FanEngagementService threshold).
        RunCyra.Stadium.CrowdSimulator.Instance?.SetPlayerIsFavourite(
            FanEngagementService.IsCrowdFavourite(_state));

        // Trigger Call Room tunnel walkout and stadium acoustic expansion
        RunCyra.Stadium.CallRoomTunnelWalkoutDirector.Instance?.StartWalkoutSequence();

        // Phase 9: World Athletics TR5.2 Spike Stack Inspection & Tournament Initialization
        var discType = ResolveOlympicDisciplineType(_currentDiscipline?.Name ?? _state?.focusEvent);
        OlympicDisciplineTournamentEngine.Instance?.StartTournamentEvent(discType);
        CarbonPlateFlexAndIaafCertManager.Instance?.RunHydraulicBendingTest("Nike Air Zoom Maxfly 2", 52.4f, 19.4f);

        SetStatus("On your marks");
        UpdateStartSignalLights(0);
        _raceAudio?.QuietForStart();
        _raceAudio?.AnnounceCue("On your marks");
        UpdateHudMetrics(0f, 0f, "Set blocks");

        if (_broadcastHudLayout.rootPanel != null)
        {
            var pbVal = _eventPersonalBest > 0f ? $"{_eventPersonalBest:0.00}s" : "—";
            string bodyType = string.IsNullOrEmpty(_state.runnerBodyType) ? "sprinter" : _state.runnerBodyType;
            int speedLv  = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Speed);
            int techLv = AthleteXPService.CurrentStatLevel(_state, AthleteXPService.Stat.Technique);
            string specialties = $"{bodyType.ToUpperInvariant()} PROFILE · SPEED LV{speedLv} · TECH LV{techLv}";
            RaceBroadcastHudService.ShowAthletePreRaceCard(ref _broadcastHudLayout, _state.athleteName, "CZE", pbVal, _state.worldRank, specialties);
        }

        if (_bridge != null)
        {
            _bridge.SendToFlutterRaw($"{{\"type\":\"race_countdown\",\"value\":{Mathf.RoundToInt(countdownSeconds)}}}");
        }

        var countdown = Mathf.Max(1, Mathf.RoundToInt(countdownSeconds));
        while (countdown > 0)
        {
            SetStatus(countdown == 1 ? "Go" : countdown.ToString());
            UpdateStartSignalLights(countdown == 1 ? 2 : Mathf.Min(1, Mathf.Max(0, 3 - countdown)));
            PlayClip(_countdownClip);
            _raceAudio?.PlayUiTick();
            UpdateHudMetrics(0f, 0f, countdown == 1 ? "Drive phase" : "Hold focus");

            if (_broadcastHudLayout.rootPanel != null)
            {
                RaceBroadcastHudService.ShowCountdown(ref _broadcastHudLayout, countdown);
            }

            var segmentElapsed = 0f;
            while (segmentElapsed < 1f)
            {
                if (WasRaceInputPressed())
                {
                    yield return FalseStartRoutine();
                    yield break;
                }

                segmentElapsed += Time.deltaTime;
                _countdownPresentationTime += Time.deltaTime;
                UpdateRaceCamera(false);

                // Blend starting block crouches based on countdown state
                // When countdown is 3 or 2, we are in "On your marks" (blend 0)
                // When countdown is 1, we blend towards "Set" (blend 1) over 0.5s
                float currentSetBlend = (countdown == 1) ? Mathf.Clamp01(segmentElapsed / 0.5f) : 0f;
                UpdateStartingBlockPoses(currentSetBlend);

                yield return null;
            }
            countdown--;
        }

        SetStatus("React!");
        UpdateStartSignalLights(2);
        PlayClip(_startClip);
        if (RunCyra.Stadium.CrowdLifeAI.Instance != null)
        {
            RunCyra.Stadium.CrowdLifeAI.Instance.TriggerStarterPistolSlapback(_startClip);
        }
        RunCyra.VFX.RaceVFXController.Instance?.OnStartPistol();
        RunCyra.Stadium.CrowdSimulator.Instance?.TriggerRandomWave(85f);
        _raceAudio?.AnnounceCue("Go");
        UpdateHudMetrics(0f, 0f, "Wait for the gun");

        if (_broadcastHudLayout.rootPanel != null)
        {
            RaceBroadcastHudService.ShowReactMessage(ref _broadcastHudLayout);
        }
        var signalTime = Time.time;
        while (Time.time - signalTime < 0.48f)
        {
            if (WasRaceInputPressed())
            {
                _reactionTime = Time.time - signalTime;
                _startInputConsumed = true;
                break;
            }

            UpdateRaceCamera(false);
            yield return null;
        }

        _raceInput.SetBeatFrequency(_strideFrequency * 20.0f);

        if (_reactionTime <= 0f)
        {
            _reactionTime = 0.48f;
            _tapQuality = Mathf.Lerp(_tapQuality, 0.42f, 0.35f);
            TriggerHaptic("error");
        }
        else if (_reactionTime <= 0.16f)
        {
            _tapQuality = Mathf.Lerp(_tapQuality, 0.96f, 0.45f);
            _boostTimer = 0.20f;
            TriggerHaptic("success");
            _audioSvc?.Play(AudioEventService.AudioEventType.ButtonTap);
        }
        else if (_reactionTime <= 0.28f)
        {
            _tapQuality = Mathf.Lerp(_tapQuality, 0.78f, 0.35f);
            TriggerHaptic("light");
        }
        else
        {
            _tapQuality = Mathf.Lerp(_tapQuality, 0.50f, 0.35f);
            TriggerHaptic("warning");
        }

        if (runnerAnimator != null)
        {
            runnerAnimator.CrossFade(startStateName, 0.12f);
        }

        if (_bridge != null)
        {
            _bridge.SendToFlutterRaw("{\"type\":\"race_started\"}");
        }

        var blockSensor = RunCyra.Stadium.TracksideBroadcastEquipmentOrchestrator.EvaluateBlockSensor(
            _playerLane,
            _reactionTime * 1000f,
            Mathf.Lerp(1100f, 1550f, _tapQuality));
        GameLog.Log($"[StadiumRaceController] SIS Start Block Sensor: {blockSensor.diagnosticStatus}");
        SetStatus(blockSensor.isFalseStart ? "FALSE START!" : $"Reaction {_reactionTime:0.000}s");
        UpdateStartSignalLights(-1);
        MobilePerformanceGovernor.SetHighActivityMode(true);
        _running = true;
        OnRaceStartedCinematic();
        CellularMetabolismAtpEngine.Instance?.StartMetabolicSprint();
        _elapsed = 0f;
        _playerDistance = 0f;
        if (_isHurdleEvent && _playerHurdleJumped != null)
        {
            System.Array.Clear(_playerHurdleJumped, 0, _playerHurdleJumped.Length);
            System.Array.Clear(_playerHurdleKnocked, 0, _playerHurdleKnocked.Length);
            int hCount = _playerHurdleJumped.Length;
            for (int i = 0; i < hCount; i++)
            {
                for (int o = 0; o < 2; o++)
                {
                    _opponentHurdleKnocked[i, o] = false;
                    _opponentHurdleRollDone[i, o] = false;
                }
            }
        }

        if (_broadcastHudLayout.rootPanel != null)
        {
            RaceBroadcastHudService.HideRacePhaseMessages(ref _broadcastHudLayout);
        }

        UpdateRaceCamera(true);

        // Create the simulation engine ONCE for the whole race so biomechanics
        // state (velocity, distance, lactate accumulation) accumulates correctly.
        var profiles = GameDataProvider.Catalog?.opponents ?? new OpponentProfileData[0];
        _raceEngine = new RaceSimulationEngine(
            _state, GetCurrentDisciplineData(),
            _weatherLabel, _windMetersPerSecond,
            runDistance, runDurationSeconds, _raceInput);
        _raceEngine.FireGun();
        AmbientAudio.Instance?.PlayStarterGun();
        _raceEngine.InitialiseOpponents(profiles);
        // Sync measured reaction time into APA so its inBlocks phase matches reality
        if (_proceduralAnimation != null)
            _proceduralAnimation.reactionTimeSec = _reactionTime;

        // Pre-compute field event flag — used inside the race loop for crowd triggers
        bool _isFieldRace = _currentDiscipline != null && IsFieldDiscipline(_currentDiscipline.Name);

        // Activate In-Track Dynamic WaveLight Pacer for track running disciplines
        if (!_isFieldRace && RunCyra.Stadium.OlympicWavelightPacerEngine.Instance != null)
        {
            bool isFemaleWl = string.Equals(_state?.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
            float wrBase = WorldRecordRegistry.GetBaselineWR(_currentDiscipline?.Name ?? "100m", isFemaleWl);
            float targetWrSpeed = wrBase > 0f ? (runDistance / wrBase) : (runDistance / Mathf.Max(1f, runDurationSeconds));
            RunCyra.Stadium.OlympicWavelightPacerEngine.Instance.StartPacer(
                RunCyra.Stadium.WavelightPacingMode.WorldRecordPace,
                targetWrSpeed);
        }

        while (_raceProgress < 1f)
        {
            var dt = Time.deltaTime;
            _elapsed += dt;
            var frame = _raceEngine.Step(_elapsed, dt, _raceProgress);
            _raceProgress = frame.Progress;
            _tapQuality = _raceInput.TapQuality;
            _boostTimer = _raceInput.BoostTimer;
            _tapCombo = _raceInput.TapCombo;
            _bestTapCombo = _raceInput.BestTapCombo;
            var t = frame.Progress;
            var forward = frame.ForwardDistance;
            var instantSpeed = frame.InstantSpeed;
            _peakSpeed = Mathf.Max(_peakSpeed, instantSpeed);

            if (!_isFieldRace && RunCyra.Stadium.OlympicWavelightPacerEngine.Instance != null && RunCyra.Stadium.OlympicWavelightPacerEngine.Instance.isPacerActive)
            {
                RunCyra.Stadium.OlympicWavelightPacerEngine.Instance.UpdateRunnerOffset(forward);
            }

            // Update Athlete Facial FACS Micro-Expressions & Carbon Spike Elastic Recoil
            RunCyra.Biomechanics.AthleteFacialFACSExpressionEngine.Instance?.SetSprintPhase(t, instantSpeed);
            if (!_isFieldRace && instantSpeed > 2f)
            {
                RunCyra.Biomechanics.CarbonSpikeStressTensorEngine.Instance?.CalculateStanceDeformation(
                    instantSpeed * 125f,
                    Mathf.Clamp(instantSpeed * 2.8f, 15f, 40f));
                RunCyra.Biomechanics.AchillesViscoelasticHysteresisEngine.Instance?.MeasureTendonElastography(
                    instantSpeed * 140f);

                if (_forwardLeanDeg > 2f || (string.Equals(_currentDiscipline?.Name, "200m", StringComparison.OrdinalIgnoreCase) || string.Equals(_currentDiscipline?.Name, "400m", StringComparison.OrdinalIgnoreCase)))
                {
                    RunCyra.Biomechanics.CurveSprintingAsymmetricTorqueEngine.Instance?.EvaluateCurveSprinting(
                        _playerLane,
                        instantSpeed);
                }
            }

            // Forward lean comes from how hard the athlete is accelerating, so it
            // is measured here and eased: the body cannot change posture in a
            // frame, and the block push is over in a third of a second.
            float forwardAccel = dt > 0.0001f ? (instantSpeed - _previousInstantSpeed) / dt : 0f;
            _previousInstantSpeed = instantSpeed;
            _forwardLeanDeg = Mathf.Lerp(_forwardLeanDeg, ForwardLeanDegrees(forwardAccel),
                                         1f - Mathf.Exp(-dt * 7f));

            _lastInstantSpeed = instantSpeed;
            _playerDistance = forward;
            if (_isHurdleEvent)
            {
                EvaluateHurdleKnockdowns(forward, dt);
            }

            if (forward >= runDistance - 30f && !_enteredFinal30m)
            {
                _enteredFinal30m = true;
                _placeAtStartOfFinal30m = GetCurrentPlace();
            }

            // World Athletics Rule TR17: High-speed 500 FPS optical inner kerb tracking in bend
            if (!_isFieldRace && (_state?.laneAssignment ?? 4) <= 2 && t > 0.40f && t - dt <= 0.40f)
            {
                RunCyra.Stadium.InnerKerbLaneInfringementEngine.Instance?.TrackRunnerKerbClearance(
                    _state?.athleteName ?? "Athlete",
                    proximityMm: 8.5f,
                    touchedKerb: false);
            }

            // ── Speed milestone VFX (8 / 10 / 12 m/s thresholds, once per race) ─
            if (!frame.IsInBlocks)
            {
                const float MS8  = 8f;
                const float MS10 = 10f;
                const float MS12 = 12f;
                float nextMilestone = instantSpeed >= MS12 ? MS12
                                    : instantSpeed >= MS10 ? MS10
                                    : instantSpeed >= MS8  ? MS8  : 0f;
                if (nextMilestone > _lastMilestoneSpeed)
                {
                    _lastMilestoneSpeed = nextMilestone;
                    Vector3 athleteWS = runnerRoot != null ? runnerRoot.position : transform.position;
                    RunCyra.VFX.RaceVFXController.Instance?.OnSpeedMilestone(nextMilestone, athleteWS);
                }
            }
            // Body sway, taken from the gait's own cycle.
            //
            // These used to be sines of race PROGRESS times the discipline's
            // StrideFrequency, which is a number of cycles per race rather than a
            // cadence: over a 100 m it produced six oscillations where the athlete
            // takes forty-five strides. The result was a slow wallow running
            // against the legs. Reading the gait phase ties the sway to the steps
            // that are actually being taken.
            //
            // The vertical component is gone entirely: AthleteFootPlantIK owns the
            // body's height now, and lifting the root underneath it only gave the
            // solver something to cancel out.
            float gaitPhase = _proceduralAnimation != null
                ? _proceduralAnimation.GaitPhase
                : t * Mathf.PI * _strideFrequency;
            var sideDrive = Mathf.Sin(gaitPhase) * 0.035f;
            // The only vertical the controller still owns is the arc over a
            // hurdle; ordinary stride height belongs to the foot plant solver.
            var hurdlePhase = EvaluateHurdleClearance(forward, out var hurdleLift);
            var verticalLift = hurdleLift;
            if (runnerRoot != null)
            {
                // Follow the lane round the real oval. sideDrive is the small
                // lateral wander of a sprinting body, applied across the lane
                // rather than along world X so it still reads correctly on a bend.
                var pathPos = TrackPathPosition(_playerLane, forward, runDistance,
                                                _runnerStartLocalPosition.y + verticalLift);
                var pathFwd = TrackPathForward(_playerLane, forward, runDistance);
                var across = Vector3.Cross(Vector3.up, pathFwd);
                runnerRoot.localPosition = pathPos + across * sideDrive;
                runnerRoot.localRotation = TrackPathRotation(
                    _playerLane, forward, runDistance, instantSpeed,
                    _forwardLeanDeg * (1f - TrunkForwardShare),
                    Mathf.Sin(gaitPhase * 2f) * 2.3f);
            }
            if (runnerAnimator != null && t > 0.1f)
            {
                runnerAnimator.CrossFade(runningStateName, 0.08f);
            }
            if (_proceduralAnimation != null)
            {
                // ── AthleteProceduralAnimation path (rig-based) ────────────────────
                // Feed live biomechanics data; APA's own Update() drives all bones.
                _proceduralAnimation.SetSpeed(instantSpeed);
                _proceduralAnimation.SetFatigue(1f - frame.FatigueMultiplier);
                _proceduralAnimation.inBlocks      = frame.IsInBlocks;
                _proceduralAnimation.forwardLeanOverrideDeg = _forwardLeanDeg * TrunkForwardShare;
                _proceduralAnimation.finishLineDip =
                    DistanceToFinish(forward, runDistance)
                        <= RunCyra.Athlete.AthleteProceduralAnimation.FinishDipMetres;

                // Bend lean for the trunk, from the same physics the body is
                // banked by and the same geometry it is placed on.
                //
                // This used to be its own model: which fraction of a race was on a
                // bend was hard-coded per event as bands of progress (t < 0.25,
                // 0.5 < t < 0.75), the radius was 40 m whatever lane the athlete
                // was drawn in, and only races literally named "200m" and "400m"
                // got any. So a 400 m hurdler and an 800 m runner rounded the same
                // bends bolt upright, and a 400 m runner leaned twice — 14 degrees
                // at the root and another 13 at the trunk, for 27 where the physics
                // asks for 14.
                _proceduralAnimation.curveLean =
                    TorsoCurveLean(_playerLane, forward, runDistance, instantSpeed);
                
                // Dynamically feed hurdle clearance phase to APA for realistic lead/trail leg sweeps
                if (hurdlePhase >= 0f)
                {
                    _proceduralAnimation.isClearingHurdle = true;
                    _proceduralAnimation.hurdleClearancePhase = hurdlePhase;
                }
                else
                {
                    _proceduralAnimation.isClearingHurdle = false;
                }

                // isHurdler is set once in ApplyDisciplineProfile — no per-frame assignment needed
                // During the drive phase the athlete works at near-maximal effort even
                // before speed peaks — override so breathing and shoulder tension fire early.
                if (t < 0.12f)
                    _proceduralAnimation.SetEffort(Mathf.Lerp(0.85f, 0.70f, t / 0.12f));
                // Preserve root lean override for blocks: APA handles bones, controller
                // still owns the root Transform rotation for the deep forward lean.
                if (frame.IsInBlocks && runnerRoot != null)
                    runnerRoot.localRotation = StartLineFacing()
                        * Quaternion.Euler(_leanDegrees * 1.4f, 0f, 0f);
                // Hurdle clearance: ApplyHurdlePose drives the controller's named children;
                // when APA is present we skip it to avoid conflicting with APA bone writes.
            }
            else if (frame.IsInBlocks)
            {
                // ── Fallback: name-based procedural pose ───────────────────────────
                ApplyProceduralPose(0f);
                if (runnerRoot != null)
                    runnerRoot.localRotation = StartLineFacing()
                        * Quaternion.Euler(_leanDegrees * 1.4f, 0f, 0f); // deep block lean
            }
            else if (hurdlePhase >= 0f)
            {
                ApplyHurdlePose(hurdlePhase);
            }
            else
            {
                ApplyProceduralPose(t);

                // --- Takeoff Stride Adjustment Solver ---
                if (_isFieldRace && _proceduralAnimation != null)
                {
                    if (t >= 0.72f && t < 0.95f)
                    {
                        if (_tapQuality < 0.50f)
                        {
                            // Player has poor rhythm: trigger stride stutter or stretch
                            string adjType = (_elapsed % 0.6f > 0.3f) ? "stutter" : "stretch";
                            _proceduralAnimation.ApplyStrideAdjustment(adjType);
                            
                            if (adjType == "stutter")
                            {
                                instantSpeed *= 0.88f; // 12% speed penalty
                            }
                            else
                            {
                                _penalizedTakeoffAngle = true;
                            }
                        }
                        else
                        {
                            _proceduralAnimation.ApplyStrideAdjustment("normal");
                            _penalizedTakeoffAngle = false;
                        }
                    }
                    else if (t >= 0.95f)
                    {
                        _proceduralAnimation.ApplyStrideAdjustment("normal");
                    }
                }
            }
            if (RunCyra.Stadium.WindTunnelDragSolver.Instance != null && _proceduralAnimation != null)
            {
                float relWind = instantSpeed - _windMetersPerSecond;
                float leanAngle = _proceduralAnimation.LeanAngle;
                float gearModifier = RunCyra.Athlete.GearSynergySolver.Instance != null ? RunCyra.Athlete.GearSynergySolver.Instance.airDragMultiplier : 1.0f;
                bool hasAero = RunCyra.Athlete.GearSynergySolver.Instance != null && RunCyra.Athlete.GearSynergySolver.Instance.hasAeroSynergy;
                RunCyra.Stadium.WindTunnelDragSolver.Instance.SolveDragForce(relWind, leanAngle, gearModifier, hasAero);
            }
            UpdateHudMetrics(_elapsed, forward, BuildRaceCue(t, forward));
            RecordSplits(t);
            UpdatePerformanceBars(t, instantSpeed, frame.FatigueMultiplier);
            UpdateRaceActors(t);
            UpdateRunnerVisualEffects(t, instantSpeed);
            bool inputTapped = (_raceInput != null && _raceInput.PendingHaptic != RaceInputModel.HapticType.None) || _boostTimer > 0f;
            bool leanActive = _forwardLeanDeg > 4f || (_proceduralAnimation != null && _proceduralAnimation.finishLineDip);
            _replayRecorder.Capture(_elapsed, t, runnerRoot, instantSpeed, _tapQuality, inputTapped, _tapQuality, leanActive);
            SyncGhostPlayback(_elapsed, forward, dt);
            // For field events the "on PB pace" signal is meaningless during the approach run
            // (no distance measured yet) — keep crowd in neutral/anticipatory state (onPBPace=true).
            bool _crowdOnPBPace = _isFieldRace || _eventPersonalBest <= 0f || _elapsed < _eventPersonalBest;
            _raceAudio?.SetCrowdState(t, _crowdOnPBPace, GetCurrentPlace());
            _raceAudio?.PlayStride(_elapsed, instantSpeed, _tapQuality);
            // Breathing fatigue uses real biomechanical lactate proxy from the engine,
            // not a crude progress curve. At t < 0.45 always some breath, rising with fatigue.
            _raceAudio?.PlayBreathing(_elapsed, Mathf.Max(Mathf.Clamp01(t * 0.4f), 1f - frame.FatigueMultiplier));
            _postProcessing?.SetRaceIntensity(t, true, _state?.qualityPreset ?? 1);

            // Crowd roar VFX and simulated crowd cheer state
            if (t > 0.05f)
            {
                // For field events, keep crowd cheering through the approach run (no distance yet).
                bool onPBPace = _isFieldRace || (_eventPersonalBest > 0f && _elapsed < _eventPersonalBest * t);
                float crowdBase    = Mathf.Lerp(0.15f, 0.5f, t);        // grows through race
                float pbBoost      = onPBPace ? 0.45f : 0f;
                float finishSurge  = t > 0.85f ? (t - 0.85f) / 0.15f * 0.4f : 0f;
                float crowdIntensity = Mathf.Clamp01(crowdBase + pbBoost + finishSurge);
                RunCyra.VFX.RaceVFXController.Instance?.OnCrowdRoar(crowdIntensity);
                // Drive crowd billboard cheer state from race progress
                RunCyra.Stadium.CrowdSimulator.Instance?.UpdateFromRaceProgress(t, onPBPace);
            }
            // Field event (LJ/TJ/HJ/PV): crowd clapping rhythm builds during the approach run.
            if (_isFieldRace && t > 0.12f && t - dt <= 0.12f)
            {
                string discName = _currentDiscipline?.Name ?? _state?.focusEvent ?? string.Empty;
                bool isJump = discName.IndexOf("JUMP", System.StringComparison.OrdinalIgnoreCase) >= 0 ||
                              discName.IndexOf("VAULT", System.StringComparison.OrdinalIgnoreCase) >= 0 ||
                              discName == "HJ" || discName == "PV" || discName == "LJ" || discName == "TJ";
                if (isJump)
                {
                    float remainingRunupSec = Mathf.Max(1.0f, (0.95f - t) * runDurationSeconds);
                    RunCyra.Stadium.CrowdSimulator.Instance?.StartRhythmicFieldClap(remainingRunupSec);
                }
            }
            // Field event (LJ/TJ): crowd buzz builds as the approach run reaches the board.
            // Triggers once when the athlete crosses 82 % of the approach distance.
            if (_isFieldRace && t > 0.82f && t - dt <= 0.82f)
            {
                RunCyra.Stadium.CrowdSimulator.Instance?.ResetForNextFieldAttempt();
                RunCyra.Stadium.CrowdSimulator.Instance?.TriggerFieldEventApproachAnticipation();
                // Hand control to the field-event camera director (approach → takeoff → arc → pit)
                _broadcastCam?.StartFieldEventApproach(_currentDiscipline?.Name ?? _state?.focusEvent ?? string.Empty);
                // Start looped approach footsteps (stopped at board by the 95% trigger below)
                _audioSvc?.StartFieldRunupLoop();
            }
            // Final strides approaching the board (~95%): tension spike + board hit sound
            if (_isFieldRace && t > 0.95f && t - dt <= 0.95f)
            {
                RunCyra.Stadium.CrowdSimulator.Instance?.StopRhythmicFieldClap();
                RunCyra.Stadium.CrowdSimulator.Instance?.TriggerFieldEventBoardAnticipation();
                _audioSvc?.StopLoop();
                _audioSvc?.PlayFieldBoardHit();
                RunCyra.VFX.RaceVFXController.Instance?.OnFieldBoardHit();
            }

            // Photo finish: automatic slow-motion on tight finish crossing
            if (!_isFieldRace && t >= 0.95f && t < 1.0f)
            {
                bool isTightFinish = false;
                for (int i = 0; i < _opponentLanes.Count && i < _opponentDurations.Count; i++)
                {
                    if (i < _opponentCountsForPlace.Count && _opponentCountsForPlace[i])
                    {
                        float oppDur = runDurationSeconds * Mathf.Max(0.7f, _opponentDurations[i]);
                        if (Mathf.Abs(runDurationSeconds - oppDur) <= 0.12f)
                        {
                            isTightFinish = true;
                            break;
                        }
                    }
                }
                if (isTightFinish && Time.timeScale > 0.3f)
                {
                    Time.timeScale = 0.22f;
                    Time.fixedDeltaTime = 0.02f * Time.timeScale;
                }
            }

            UpdateProgressFill(t);
            UpdateRaceCamera(false);
            yield return null;
        }

        Time.timeScale = 1.0f;
        Time.fixedDeltaTime = 0.02f;

        if (runnerAnimator != null)
        {
            runnerAnimator.CrossFade(finishStateName, 0.12f);
        }

        _running = false;
        _raceFinished = true;
        _finishPresentationTime = 0f;
        RunCyra.Stadium.CrowdSimulator.Instance?.StopRhythmicFieldClap();
        if (RunCyra.Stadium.OlympicWavelightPacerEngine.Instance != null)
        {
            RunCyra.Stadium.OlympicWavelightPacerEngine.Instance.isPacerActive = false;
        }

        // Evaluate World Athletics Rule TR19.2: Torso-Dip Laser Timing at Finish Line
        if (!_isFieldRace && RunCyra.Stadium.LaserFinishLineTorsoDipEngine.Instance != null)
        {
            var torsoRecord = RunCyra.Stadium.LaserFinishLineTorsoDipEngine.Instance.EvaluateFinishLineCross(
                _playerDistance,
                _elapsed,
                _forwardLeanDeg);
            if (torsoRecord.timeSavedByDipSeconds > 0.001f)
            {
                GameLog.Log($"[StadiumRaceController] Torso Dip TR19.2 saved {torsoRecord.timeSavedByDipSeconds * 1000f:F1}ms! Adjusted official clock: {torsoRecord.officialClockTimeSeconds:F3}s");
                _elapsed = torsoRecord.officialClockTimeSeconds;
            }
        }
        RunCyra.Biomechanics.AthleteFacialFACSExpressionEngine.Instance?.SetSprintPhase(1.0f, 0f);
        MobilePerformanceGovernor.SetHighActivityMode(false);
        SetStatus("Finish");
        PlayClip(_finishClip);
        TriggerHaptic();
        UpdateHudMetrics(_elapsed, runDistance, "Cooldown lane");
        RecordSplits(1f);
        UpdatePerformanceBars(1f, 0f, 0f);
        UpdateRaceActors(1f);
        UpdateRunnerVisualEffects(1f, 0f);
        UpdateProgressFill(1f);
        // For field events (Long Jump / Triple Jump) the performance metric is the best
        // legal mark in metres — NOT the approach-run animation time (_elapsed, seconds).
        // Passing _elapsed to ApplyRaceProgression would compare seconds against a stored
        // distance in metres, giving wrong PB results and potentially corrupting the record.
        string _fEvN    = (_currentDiscipline?.Name ?? _state?.focusEvent ?? string.Empty).ToUpperInvariant();
        bool   _isFldEv = IsFieldDiscipline(_fEvN);
        float  _fldBest = _isFldEv ? FieldEventScoreboardService.GetPlayerBoard().bestMark : 0f;
        _lastRaceReward = ApplyRaceProgression(_isFldEv ? _fldBest : _elapsed);

        // ── Post-race body language (winner celebration / exhaustion / …) ────
        int finalPlace = _lastRaceReward?.Place ?? 1;
        if (finalPlace == 1 || (_lastRaceReward?.IsPersonalBest ?? false))
        {
            TriggerHaptic("success");
        }
        if (_proceduralAnimation != null)
        {
            _proceduralAnimation.SetPostRaceReaction(RunCyra.Athlete.PostRaceReactionService.Resolve(
                finalPlace, _proceduralAnimation.fatigue, _lastRaceReward?.IsPersonalBest ?? false));

            // Winner works the crowd: after the arms-up celebration reads, an upper-body wave
            // layers over it (legs keep the celebration bounce / victory jog).
            if (finalPlace == 1)
            {
                var ceremonyLayer = _proceduralAnimation.GetComponent<RunCyra.Athlete.AthleteActionAnimator>();
                if (ceremonyLayer == null)
                {
                    ceremonyLayer = _proceduralAnimation.gameObject.AddComponent<RunCyra.Athlete.AthleteActionAnimator>();
                    ceremonyLayer.BindFrom(_proceduralAnimation);
                }
                ceremonyLayer.Play(RunCyra.Athlete.AthleteAction.WaveToCrowd, loop: true, delaySeconds: 2.8f);
            }
        }
        if (!_isFldEv)
        {
            for (int i = 0; i < _opponentAnims.Count; i++)
            {
                var oppAnim = _opponentAnims[i];
                if (oppAnim == null || i >= _opponentCountsForPlace.Count || !_opponentCountsForPlace[i])
                {
                    continue;
                }
                bool beatPlayer = GetOpponentFinishTime(i) < _elapsed;
                oppAnim.SetPostRaceReaction(beatPlayer && finalPlace > 1
                    ? RunCyra.Athlete.PostRaceReaction.Celebration
                    : RunCyra.Athlete.PostRaceReaction.Relief);
            }

            // Victory podium ceremony on the infield (auto-destroyed with the
            // race actors when the next race is built).
            if (_dynamicRaceActorsRoot != null && _opponentCountsForPlace.Contains(true))
            {
                // The victory podium goes on the infield grass just inside the
                // finish line — for a lap race "start z + distance" would put it
                // hundreds of metres outside the stadium.
                var finishPoint = TrackPathPosition(1, runDistance, runDistance, 0f);
                var podiumPosition = new Vector3(finishPoint.x - 8.5f, 0f, finishPoint.z - 6f);
                var playerKit = _runnerKitMaterial != null ? _runnerKitMaterial.color : new Color(0.18f, 0.82f, 0.95f, 1f);
                RunCyra.Stadium.PodiumCeremonyBuilder.Build(
                    _dynamicRaceActorsRoot, podiumPosition, finalPlace, playerKit, _opponentKitColors.ToArray());
            }
        }

        // ── Evaluate race-triggered challenges ────────────────────────────────
        string meetTierForChallenges = GetMeetTierFromId(_state?.activeMeetId);
        bool isFieldEventForChallenges = _isFldEv;
        CareerController.EvaluateChallengesAfterRace(
            reactionTime:   _reactionTime,
            peakSpeed:      _peakSpeed,
            place:          _lastRaceReward?.Place ?? 1,
            isPB:           _lastRaceReward?.IsPersonalBest ?? false,
            hadFalseStart:  _falseStarts > 0,
            fansGained:     _lastRaceReward?.Fans ?? 0,
            meetTier:       meetTierForChallenges,
            bestCombo:      _bestTapCombo,
            wasBehindAt50m: _wasBehindAt50m,
            finishTime:     isFieldEventForChallenges ? _fldBest : 0f,
            isFieldEvent:   isFieldEventForChallenges,
            validJumps:     _validJumpAttempts,
            hadFoulAttempt: _hadFoulAttempt
        );

        _raceAudio?.CheerFinish(_lastRaceReward.IsPersonalBest, _lastRaceReward.Place);
        _postProcessing?.SetRaceIntensity(1f, false, _state?.qualityPreset ?? 1);
        // Lock APA into a stable post-finish state
        if (_proceduralAnimation != null)
        {
            _proceduralAnimation.inBlocks       = false;
            _proceduralAnimation.falseStartPose = false;
            _proceduralAnimation.finishLineDip  = false;
            _proceduralAnimation.SetSpeed(0f);
        }

        // ── Race-result VFX ────────────────────────────────────────────────────
        var vfx  = RunCyra.VFX.RaceVFXController.Instance;
        var rpos = runnerRoot != null ? runnerRoot.position : transform.position;
        bool isWinnerVfx = (_lastRaceReward?.Place ?? 99) == 1;
        vfx?.OnFinishLineCross(_lastRaceReward?.Place ?? 99, isWinnerVfx);
        if (isWinnerVfx)
        {
            RunCyra.Stadium.OlympicPodiumCeremonyOrchestrator.Instance?.TriggerCeremony(
                _state?.athleteName ?? "Champion",
                _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m");
        }
        // World-record-level: won with a personal best on a legal wind (gold run)
        bool isGoldRun = isWinnerVfx && (_lastRaceReward?.IsPersonalBest == true)
                         && (_lastRaceReward?.WindLegalForRecord == true);
        if (isGoldRun)
        {
            vfx?.OnWorldRecord(rpos);
            RunCyra.Stadium.OlympicEvsSuperSlowMoReplayEngine.Instance?.TriggerSuperSlowMotionReplay(
                "WORLD RECORD / GOLD RUN FINISH CONTACT",
                rpos);
        }
        else if (_lastRaceReward?.IsPersonalBest == true)
            vfx?.OnPersonalBest(rpos);
        // ── Post-race crowd celebration ────────────────────────────────────────
        CrowdReactionManager.Instance?.OnFinishLine(
            _lastRaceReward?.IsPersonalBest ?? false,
            _lastRaceReward?.Place ?? 99);
        if (isWinnerVfx)
        {
            CrowdReactionManager.Instance?.TriggerVictoryConfetti(rpos);
        }

        CrowdManager.Instance?.TriggerFinishLineExcitement();

        var crowd = RunCyra.Stadium.CrowdSimulator.Instance;
        crowd?.SetCheerState(RunCyra.Stadium.CrowdSimulator.CheerLevel.Ovation);
        if (_lastRaceReward?.Place <= 3 || _lastRaceReward?.IsPersonalBest == true)
            crowd?.TriggerRandomWave();
        // ──────────────────────────────────────────────────────────────────────

        // For field events pass the best legal mark (metres); for track pass the race time (seconds).
        ShowFinishPanel(_isFldEv ? _fldBest : _elapsed);
        if (_primaryButton != null)
        {
            _primaryButton.interactable = true;
        }
        if (_backButton != null)
        {
            _backButton.interactable = true;
        }
        if (_pauseButton != null)
        {
            _pauseButton.interactable = false;
        }
        _paused = false;
        Time.timeScale = 1f;
        _raceSequenceActive = false;
        UpdateDisciplineButtons();

        // ── Broadcast bridge event to Flutter (Item 544) ──────────────────────
        // All fields from RaceReward are unpacked so Flutter receives a complete
        // summary without needing to call back into Unity for split times, coins,
        // or coach tips.
        if (_bridge != null)
        {
            // Build meet tier string from activeMeetId
            string _meetTier = GetMeetTierFromId(_state?.activeMeetId);

            // PB improvement delta.
            // Track events: lower time = better → improvement = prevBest - elapsed (seconds saved).
            // Field events: higher distance = better → improvement = newMark - prevBest (metres gained).
            float prevBest   = _lastRaceReward?.PreviousBest ?? -1f;
            float improvement = (_lastRaceReward?.IsPersonalBest == true && prevBest > 0f)
                               ? (isFieldEventForChallenges ? _fldBest - prevBest : prevBest - _elapsed) : 0f;

            // Split arrays: send the three intermediate splits (25%/50%/75%)
            var splitTimesOut   = new List<object>();
            var splitLabelsOut  = new List<object>();
            if (_splitFractions != null && _splitTimes != null)
            {
                for (int si = 0; si < _splitFractions.Length - 1; si++)  // skip final (finish)
                {
                    if (si < _splitTimes.Length && _splitTimes[si] >= 0f)
                    {
                        splitTimesOut.Add((double)_splitTimes[si]);
                        splitLabelsOut.Add($"{(int)(_splitFractions[si] * runDistance)}m");
                    }
                }
            }

            var biomech = RunCyra.Stadium.BiomechanicalReplayAnalyzerService.AnalyzeRaceTelemetry(
                _forwardLeanDeg,
                _peakSpeed,
                runDistance,
                Mathf.Max(6, (int)(runDistance / Mathf.Max(0.5f, _strideLength))),
                78f);
            var anemometer = RunCyra.Stadium.TracksideBroadcastEquipmentOrchestrator.EvaluateWindGauge(_windMetersPerSecond);

            string discFinal = _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m";
            bool isFemScore = string.Equals(_state?.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
            double markVal = _isFldEv ? (double)_fldBest : (double)_elapsed;
            int iaafPoints = RunCyra.Disciplines.DecathlonHeptathlonScoringEngine.CalculateDisciplinePoints(
                discFinal,
                markVal,
                isFemScore);

            // Phase 9: Record Olympic Tournament Attempt & WADA ABP Anti-Doping Verification
            var discRec = OlympicDisciplineTournamentEngine.Instance?.RecordAttempt(_isFldEv ? _fldBest : _elapsed, isFoul: false);
            var passport = OlympicBiologicalPassportEngine.Instance?.ConductRandomAntiDopingTest(_state?.stadiumTier ?? 1f);
            var flexReport = CarbonPlateFlexAndIaafCertManager.Instance?.latestFlexReport;

            // Phase 10: Samozino Force-Velocity-Power Profiling & Metabolic Kinetics
            CellularMetabolismAtpEngine.Instance?.StopMetabolicSprint();
            var fvp = SprintForceVelocityProfiler.Instance;
            if (!_isFldEv && fvp != null && _splitFractions != null && _splitTimes != null)
            {
                var fvpSplits = new List<SplitTimeMeasurement>();
                for (int si = 0; si < _splitFractions.Length; si++)
                {
                    if (si < _splitTimes.Length && _splitTimes[si] > 0f)
                    {
                        fvpSplits.Add(new SplitTimeMeasurement {
                            distanceMeters = _splitFractions[si] * runDistance,
                            timeSeconds = _splitTimes[si]
                        });
                    }
                }
                if (fvpSplits.Count >= 3)
                {
                    fvp.ComputeForceVelocityProfile(fvpSplits);
                }
            }

            var waRanking = RunCyra.Career.WorldAthleticsGlobalRankingEngine.CalculateRankingScore(
                RunCyra.Career.WorldAthleticsGlobalRankingEngine.CompetitionCategory.CategoryGW_DiamondLeagueMeet,
                _lastRaceReward?.Place ?? 1,
                _isFldEv ? _fldBest : _elapsed,
                _windMetersPerSecond);

            var diamondReward = RunCyra.Career.DiamondLeagueTrophyCircuitService.CalculateMeetReward(
                _lastRaceReward?.Place ?? 1,
                isGrandFinal: false,
                currentSeasonPoints: _state?.seasonScore ?? 0);

            RunCyra.Stadium.OlympicStadiumDecibelAcousticEngine.Instance?.RegisterAcousticSurge(
                excitement01: (_lastRaceReward?.Place ?? 99) <= 3 ? 0.95f : 0.60f,
                athleteVelocityMps: _peakSpeed,
                isRhythmicClapping: _isFldEv,
                isRecordOrGold: (_lastRaceReward?.Place ?? 99) == 1 && (_lastRaceReward?.IsPersonalBest ?? false));

            var callRoomCheck = RunCyra.Career.CallRoomTechnicalInspectionEngine.ConductInspection(
                discipline: discFinal,
                spikeLengthMm: _isFldEv && (discFinal.Contains("HJ") || discFinal.Contains("JT")) ? 11.5f : 7.0f,
                pinCount: 6,
                isPyramidOrCompression: true,
                manufacturerLogoCm2: 28.5f,
                sponsorBadgeCm2: 85.0f,
                transponderActive: true);

            float rainIntensity = _weatherLabel != null && _weatherLabel.ToLowerInvariant().Contains("rain") ? 14.5f : 0f;
            var trackSurface = RunCyra.Stadium.TrackSurfacePrecipitationEngine.CalculateSurfaceState(
                rainfallIntensityMmPerHour: rainIntensity,
                runnerSpeedMps: _peakSpeed > 1f ? _peakSpeed : 10.2f,
                curveRadiusM: 36.5f + ((_state?.laneAssignment ?? 4) - 1) * 1.22f,
                isFootPlantOnPaintedLine: false);

            bool isMixedRelay = discFinal.IndexOf("mixed", StringComparison.OrdinalIgnoreCase) >= 0 || discFinal == "4x400X";
            RunCyra.MixedRelayTacticalMatrixEngine.MixedRelayRaceResult mixedRelayResult = default;
            if (isMixedRelay)
            {
                mixedRelayResult = RunCyra.MixedRelayTacticalMatrixEngine.SolveMixedRelay(
                    runnerOrder: new[] {
                        RunCyra.MixedRelayTacticalMatrixEngine.RunnerGender.Male,
                        RunCyra.MixedRelayTacticalMatrixEngine.RunnerGender.Female,
                        RunCyra.MixedRelayTacticalMatrixEngine.RunnerGender.Male,
                        RunCyra.MixedRelayTacticalMatrixEngine.RunnerGender.Female
                    },
                    individual400mTimes: new[] { 44.75f, 49.65f, 44.30f, 49.15f },
                    breaklineCutDistanceM: 100.2f,
                    incomingRankAt200m: _lastRaceReward?.Place ?? 1,
                    batonExchangePrecision: 0.94f);
            }

            bool isRoadRace = discFinal.IndexOf("marathon", StringComparison.OrdinalIgnoreCase) >= 0;
            RunCyra.MarathonRoadPacingStrategyEngine.MarathonPacingResult roadRaceResult = default;
            if (isRoadRace)
            {
                float raceDistM = discFinal.IndexOf("half", StringComparison.OrdinalIgnoreCase) >= 0
                    ? RunCyra.MarathonRoadPacingStrategyEngine.OfficialHalfMarathonDistanceM
                    : RunCyra.MarathonRoadPacingStrategyEngine.OfficialMarathonDistanceM;
                roadRaceResult = RunCyra.MarathonRoadPacingStrategyEngine.SimulateRoadRace(
                    distanceM: raceDistM,
                    targetFlatPaceMinPerKm: raceDistM > 30000f ? 2.88f : 2.74f,
                    averageCourseGrade: 0.002f,
                    athleteMassKg: 65.0f,
                    vo2MaxMlKgMin: 78.5f,
                    fuelingGramsPerHour: 60.0f,
                    isInDraftingPack: true,
                    startElevationM: 45.0f,
                    finishElevationM: 42.0f,
                    startFinishDirectDistanceM: raceDistM * 0.35f);
            }

            var wakeDraft = RunCyra.Stadium.WindTunnelAerodynamicWakeEngine.EvaluateDraftingPosition(
                new UnityEngine.Vector3(1.4f, 0.1f, 0f),
                runnerSpeedMps: _peakSpeed > 1f ? _peakSpeed : 10.2f);

            var foamDma = RunCyra.Equipment.SupercriticalFoamThermodynamicsEngine.EvaluateMidsoleThermodynamics(
                isRoadRace ? RunCyra.Equipment.SupercriticalFoamThermodynamicsEngine.ShoeDisciplineCategory.RoadMarathon : RunCyra.Equipment.SupercriticalFoamThermodynamicsEngine.ShoeDisciplineCategory.TrackSprint,
                RunCyra.Equipment.SupercriticalFoamThermodynamicsEngine.MidsolePolymerType.SupercriticalPebaxBlockCopolymer,
                forefootStackMm: isRoadRace ? 32.0f : 16.5f,
                heelStackMm: isRoadRace ? 39.5f : 19.5f,
                runnerMassKg: 65.0f,
                completedStrides: isRoadRace ? 22000 : 45,
                ambientTempCelsius: 20.0f,
                hasFullLengthCarbonPlate: true);

            var racePayload = new Dictionary<string, object>
            {
                ["type"]               = "race_finished",
                ["discipline"]         = discFinal,
                // For field events send the best legal mark (metres); for track send the race time (seconds).
                // Flutter must check isFieldEvent before interpreting this value.
                ["time"]               = _isFldEv ? _fldBest : _elapsed,
                ["iaafPoints"]         = iaafPoints,
                ["worldRankingScore"]  = waRanking.totalRankingScore,
                ["projectedWorldRank"] = waRanking.projectedWorldRank,
                ["diamondPointsWon"]   = diamondReward.pointsAwarded,
                ["diamondPrizeMoney"]  = diamondReward.prizeMoneyWonDollars,
                ["stadiumSplDba"]      = RunCyra.Stadium.OlympicStadiumDecibelAcousticEngine.Instance?.activeTelemetry?.currentSplDba ?? 65f,
                ["callRoomVerdict"]    = callRoomCheck.verdict.ToString(),
                ["callRoomCleared"]    = callRoomCheck.isClearedForTrack,
                ["callRoomDocket"]     = callRoomCheck.inspectionDocketNumber,
                ["trackWaterFilmDepthMm"] = trackSurface.surfaceWaterFilmDepthMm,
                ["mondoFrictionCoeff"] = trackSurface.dynamicMondoFrictionCoeff,
                ["curveSlipRiskPercent"] = trackSurface.curveSlipProbabilityPercent,
                ["isMixedRelay"]       = isMixedRelay,
                ["mixedRelayTotalSec"] = isMixedRelay ? mixedRelayResult.totalRelayDurationSec : 0f,
                ["isRoadRace"]         = isRoadRace,
                ["roadGapPaceMinPerKm"] = isRoadRace ? roadRaceResult.gradeAdjustedPaceMinPerKm : 0f,
                ["glycogenReservePercent"] = isRoadRace ? (100f - roadRaceResult.glycogenDepletionPercent) : 100f,
                ["hitTheWall"]         = isRoadRace && roadRaceResult.hasHitTheWall,
                ["courseRuleTR31Legal"] = isRoadRace ? roadRaceResult.courseCertification.isWorldRecordEligible : true,
                ["draftingSavingsWatts"] = wakeDraft.powerSavingsWatts,
                ["foamEnergyReturnPercent"] = foamDma.energyReturnPercentage,
                ["isShoeTR5Legal"]     = foamDma.ruleTR5Certification.isWorldAthleticsApproved,
                ["passportCertificate"]= passport != null ? passport.verificationCertificate : "WADA-ABP-PASSPORT-CLEAN-2026",
                ["isSpikeCertifiedTR5"]= flexReport != null ? flexReport.isIaafOlympicCertified : true,
                ["tournamentRound"]    = discRec != null ? discRec.roundNumber : 1,
                ["tournamentMark"]     = discRec != null ? discRec.achievedMark : (_isFldEv ? _fldBest : _elapsed),
                ["f0ForceNkg"]         = fvp != null ? fvp.f0TheoreticalMaxForceNkg : 9.45f,
                ["v0VelocityMps"]      = fvp != null ? fvp.v0TheoreticalMaxVelocityMps : 12.15f,
                ["pmaxWattsPerKg"]     = fvp != null ? fvp.pmaxMaximalPowerWkg : 28.71f,
                ["fvProfileBalancePercent"] = fvp != null ? fvp.fvProfileBalancePercent : 94.8f,
                ["bloodLactateMmolL"]  = CellularMetabolismAtpEngine.Instance?.bloodLactateMmolPerLiter ?? 1.2f,
                ["intracellularPh"]    = CellularMetabolismAtpEngine.Instance?.intracellularPh ?? 7.35f,
                ["achillesShearModulusKPa"] = AchillesViscoelasticHysteresisEngine.Instance?.activeTendon?.shearModulusKPa ?? 142.0f,
                ["achillesElasticReturnPercent"] = AchillesViscoelasticHysteresisEngine.Instance?.activeTendon?.elasticEnergyRetentionPercent ?? 95.8f,
                ["curveLeanAngleDeg"]  = CurveSprintingAsymmetricTorqueEngine.Instance?.activeCurve?.centripetalLeanAngleDeg ?? 0f,
                ["curveTimePenalty"]   = CurveSprintingAsymmetricTorqueEngine.Instance?.activeCurve?.curveTimePenaltySeconds ?? 0f,
                ["isFieldEvent"]       = _isFldEv,
                ["distance"]           = runDistance,
                ["reaction"]           = _reactionTime,
                ["falseStarts"]        = _falseStarts,
                ["peakSpeed"]          = _peakSpeed,
                ["coins"]              = _lastRaceReward?.Coins      ?? 0,
                ["fans"]               = _lastRaceReward?.Fans       ?? 0,
                ["prestige"]           = _lastRaceReward?.Prestige   ?? 0,
                ["personalBest"]       = _lastRaceReward?.IsPersonalBest ?? false,
                ["wind"]               = _windMetersPerSecond,
                ["windLegal"]          = Mathf.Abs(_windMetersPerSecond) <= 2.0f,
                ["windReadingDisplay"] = anemometer.digitalLedDisplayString,
                ["isWindLegalWR"]      = anemometer.isLegalWorldRecord,
                ["weather"]            = _weatherLabel,
                ["airDensityKgM3"]     = RunCyra.Biomechanics.AtmosphericAirDensityDragMatrix.Instance?.activeDrag?.airDensityKgM3 ?? 1.205f,
                ["aeroDragN"]          = RunCyra.Biomechanics.AtmosphericAirDensityDragMatrix.Instance?.activeDrag?.aerodynamicResistanceForceN ?? 32.0f,
                ["carbonPlateWatts"]   = RunCyra.Biomechanics.CarbonSpikeStressTensorEngine.Instance?.returnedPropulsionPowerWatts ?? 0f,
                ["lane"]               = _state?.laneAssignment      ?? 4,
                ["stadiumTier"]        = _state?.stadiumTier         ?? 1,
                ["sponsorLevel"]       = _state?.sponsorLevel        ?? 0,
                ["seasonScore"]        = _lastRaceReward?.SeasonScore  ?? 0,
                ["rankingPoints"]      = RaceResultRulesServiceV2.ComputeRankingPoints(
                                             _lastRaceReward?.Place ?? 1,
                                             _meetTier,
                                             _lastRaceReward?.IsPersonalBest ?? false,
                                             Mathf.Abs(_windMetersPerSecond) <= 2.0f),
                ["challengeCompleted"] = _lastRaceReward?.ChallengeCompleted ?? false,
                ["place"]              = _lastRaceReward?.Place       ?? 1,
                ["numRunners"]         = 8,
                ["coachTip"]           = _lastRaceReward?.CoachTip    ?? string.Empty,
                ["medal"]              = _lastRaceReward?.Medal       ?? string.Empty,
                ["rivalLeftTime"]      = _lastRaceReward?.RivalLeftTime  ?? 0f,
                ["rivalRightTime"]     = _lastRaceReward?.RivalRightTime ?? 0f,
                ["meetTier"]           = _meetTier,
                ["improvement"]        = improvement,
                ["prevBest"]           = prevBest,
                ["xpGained"]           = _lastRaceReward?.XpGained ?? 0,
                ["splits"]             = splitTimesOut,
                ["splitLabels"]        = splitLabelsOut,
                ["nationalRank"]       = _state?.nationalRank  ?? 999,
                ["worldRank"]          = _state?.worldRank     ?? 9999,
                ["bestCombo"]          = _bestTapCombo,
                ["biomechReport"]      = biomech.diagnosticReport,
                ["peakPropulsiveForceN"] = biomech.peakPropulsiveForceN,
                ["avgGroundContactMs"] = biomech.averageGroundContactMs,
                ["velocityEfficiency"] = biomech.velocityEfficiency01,
                ["statLevelUps"]       = BuildStatLevelUpsPayload(_lastRaceReward?.StatLevelUps),
                ["viralMoment"]        = _lastRaceReward?.ViralMoment  ?? false,
                ["viralReason"]        = _lastRaceReward?.ViralReason  ?? string.Empty,
                ["comebackWin"]        = _wasBehindAt50m && (_lastRaceReward?.Place ?? 99) == 1,
                ["photoFinishBase64"]  = PhotoFinishCameraSystem.Instance != null ? PhotoFinishCameraSystem.Instance.GetFinishStripBase64() : string.Empty,
                ["photoFinishLocalPath"] = PhotoFinishCameraSystem.Instance != null ? PhotoFinishCameraSystem.Instance.SaveFinishStripToLocalFile() : string.Empty,
                ["athleteMudSplatter"] = RunCyra.Athlete.AthleteSplatterController.Instance != null ? RunCyra.Athlete.AthleteSplatterController.Instance.GetMudAmount() : 0.0f,
                // Field events: attach the full 6-attempt scoreboard so Flutter can render
                // the attempt table directly from this payload without a separate request.
                ["fieldScoreboard"]    = isFieldEventForChallenges
                    ? (object)FieldEventScoreboardService.BuildFlutterDict()
                    : null,
            };
            RunCyra.Bridge.FlutterBridgeController.SendHaptic("success");
            RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
                "race_finished", RunCyra.Core.MiniJSONHelper.Serialize(racePayload));

            // ── Career narrative moment ────────────────────────────────────────
            var moment = CareerNarrativeService.GetCurrentPriorityMoment(_state, _lastRaceReward);
            if (moment != null)
            {
                RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
                    "career_narrative",
                    RunCyra.Core.MiniJSONHelper.Serialize(new Dictionary<string, object>
                    {
                        ["type"]          = "career_narrative",
                        ["narrativeType"] = moment.type     ?? string.Empty,
                        ["headline"]      = moment.headline ?? string.Empty,
                        ["body"]          = moment.body     ?? string.Empty,
                        ["ctaLabel"]      = moment.ctaLabel ?? string.Empty,
                        ["ctaZone"]       = moment.ctaZone  ?? string.Empty,
                        ["priority"]      = moment.priority,
                    }));
            }

            // ── Fan sentiment, injury risk, post-race CTA debrief ────────────
            // Send a lightweight debrief message so RaceResultScreen can show
            // fan reaction, injury risk, and contextual coaching CTAs.
            if (_state != null)
            {
                var fanExpect = FanEngagementService.BuildExpectation(_state, _meetTier);
                // For field events, pass the best mark (metres); for track, pass finish time (seconds).
                var (sentiment, fanDelta, fanNarrative) = FanEngagementService.CalculatePostRaceSentiment(
                    _state, _isFldEv ? _fldBest : _elapsed, _lastRaceReward?.Place ?? 1,
                    _lastRaceReward?.IsPersonalBest ?? false, false, fanExpect);
                var riskForecast = RunCyra.Career.InjuryRecoveryService.ForecastRisk(_state);

                // Post-race coaching tip from PostRaceDebriefService (more detailed than CoachAdvisor)
                string coachTipDebrief = PostRaceDebriefService.BuildCoachTip(
                    _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m",
                    _reactionTime, _peakSpeed, _elapsed, _bestTapCombo);

                // Contextual CTAs (e.g. "Go to Recovery Zone", "Check Rivals")
                var (ctaLabels, ctaZones) = PostRaceDebriefService.GetCTAsForResult(
                    _lastRaceReward?.IsPersonalBest ?? false,
                    (_lastRaceReward?.Place ?? 99) == 1,
                    _meetTier,
                    _state?.injuryStatus ?? "healthy");
                var ctaList = new List<object>();
                for (int ci = 0; ci < ctaLabels.Count && ci < ctaZones.Count; ci++)
                    ctaList.Add(new Dictionary<string, object>
                    {
                        ["label"] = ctaLabels[ci] ?? string.Empty,
                        ["zone"]  = ctaZones[ci]  ?? string.Empty,
                    });

                var highlights = new List<string>();
                if (_reactionTime > 0f && _reactionTime < 0.140f)
                    highlights.Add("Blesková reakce");
                if (_peakSpeed > 11.2f)
                    highlights.Add("Závratná rychlost");
                if (_bestTapCombo >= 10)
                    highlights.Add("Bezchybný rytmus");
                if (_placeAtStartOfFinal30m != -1 && (_lastRaceReward?.Place ?? 99) < _placeAtStartOfFinal30m)
                    highlights.Add("Dramatický finiš");
                if ((_lastRaceReward?.Place ?? 99) == 1)
                    highlights.Add("Vítězný sprint");
                if (_lastRaceReward?.IsPersonalBest == true)
                    highlights.Add("Překonaný rekord");

                RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
                    "race_debrief",
                    RunCyra.Core.MiniJSONHelper.Serialize(new Dictionary<string, object>
                    {
                        ["type"]           = "race_debrief",
                        ["fanSentiment"]   = FanEngagementService.GetSentimentLabel(sentiment),
                        ["fanDelta"]       = fanDelta,
                        ["fanNarrative"]   = fanNarrative       ?? string.Empty,
                        ["injuryRiskLabel"]= riskForecast.riskLabel,
                        ["injuryRiskPct"]  = riskForecast.riskPercent,
                        ["injuryWarning"]  = riskForecast.primaryWarning  ?? string.Empty,
                        ["injuryReco"]     = riskForecast.recommendation  ?? string.Empty,
                        ["coachTipDebrief"]= coachTipDebrief    ?? string.Empty,
                        ["ctas"]           = ctaList,
                        ["cinematicHighlights"] = highlights,
                    }));
            }

            // ── Sync full state to Flutter ─────────────────────────────────────
            // Reload the saved state (now includes race rewards) and broadcast
            // a state_update so CareerHubScreen coin/fan counters stay accurate.
            RunCyra.Core.AppLifecycleManager.Instance?.ReloadAndBroadcastState();
        }
    }

    public static float GetFieldDisciplineBenchmark(string eventName, bool isFemale)
    {
        var norm = (eventName ?? string.Empty).ToLowerInvariant().Trim();
        if (norm.Contains("high") || norm == "hj")
            return isFemale ? 1.75f : 2.05f;
        if (norm.Contains("vault") || norm == "pv")
            return isFemale ? 4.00f : 5.10f;
        if (norm.Contains("javelin") || norm == "jt")
            return isFemale ? 48.0f : 68.0f;
        if (norm.Contains("shot") || norm.Contains("put") || norm == "sp")
            return isFemale ? 13.5f : 16.5f;
        if (norm.Contains("discus") || norm == "dt")
            return isFemale ? 52.0f : 62.0f;
        if (norm.Contains("hammer") || norm == "ht")
            return isFemale ? 65.0f : 74.0f;
        if (norm.Contains("triple") || norm == "tj")
            return isFemale ? 11.50f : 14.50f;
        return isFemale ? 5.50f : 6.80f; // Long Jump default
    }

    private RaceProgressionResult ApplyRaceProgression(float finishTime)
    {
        _state ??= WorldGameStateStore.Load();
        CareerProgressionService.EnsureSeasonCalendar(_state);
        RaceProgressionService.ApplyMetaProgression(_state);
        _state.racesRun++;
        _eventPersonalBest = GetExistingBestTime(_state, _currentDiscipline?.Name ?? _state.focusEvent);
        var meetData = GameDataProvider.FindMeet(_state.activeMeetId);
        var rewardTable = RaceProgressionService.RewardTableForMeet(meetData);
        var disciplineData = GetCurrentDisciplineData();
        // Canonical field-event flag — declared here so it can be used both in the
        // opponentFinishTimes loop below and throughout the rest of ApplyRaceProgression.
        string _discNmUpper = (_currentDiscipline?.Name ?? _state?.focusEvent ?? string.Empty).ToUpperInvariant();
        bool _isFieldEvent  = IsFieldDiscipline(_discNmUpper);

        var opponentFinishTimes = new List<float>();
        for (var i = 0; i < _opponentDurations.Count; i++)
        {
            if (i < _opponentCountsForPlace.Count && _opponentCountsForPlace[i])
            {
                if (_isFieldEvent)
                {
                    // For field events _opponentDurations holds approach-run animation speed factors,
                    // not jump distances.  A faster approach run (factor < 1.0) means a more capable
                    // athlete who should jump FARTHER (higher distance = better).
                    // Transform: oppMark = playerMark * (2.0 − factor), where factor ∈ [0.75, 1.15].
                    // Example: player 8.12m, opponent factor 0.95 → 8.12 × 1.05 = 8.53m (opponent better).
                    //          player 8.12m, opponent factor 1.05 → 8.12 × 0.95 = 7.71m (opponent weaker).
                    float factor  = Mathf.Max(0.70f, _opponentDurations[i]);
                    float oppMark = Mathf.Clamp(finishTime * (2.0f - factor),
                                                finishTime * 0.72f, finishTime * 1.28f);
                    opponentFinishTimes.Add(oppMark);
                }
                else
                {
                    opponentFinishTimes.Add(GetOpponentFinishTime(i));
                }
            }
        }

        var result = new RaceProgressionResult();
        result.FinishTime = finishTime; // stored so CareerNarrativeService can reference the actual time
        // _discNmUpper and _isFieldEvent are declared above the opponentFinishTimes loop.
        result.Place = RaceResultRulesServiceV2.CalculatePlace(finishTime, opponentFinishTimes, _isFieldEvent);
        result.Medal = RaceProgressionService.MedalForPlace(result.Place);
        // For field events use the same inverted-factor transform applied to opponentFinishTimes
        // so that RivalLeftTime / RivalRightTime represent realistic jump distances (metres).
        if (_isFieldEvent)
        {
            float leftFactor  = _opponentDurations.Count > 0 ? Mathf.Max(0.70f, _opponentDurations[0]) : 1.0f;
            float rightFactor = _opponentDurations.Count > 1 ? Mathf.Max(0.70f, _opponentDurations[1]) : 1.0f;
            result.RivalLeftTime  = Mathf.Clamp(finishTime * (2.0f - leftFactor),  finishTime * 0.72f, finishTime * 1.28f);
            result.RivalRightTime = Mathf.Clamp(finishTime * (2.0f - rightFactor), finishTime * 0.72f, finishTime * 1.28f);
        }
        else
        {
            result.RivalLeftTime  = GetOpponentFinishTime(0);
            result.RivalRightTime = GetOpponentFinishTime(1);
        }

        float closestMargin = float.MaxValue;
        float closestOppTime = 0f;
        for (int oi = 0; oi < opponentFinishTimes.Count; oi++)
        {
            float diff = Mathf.Abs(finishTime - opponentFinishTimes[oi]);
            if (diff < closestMargin)
            {
                closestMargin = diff;
                closestOppTime = opponentFinishTimes[oi];
            }
        }

        _isLastRacePhotoFinish = !_isFieldEvent && opponentFinishTimes.Count > 0 && closestMargin <= 0.08f;
        _photoFinishMarginSeconds = closestMargin;
        _photoFinishOpponentTime = closestOppTime;
        // For field events the coaching threshold is the athlete's PB (or a sensible default)
        // rather than _baseRunDurationSeconds which is the approach-run animation time, not a distance.
        // Coaching baseline for field events: use actual PB, or a gender-appropriate club-level
        // default (women's club LJ ≈ 5.0m / TJ ≈ 10.8m; men's ≈ 7.0m / 14.0m).
        bool _isFemaleCoach = string.Equals(_state?.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        float _fieldFallback = GetFieldDisciplineBenchmark(_currentDiscipline?.Name ?? _state?.focusEvent, _isFemaleCoach);
        float coachBaselineForTip = _isFieldEvent
            ? (_eventPersonalBest > 0f ? _eventPersonalBest : _fieldFallback)
            : _baseRunDurationSeconds;
        bool _isMiddleDistanceTip = _discNmUpper == "800M" || _discNmUpper == "1500M";
        result.CoachTip = RaceSimulationService.BuildCoachTip(_reactionTime, _tapQuality, _weatherLabel, _windMetersPerSecond, finishTime, coachBaselineForTip, _isFieldEvent, _isMiddleDistanceTip);
        result.WindLegalForRecord = RaceResultRulesServiceV2.IsWindLegal(disciplineData, _windMetersPerSecond);
        var record = GetOrCreateRecord(_state, _currentDiscipline?.Name ?? _state.focusEvent);
        result.PreviousBest = record.bestTime;
        // _isFieldEvent is the canonical field-event flag declared at the top of this method.
        // Track events: lower time = better. Field events (Long Jump): higher distance = better.
        result.IsPersonalBest = result.WindLegalForRecord &&
                                (record.bestTime <= 0f ||
                                 (_isFieldEvent ? finishTime > record.bestTime : finishTime < record.bestTime));

        if (result.IsPersonalBest)
        {
            record.bestTime     = finishTime;
            record.bestReaction = _reactionTime;
            record.peakSpeed    = _peakSpeed;
            record.bestCombo    = _bestTapCombo;
            record.pbSeason     = _state.season;
            record.pbWeek       = _state.seasonWeek;
            _state.personalBestsSet++;

            if (_currentDiscipline != null)
            {
                string fileName = "pb_run_" + _currentDiscipline.Name.Replace(" ", "_") + ".json";
                string path = System.IO.Path.Combine(Application.persistentDataPath, fileName);
                _replayRecorder.SaveToJson(path);
                _pbRecorder.LoadFromJson(path);
            }
        }
        else
        {
            record.bestReaction = record.bestReaction <= 0f ? _reactionTime : Mathf.Min(record.bestReaction, _reactionTime);
            record.peakSpeed    = Mathf.Max(record.peakSpeed, _peakSpeed);
            record.bestCombo    = Mathf.Max(record.bestCombo, _bestTapCombo);
        }

        SaveCompletedRaceGhost(finishTime, result.IsPersonalBest);
        OnRaceFinishedCinematic(finishTime, result, opponentFinishTimes);

        // Update season best (tracks within current season regardless of all-time PB)
        bool isSeasonBetter = (record.seasonBestIn != _state.season)  // different season → reset
            || record.seasonBest <= 0f
            || (_isFieldEvent ? finishTime > record.seasonBest : finishTime < record.seasonBest);
        if (result.WindLegalForRecord && isSeasonBetter)
        {
            record.seasonBest   = finishTime;
            record.seasonBestIn = _state.season;
        }

        var rhythmBonus = Mathf.RoundToInt(Mathf.Clamp01(_tapQuality) * 8f);
        var reactionBonus = _reactionTime > 0f && _reactionTime <= 0.18f ? 6 : _reactionTime <= 0.28f ? 3 : 0;
        var sponsorBonus = _state.sponsorLevel * 6;
        var tierBonus = Mathf.Max(0, _state.stadiumTier - 1) * 4;
        var meetTierBonus = meetData != null ? meetData.baseCoinReward / 3 : 0;
        var legalWind = _windMetersPerSecond <= 2.0f;
        var placingBonus = result.Place <= 1 ? rewardTable?.winBonus ?? 16 : result.Place <= 3 ? rewardTable?.podiumBonus ?? 8 : 0;
        result.Coins = (rewardTable?.participationCoins ?? 12) + rhythmBonus + reactionBonus + sponsorBonus + tierBonus + meetTierBonus + placingBonus + (result.IsPersonalBest ? rewardTable?.personalBestBonus ?? 18 : 0);
        // Use FanGrowthService for richer fan computation:
        //   PB spike, viral moments, sponsor multiplier, podium streak, milestone coins.
        string meetTierForFans = GetMeetTierFromId(_state?.activeMeetId);
        var fanResult = FanGrowthService.CalculateRaceFanGain(
            _state, result.Place, RivalCount,
            meetTierForFans, result.IsPersonalBest, false /* isWR */,
            _wasBehindAt50m && result.Place == 1 /* dramaticComeback */);
        result.Fans                  = fanResult.fansGained;
        result.ViralMoment           = fanResult.viralMoment;
        result.ViralReason           = fanResult.viralReason ?? string.Empty;
        result.FansAppliedByService  = true;
        // FanGrowthService already applied fans + milestone coins to _state — see guard below.
        result.Prestige = (meetData?.basePrestigeReward ?? 0) + (result.IsPersonalBest && legalWind ? 1 : 0);
        if (result.Place <= 1)
        {
            _state.raceWins++;
            _state.goldMedals++;
            SeasonProgressionService.RecordWin(_state);    // feeds promotion logic
            SeasonProgressionService.RecordPodium(_state);
        }
        else if (result.Place == 2)
        {
            _state.silverMedals++;
            SeasonProgressionService.RecordPodium(_state);
        }
        else if (result.Place == 3)
        {
            _state.bronzeMedals++;
            SeasonProgressionService.RecordPodium(_state);
        }
        if (result.Place <= 3)
        {
            _state.podiumFinishes++;
        }

        _state.coins = Mathf.Clamp(_state.coins + result.Coins, 0, 999999);
        // FanGrowthService already applied fan gains (and milestone coins) to _state;
        // only apply manually if it was skipped (e.g. service unavailable).
        if (!result.FansAppliedByService)
            _state.fans = Mathf.Clamp(_state.fans + result.Fans, 0, 999999);
        _state.prestige = Mathf.Clamp(_state.prestige + result.Prestige, 0, 9999);
        // Evaluate sponsor upgrade AFTER prestige/fans from this race are applied,
        // so the new values are visible to the threshold check.
        SponsorContractService.EnsureBestAvailableContract(_state);
        result.SeasonScore = Mathf.RoundToInt(Mathf.Max(1f, _currentDiscipline?.DisplayDistance ?? 100f) / 10f) + (result.IsPersonalBest ? 15 : 4);
        if (CompletesDailyChallenge(finishTime))
        {
            result.ChallengeCompleted = true;
            var challengeCoinBonus = rewardTable?.dailyChallengeCoinBonus ?? 25;
            var challengeFanBonus = rewardTable?.dailyChallengeFanBonus ?? 40;
            var challengeSeasonBonus = rewardTable?.dailyChallengeSeasonScoreBonus ?? 50;
            result.Coins += challengeCoinBonus;
            result.Fans += challengeFanBonus;
            result.SeasonScore += challengeSeasonBonus;
            _state.coins = Mathf.Clamp(_state.coins + challengeCoinBonus, 0, 999999);
            _state.fans = Mathf.Clamp(_state.fans + challengeFanBonus, 0, 999999);
            _state.challengeStreak++;
            _state.dailyChallengeCompleted = true;
            AddInventory(_state, "daily_challenge_medal", 1);
        }
        else if (!string.Equals(_state.dailyChallengeEvent, _currentDiscipline?.Name, System.StringComparison.OrdinalIgnoreCase))
        {
            _state.challengeStreak = 0;
        }

        _state.seasonScore = Mathf.Clamp(_state.seasonScore + result.SeasonScore, 0, 999999);
        _state.lastCoachTip = result.CoachTip;
        _state.lastRacePlace = result.Place;
        var recoveryBonus = result.Place <= 1 ? 2 : result.Place <= 3 ? 1 : 0;
        _state.morale = Mathf.Clamp(_state.morale + (result.IsPersonalBest ? 4 : 1) + recoveryBonus, 0, 100);
        _state.energy = Mathf.Clamp(_state.energy - Mathf.Max(2, 5 - recoveryBonus), 0, 100);
        // RecordRaceHistory call moved below XP calculation so xpGained can be included.
        var meetProgress = CareerProgressionService.CompleteMeetRound(_state, result.Place, result.IsPersonalBest, result.WindLegalForRecord);
        if (meetProgress.QualifiedForNextRound)
        {
            result.Coins += rewardTable?.roundAdvanceCoinBonus ?? 6;
            _state.coins = Mathf.Clamp(_state.coins + (rewardTable?.roundAdvanceCoinBonus ?? 6), 0, 999999);
        }
        result.CoachTip = $"{result.CoachTip}\n{meetProgress.Summary}";
        AddRecentResult(_state, finishTime, result);

        result.AchievementLabel = UnlockRaceAchievements(_state, finishTime, result.IsPersonalBest);

        // Field event: check foul-free session achievement (must be after jump attempts are tallied)
        {
            string focN = (_state?.focusEvent ?? string.Empty).ToUpperInvariant();
            bool isFieldSession = IsFieldDiscipline(focN);
            if (isFieldSession) CheckFieldFoulFreeAchievement(_state);
        }

        UnlockProgressionTiers(_state);
        RaceProgressionService.ApplyMetaProgression(_state);

        // ── XP award and stat level-up detection ──────────────────────────────
        // Snapshot stat levels before applying XP so we can detect level-ups.
        int[] levBefore = new int[AthleteXPService.StatsCount];
        for (int i = 0; i < AthleteXPService.StatsCount; i++)
            levBefore[i] = AthleteXPService.CurrentStatLevel(_state, (AthleteXPService.Stat)i);

        string raceMetTier = GetMeetTierFromId(_state?.activeMeetId);

        // Apply equipment XP multiplier (wearables, championship gear, etc.)
        float equipXpMult = RunCyra.Career.EquipmentStatService.GetEquipmentStats(_state).xpMult;

        result.XpGained = AthleteXPService.ApplyRaceXP(
            _state, result.Place, 7,   // 8 runners → 7 opponents
            raceMetTier, result.IsPersonalBest, false /* WR */,
            equipXpMult);

        // Compute ranking points (same formula as SendRaceResultToFlutter uses for the bridge payload)
        result.RankingPoints = RaceResultRulesServiceV2.ComputeRankingPoints(
            result.Place, raceMetTier, result.IsPersonalBest, result.WindLegalForRecord);

        // Collect level-ups
        result.StatLevelUps = new List<(AthleteXPService.Stat stat, int newLevel)>();
        for (int i = 0; i < AthleteXPService.StatsCount; i++)
        {
            int after = AthleteXPService.CurrentStatLevel(_state, (AthleteXPService.Stat)i);
            if (after > levBefore[i])
                result.StatLevelUps.Add(((AthleteXPService.Stat)i, after));
        }

        // Record full race history entry now that XP, fans, coins, and ranking points are finalised.
        CareerProgressionService.RecordRaceHistory(
            _state, _state.activeMeetId, _state.activeRound,
            _currentDiscipline?.Name ?? _state.focusEvent, _state.laneAssignment,
            finishTime, result.WindLegalForRecord, result.IsPersonalBest,
            place:         result.Place,
            fansGained:    result.Fans,
            coinsGained:   result.Coins,
            xpGained:      result.XpGained,
            rankingPoints: result.RankingPoints);

        // ── World record check ────────────────────────────────────────────────
        // Must run after PB logic is settled and only for legal wind.
        string disciplineName = _currentDiscipline?.Name ?? _state.focusEvent ?? "100m";
        if (result.WindLegalForRecord)
        {
            bool isFemale = string.Equals(_state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
            var wrCheck   = WorldRecordRegistry.CheckAndUpdate(_state, disciplineName, finishTime, isFemale);
            if (wrCheck.isWorldRecord)
            {
                result.IsWorldRecord = true;
                // Escalate: re-classify this result as a WR-level achievement.
                // Apply bonus XP on top of the already-applied race XP.
                int wrXpBonus = AthleteXPService.ApplyRaceXP(
                    _state, result.Place, 7, raceMetTier, true /* treat as PB */, true /* isWR */,
                    RunCyra.Career.EquipmentStatService.GetEquipmentStats(_state).xpMult);
                result.XpGained += wrXpBonus;
                GameLog.Log($"[StadiumRace] WORLD RECORD: {disciplineName} {finishTime:F3}s " +
                          $"(prev {wrCheck.previousRecord:F3})");
            }
        }

        // ── Update national / world rank estimate ─────────────────────────────
        // Deterministic estimate based on finish time vs reference performance curve.
        // Only update if the new rank is better (lower number) to avoid jumping up
        // after a bad race — ranking improvement requires a genuine performance.
        bool _isFemaleAthleteRank = string.Equals(_state?.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        int newNatRank   = LeaderboardService.EstimateNationalRank(disciplineName, finishTime, _isFemaleAthleteRank);
        int newWorldRank = LeaderboardService.EstimateWorldRank(disciplineName, finishTime, _isFemaleAthleteRank);
        if (newNatRank   < _state.nationalRank)  _state.nationalRank  = newNatRank;
        if (newWorldRank < _state.worldRank)     _state.worldRank     = newWorldRank;

        // ── Submit to online leaderboard (Supabase via Flutter bridge) ────────
        // Legal-wind PBs are the standard; wind-aided times are excluded inside SubmitOnlineResult.
        LeaderboardService.SubmitOnlineResult(
            _state, disciplineName, finishTime,
            result.WindLegalForRecord, _windMetersPerSecond,
            result.Place, raceMetTier,
            isPB:          result.IsPersonalBest,
            reactionTime:  _reactionTime);

        // ── Update rival head-to-head records ─────────────────────────────────
        // Check each rival's stored PB against the player's finish time to determine
        // whether the player beat them.  A rival is considered "in the race" if their
        // PB is within 5 % of the player's base duration (plausible field).
        var rivals = RivalAthleteService.GetRivals(_state);
        foreach (var rival in rivals)
        {
            if (rival.personalBest <= 0f) continue;
            // On-day variance: track = rival runs slightly slower (+0 to +4%), field = rival jumps slightly shorter (-0 to -4%)
            float varianceFactor = Mathf.Lerp(1.00f, 1.04f, UnityEngine.Random.value);
            float rivalTime = _isFieldEvent
                ? rival.personalBest / varianceFactor    // field: divide to get slightly less distance
                : rival.personalBest * varianceFactor;   // track: multiply to get slightly slower time
            // Track: player wins if they ran faster (lower time). Field: player wins if they jumped further (higher distance).
            bool playerBeat = _isFieldEvent ? finishTime > rivalTime : finishTime < rivalTime;
            float margin    = Mathf.Abs(rivalTime - finishTime);
            // Only record as a head-to-head encounter if marks are competitive (<5% gap).
            // For field events use rival.personalBest as the denominator (distance scale ≠ time scale).
            float denominator = _isFieldEvent
                ? Mathf.Max(1f, rival.personalBest)
                : Mathf.Max(1f, _baseRunDurationSeconds);
            if (margin / denominator < 0.05f)
            {
                RivalAthleteService.RecordRaceResult(_state, rival.id, playerBeat, margin);
                // Also track global rival head-to-head in CareerStatsService counters
                CareerStatsService.RecordRivalResult(_state, playerBeat);
            }
        }

        // Update peak fans (CareerStatsService tracks all-time peak)
        CareerStatsService.BuildSnapshot(_state);   // side-effect: updates peak_fans_alltime

        // ── Seed field event scoreboard with simulated opponent marks ─────────
        // Each opponent gets one "best attempt" entry derived from their finish time
        // (which for field events represents their best distance).  This populates
        // the opponent rows on the 6-attempt board so Flutter can show a full table.
        if (_isFieldEvent)
        {
            var rng = new System.Random();
            for (int oppIdx = 0; oppIdx < Mathf.Min(7, _opponentCountsForPlace.Count); oppIdx++)
            {
                if (oppIdx >= _opponentDurations.Count) break;
                if (!_opponentCountsForPlace[oppIdx]) continue;

                // Opponent index on the scoreboard is oppIdx+1 (player is idx 0).
                int boardIdx = oppIdx + 1;

                // Field events: derive opponent mark from the player's result and their
                // relative finish position using discipline-calibrated benchmarks and scales.
                bool _isFemaleField = string.Equals(_state?.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
                float fallbackMark = GetFieldDisciplineBenchmark(_discNmUpper, _isFemaleField);
                float playerMark   = finishTime > 0.5f ? finishTime : fallbackMark;

                // Scale offsets and variances by discipline type
                float rankScale = 0.12f;
                float varScale  = 0.35f;
                if (_discNmUpper.Contains("HIGH") || _discNmUpper == "HJ")
                {
                    rankScale = 0.03f;
                    varScale  = 0.05f;
                }
                else if (_discNmUpper.Contains("VAULT") || _discNmUpper == "PV")
                {
                    rankScale = 0.08f;
                    varScale  = 0.12f;
                }
                else if (_discNmUpper.Contains("JAVELIN") || _discNmUpper == "JT")
                {
                    rankScale = 1.80f;
                    varScale  = 3.50f;
                }
                else if (_discNmUpper.Contains("SHOT") || _discNmUpper == "SP")
                {
                    rankScale = 0.45f;
                    varScale  = 0.80f;
                }
                else if (_discNmUpper.Contains("TRIPLE") || _discNmUpper == "TJ")
                {
                    rankScale = 0.25f;
                    varScale  = 0.55f;
                }

                int opponentRank   = oppIdx + 1;
                float markOffset   = result.Place > opponentRank
                    ? (result.Place - opponentRank) * rankScale           // ahead of player
                    : -(opponentRank - result.Place + 1) * (rankScale * 0.85f); // behind player
                float oppDist = Mathf.Max(0.5f, playerMark + markOffset);

                float oppWind  = Mathf.Clamp((float)(rng.NextDouble() * 4.0 - 2.0), -4f, 4f);

                // Spread across 6 attempts: best mark at attempt 1, slight variation on others
                for (int att = 1; att <= FieldEventScoreboardService.MaxAttempts; att++)
                {
                    float variance = ((float)rng.NextDouble() - 0.5f) * varScale;
                    float attDist  = att == 1
                        ? oppDist                           // best on first attempt
                        : Mathf.Max(0f, oppDist + variance);
                    bool foul = rng.NextDouble() < 0.10;   // 10% foul chance per attempt
                    float attWind = Mathf.Clamp((float)(rng.NextDouble() * 4.0 - 2.0), -4f, 4f);
                    FieldEventScoreboardService.RecordOpponentAttempt(
                        boardIdx, att, foul ? 0f : attDist, attWind, foul);
                }
            }
        }

        // Field event near-miss PB notification: schedule if session best was within reasonable threshold
        if (!result.IsPersonalBest && _state != null)
        {
            string discN = _currentDiscipline?.Name ?? _state.focusEvent ?? string.Empty;
            if (IsFieldDiscipline(discN))
            {
                var playerBoard = FieldEventScoreboardService.GetPlayerBoard();
                float sessionBest = playerBoard.bestMark;
                if (sessionBest > 0f && result.PreviousBest > 0f)
                {
                    float gap = result.PreviousBest - sessionBest;
                    float gapThreshold = (discN.ToLowerInvariant().Contains("javelin") || discN.ToLowerInvariant() == "jt") ? 1.50f : 0.25f;
                    if (gap > 0f && gap <= gapThreshold)
                        RunCyra.Core.PushNotificationService.ScheduleFieldPBNearMiss(
                            discN, sessionBest, result.PreviousBest, gap);
                }
            }
        }

        WorldGameStateStore.Save(_state);
        return result;
    }

    /// <summary>
    /// How many rivals line up against the player and are scored.
    ///
    /// A championship final has seven. This is two, because each athlete is a
    /// full rig — around fifty-five parts plus a skinned body — and the stadium
    /// already carries a crowd and a bowl. Raising it fills the empty lanes and
    /// makes a place of fourth possible, at roughly fifty-five renderers each;
    /// it is one number, and every count in the race now reads it rather than
    /// carrying its own copy. The fan model used to be told the field was seven
    /// while two athletes were on the track.
    /// </summary>
    private const int RivalCount = 2;

    /// <summary>
    /// True when this rival's position comes from the biomechanical simulation
    /// rather than from a pre-computed duration factor.
    ///
    /// Every site that draws, times or places a rival asks this, so a rival can
    /// never be drawn by one model and scored by the other.
    /// </summary>
    private IEnumerator FalseStartRoutine()
    {
        _falseStarts++;
        _raceSequenceActive = false;
        _running = false;
        MobilePerformanceGovernor.SetHighActivityMode(false);
        RunCyra.VFX.RaceVFXController.Instance?.OnFalseStart();
        CrowdReactionManager.Instance?.OnFalseStart();
        SetStatus(_falseStarts >= 2 ? "Disqualified start - reset and focus" : "False start - wait for the gun");
        UpdateHudMetrics(0f, 0f, $"False starts {_falseStarts}");

        if (_broadcastHudLayout.rootPanel != null)
        {
            if (_falseStarts >= 2)
                RaceBroadcastHudService.ShowDisqualification(ref _broadcastHudLayout);
            else
                RaceBroadcastHudService.ShowFalseStart(ref _broadcastHudLayout);
        }

        if (_bridge != null)
        {
            _bridge.SendToFlutterRaw($"{{\"type\":\"false_start\",\"count\":{_falseStarts}}}");
        }

        if (runnerRoot != null)
        {
            ResetPlayerToStartLine();
            if (_proceduralAnimation != null)
            {
                _proceduralAnimation.inBlocks       = false;
                _proceduralAnimation.falseStartPose = true;
                _proceduralAnimation.finishLineDip  = false;
            }
            else
            {
                ApplyProceduralPose(0f);
            }
        }

        yield return new WaitForSeconds(0.9f);
        // Clear false-start pose so the athlete returns to neutral / ready-in-blocks
        if (_proceduralAnimation != null)
            _proceduralAnimation.falseStartPose = false;
        if (_primaryButton != null)
        {
            _primaryButton.interactable = true;
        }
        if (_backButton != null)
        {
            _backButton.interactable = true;
        }
        if (_pauseButton != null)
        {
            _pauseButton.interactable = false;
        }
        _paused = false;
        Time.timeScale = 1f;
        UpdateDisciplineButtons();
        UpdateRaceCamera(true);
    }

    private static void TriggerHaptic(string style = "medium")
    {
        RunCyra.Bridge.FlutterBridgeController.SendHaptic(style);
        if (Application.isMobilePlatform)
        {
            Handheld.Vibrate();
        }
    }

    private void BuildHud()
    {
        WorldRuntimeEnhancer.EnsureEventSystem();

        var existingHud = GameObject.Find("StadiumHud");
        if (existingHud != null)
        {
            Destroy(existingHud);
        }

        var canvasGo = new GameObject("StadiumHud");
        var canvas = canvasGo.AddComponent<Canvas>();
        canvas.renderMode = RenderMode.ScreenSpaceOverlay;
        _hudController = canvasGo.AddComponent<RaceHudController>();
        var scaler = canvasGo.AddComponent<CanvasScaler>();
        scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
        scaler.referenceResolution = new Vector2(1920f, 1080f);
        scaler.matchWidthOrHeight = 0.6f;
        canvasGo.AddComponent<GraphicRaycaster>();
        EnsureAudioClips();
        canvasGo.AddComponent<StadiumAnnouncerSystem>();

        var panel = CreatePanel(canvasGo.transform, "HudPanel", new Color(0.04f, 0.08f, 0.12f, 0.64f));
        var panelRect = panel.GetComponent<RectTransform>();
        panelRect.anchorMin = new Vector2(0.03f, 0.69f);
        panelRect.anchorMax = new Vector2(0.31f, 0.95f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        _eventText = CreateText(panel.transform, "Event", "Campus Stadium", 22, TextAnchor.UpperLeft);
        Stretch(_eventText.rectTransform, 18f, 18f, 14f, 92f);

        _statusText = CreateText(panel.transform, "Status", "Ready", 26, TextAnchor.UpperLeft);
        Stretch(_statusText.rectTransform, 18f, 18f, 46f, 58f);

        _metricsText = CreateText(panel.transform, "Metrics", "--", 18, TextAnchor.UpperLeft);
        Stretch(_metricsText.rectTransform, 18f, 18f, 82f, 24f);

        _splitsText = CreateText(panel.transform, "Splits", "Splits --", 15, TextAnchor.UpperLeft);
        Stretch(_splitsText.rectTransform, 18f, 18f, 118f, 10f);

        var timerPanel = CreatePanel(canvasGo.transform, "TimerPanel", new Color(0.05f, 0.12f, 0.18f, 0.82f));
        var timerRect = timerPanel.GetComponent<RectTransform>();
        timerRect.anchorMin = new Vector2(0.83f, 0.83f);
        timerRect.anchorMax = new Vector2(0.96f, 0.95f);
        timerRect.offsetMin = Vector2.zero;
        timerRect.offsetMax = Vector2.zero;

        _timerText = CreateText(timerPanel.transform, "Timer", "00.00", 30, TextAnchor.MiddleCenter);
        Stretch(_timerText.rectTransform, 14f, 14f, 14f, 14f);

        var broadcastPanel = CreatePanel(canvasGo.transform, "BroadcastPanel", new Color(0.03f, 0.06f, 0.10f, 0.82f));
        var broadcastRect = broadcastPanel.GetComponent<RectTransform>();
        broadcastRect.anchorMin = new Vector2(0.33f, 0.91f);
        broadcastRect.anchorMax = new Vector2(0.67f, 0.98f);
        broadcastRect.offsetMin = Vector2.zero;
        broadcastRect.offsetMax = Vector2.zero;

        _broadcastText = CreateText(broadcastPanel.transform, "BroadcastText", "RUN CYRA TRACK SERIES", 20, TextAnchor.MiddleCenter);
        Stretch(_broadcastText.rectTransform, 18f, 18f, 8f, 8f);

        var rivalPanel = CreatePanel(canvasGo.transform, "RivalPanel", new Color(0.03f, 0.06f, 0.10f, 0.78f));
        var rivalRect = rivalPanel.GetComponent<RectTransform>();
        rivalRect.anchorMin = new Vector2(0.71f, 0.84f);
        rivalRect.anchorMax = new Vector2(0.96f, 0.91f);
        rivalRect.offsetMin = Vector2.zero;
        rivalRect.offsetMax = Vector2.zero;

        _rivalText = CreateText(rivalPanel.transform, "RivalText", "Lane story loading", 16, TextAnchor.MiddleLeft);
        Stretch(_rivalText.rectTransform, 16f, 16f, 10f, 10f);

        var lineupPanel = CreatePanel(canvasGo.transform, "LineupPanel", new Color(0.03f, 0.06f, 0.10f, 0.74f));
        var lineupRect = lineupPanel.GetComponent<RectTransform>();
        lineupRect.anchorMin = new Vector2(0.34f, 0.74f);
        lineupRect.anchorMax = new Vector2(0.66f, 0.83f);
        lineupRect.offsetMin = Vector2.zero;
        lineupRect.offsetMax = Vector2.zero;

        _lineupText = CreateText(lineupPanel.transform, "LineupText", "Introducing finalists", 17, TextAnchor.MiddleCenter);
        Stretch(_lineupText.rectTransform, 16f, 16f, 10f, 10f);

        var progressBack = CreatePanel(canvasGo.transform, "RaceProgressBack", new Color(0.02f, 0.04f, 0.06f, 0.72f));
        var progressRect = progressBack.GetComponent<RectTransform>();
        progressRect.anchorMin = new Vector2(0.24f, 0.05f);
        progressRect.anchorMax = new Vector2(0.76f, 0.072f);
        progressRect.offsetMin = Vector2.zero;
        progressRect.offsetMax = Vector2.zero;
        _progressFill = CreatePanel(progressBack.transform, "RaceProgressFill", new Color(0.18f, 0.78f, 0.94f, 0.95f));
        Stretch(_progressFill.rectTransform, 0f, 0f, 0f, 0f);
        UpdateProgressFill(0f);

        var speedBack = CreatePanel(canvasGo.transform, "SpeedBack", new Color(0.02f, 0.04f, 0.06f, 0.72f));
        var speedRect = speedBack.GetComponent<RectTransform>();
        speedRect.anchorMin = new Vector2(0.79f, 0.20f);
        speedRect.anchorMax = new Vector2(0.96f, 0.228f);
        speedRect.offsetMin = Vector2.zero;
        speedRect.offsetMax = Vector2.zero;
        _speedFill = CreatePanel(speedBack.transform, "SpeedFill", new Color(0.18f, 0.78f, 0.94f, 0.95f));
        Stretch(_speedFill.rectTransform, 0f, 0f, 0f, 0f);

        var fatigueBack = CreatePanel(canvasGo.transform, "FatigueBack", new Color(0.02f, 0.04f, 0.06f, 0.72f));
        var fatigueRect = fatigueBack.GetComponent<RectTransform>();
        fatigueRect.anchorMin = new Vector2(0.79f, 0.158f);
        fatigueRect.anchorMax = new Vector2(0.96f, 0.186f);
        fatigueRect.offsetMin = Vector2.zero;
        fatigueRect.offsetMax = Vector2.zero;
        _fatigueFill = CreatePanel(fatigueBack.transform, "FatigueFill", new Color(0.95f, 0.58f, 0.18f, 0.95f));
        Stretch(_fatigueFill.rectTransform, 0f, 0f, 0f, 0f);

        var rhythmBack = CreatePanel(canvasGo.transform, "RhythmBack", new Color(0.02f, 0.04f, 0.06f, 0.78f));
        var rhythmRect = rhythmBack.GetComponent<RectTransform>();
        rhythmRect.anchorMin = new Vector2(0.79f, 0.116f);
        rhythmRect.anchorMax = new Vector2(0.96f, 0.144f);
        rhythmRect.offsetMin = Vector2.zero;
        rhythmRect.offsetMax = Vector2.zero;
        _rhythmFill = CreatePanel(rhythmBack.transform, "RhythmFill", new Color(0.42f, 0.92f, 0.36f, 0.95f));
        Stretch(_rhythmFill.rectTransform, 0f, 0f, 0f, 0f);

        _rhythmText = CreateText(canvasGo.transform, "RhythmText", "Rhythm --", 16, TextAnchor.MiddleRight);
        var rhythmTextRect = _rhythmText.rectTransform;
        rhythmTextRect.anchorMin = new Vector2(0.79f, 0.083f);
        rhythmTextRect.anchorMax = new Vector2(0.96f, 0.108f);
        rhythmTextRect.offsetMin = Vector2.zero;
        rhythmTextRect.offsetMax = Vector2.zero;

        _hudController.Bind(_eventText, _statusText, _metricsText, _splitsText, _timerText, _progressFill, _speedFill, _fatigueFill);

        var startButton = CreateButton(panel.transform, "PrimaryButton", "Start Race", new Color(0.18f, 0.62f, 0.93f, 1f));
        var startRect = startButton.GetComponent<RectTransform>();
        startRect.anchorMin = new Vector2(0.05f, 0.06f);
        startRect.anchorMax = new Vector2(0.58f, 0.24f);
        startRect.offsetMin = Vector2.zero;
        startRect.offsetMax = Vector2.zero;
        startButton.onClick.AddListener(StartRace);
        _primaryButton = startButton;

        var backButton = CreateButton(panel.transform, "BackButton", "Back To Campus", new Color(0.18f, 0.20f, 0.26f, 1f));
        var backRect = backButton.GetComponent<RectTransform>();
        backRect.anchorMin = new Vector2(0.62f, 0.06f);
        backRect.anchorMax = new Vector2(0.95f, 0.24f);
        backRect.offsetMin = Vector2.zero;
        backRect.offsetMax = Vector2.zero;
        backButton.onClick.AddListener(() => StartCoroutine(LoadCampusAsync()));
        _backButton = backButton;

        var pauseButton = CreateButton(canvasGo.transform, "PauseButton", "Pause", new Color(0.12f, 0.16f, 0.22f, 0.88f));
        var pauseRect = pauseButton.GetComponent<RectTransform>();
        pauseRect.anchorMin = new Vector2(0.87f, 0.75f);
        pauseRect.anchorMax = new Vector2(0.96f, 0.81f);
        pauseRect.offsetMin = Vector2.zero;
        pauseRect.offsetMax = Vector2.zero;
        pauseButton.onClick.AddListener(TogglePause);
        pauseButton.interactable = false;
        _pauseButton = pauseButton;

        BuildDisciplinePanel(canvasGo.transform);
        BuildFinishPanel(canvasGo.transform);
        BuildGhostTrainingUI(canvasGo.transform);
        BuildPhotoModeUI(canvasGo.transform);
        BuildTrophyRoomUI(canvasGo.transform);

        _broadcastHudLayout = RaceBroadcastHudService.BuildBroadcastHud(canvasGo.transform);
        if (_broadcastHudLayout.replayButton != null)
            _broadcastHudLayout.replayButton.onClick.AddListener(StartFinishReplay);
        if (_broadcastHudLayout.runAgainButton != null)
            _broadcastHudLayout.runAgainButton.onClick.AddListener(StartRace);
        if (_broadcastHudLayout.returnButton != null)
            _broadcastHudLayout.returnButton.onClick.AddListener(() => StartCoroutine(LoadCampusAsync()));

        UpdateHudLabels();
        UpdateRhythmHud();
        UpdateDisciplineButtons();
    }

    private void ApplyDisciplineProfile(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        bool isFemaleAthlete = string.Equals(state?.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);

        // Gender-event correction: 110m Hurdles is a men's event (1.067 m hurdles).
        // Female athletes run 100m Hurdles (0.838 m hurdles) — redirect so the correct
        // BaseDuration, hurdle count, and clearance cues are used and no 1.095× penalty
        // is applied on top of an already-men's-calibrated profile.
        string requestedFocusEvent = state.focusEvent;
        if (isFemaleAthlete &&
            string.Equals(requestedFocusEvent, "110m Hurdles", System.StringComparison.OrdinalIgnoreCase))
        {
            state.focusEvent = "100m Hurdles";
        }

        var profile = FindDisciplineProfile(state.focusEvent);
        _currentDiscipline = profile;
        state.focusEvent = profile.Name;
        WorldGameStateStore.Save(state);
        _eventPersonalBest = GetExistingBestTime(state, profile.Name);

        runDistance = profile.TrackDistance;
        _baseRunDurationSeconds = profile.BaseDuration;

        // Gender adjustment: women run ~9.5 % slower than men across all track/hurdle events.
        // Apply a 1.095× multiplier so female athletes start from a realistic baseline:
        //   100m men 10.20s → women 11.17s  (women's WR 10.49s, ratio 1.065 ✓)
        //   400m men 46.8s  → women 51.25s  (women's WR 47.60s, ratio 1.077 ✓)
        //   400mH men 50.0s → women 54.75s  (women's WR 50.65s, ratio 1.081 ✓)
        // Exceptions:
        //   • Field events (LJ/TJ): BaseDuration drives approach-run animation, not race result
        //   • "100m Hurdles": an exclusively women's event — already calibrated to women's WR
        //   • "110m Hurdles": redirected to 100m Hurdles for female athletes (see above)
        bool isApproachRunEvent = string.Equals(profile.Name, "Long Jump",   System.StringComparison.OrdinalIgnoreCase)
                               || string.Equals(profile.Name, "Triple Jump", System.StringComparison.OrdinalIgnoreCase);
        bool isWomenOnlyEvent   = string.Equals(profile.Name, "100m Hurdles", System.StringComparison.OrdinalIgnoreCase);
        if (isFemaleAthlete && !isApproachRunEvent && !isWomenOnlyEvent)
        {
            _baseRunDurationSeconds *= 1.095f;
        }

        runDurationSeconds = _baseRunDurationSeconds;
        _strideFrequency = profile.StrideFrequency;
        _strideLength = profile.StrideLength;
        _leanDegrees = profile.LeanDegrees;
        _isHurdleEvent = profile.Hurdles;
        BuildHurdlePositions(profile);
        // Bind the race to its lane on the real oval. Sprints run the home
        // straight; anything longer runs the bends, with the stagger falling out
        // of each lane's own measure line rather than being applied by hand.
        ConfigureTrackPath(state?.laneAssignment ?? 4, runDistance, isApproachRunEvent);
        if (_isHurdleEvent)
        {
            int hCount = profile.HurdleCount;
            _playerHurdleJumped = new bool[hCount];
            _playerHurdleKnocked = new bool[hCount];
            _opponentHurdleKnocked = new bool[hCount, 2];
            _opponentHurdleRollDone = new bool[hCount, 2];
            _hurdleTransforms = new Transform[hCount, 4];
        }
        else
        {
            _playerHurdleJumped = null;
            _playerHurdleKnocked = null;
            _opponentHurdleKnocked = null;
            _opponentHurdleRollDone = null;
            _hurdleTransforms = null;
        }
        // Initialise field event scoreboard whenever the player switches to LJ or TJ.
        // BeginEvent resets all 6 attempt slots and seeds opponent boards.
        bool _isFieldEvent = string.Equals(profile.Name, "Long Jump",   System.StringComparison.OrdinalIgnoreCase) ||
                             string.Equals(profile.Name, "Triple Jump", System.StringComparison.OrdinalIgnoreCase);
        if (_isFieldEvent && state != null)
        {
            bool isFem = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
            FieldEventScoreboardService.BeginEvent(profile.Name, isFem,
                BuildFieldAthleteNames(state), state.athleteName);
        }
        // Sync isHurdler flag on APA once per discipline change — not per frame
        if (_proceduralAnimation != null)
            _proceduralAnimation.isHurdler = profile.Hurdles;
        RefreshDynamicDisciplineProps();
        UpdateDisciplineButtons();
        LoadPersonalBestReplay();
        InitGhostTrainingMode();
    }

    private static DisciplineProfile FindDisciplineProfile(string eventName)
    {
        var catalogDiscipline = GameDataProvider.FindDiscipline(eventName);
        if (catalogDiscipline != null)
        {
            return new DisciplineProfile
            {
                Name = catalogDiscipline.eventName,
                Label = catalogDiscipline.label,
                DisplayDistance = catalogDiscipline.displayDistance,
                TrackDistance = catalogDiscipline.trackDistance,
                BaseDuration = catalogDiscipline.baseDuration,
                StrideFrequency = catalogDiscipline.strideFrequency,
                StrideLength = catalogDiscipline.strideLength,
                LeanDegrees = catalogDiscipline.leanDegrees,
                Hurdles = catalogDiscipline.hurdles,
                HurdleCount = catalogDiscipline.hurdleCount,
                Cue = catalogDiscipline.cue,
            };
        }

        if (string.IsNullOrEmpty(eventName))
        {
            return DisciplineProfiles[1];
        }

        for (var i = 0; i < DisciplineProfiles.Length; i++)
        {
            var profile = DisciplineProfiles[i];
            if (string.Equals(profile.Name, eventName, System.StringComparison.OrdinalIgnoreCase) ||
                string.Equals(profile.Label, eventName, System.StringComparison.OrdinalIgnoreCase))
            {
                return profile;
            }
        }

        var normalized = eventName.ToLowerInvariant();
        // Hurdle events must be tested BEFORE the generic substring loop.
        // Without this guard "100m Hurdles" matches the flat "100m" profile and
        // "400m Hurdles" matches the flat "400m" profile — both silently lose the
        // Hurdles flag and all hurdle-clearance behaviour.
        // Abbreviated aliases (100h, 110h, 300h, 400h) are caught by the Label
        // exact-match loop above; this guard handles partial/unrecognised strings.
        if (normalized.Contains("hurdle") || normalized.Contains("hurd"))
        {
            if (normalized.Contains("400")) return DisciplineProfiles[10]; // 400m Hurdles
            if (normalized.Contains("300")) return DisciplineProfiles[8];  // 300m Hurdles
            if (normalized.Contains("100")) return DisciplineProfiles[9];  // 100m Hurdles
            return DisciplineProfiles[7];                                   // 110m Hurdles (default)
        }

        // Jump events — guard before the distance-based substring checks below.
        if (normalized.Contains("triple") || normalized == "tj")
            return DisciplineProfiles[12]; // Triple Jump
        if (normalized.Contains("long") || normalized.Contains("jump") || normalized == "lj")
            return DisciplineProfiles[11]; // Long Jump

        for (var i = 0; i < DisciplineProfiles.Length; i++)
        {
            var profile = DisciplineProfiles[i];
            if (normalized.Contains(profile.Label.ToLowerInvariant()) ||
                normalized.Contains(profile.Name.ToLowerInvariant()))
            {
                return profile;
            }
        }
        if (normalized.Contains("1500"))
        {
            return DisciplineProfiles[6];
        }
        if (normalized.Contains("800"))
        {
            return DisciplineProfiles[5];
        }
        if (normalized.Contains("400"))
        {
            return DisciplineProfiles[4];
        }
        if (normalized.Contains("300"))
        {
            return DisciplineProfiles[3];
        }
        if (normalized.Contains("200"))
        {
            return DisciplineProfiles[2];
        }
        if (normalized.Contains("60"))
        {
            return DisciplineProfiles[0];
        }

        return DisciplineProfiles[1];
    }

    private DisciplineData GetCurrentDisciplineData()
    {
        return GameDataProvider.FindDiscipline(_currentDiscipline?.Name ?? _state?.focusEvent ?? "100m");
    }

    private DisciplineInputModel GetActiveInputModel()
    {
        var data = GetCurrentDisciplineData();
        if (data?.inputModel != null && (data.inputModel.hasHurdleInput || data.inputModel.hasApproachPhase || data.inputModel.hasThrowAimPhase || data.inputModel.hasLaneChange || data.inputModel.hasRelayExchange))
        {
            return data.inputModel;
        }

        string eventName = _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m";
        return RaceInputModel.GetDisciplineConfig(eventName);
    }

    private bool IsCurrentRunWindLegal()
    {
        return RaceResultRulesServiceV2.IsWindLegal(GetCurrentDisciplineData(), _windMetersPerSecond);
    }

    /// <summary>
    /// Positions of the flights in a hurdle race, measured from the start line.
    ///
    /// They used to be spread evenly between 12 % and 88 % of the race, which put
    /// the men's first hurdle at 13.2 m of a 110 m race by luck and every later
    /// one in the wrong place — and made the three-stride rhythm between hurdles,
    /// the thing the event is actually about, impossible to hit. The certified
    /// layouts now live in TrackGeometry, next to the track they are painted on.
    /// </summary>
    private void BuildHurdlePositions(DisciplineProfile profile)
    {
        if (profile == null || !profile.Hurdles || profile.HurdleCount <= 0)
        {
            _hurdlePositions = new float[0];
            return;
        }

        if (!TrackGeometry.TryGetHurdleLayout(profile.Name, out var layout))
        {
            // Unknown hurdle event: fall back to an even spread that at least
            // leaves a run-in, rather than guessing at a certified layout.
            float first = Mathf.Max(5.5f, profile.TrackDistance * 0.12f);
            float last = Mathf.Min(profile.TrackDistance - 6f, profile.TrackDistance * 0.88f);
            _hurdlePositions = new float[profile.HurdleCount];
            for (var i = 0; i < profile.HurdleCount; i++)
            {
                _hurdlePositions[i] = Mathf.Lerp(first, last,
                    profile.HurdleCount == 1 ? 0f : i / (profile.HurdleCount - 1f));
            }
            return;
        }

        _hurdleHeight = layout.Height;
        _hurdlePositions = new float[profile.HurdleCount];
        for (var i = 0; i < profile.HurdleCount; i++)
        {
            _hurdlePositions[i] = layout.DistanceToHurdle(i);
        }
    }

    private void BuildDisciplinePanel(Transform parent)
    {
        _disciplineButtons.Clear();

        var panel = CreatePanel(parent, "DisciplinePanel", new Color(0.015f, 0.035f, 0.055f, 0.82f));
        var panelRect = panel.GetComponent<RectTransform>();
        panelRect.anchorMin = new Vector2(0.07f, 0.06f);
        panelRect.anchorMax = new Vector2(0.93f, 0.15f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = CreateText(panel.transform, "Title", "Disciplines", 18, TextAnchor.MiddleLeft);
        Stretch(title.rectTransform, 18f, 18f, 6f, 52f);

        for (var i = 0; i < DisciplineProfiles.Length; i++)
        {
            var profile = DisciplineProfiles[i];
            var button = CreateButton(panel.transform, $"Discipline{profile.Label}", profile.Label, new Color(0.12f, 0.20f, 0.30f, 0.95f));
            var rect = button.GetComponent<RectTransform>();
            var left = 0.018f + i * 0.108f;
            rect.anchorMin = new Vector2(left, 0.18f);
            rect.anchorMax = new Vector2(left + 0.095f, 0.76f);
            rect.offsetMin = Vector2.zero;
            rect.offsetMax = Vector2.zero;
            var label = button.transform.Find("Label")?.GetComponent<TMP_Text>();
            if (label != null)
            {
                label.fontSize = 16;
            }
            var disciplineName = profile.Name;
            button.onClick.AddListener(() => SelectDiscipline(disciplineName));
            _disciplineButtons.Add(button);
        }
    }

    private void SelectDiscipline(string disciplineName)
    {
        if (_raceSequenceActive)
        {
            SetStatus("Finish current race first");
            return;
        }

        _state ??= WorldGameStateStore.Load();
        _state.focusEvent = disciplineName;
        WorldGameStateStore.Save(_state);
        ApplyDisciplineProfile(_state);
        HideFinishPanel();
        UpdateHudLabels();
        UpdateHudMetrics(0f, 0f, _currentDiscipline?.Cue ?? "Ready lane");
        ResetSplitTimes();
        ResetRaceActors();
        UpdatePerformanceBars(0f, 0f, 1f);
        UpdateProgressFill(0f);
        if (runnerRoot != null)
        {
            ResetPlayerToStartLine();
            // For field events (LJ/TJ) there are no starting blocks — use standing start pose.
            bool isFieldForBlocks = _currentDiscipline != null &&
                (string.Equals(_currentDiscipline.Name, "Long Jump",   System.StringComparison.OrdinalIgnoreCase) ||
                 string.Equals(_currentDiscipline.Name, "Triple Jump", System.StringComparison.OrdinalIgnoreCase));

            // Configure and show/hide starting blocks
            var blocksCtrl = RunCyra.Race.StartingBlocksController.Instance;
            if (blocksCtrl != null) blocksCtrl.ConfigureForEvent(disciplineName);

            // Re-initialise field event scoreboard so attempt history is fresh
            if (isFieldForBlocks && _state != null)
            {
                bool isFemSel = string.Equals(_state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
                FieldEventScoreboardService.BeginEvent(disciplineName, isFemSel,
                    BuildFieldAthleteNames(_state), _state.athleteName);
            }

            if (_proceduralAnimation != null)
            {
                _proceduralAnimation.isFieldJumper  = isFieldForBlocks;
                _proceduralAnimation.inBlocks       = !isFieldForBlocks; // field athletes use standing start
                _proceduralAnimation.falseStartPose = false;
                _proceduralAnimation.finishLineDip  = false;
                _proceduralAnimation.SetJumpRunup();   // reset jump pose flags
                _proceduralAnimation.SetSpeed(0f);
                _proceduralAnimation.SetFatigue(0f);
            }
            else
            {
                ApplyProceduralPose(0f);
            }
        }
        UpdateRaceCamera(true);
    }

    private void UpdateDisciplineButtons()
    {
        if (_disciplineButtons.Count == 0)
        {
            return;
        }

        var selected = _currentDiscipline?.Name ?? "100m";
        for (var i = 0; i < _disciplineButtons.Count; i++)
        {
            var button = _disciplineButtons[i];
            if (button == null)
            {
                continue;
            }

            button.interactable = !_raceSequenceActive;
            var image = button.GetComponent<Image>();
            if (image != null)
            {
                var isSelected = string.Equals(DisciplineProfiles[i].Name, selected, System.StringComparison.OrdinalIgnoreCase);
                image.color = isSelected ? new Color(0.12f, 0.68f, 0.88f, 1f) : new Color(0.12f, 0.20f, 0.30f, 0.95f);
            }
        }
    }

    private void RefreshDynamicDisciplineProps()
    {
        if (_dynamicDisciplineRoot != null)
        {
            Destroy(_dynamicDisciplineRoot.gameObject);
        }

        var stadiumRoot = StadiumRoot;
        if (stadiumRoot == null || _currentDiscipline == null)
        {
            return;
        }

        _dynamicDisciplineRoot = new GameObject("DynamicDisciplineProps").transform;
        _dynamicDisciplineRoot.SetParent(stadiumRoot, false);
        _startSignalLights.Clear();

        // Anchors that carry the start-line and finish-line furniture. On a lap
        // race the two are in completely different parts of the stadium and the
        // start is angled across a bend, so the props hang off oriented anchors
        // rather than being laid out along world +Z.
        var startAnchor = CreatePathAnchor("StartLineAnchor", _playerLane, 0f);
        var finishAnchor = CreatePathAnchor("FinishLineAnchor", _playerLane, runDistance);

        // The finish line itself is painted on the track surface at its real
        // place; only the trackside hardware is per-race.
        CreateRuntimePrimitive(finishAnchor, PrimitiveType.Cube, "PhotoFinishBoard", new Vector3(3.95f, 1.55f, 0f), new Vector3(0.18f, 2.7f, 0.12f), new Color(0.05f, 0.07f, 0.09f, 1f));
        CreateStartPresentationStage(startAnchor, -2.6f);
        CreateStartSignalRig(startAnchor, -1.2f);
        CreateFinishPresentationStage(finishAnchor, 0.2f);

        // Split markers on the inside of the track at each quarter of the race.
        for (var i = 1; i <= 4; i++)
        {
            float covered = runDistance * i / 5f;
            var marker = CreatePathAnchor($"SplitMarkerAnchor_{i}", 1, covered);
            CreateRuntimePrimitive(marker, PrimitiveType.Cube, "SplitMarker", new Vector3(-1.1f, 0.28f, 0f), new Vector3(0.18f, 0.46f, 0.08f), new Color(0.96f, 0.72f, 0.22f, 1f));
        }

        if (_isHurdleEvent)
        {
            // Hurdles stand in the player's lane and its neighbours, at the
            // certified distances from that lane's own start line.
            var hurdleLanes = HurdleLaneSpread(_playerLane);
            for (var i = 0; i < _hurdlePositions.Length; i++)
            {
                for (var l = 0; l < hurdleLanes.Length; l++)
                {
                    _hurdleTransforms[i, l] = CreateLaneHurdle(
                        _dynamicDisciplineRoot, hurdleLanes[l], _hurdlePositions[i], i, l);
                }
            }
        }
        else if (_currentDiscipline.DisplayDistance >= 800f)
        {
            // The lap bell lives at the finish line, where the last lap is rung.
            CreateRuntimePrimitive(finishAnchor, PrimitiveType.Cube, "LapBellTable", new Vector3(-5.2f, 0.55f, -3.0f), new Vector3(1.25f, 0.16f, 0.7f), new Color(0.12f, 0.16f, 0.20f, 1f));
            CreateRuntimePrimitive(finishAnchor, PrimitiveType.Sphere, "LapBell", new Vector3(-5.2f, 0.86f, -3.0f), new Vector3(0.24f, 0.24f, 0.24f), new Color(0.95f, 0.72f, 0.18f, 1f));
        }
    }

    /// <summary>
    /// An empty transform sitting on the running path, oriented down the lane, so
    /// trackside props can be laid out in comfortable local coordinates and still
    /// end up correctly placed and rotated on a bend.
    /// </summary>
    private Transform CreatePathAnchor(string name, int lane, float distanceRun)
    {
        var anchor = new GameObject(name).transform;
        anchor.SetParent(_dynamicDisciplineRoot, false);
        anchor.localPosition = TrackPathPosition(lane, distanceRun, runDistance, 0f);
        anchor.localRotation = Quaternion.LookRotation(
            TrackPathForward(lane, distanceRun, runDistance), Vector3.up);
        return anchor;
    }

    /// <summary>Four lanes of hurdles centred on the player's lane.</summary>
    private static int[] HurdleLaneSpread(int playerLane)
    {
        var lanes = new int[4];
        int first = Mathf.Clamp(playerLane - 1, 1, TrackGeometry.LaneCount - 3);
        for (int i = 0; i < 4; i++) lanes[i] = first + i;
        return lanes;
    }

    private void BuildRaceActors()
    {
        if (_dynamicRaceActorsRoot != null)
        {
            Destroy(_dynamicRaceActorsRoot.gameObject);
        }

        _opponentRoots.Clear();
        _opponentDurations.Clear();
        _opponentLiveDistances.Clear();
        _opponentPreviousSpeeds.Clear();
        _opponentStartPositions.Clear();
        _opponentLanes.Clear();
        _opponentCountsForPlace.Clear();
        _opponentParts.Clear();
        _opponentAnims.Clear();
        _opponentDisplayNames.Clear();
        _opponentKitColors.Clear();

        var stadiumRoot = StadiumRoot;
        if (stadiumRoot == null || runnerRoot == null)
        {
            return;
        }

        _dynamicRaceActorsRoot = new GameObject("DynamicRaceActors").transform;
        _dynamicRaceActorsRoot.SetParent(stadiumRoot, false);

        var discipline = GetCurrentDisciplineData();
        var profiles = GameDataProvider.Catalog?.opponents ?? new OpponentProfileData[0];
        var simulation = new RaceSimulationEngine(_state ?? WorldGameStateStore.Load(), discipline, _weatherLabel, _windMetersPerSecond, runDistance, Mathf.Max(1f, runDurationSeconds), _raceInput);
        var finishTimes = simulation.BuildOpponentFinishTimes(profiles, _state?.laneAssignment ?? 4);
        var rivalLanes = NeighbouringLanes(_playerLane, RivalCount + 1);
        for (var i = 0; i < Mathf.Min(RivalCount, finishTimes.Count); i++)
        {
            var profile = profiles[i];
            var durationFactor = Mathf.Clamp(finishTimes[i] / Mathf.Max(1f, runDurationSeconds), 0.75f, 1.15f);
            CreateRaceAthlete(
                profile != null ? profile.displayName.Replace(" ", string.Empty) : $"RivalLane{i}",
                rivalLanes[i],
                profile != null ? profile.kitColor : (i == 0 ? new Color(0.95f, 0.22f, 0.18f, 1f) : new Color(0.95f, 0.72f, 0.16f, 1f)),
                durationFactor,
                true,
                profile
            );
        }
        CreateRaceAthlete("GhostPersonalBest", rivalLanes[RivalCount],
            new Color(0.12f, 0.90f, 1f, 0.58f), GetGhostDurationFactor(), false);
    }

    /// <summary>
    /// Lanes to draw the rivals into: the ones either side of the player first,
    /// then working outward, never reusing the player's own lane and never
    /// running off the eight-lane track.
    /// </summary>
    private static int[] NeighbouringLanes(int playerLane, int count)
    {
        var lanes = new int[count];
        int filled = 0;
        for (int spread = 1; spread <= TrackGeometry.LaneCount && filled < count; spread++)
        {
            foreach (int candidate in new[] { playerLane - spread, playerLane + spread })
            {
                if (filled >= count) break;
                if (candidate < 1 || candidate > TrackGeometry.LaneCount) continue;
                lanes[filled++] = candidate;
            }
        }
        // Degenerate track configs (fewer lanes than rivals) fall back to the
        // player's lane rather than leaving an unassigned zero.
        for (int i = 0; i < count; i++) if (lanes[i] == 0) lanes[i] = playerLane;
        return lanes;
    }

    private void BuildRunnerVisualEffects()
    {
        if (_runnerVisualEffectsRoot != null)
        {
            Destroy(_runnerVisualEffectsRoot.gameObject);
        }

        _speedLines.Clear();
        _streamlines.Clear();
        _sweatGlints.Clear();
        _splitBeacons.Clear();
        var stadiumRoot = StadiumRoot;
        if (stadiumRoot == null)
        {
            return;
        }

        _runnerVisualEffectsRoot = new GameObject("RunnerVisualEffects").transform;
        _runnerVisualEffectsRoot.SetParent(stadiumRoot, false);
        _runnerShadow = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Cube, "RunnerContactShadow", new Vector3(0f, 0.105f, 0f), new Vector3(0.72f, 0.018f, 1.15f), new Color(0f, 0f, 0f, 0.42f)).transform;
        _leftFootStrike = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Cube, "LeftFootStrikeFlash", new Vector3(0f, 0.13f, 0f), new Vector3(0.32f, 0.025f, 0.20f), new Color(0.18f, 0.82f, 1f, 0.8f)).transform;
        _rightFootStrike = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Cube, "RightFootStrikeFlash", new Vector3(0f, 0.13f, 0f), new Vector3(0.32f, 0.025f, 0.20f), new Color(0.18f, 0.82f, 1f, 0.8f)).transform;
        _leftDustPuff = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Sphere, "LeftTrackDust", Vector3.zero, new Vector3(0.12f, 0.045f, 0.12f), new Color(0.72f, 0.48f, 0.36f, 0.48f)).transform;
        _rightDustPuff = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Sphere, "RightTrackDust", Vector3.zero, new Vector3(0.12f, 0.045f, 0.12f), new Color(0.72f, 0.48f, 0.36f, 0.48f)).transform;
        var flashPoint = TrackPathPosition(_playerLane, runDistance, runDistance, 1.8f);
        _finishFlash = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Cube, "PhotoFinishFlash", flashPoint, new Vector3(8.2f, 3.2f, 0.035f), new Color(1f, 1f, 1f, 0.72f)).transform;
        _finishFlash.localRotation = Quaternion.LookRotation(
            TrackPathForward(_playerLane, runDistance, runDistance), Vector3.up);
        _finishFlash.gameObject.SetActive(false);
        _replayGhostRoot = BuildReplayGhost(_runnerVisualEffectsRoot);
        _replayGhostRoot.gameObject.SetActive(false);

        for (var i = 0; i < 5; i++)
        {
            var line = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Cube, "SpeedLine", Vector3.zero, new Vector3(0.035f, 0.035f, 0.95f + i * 0.16f), new Color(0.16f, 0.78f, 1f, 0.54f)).transform;
            _speedLines.Add(line);
        }

        for (var i = 0; i < 8; i++)
        {
            var line = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Cube, "WindStreamline", Vector3.zero, new Vector3(0.015f, 0.015f, 0.8f), new Color(0.80f, 0.96f, 1.0f, 0.28f)).transform;
            _streamlines.Add(line);
        }

        for (var i = 0; i < 8; i++)
        {
            var glint = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Sphere, "SweatGlint", Vector3.zero, new Vector3(0.035f, 0.035f, 0.035f), new Color(0.78f, 0.96f, 1f, 0.72f)).transform;
            glint.gameObject.SetActive(false);
            _sweatGlints.Add(glint);
        }

        for (var i = 1; i <= 4; i++)
        {
            var beaconPoint = TrackPathPosition(TrackGeometry.LaneCount, runDistance * (i * 0.25f), runDistance, 0.42f);
            var outward = Vector3.Cross(Vector3.up, TrackPathForward(TrackGeometry.LaneCount, runDistance * (i * 0.25f), runDistance));
            var beacon = CreateRuntimePrimitive(_runnerVisualEffectsRoot, PrimitiveType.Cylinder, "RaceSplitBeacon", beaconPoint + outward * 1.4f, new Vector3(0.18f, 0.84f, 0.18f), new Color(0.16f, 0.78f, 1f, 0.82f)).transform;
            _splitBeacons.Add(beacon);
        }

        UpdateRunnerVisualEffects(0f, 0f);
    }

    private Transform BuildReplayGhost(Transform parent)
    {
        var ghost = new GameObject("ReplayGhostRunner").transform;
        ghost.SetParent(parent, false);
        CreateRuntimePrimitive(ghost, PrimitiveType.Capsule, "GhostBody", new Vector3(0f, 1.18f, 0f), new Vector3(0.36f, 0.72f, 0.28f), new Color(0.26f, 0.92f, 1f, 0.42f));
        CreateRuntimePrimitive(ghost, PrimitiveType.Sphere, "GhostHead", new Vector3(0f, 1.86f, 0f), new Vector3(0.25f, 0.27f, 0.25f), new Color(0.78f, 0.96f, 1f, 0.42f));
        CreateRuntimePrimitive(ghost, PrimitiveType.Cylinder, "GhostLeftLeg", new Vector3(-0.12f, 0.54f, 0f), new Vector3(0.07f, 0.54f, 0.07f), new Color(0.18f, 0.62f, 1f, 0.42f));
        CreateRuntimePrimitive(ghost, PrimitiveType.Cylinder, "GhostRightLeg", new Vector3(0.12f, 0.54f, 0f), new Vector3(0.07f, 0.54f, 0.07f), new Color(0.18f, 0.62f, 1f, 0.42f));
        CreateRuntimePrimitive(ghost, PrimitiveType.Cube, "GhostTrail", new Vector3(0f, 1.05f, -0.72f), new Vector3(0.42f, 0.08f, 1.35f), new Color(0.18f, 0.78f, 1f, 0.30f));
        return ghost;
    }

    private WorldGameState GenerateOpponentGeneticState(OpponentProfileData profile)
    {
        var opponentState = new WorldGameState();
        if (profile != null)
        {
            // Map skills (usually 0.5 to 1.0) to gene levels (1 to 5)
            opponentState.mstnLevel = Mathf.Clamp(Mathf.RoundToInt(1.0f + profile.accelerationSkill * 4.0f), 1, 5);
            opponentState.actn3Level = Mathf.Clamp(Mathf.RoundToInt(1.0f + profile.maxSpeedSkill * 4.0f), 1, 5);
            opponentState.pparLevel = Mathf.Clamp(Mathf.RoundToInt(1.0f + profile.enduranceSkill * 4.0f), 1, 5);
            opponentState.aceLevel = Mathf.Clamp(Mathf.RoundToInt(1.0f + profile.enduranceSkill * 4.0f), 1, 5);
            opponentState.mct1Level = Mathf.Clamp(Mathf.RoundToInt(1.0f + profile.enduranceSkill * 4.0f), 1, 5);
            
            // Map base skills
            opponentState.speed = Mathf.RoundToInt(50 + (profile.maxSpeedSkill - 0.5f) * 40);
            opponentState.acceleration = Mathf.RoundToInt(50 + (profile.accelerationSkill - 0.5f) * 40);
            opponentState.endurance = Mathf.RoundToInt(50 + (profile.enduranceSkill - 0.5f) * 40);
            opponentState.currentWeather = _weatherLabel;
        }
        else
        {
            // Default middle-ground genetic levels
            opponentState.mstnLevel = 2;
            opponentState.actn3Level = 2;
            opponentState.pparLevel = 2;
            opponentState.aceLevel = 2;
            opponentState.mct1Level = 2;
            opponentState.currentWeather = _weatherLabel;
        }
        return opponentState;
    }

    private void CreateRaceAthlete(string name, int lane, Color kitColor, float durationFactor, bool countsForPlace, OpponentProfileData profile = null)
    {
        // Rivals stand on their own lane's start, which on a lap race is already
        // staggered by the geometry — lane 5 begins 7.67 m further round the bend
        // than lane 4 because its measure line is 7.67 m longer.
        var localStart = TrackPathPosition(lane, 0f, runDistance, _runnerStartLocalPosition.y);
        var athlete = new GameObject(name).transform;
        athlete.SetParent(_dynamicRaceActorsRoot, false);
        athlete.localPosition = localStart;
        athlete.localRotation = Quaternion.LookRotation(
            TrackPathForward(lane, 0f, runDistance), Vector3.up);
        WorldRuntimeEnhancer.EnsureRunner(_dynamicRaceActorsRoot, athlete);
        WorldRuntimeEnhancer.ApplyAthleteAppearance(athlete, BuildOpponentAppearanceState(name, kitColor, countsForPlace));

        if (countsForPlace)
        {
            athlete.gameObject.AddComponent<FloatingDistanceMarker>();
        }

        var laneTag = CreateRuntimePrimitive(athlete, PrimitiveType.Cube, "LaneTag", new Vector3(0f, 2.55f, 0f), new Vector3(0.62f, 0.18f, 0.04f), new Color(0.08f, 0.10f, 0.12f, 0.92f));
        laneTag.transform.localRotation = Quaternion.identity;
        CreateRuntimePrimitive(laneTag.transform, PrimitiveType.Cube, "LaneTagGlow", new Vector3(0f, 0f, -0.02f), new Vector3(0.42f, 0.08f, 0.02f), countsForPlace ? kitColor : new Color(0.18f, 0.84f, 1f, 0.7f));

        _opponentRoots.Add(athlete);
        _opponentDurations.Add(durationFactor);
        _opponentLiveDistances.Add(0f);
        _opponentPreviousSpeeds.Add(0f);
        _opponentStartPositions.Add(localStart);
        _opponentLanes.Add(lane);
        _opponentCountsForPlace.Add(countsForPlace);
        _opponentParts.Add(CacheAthleteParts(athlete));

        // EnsureRunner builds the skeletal rig with AthleteProceduralAnimation —
        // cache it so opponents run on the same biomechanical gait engine as the player.
        var opponentAnim = athlete.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
        if (opponentAnim != null)
        {
            opponentAnim.isHurdler = _isHurdleEvent;
            opponentAnim.inBlocks = true;
            var go = opponentAnim.gameObject;
            if (go.GetComponent<RunCyra.Athlete.KitMaterialApplicator>() == null)
            {
                go.AddComponent<RunCyra.Athlete.KitMaterialApplicator>();
            }
            if (go.GetComponent<RunCyra.Athlete.AthleteSkinShaderManager>() == null)
            {
                go.AddComponent<RunCyra.Athlete.AthleteSkinShaderManager>();
            }
            if (go.GetComponent<RunCyra.Stadium.ClothFlutterSolver>() == null)
            {
                go.AddComponent<RunCyra.Stadium.ClothFlutterSolver>();
            }
            
            var muscleSolver = go.GetComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>();
            if (muscleSolver == null)
            {
                muscleSolver = go.AddComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>();
            }
            
            var bioSolver = go.GetComponent<RunCyra.Athlete.MetabolicBioSolver>();
            if (bioSolver == null)
            {
                bioSolver = go.AddComponent<RunCyra.Athlete.MetabolicBioSolver>();
            }

            var oppState = GenerateOpponentGeneticState(profile);
            muscleSolver.LoadGeneticProfile(oppState);
            bioSolver.LoadGeneticProfile(oppState);
        }
        if (athlete.GetComponent<GrassDisplacementTrail>() == null)
        {
            athlete.gameObject.AddComponent<GrassDisplacementTrail>();
        }
        // Every athlete on the track gets a slot, whether or not they are racing
        // for a place, so this list lines up with the roots, the lanes and the
        // counts-for-place flags. The personal-best ghost used to be left out of
        // it: it still had a rig with its own animator running on an unset speed,
        // and the controller posed the same bones by hand from the other branch —
        // two animators on one skeleton, with script order picking the winner.
        // A null slot is still possible if a rig failed to build, and that is what
        // the hand-posed branch is for.
        _opponentAnims.Add(opponentAnim);
        if (countsForPlace)
        {
            _opponentDisplayNames.Add(name);
            _opponentKitColors.Add(kitColor);
        }
    }

    private WorldGameState BuildOpponentAppearanceState(string name, Color kitColor, bool countsForPlace)
    {
        var hash = Mathf.Abs(name.GetHashCode());

        // Body type biased toward current discipline for visual coherence in the race.
        string discNmOpp = (_currentDiscipline?.Name ?? string.Empty).ToUpperInvariant();
        bool isMidOpp    = discNmOpp == "800M" || discNmOpp == "1500M";
        bool isHurdOpp   = discNmOpp.Contains("HURDLE") || discNmOpp.Contains("110H") || discNmOpp.Contains("100H");
        string bodyType  = "sprinter";
        if (countsForPlace)
        {
            if (isMidOpp)
                bodyType = hash % 3 == 0 ? "sprinter" : "middle_distance";          // 67% middle_distance
            else if (isHurdOpp)
                bodyType = hash % 2 == 0 ? "hurdler" : "sprinter";                  // 50% hurdler
            else
                bodyType = hash % 3 == 0 ? "sprinter" : hash % 3 == 1 ? "hurdler" : "middle_distance";
        }

        // Match opponent gender to player for realistic same-sex competition.
        string opGender  = (_state?.runnerGender ?? "male");
        bool opIsFemale  = string.Equals(opGender, "female", System.StringComparison.OrdinalIgnoreCase);
        string hairStyle = countsForPlace
            ? (opIsFemale ? (hash % 2 == 0 ? "ponytail" : "braid") : (hash % 2 == 0 ? "buzz" : "short"))
            : "short";

        return new WorldGameState
        {
            runnerGender = opGender,
            runnerKitColorValue = ColorToArgb(kitColor),
            runnerKitKey = countsForPlace ? "rival_competition" : "ghost_projection",
            runnerBodyType = bodyType,
            runnerSkinToneIndex = hash % 5,
            runnerHairStyle = hairStyle,
            runnerHairColorValue = unchecked((int)0xFF251C16),
            runnerSpikeColorValue = countsForPlace ? unchecked((int)0xFFF5F6F8) : unchecked((int)0xFF8EEFFF),
            runnerBibNumber = 100 + hash % 800,
            runnerHeightScale = countsForPlace ? 0.95f + (hash % 7) * 0.015f : 1.0f,
        };
    }

    private float GetGhostDurationFactor()
    {
        var state = _state ?? WorldGameStateStore.Load();
        var eventName = _currentDiscipline?.Name ?? state.focusEvent;

        // Field events store distance (metres), not time — ratio vs runDurationSeconds is meaningless.
        string evN = (eventName ?? string.Empty).ToUpperInvariant();
        bool isFieldGhost = IsFieldDiscipline(evN);
        if (isFieldGhost) return 0.955f;  // use default ghost factor for field events

        for (var i = 0; i < state.personalRecords.Count; i++)
        {
            var record = state.personalRecords[i];
            if (string.Equals(record.eventName, eventName, System.StringComparison.OrdinalIgnoreCase) && record.bestTime > 0f)
            {
                return Mathf.Clamp(record.bestTime / Mathf.Max(1f, runDurationSeconds), 0.82f, 1.18f);
            }
        }

        return 0.955f;
    }

    private void ResetRaceActors()
    {
        for (var i = 0; i < _opponentRoots.Count; i++)
        {
            if (_opponentRoots[i] == null)
            {
                continue;
            }

            _opponentRoots[i].localPosition = _opponentStartPositions[i];
            _opponentRoots[i].localRotation = Quaternion.LookRotation(
                TrackPathForward(i < _opponentLanes.Count ? _opponentLanes[i] : _playerLane, 0f, runDistance),
                Vector3.up);

            var apa = i < _opponentAnims.Count ? _opponentAnims[i] : null;
            if (apa != null)
            {
                apa.SetSpeed(0f);
                apa.SetFatigue(0f);
                apa.inBlocks = true;
                apa.blockSetBlend = 0f;
                apa.isClearingHurdle = false;
            }
            else
            {
                ApplyOpponentProceduralPose(i, 0f, 0f);
            }
        }
    }

    /// <summary>
    /// Puts the player back behind their own start line, facing down the lane.
    /// On a lap race that line is staggered, so this is not simply the scene's
    /// authored spawn point.
    /// </summary>
    private void ResetPlayerToStartLine()
    {
        if (runnerRoot == null) return;
        runnerRoot.localPosition = TrackPathPosition(
            _playerLane, 0f, runDistance, _runnerStartLocalPosition.y);
        runnerRoot.localRotation = StartLineFacing();
    }

    /// <summary>
    /// Which way the athlete faces in the blocks. On a staggered start that is
    /// down the tangent of their own lane, not down world +Z: a 200 m runner in
    /// lane 8 sets up pointing across the bend.
    /// </summary>
    private Quaternion StartLineFacing()
        => Quaternion.LookRotation(TrackPathForward(_playerLane, 0f, runDistance), Vector3.up);

    private void UpdateStartingBlockPoses(float setFactor)
    {
        if (_proceduralAnimation != null)
        {
            _proceduralAnimation.inBlocks = true;
            _proceduralAnimation.blockSetBlend = setFactor;

            // A leftover victory-wave layer from the previous race must not play over the blocks.
            var ceremonyLayer = _proceduralAnimation.GetComponent<RunCyra.Athlete.AthleteActionAnimator>();
            if (ceremonyLayer != null && ceremonyLayer.IsPlaying)
            {
                ceremonyLayer.Stop();
            }
        }
        for (int i = 0; i < _opponentAnims.Count; i++)
        {
            if (_opponentAnims[i] != null)
            {
                _opponentAnims[i].inBlocks = true;
                _opponentAnims[i].blockSetBlend = setFactor;
            }
        }
    }

    private void UpdateRaceActors(float playerProgress)
    {
        for (var i = 0; i < _opponentRoots.Count; i++)
        {
            var opponent = _opponentRoots[i];
            if (opponent == null)
            {
                continue;
            }

            // Prefer live biomechanics distance from the engine when available.
            // Fall back to pre-computed duration factor for ghost / PB lanes.
            float opponentProgress;
            bool  useBiomechanics = IsEngineDriven(i);
            if (useBiomechanics)
            {
                float oppDist = _raceEngine.GetOpponentDistance(i);
                opponentProgress = Mathf.Clamp01(oppDist / Mathf.Max(1f, runDistance));
            }
            else
            {
                var durationFactor = Mathf.Max(0.7f, _opponentDurations[i]);
                opponentProgress = Mathf.Clamp01(playerProgress / durationFactor);
            }
            var eased = Mathf.SmoothStep(0f, 1f, opponentProgress);
            var start = _opponentStartPositions[i];
            var wave = Mathf.Sin(opponentProgress * Mathf.PI * _strideFrequency);
            var stride = wave * 0.035f;
            var oppCovered = runDistance * eased;
            if (i < _opponentLiveDistances.Count) _opponentLiveDistances[i] = oppCovered;
            var clearanceLift = EvaluateOpponentHurdleLift(oppCovered);
            int oppLane = i < _opponentLanes.Count ? _opponentLanes[i] : _playerLane;
            opponent.localPosition = TrackPathPosition(
                oppLane, oppCovered, runDistance, start.y + stride + clearanceLift);

            float oppFatigue = Mathf.Clamp01((opponentProgress - 0.55f) / 0.45f);
            float oppSpeed = useBiomechanics
                ? _raceEngine.GetOpponentSpeed(i)
                : Mathf.Clamp(runDistance / Mathf.Max(1f, runDurationSeconds * Mathf.Max(0.7f, _opponentDurations[i])), 3f, 11.5f);

            // Rivals lean forward by the same physics the player does, from their
            // own change of speed rather than from a curve of race progress.
            float oppLean = ForwardLeanDegrees(0f);
            if (i < _opponentPreviousSpeeds.Count)
            {
                float dtOpp = Time.deltaTime;
                float oppAccel = dtOpp > 0.0001f
                    ? (oppSpeed - _opponentPreviousSpeeds[i]) / dtOpp : 0f;
                _opponentPreviousSpeeds[i] = oppSpeed;
                oppLean = ForwardLeanDegrees(oppAccel);
            }

            var apa = i < _opponentAnims.Count ? _opponentAnims[i] : null;
            if (apa != null)
            {
                // Biomechanical gait engine drives the opponent's joint chains.
                apa.inBlocks = opponentProgress <= 0.0005f && playerProgress <= 0.0005f;
                apa.SetSpeed(opponentProgress >= 1f ? 2.2f : oppSpeed);
                apa.SetFatigue(oppFatigue);
                // And round the same bends, leaning into them by the same physics.
                apa.curveLean = TorsoCurveLean(oppLane, oppCovered, runDistance, oppSpeed);
                apa.forwardLeanOverrideDeg = oppLean * TrunkForwardShare;
                if (_isHurdleEvent)
                {
                    var hurdlePhase = EvaluateHurdleClearance(runDistance * eased, out _);
                    apa.isClearingHurdle = hurdlePhase >= 0f;
                    apa.hurdleClearancePhase = Mathf.Max(0f, hurdlePhase);
                }
            }
            else
            {
                ApplyOpponentProceduralPose(i, opponentProgress, clearanceLift);
            }

            // Face along the lane and bank into the bend, same as the player.
            opponent.localRotation = TrackPathRotation(
                oppLane, oppCovered, runDistance, oppSpeed,
                oppLean * (1f - TrunkForwardShare),
                wave * 2.1f);

            // Drive opponent breath steam particles based on progress/speed
            UpdateBreathParticles(opponent, oppFatigue, Mathf.Clamp01(oppSpeed / 11f));
        }
    }

    private Dictionary<string, Transform> CacheAthleteParts(Transform athlete)
    {
        var parts = new Dictionary<string, Transform>();
        CacheAthletePart(parts, athlete, "Torso");
        CacheAthletePart(parts, athlete, "ChestPanel");
        CacheAthletePart(parts, athlete, "Head");
        CacheAthletePart(parts, athlete, "Hips");
        CacheAthletePart(parts, athlete, "LeftArm");
        CacheAthletePart(parts, athlete, "RightArm");
        CacheAthletePart(parts, athlete, "LeftForearm");
        CacheAthletePart(parts, athlete, "RightForearm");
        CacheAthletePart(parts, athlete, "LeftLeg");
        CacheAthletePart(parts, athlete, "RightLeg");
        CacheAthletePart(parts, athlete, "LeftShin");
        CacheAthletePart(parts, athlete, "RightShin");
        CacheAthletePart(parts, athlete, "LeftShoe");
        CacheAthletePart(parts, athlete, "RightShoe");
        return parts;
    }

    private static void CacheAthletePart(Dictionary<string, Transform> parts, Transform athlete, string partName)
    {
        // Deep search: body parts live inside the skeletal rig hierarchy.
        var part = RunCyra.Athlete.AthleteRigBuilder.FindDeep(athlete, partName);
        if (part != null)
        {
            parts[partName] = part;
        }
    }

    private void ApplyOpponentProceduralPose(int opponentIndex, float progress, float hurdleLift)
    {
        if (opponentIndex < 0 || opponentIndex >= _opponentParts.Count)
        {
            return;
        }

        var parts = _opponentParts[opponentIndex];
        if (parts == null || parts.Count == 0)
        {
            return;
        }

        var disciplineData = GetCurrentDisciplineData();
        var phase = disciplineData != null ? disciplineData.phaseTuning : new DisciplinePhaseTuning();
        var family = disciplineData != null ? disciplineData.family : "sprint";
        var frequency = Mathf.Max(7f, _strideFrequency * 0.96f);
        var wave = Mathf.Sin(progress * Mathf.PI * frequency);
        var counterWave = Mathf.Cos(progress * Mathf.PI * frequency);
        var drivePhase = Mathf.Clamp01(1f - progress / Mathf.Max(0.08f, phase.drivePhase));
        var maxVelocityPhase = Mathf.Clamp01(Mathf.InverseLerp(phase.transitionPhase, Mathf.Max(phase.maxVelocityPhase, phase.transitionPhase + 0.05f), progress));
        var fatiguePhase = Mathf.Clamp01(Mathf.InverseLerp(phase.speedEndurancePhase, 1f, progress));
        var familyOffset = family == "middle_distance" ? -2.5f : family == "hurdles" ? 2f : 0f;
        var torsoLean = _leanDegrees * (0.42f + drivePhase * 0.62f - fatiguePhase * 0.16f) + familyOffset;
        var armSwing = wave * Mathf.Lerp(44f, 28f, fatiguePhase) * Mathf.Max(0.84f, _strideLength);
        var legSwing = -wave * Mathf.Lerp(42f, 27f, fatiguePhase) * Mathf.Max(0.82f, _strideLength);
        var hurdleBias = hurdleLift > 0.02f ? Mathf.Lerp(0f, 38f, hurdleLift / 0.58f) : 0f;
        var headNod = -5f + Mathf.Abs(wave) * 1.8f + fatiguePhase * 4f;

        RotateAthletePart(parts, "Torso", 5f + torsoLean, counterWave * 0.9f, counterWave * 2.2f + fatiguePhase * 3f);
        RotateAthletePart(parts, "ChestPanel", 5f + torsoLean, counterWave * 0.9f, counterWave * 2.2f + fatiguePhase * 3f);
        RotateAthletePart(parts, "Head", headNod, -counterWave * 0.9f, -counterWave * 0.4f);
        RotateAthletePart(parts, "Hips", 0f, -counterWave * 0.6f, -counterWave * 1.6f);

        RotateAthletePart(parts, "LeftArm", 12f + armSwing - drivePhase * 7f, 0f, 18f + counterWave * 2f);
        RotateAthletePart(parts, "RightArm", 12f - armSwing - drivePhase * 7f, 0f, -18f + counterWave * 2f);
        RotateAthletePart(parts, "LeftForearm", 24f - armSwing * 0.68f, 0f, 6f);
        RotateAthletePart(parts, "RightForearm", 24f + armSwing * 0.68f, 0f, -6f);

        RotateAthletePart(parts, "LeftLeg", legSwing + hurdleBias, 0f, 8f);
        RotateAthletePart(parts, "RightLeg", -legSwing - hurdleBias * 0.45f, 0f, -8f);
        RotateAthletePart(parts, "LeftShin", -counterWave * 38f - hurdleBias * 1.15f, 0f, 2f);
        RotateAthletePart(parts, "RightShin", counterWave * 38f + hurdleBias * 0.3f, 0f, -2f);
        RotateAthletePart(parts, "LeftShoe", -counterWave * 16f + (wave > 0f ? -6f : 4f) - hurdleBias * 0.28f, 0f, 0f);
        RotateAthletePart(parts, "RightShoe", counterWave * 16f + (wave < 0f ? -6f : 4f), 0f, 0f);

        if (_isHurdleEvent && hurdleLift > 0.02f)
        {
            RotateAthletePart(parts, "LeftArm", 4f + armSwing * 0.35f, 0f, 26f);
            RotateAthletePart(parts, "RightArm", 24f - armSwing * 0.18f, 0f, -24f);
        }
        else if (maxVelocityPhase > 0.65f)
        {
            RotateAthletePart(parts, "Torso", 4f + torsoLean - 1.8f, counterWave * 0.7f, counterWave * 1.2f + fatiguePhase * 4f);
        }
    }

    private static void RotateAthletePart(Dictionary<string, Transform> parts, string partName, float x, float y, float z)
    {
        if (parts.TryGetValue(partName, out var part) && part != null)
        {
            part.localRotation = Quaternion.Euler(x, y, z);
        }
    }

    private float EvaluateOpponentHurdleLift(float forwardDistance)
    {
        if (!_isHurdleEvent)
        {
            return 0f;
        }

        // The same arc the player clears on. Rivals used to hurdle at roughly
        // half the player's height over the same barriers.
        var phase = EvaluateHurdleClearance(forwardDistance, out var lift);
        return phase >= 0f ? lift : 0f;
    }

    private void UpdateRunnerVisualEffects(float progress, float speed)
    {
        if (runnerRoot == null || _runnerVisualEffectsRoot == null)
        {
            return;
        }

        var basePosition = runnerRoot.localPosition;
        if (_runnerShadow != null)
        {
            _runnerShadow.localPosition = new Vector3(basePosition.x, 0.112f, basePosition.z + 0.12f);
            var strideScale = 1f + Mathf.Abs(Mathf.Sin(progress * Mathf.PI * _strideFrequency)) * 0.15f;
            _runnerShadow.localScale = new Vector3(0.68f * strideScale, 0.018f, 1.12f);
        }

        var wave = Mathf.Sin(progress * Mathf.PI * _strideFrequency);
        var leftIntensity = Mathf.Max(0f, wave);
        var rightIntensity = Mathf.Max(0f, -wave);
        UpdateFootStrike(_leftFootStrike, basePosition + new Vector3(-0.22f, 0f, wave > 0f ? 0.38f : -0.18f), leftIntensity);
        UpdateFootStrike(_rightFootStrike, basePosition + new Vector3(0.22f, 0f, wave < 0f ? 0.38f : -0.18f), rightIntensity);
        UpdateDustPuff(_leftDustPuff, basePosition + new Vector3(-0.22f, 0f, -0.02f), leftIntensity, speed);
        UpdateDustPuff(_rightDustPuff, basePosition + new Vector3(0.22f, 0f, -0.02f), rightIntensity, speed);

        for (var i = 0; i < _speedLines.Count; i++)
        {
            var line = _speedLines[i];
            if (line == null)
            {
                continue;
            }

            var active = _running && speed > 3f;
            line.gameObject.SetActive(active);
            if (!active)
            {
                continue;
            }

            var side = i % 2 == 0 ? -0.48f : 0.48f;
            line.localPosition = basePosition + new Vector3(side, 1.05f + i * 0.16f, -0.72f - i * 0.24f);
            line.localRotation = _runnerStartLocalRotation * Quaternion.Euler(0f, 0f, side < 0f ? -8f : 8f);
            line.localScale = new Vector3(0.025f, 0.025f, Mathf.Lerp(0.65f, 1.65f, Mathf.Clamp01(speed / 11f)));
        }

        // Flow wind tunnel streamlines
        bool hasAero = RunCyra.Athlete.GearSynergySolver.Instance != null && RunCyra.Athlete.GearSynergySolver.Instance.hasAeroSynergy;
        Color windColor = hasAero ? new Color(0.22f, 0.95f, 0.82f, 0.38f) : new Color(0.85f, 0.95f, 1.0f, 0.22f);
        for (var i = 0; i < _streamlines.Count; i++)
        {
            var line = _streamlines[i];
            if (line == null)
            {
                continue;
            }

            var active = _running && speed > 2.0f;
            line.gameObject.SetActive(active);
            if (!active)
            {
                continue;
            }

            float speedFactor = Mathf.Max(speed, 5.0f);
            float cycleZ = -((Time.time * speedFactor * 1.5f + i * 2.3f) % 4.5f) + 2.2f;
            
            float offsetX = Mathf.Sin(i * 1.7f) * 0.35f;
            float offsetY = 0.8f + Mathf.Cos(i * 2.3f) * 0.45f;
            
            line.localPosition = basePosition + new Vector3(offsetX, offsetY, cycleZ);
            line.localScale = new Vector3(0.012f, 0.012f, Mathf.Min(0.5f + speed * 0.08f, 1.8f));
            
            var mr = line.GetComponent<MeshRenderer>();
            if (mr != null && mr.sharedMaterial != null)
            {
                mr.sharedMaterial.color = windColor;
            }
        }

        UpdateSweatGlints(basePosition, progress, speed);
        
        if (_proceduralAnimation != null)
        {
            UpdateBreathParticles(runnerRoot, _proceduralAnimation.fatigue, _proceduralAnimation.effort);
        }
        else
        {
            var f = Mathf.Clamp01((progress - 0.55f) / 0.45f);
            UpdateBreathParticles(runnerRoot, f, Mathf.Clamp01(speed / 11f));
        }

        UpdateSplitBeacons(progress);

        if (_finishFlash != null)
        {
            var showFlash = progress > 0.985f && progress < 1f && _running;
            _finishFlash.gameObject.SetActive(showFlash);
            if (showFlash)
            {
                _finishFlash.localPosition = TrackPathPosition(_playerLane, runDistance, runDistance, 1.82f);
                _finishFlash.localScale = new Vector3(8.2f, 2.4f + Mathf.Sin(Time.time * 70f) * 0.35f, 0.035f);
            }
        }
    }

    private void UpdateSplitBeacons(float progress)
    {
        for (var i = 0; i < _splitBeacons.Count; i++)
        {
            var beacon = _splitBeacons[i];
            if (beacon == null)
            {
                continue;
            }

            var passed = progress >= (i + 1) * 0.25f;
            var pulse = passed ? 1f + Mathf.Sin(Time.time * 10f + i) * 0.08f : 0.72f + Mathf.Sin(Time.time * 3f + i) * 0.04f;
            beacon.localScale = new Vector3(0.18f * pulse, passed ? 1.18f : 0.84f, 0.18f * pulse);
            // Renderer cached per beacon — this runs every frame, GetComponent here was a per-frame scan.
            if (!_beaconRendererCache.TryGetValue(beacon, out var renderer))
            {
                renderer = beacon.GetComponent<Renderer>();
                _beaconRendererCache[beacon] = renderer;
            }
            if (renderer != null)
            {
                // Per-renderer override via MaterialPropertyBlock. The old code mutated the
                // SHARED material, which both leaked a material instance per frame in the editor
                // and meant every beacon ended up the last-written colour. The block also avoids
                // any allocation. Set both URP (_BaseColor) and built-in (_Color) so it is
                // shader-agnostic; an absent property is simply ignored.
                var color = passed ? new Color(0.96f, 0.72f, 0.18f, 0.95f) : new Color(0.16f, 0.78f, 1f, 0.82f);
                _beaconPropertyBlock ??= new MaterialPropertyBlock();
                renderer.GetPropertyBlock(_beaconPropertyBlock);
                _beaconPropertyBlock.SetColor(BeaconBaseColorId, color);
                _beaconPropertyBlock.SetColor(BeaconColorId, color);
                renderer.SetPropertyBlock(_beaconPropertyBlock);
            }
        }
    }

    private static void UpdateFootStrike(Transform marker, Vector3 localPosition, float intensity)
    {
        if (marker == null)
        {
            return;
        }

        marker.gameObject.SetActive(intensity > 0.78f);
        marker.localPosition = new Vector3(localPosition.x, 0.13f, localPosition.z);
        marker.localScale = new Vector3(0.24f + intensity * 0.20f, 0.025f, 0.16f + intensity * 0.12f);
    }

    private static void UpdateDustPuff(Transform marker, Vector3 localPosition, float intensity, float speed)
    {
        if (marker == null)
        {
            return;
        }

        var active = intensity > 0.86f && speed > 5f;
        marker.gameObject.SetActive(active);
        if (!active)
        {
            return;
        }

        var scale = Mathf.Lerp(0.10f, 0.32f, Mathf.Clamp01(speed / 11f));
        marker.localPosition = new Vector3(localPosition.x, 0.16f, localPosition.z - 0.22f);
        marker.localScale = new Vector3(scale, 0.045f, scale * 0.85f);
    }

    private void UpdateSweatGlints(Vector3 basePosition, float progress, float speed)
    {
        var fatigue = Mathf.Clamp01((progress - 0.55f) / 0.45f);
        for (var i = 0; i < _sweatGlints.Count; i++)
        {
            var glint = _sweatGlints[i];
            if (glint == null)
            {
                continue;
            }

            var phase = Mathf.Sin(Time.time * (5.5f + i * 0.4f) + i);
            var active = _running && fatigue > 0.12f && phase > 0.2f;
            glint.gameObject.SetActive(active);
            if (!active)
            {
                continue;
            }

            var side = i % 2 == 0 ? -0.22f : 0.22f;
            var height = i < 4 ? 1.55f + i * 0.08f : 1.98f + (i - 4) * 0.04f;
            glint.localPosition = basePosition + new Vector3(side + Mathf.Sin(i * 1.7f) * 0.06f, height, 0.20f + Mathf.Cos(i) * 0.05f);
            var scale = Mathf.Lerp(0.018f, 0.055f, fatigue) * Mathf.Lerp(0.8f, 1.2f, Mathf.Clamp01(speed / 10f));
            glint.localScale = new Vector3(scale, scale, scale);
        }
    }

    private void UpdateBreathParticles(Transform runner, float fatigue, float effort)
    {
        if (runner == null) return;
        var head = RunCyra.Athlete.AthleteRigBuilder.FindDeep(runner, "Head");
        if (head == null) return;

        var psTransform = head.Find("BreathSteamParticles");
        ParticleSystem ps = null;
        if (psTransform == null)
        {
            var psGo = new GameObject("BreathSteamParticles");
            psGo.transform.SetParent(head, false);
            // Head geometry faces −Z in rig space — mouth sits at the front (−Z),
            // and the cone is yawed 180° so steam blows forward, not backward.
            psGo.transform.localPosition = new Vector3(0f, -0.1f, -0.22f);
            psGo.transform.localRotation = Quaternion.Euler(15f, 180f, 0f);

            ps = psGo.AddComponent<ParticleSystem>();
            ps.Stop(true, ParticleSystemStopBehavior.StopEmittingAndClear);
            var main = ps.main;
            main.duration = 1f;
            main.loop = true;
            main.startLifetime = 1.1f;
            main.startSpeed = 0.82f;
            main.startSize = 0.08f;
            main.startColor = new Color(0.92f, 0.94f, 0.96f, 0.22f); // soft grey-white steam
            main.simulationSpace = ParticleSystemSimulationSpace.World;
            main.maxParticles = 60;

            var emission = ps.emission;
            emission.enabled = true;
            emission.rateOverTime = 0f;

            var shape = ps.shape;
            shape.shapeType = ParticleSystemShapeType.Cone;
            shape.radius = 0.02f;
            shape.angle = 12f;

            var sizeOverLifetime = ps.sizeOverLifetime;
            sizeOverLifetime.enabled = true;
            var curve = new AnimationCurve();
            curve.AddKey(0f, 1f);
            curve.AddKey(1f, 3.2f);
            sizeOverLifetime.size = new ParticleSystem.MinMaxCurve(1f, curve);

            var colorOverLifetime = ps.colorOverLifetime;
            colorOverLifetime.enabled = true;
            var gradient = new Gradient();
            gradient.SetKeys(
                new GradientColorKey[] { new GradientColorKey(Color.white, 0f), new GradientColorKey(Color.white, 1f) },
                new GradientAlphaKey[] { new GradientAlphaKey(0.22f, 0f), new GradientAlphaKey(0f, 1f) }
            );
            colorOverLifetime.color = gradient;
            ps.Play();
        }
        else
        {
            ps = psTransform.GetComponent<ParticleSystem>();
        }

        if (ps != null)
        {
            var emission = ps.emission;
            // Effort-dependent breathing rates (sprint heavy breathing)
            float breathPhase = Time.time * Mathf.PI * Mathf.Lerp(1.0f, 2.8f, effort);
            float breathCycle = Mathf.Max(0f, Mathf.Sin(breathPhase)); // exhale pulse
            
            float weatherMult = string.Equals(_weatherLabel, "cold", System.StringComparison.OrdinalIgnoreCase) ? 1.0f : 0.25f;
            float targetRate = Mathf.Lerp(0f, 16f, effort * 0.4f + fatigue * 0.6f) * breathCycle * weatherMult;
            
            emission.rateOverTime = targetRate;
        }
    }

    /// <summary>
    /// Stands a hurdle in <paramref name="lane"/> at <paramref name="fromStart"/>
    /// metres past that lane's start line — so on the 400 m hurdles the flights
    /// follow the bend and stay square to the direction of running.
    /// </summary>
    private Transform CreateLaneHurdle(Transform parent, int lane, float fromStart, int hurdleIndex, int laneIndex)
    {
        var hurdleObj = new GameObject($"Hurdle_{hurdleIndex}_Lane_{laneIndex}").transform;
        hurdleObj.SetParent(parent, false);
        hurdleObj.localPosition = TrackPathPosition(lane, fromStart, runDistance, 0f);
        hurdleObj.localRotation = Quaternion.LookRotation(
            TrackPathForward(lane, fromStart, runDistance), Vector3.up);

        var state = WorldGameStateStore.Load();
        string hurdlesModel = "";
        if (state != null && state.inventory != null)
        {
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                {
                    string equippedId = entry.itemId.Substring("item_equipped_".Length);
                    if (equippedId == "hurdles_02" || equippedId == "hurdles_neon") hurdlesModel = "Hurdle_Neon";
                    else if (equippedId == "hurdles_steam") hurdlesModel = "Hurdle_Steam";
                    else if (equippedId == "hurdles_03" || equippedId == "hurdles_gold") hurdlesModel = "Hurdle_Gold";
                    else if (equippedId == "hurdles_dragon") hurdlesModel = "Hurdle_Dragon";
                    else if (equippedId == "hurdles_valkyrie") hurdlesModel = "Hurdle_Valkyrie";
                    else if (equippedId == "hurdles_solar") hurdlesModel = "Hurdle_Solar";
                    else if (equippedId == "hurdles_void") hurdlesModel = "Hurdle_Void";
                    else if (equippedId == "hurdles_emerald") hurdlesModel = "Hurdle_Emerald";
                }
            }
        }

        GameObject customHurdlePrefab = null;
        if (!string.IsNullOrEmpty(hurdlesModel))
        {
            customHurdlePrefab = Resources.Load<GameObject>("Models/Equipment/MOD_" + hurdlesModel)
                              ?? Resources.Load<GameObject>("Models/Equipment/" + hurdlesModel)
                              ?? Resources.Load<GameObject>("Models/Environment/MOD_" + hurdlesModel)
                              ?? Resources.Load<GameObject>("Models/" + hurdlesModel);
        }

        if (customHurdlePrefab != null)
        {
            var customInst = UnityEngine.Object.Instantiate(customHurdlePrefab, hurdleObj, false);
            customInst.name = "CustomHurdleModel";
            customInst.transform.localPosition = Vector3.zero;
            customInst.transform.localRotation = Quaternion.identity;
            customInst.transform.localScale = Vector3.one;
        }
        else
        {
            var iaafHurdlePrefab = Resources.Load<GameObject>("Models/Environment/MOD_Stadium_Hurdle_IAAF");
            if (iaafHurdlePrefab != null)
            {
                var inst = UnityEngine.Object.Instantiate(iaafHurdlePrefab, hurdleObj, false);
                inst.name = "IAAF_Hurdle_3D";
                inst.transform.localPosition = Vector3.zero;
                inst.transform.localRotation = Quaternion.identity;
                inst.transform.localScale = Vector3.one;

                var rend = inst.GetComponentInChildren<Renderer>();
                if (rend != null)
                {
                    var zebraTex = Resources.Load<Texture2D>("Textures/Hurdle_IAAF_Zebra_Tex");
                    if (zebraTex != null)
                    {
                        var mat = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
                        mat.mainTexture = zebraTex;
                        mat.SetTexture("_BaseMap", zebraTex);
                        rend.sharedMaterial = mat;
                    }
                }
            }
            else
            {
                var barColor = hurdleIndex % 2 == 0 ? new Color(0.95f, 0.96f, 0.98f, 1f) : new Color(0.18f, 0.72f, 0.90f, 1f);
                CreateRuntimePrimitive(hurdleObj, PrimitiveType.Cube, "HurdleBar", new Vector3(0f, 1.02f, 0f), new Vector3(1.18f, 0.08f, 0.08f), barColor);
                CreateRuntimePrimitive(hurdleObj, PrimitiveType.Cube, "HurdleLeftLeg", new Vector3(-0.55f, 0.50f, 0f), new Vector3(0.08f, 0.94f, 0.08f), new Color(0.58f, 0.62f, 0.66f, 1f));
                CreateRuntimePrimitive(hurdleObj, PrimitiveType.Cube, "HurdleRightLeg", new Vector3(0.55f, 0.50f, 0f), new Vector3(0.08f, 0.94f, 0.08f), new Color(0.58f, 0.62f, 0.66f, 1f));
                CreateRuntimePrimitive(hurdleObj, PrimitiveType.Cube, "HurdleFootLeft", new Vector3(-0.55f, 0.12f, -0.26f), new Vector3(0.12f, 0.08f, 0.78f), new Color(0.08f, 0.09f, 0.10f, 1f));
                CreateRuntimePrimitive(hurdleObj, PrimitiveType.Cube, "HurdleFootRight", new Vector3(0.55f, 0.12f, -0.26f), new Vector3(0.12f, 0.08f, 0.78f), new Color(0.08f, 0.09f, 0.10f, 1f));
            }
        }

        hurdleObj.gameObject.AddComponent<RunCyra.Track.HurdleCollisionSolver>();
        return hurdleObj;
    }

    private bool TryGetNearestHurdleIndex(float forward, out int index, out float delta)
    {
        index = -1;
        delta = 999f;
        if (_hurdlePositions.Length == 0)
        {
            return false;
        }

        for (var i = 0; i < _hurdlePositions.Length; i++)
        {
            var currentDelta = forward - _hurdlePositions[i];
            if (Mathf.Abs(currentDelta) < Mathf.Abs(delta))
            {
                delta = currentDelta;
                index = i;
            }
        }
        return true;
    }

    private System.Collections.IEnumerator KnockdownHurdleRoutine(Transform hurdleTransform)
    {
        if (hurdleTransform == null) yield break;
        float duration = 0.28f;
        float elapsed = 0f;
        Quaternion startRot = hurdleTransform.localRotation;
        Quaternion targetRot = startRot * Quaternion.Euler(78f, 0f, 0f);
        
        while (elapsed < duration)
        {
            elapsed += Time.deltaTime;
            float t = Mathf.Clamp01(elapsed / duration);
            float easedT = t * t * (3f - 2f * t);
            hurdleTransform.localRotation = Quaternion.Slerp(startRot, targetRot, easedT);
            yield return null;
        }
        hurdleTransform.localRotation = targetRot;
    }

    private void EvaluateHurdleKnockdowns(float playerForward, float dt)
    {
        if (!_isHurdleEvent || _hurdlePositions.Length == 0) return;

        // 1. Evaluate player knockdown
        if (TryGetNearestHurdleIndex(playerForward, out int pIndex, out float pDelta))
        {
            if (pDelta >= -0.1f && pDelta <= 0.3f)
            {
                if (!_playerHurdleKnocked[pIndex] && !_playerHurdleJumped[pIndex])
                {
                    _playerHurdleKnocked[pIndex] = true;
                    
                    if (_raceEngine != null)
                    {
                        _raceEngine.ApplyHurdleStumble(0.78f);
                    }

                    // Show it on the athlete, not just in the status line and the
                    // speed. The stumble pose — trunk thrown forward, arms out,
                    // head snapped down — was written and then never reached: the
                    // only thing that ever touched hurdleStumbleFactor was the
                    // decay that eases it back to zero. So a knocked hurdle
                    // toppled, the HUD said so, the athlete lost 22 % of their
                    // speed, and their body ran on as though nothing had happened.
                    if (_proceduralAnimation != null)
                    {
                        _proceduralAnimation.hurdleStumbleFactor = 1f;
                    }

                    TriggerHaptic("heavy");
                    _audioSvc?.Play(AudioEventService.AudioEventType.CrampSpasm);
                    SetStatus("Sražená překážka!");
                    
                    var hurdleTransform = _hurdleTransforms[pIndex, 1];
                    if (hurdleTransform != null)
                    {
                        StartCoroutine(KnockdownHurdleRoutine(hurdleTransform));
                    }
                }
            }
        }

        // 2. Evaluate opponent knockdowns (Rival 0, Rival 1, Ghost)
        for (int oppIdx = 0; oppIdx < _opponentRoots.Count; oppIdx++)
        {
            var opponent = _opponentRoots[oppIdx];
            if (opponent == null) continue;

            float oppDistance;
            bool useBiomechanics = IsEngineDriven(oppIdx);
            if (useBiomechanics)
            {
                oppDistance = _raceEngine.GetOpponentDistance(oppIdx);
            }
            else
            {
                float oppProgress;
                if (_opponentDurations.Count > oppIdx)
                {
                    var durationFactor = Mathf.Max(0.7f, _opponentDurations[oppIdx]);
                    oppProgress = Mathf.Clamp01((_elapsed / durationFactor) / Mathf.Max(1f, runDurationSeconds));
                }
                else
                {
                    oppProgress = Mathf.Clamp01(_elapsed / Mathf.Max(1f, runDurationSeconds));
                }
                var eased = Mathf.SmoothStep(0f, 1f, oppProgress);
                oppDistance = runDistance * eased;
            }

            if (TryGetNearestHurdleIndex(oppDistance, out int hIndex, out float oppDelta))
            {
                int laneIndex = oppIdx == 0 ? 0 : (oppIdx == 1 ? 2 : 3);
                if (oppDelta >= -0.1f && oppDelta <= 0.3f)
                {
                    if (!_opponentHurdleKnocked[hIndex, oppIdx])
                    {
                        _opponentHurdleKnocked[hIndex, oppIdx] = true;
                        
                        if (!_opponentHurdleRollDone[hIndex, oppIdx])
                        {
                            _opponentHurdleRollDone[hIndex, oppIdx] = true;
                            bool knocked = UnityEngine.Random.value < 0.12f;
                            if (knocked)
                            {
                                if (useBiomechanics && _raceEngine != null)
                                {
                                    _raceEngine.ApplyOpponentHurdleStumble(oppIdx, 0.85f);
                                }

                                var oppAnim = oppIdx < _opponentAnims.Count
                                    ? _opponentAnims[oppIdx] : null;
                                if (oppAnim != null) oppAnim.hurdleStumbleFactor = 1f;

                                var hurdleTransform = _hurdleTransforms[hIndex, laneIndex];
                                if (hurdleTransform != null)
                                {
                                    StartCoroutine(KnockdownHurdleRoutine(hurdleTransform));
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private static GameObject CreateRuntimePrimitive(Transform parent, PrimitiveType type, string name, Vector3 localPosition, Vector3 localScale, Color color)
    {
        var go = GameObject.CreatePrimitive(type);
        go.name = name;
        go.transform.SetParent(parent, false);
        go.transform.localPosition = localPosition;
        go.transform.localScale = localScale;
        var renderer = go.GetComponent<Renderer>();
        if (renderer != null)
        {
            var material = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"))
            {
                color = color
            };
            material.SetFloat("_Glossiness", 0.44f);
            renderer.sharedMaterial = material;
        }
        var collider = go.GetComponent<Collider>();
        if (collider != null)
        {
            UnityEngine.Object.Destroy(collider);
        }
        return go;
    }

    private void ApplyRunnerStyle(WorldGameState state)
    {
        if (runnerRoot == null || state == null)
        {
            return;
        }

        var accent = IntToColor(state.runnerKitColorValue);
        if (_runnerKitMaterial == null)
        {
            _runnerKitMaterial = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"))
            {
                name = "RuntimeRunnerKit"
            };
            _runnerKitMaterial.SetFloat("_Metallic", 0.03f);
            _runnerKitMaterial.SetFloat("_Glossiness", 0.42f);
        }
        _runnerKitMaterial.color = accent;
        WorldRuntimeEnhancer.ApplyAthleteAppearance(runnerRoot, state, _runnerKitMaterial);
    }

    private void ApplyProceduralPose(float t)
    {
        if (runnerRoot == null)
        {
            return;
        }

        var disciplineData = GetCurrentDisciplineData();
        var phase = disciplineData != null ? disciplineData.phaseTuning : new DisciplinePhaseTuning();
        var family = disciplineData != null ? disciplineData.family : "sprint";
        var wave = Mathf.Sin(t * Mathf.PI * _strideFrequency);
        var counterWave = Mathf.Cos(t * Mathf.PI * _strideFrequency);
        var drivePhase = Mathf.Clamp01(1f - t / Mathf.Max(0.08f, phase.drivePhase));
        var transitionPhase = Mathf.Clamp01(Mathf.InverseLerp(phase.drivePhase, Mathf.Max(phase.transitionPhase, phase.drivePhase + 0.05f), t));
        var maxVelocityPhase = Mathf.Clamp01(Mathf.InverseLerp(phase.transitionPhase, Mathf.Max(phase.maxVelocityPhase, phase.transitionPhase + 0.05f), t));
        var fatiguePhase = Mathf.Clamp01(Mathf.InverseLerp(phase.speedEndurancePhase, 1f, t));
        var curveLean = (string.Equals(_currentDiscipline?.Name, "200m", System.StringComparison.OrdinalIgnoreCase) ||
                         string.Equals(_currentDiscipline?.Name, "400m", System.StringComparison.OrdinalIgnoreCase))
            ? Mathf.Lerp(8f, 0f, transitionPhase)
            : 0f;
        var familyPostureOffset = family == "middle_distance" ? -2f : family == "hurdles" ? 2f : 0f;
        var postureLean = _leanDegrees * (0.44f + drivePhase * 0.70f - maxVelocityPhase * 0.10f - fatiguePhase * 0.18f) + familyPostureOffset;
        var armSwing = wave * Mathf.Lerp(52f, 36f, fatiguePhase) * _strideLength;
        var legSwing = -wave * Mathf.Lerp(50f, 33f, fatiguePhase) * _strideLength;
        var shoulderRoll = counterWave * 7f;
        var hipRoll = -counterWave * 5f;
        var driveLift = Mathf.Abs(wave) * Mathf.Lerp(0.075f, 0.032f, maxVelocityPhase);
        var breathing = 1f + Mathf.Sin(t * Mathf.PI * (_strideFrequency * 0.22f)) * 0.018f + fatiguePhase * 0.035f;
        var mouthOpen = 1f + fatiguePhase * 1.15f + Mathf.Abs(wave) * 0.18f;
        var frontSideMechanics = Mathf.Lerp(0.72f, 1.08f, maxVelocityPhase);
        var recoveryKneeLift = Mathf.Lerp(0.86f, 1.18f, maxVelocityPhase);

        ScaleChild("Torso", 1f, breathing, 1f + fatiguePhase * 0.025f);
        ScaleChild("ChestPanel", 1f, breathing, 1f);
        ScaleChild("RaceBib", 1f, breathing, 1f);
        ScaleChild("Mouth", 1f + fatiguePhase * 0.35f, mouthOpen, 1f);

        RotateChild("Torso", 6f + postureLean, shoulderRoll * 0.18f, shoulderRoll * 0.30f + fatiguePhase * 4f - curveLean);
        RotateChild("ChestPanel", 6f + postureLean, shoulderRoll * 0.18f, shoulderRoll * 0.30f + fatiguePhase * 4f - curveLean);
        RotateChild("LeftKitStripe", 6f + postureLean, shoulderRoll * 0.18f, shoulderRoll * 0.30f + fatiguePhase * 4f - curveLean);
        RotateChild("RightKitStripe", 6f + postureLean, shoulderRoll * 0.18f, shoulderRoll * 0.30f + fatiguePhase * 4f - curveLean);
        RotateChild("RaceBib", 6f + postureLean, shoulderRoll * 0.18f, shoulderRoll * 0.30f + fatiguePhase * 4f - curveLean);
        RotateChild("BibNumberBarA", 6f + postureLean, shoulderRoll * 0.18f, shoulderRoll * 0.30f + fatiguePhase * 4f - curveLean);
        RotateChild("BibNumberBarB", 6f + postureLean, shoulderRoll * 0.18f, shoulderRoll * 0.30f + fatiguePhase * 4f - curveLean);
        RotateChild("Head", -7f + Mathf.Abs(wave) * 2f + fatiguePhase * 6f, -shoulderRoll * 0.24f, -shoulderRoll * 0.10f);
        RotateChild("Mouth", -7f + Mathf.Abs(wave) * 2f + fatiguePhase * 6f, -shoulderRoll * 0.24f, -shoulderRoll * 0.10f);
        RotateChild("Hips", 0f, hipRoll * 0.35f, hipRoll - curveLean * 0.75f);
        RotateChild("WaistBand", 0f, hipRoll * 0.35f, hipRoll - curveLean * 0.75f);
        RotateChild("LeftShortLeg", legSwing * 0.35f, 0f, 7f + hipRoll * 0.4f);
        RotateChild("RightShortLeg", -legSwing * 0.35f, 0f, -7f + hipRoll * 0.4f);

        RotateChild("LeftShoulder", 0f, 0f, 10f + shoulderRoll);
        RotateChild("RightShoulder", 0f, 0f, -10f + shoulderRoll);
        RotateChild("LeftArm", 12f + armSwing - drivePhase * 8f, 0f, 20f + shoulderRoll * 0.5f);
        RotateChild("RightArm", 12f - armSwing - drivePhase * 8f, 0f, -20f + shoulderRoll * 0.5f);
        RotateChild("LeftForearm", 28f - armSwing * 0.82f, 0f, 8f);
        RotateChild("RightForearm", 28f + armSwing * 0.82f, 0f, -8f);
        RotateChild("LeftElbow", 18f + armSwing * 0.25f, 0f, 10f);
        RotateChild("RightElbow", 18f - armSwing * 0.25f, 0f, -10f);

        RotateChild("LeftLeg", legSwing * recoveryKneeLift, 0f, 10f + hipRoll * 0.4f);
        RotateChild("RightLeg", -legSwing * recoveryKneeLift, 0f, -10f + hipRoll * 0.4f);
        RotateChild("LeftKnee", legSwing * 0.45f * frontSideMechanics, 0f, 4f);
        RotateChild("RightKnee", -legSwing * 0.45f * frontSideMechanics, 0f, -4f);
        RotateChild("LeftShin", -counterWave * 48f - driveLift * 120f, 0f, 4f);
        RotateChild("RightShin", counterWave * 48f - driveLift * 120f, 0f, -4f);
        RotateChild("LeftShoe", -counterWave * 24f + (wave > 0f ? -8f : 6f), 0f, 0f);
        RotateChild("RightShoe", counterWave * 24f + (wave < 0f ? -8f : 6f), 0f, 0f);
        RotateChild("LeftSpikePlate", -counterWave * 24f + (wave > 0f ? -8f : 6f), 0f, 0f);
        RotateChild("RightSpikePlate", counterWave * 24f + (wave < 0f ? -8f : 6f), 0f, 0f);
        RotateChild("LeftShoeLace", -counterWave * 24f + (wave > 0f ? -8f : 6f), 0f, 0f);
        RotateChild("RightShoeLace", counterWave * 24f + (wave < 0f ? -8f : 6f), 0f, 0f);
        RotateChild("LeftToeSpike", -counterWave * 24f + (wave > 0f ? -8f : 6f), 0f, 0f);
        RotateChild("RightToeSpike", counterWave * 24f + (wave < 0f ? -8f : 6f), 0f, 0f);
        RotateChild("LeftAnkle", -counterWave * 18f, 0f, 0f);
        RotateChild("RightAnkle", counterWave * 18f, 0f, 0f);
    }

    private void ScaleChild(string childName, float xScale, float yScale, float zScale)
    {
        if (_runnerParts.TryGetValue(childName, out var child) && child != null && _runnerPartBaseScales.TryGetValue(childName, out var baseScale))
        {
            child.localScale = new Vector3(baseScale.x * xScale, baseScale.y * yScale, baseScale.z * zScale);
        }
    }

    private float EvaluateHurdleClearance(float forward, out float lift)
    {
        lift = 0f;
        if (!_isHurdleEvent || _hurdlePositions.Length == 0)
        {
            return -1f;
        }

        if (!TryGetNearestHurdleDelta(forward, out var delta))
        {
            return -1f;
        }

        return TrackGeometry.HurdleClearance(delta, _hurdleHeight, out lift);
    }

    private bool TryGetNearestHurdleDelta(float forward, out float delta)
    {
        delta = 999f;
        if (_hurdlePositions.Length == 0)
        {
            return false;
        }

        for (var i = 0; i < _hurdlePositions.Length; i++)
        {
            var currentDelta = forward - _hurdlePositions[i];
            if (Mathf.Abs(currentDelta) < Mathf.Abs(delta))
            {
                delta = currentDelta;
            }
        }

        return true;
    }

    private void ApplyHurdlePose(float phase)
    {
        var rise = Mathf.Sin(phase * Mathf.PI);
        var snap = Mathf.SmoothStep(0f, 1f, phase);
        RotateChild("Torso", -6f - rise * 12f, 0f, rise * 2f);
        RotateChild("Head", 6f - rise * 6f, 0f, 0f);
        RotateChild("Hips", -8f * rise, 0f, -10f * rise);
        RotateChild("LeftArm", 16f - rise * 26f, 0f, 22f);
        RotateChild("RightArm", 18f + rise * 24f, 0f, -22f);
        RotateChild("LeftForearm", -16f - rise * 22f, 0f, 10f);
        RotateChild("RightForearm", 24f + rise * 14f, 0f, -10f);
        RotateChild("LeftLeg", Mathf.Lerp(-74f, 34f, snap), 0f, 4f);
        RotateChild("LeftShin", Mathf.Lerp(8f, -52f, snap), 0f, 0f);
        RotateChild("LeftShoe", Mathf.Lerp(16f, -22f, snap), 0f, 0f);
        RotateChild("RightLeg", 58f - rise * 10f, 22f * rise, -32f * rise);
        RotateChild("RightShin", -82f + rise * 20f, 0f, -16f * rise);
        RotateChild("RightShoe", 12f, 0f, 0f);
        RotateChild("RightSpikePlate", 12f, 0f, 0f);
    }

    private void RotateChild(string childName, float xAngle, float yAngle, float zAngle)
    {
        if (_runnerParts.TryGetValue(childName, out var child) && child != null)
        {
            child.localRotation = Quaternion.Euler(xAngle, yAngle, zAngle);
        }
    }

    private void PrimeRunnerParts()
    {
        _runnerParts.Clear();
        _runnerPartBaseScales.Clear();
        if (runnerRoot == null)
        {
            return;
        }

        CacheRunnerPart("LeftArm");
        CacheRunnerPart("RightArm");
        CacheRunnerPart("LeftShoulder");
        CacheRunnerPart("RightShoulder");
        CacheRunnerPart("LeftForearm");
        CacheRunnerPart("RightForearm");
        CacheRunnerPart("LeftElbow");
        CacheRunnerPart("RightElbow");
        CacheRunnerPart("LeftArmDefinition");
        CacheRunnerPart("RightArmDefinition");
        CacheRunnerPart("LeftWristband");
        CacheRunnerPart("RightWristband");
        CacheRunnerPart("Torso");
        CacheRunnerPart("ChestPanel");
        CacheRunnerPart("LeftKitStripe");
        CacheRunnerPart("RightKitStripe");
        CacheRunnerPart("RaceBib");
        CacheRunnerPart("BibNumberBarA");
        CacheRunnerPart("BibNumberBarB");
        CacheRunnerPart("Head");
        CacheRunnerPart("Mouth");
        CacheRunnerPart("Hips");
        CacheRunnerPart("WaistBand");
        CacheRunnerPart("LeftShortLeg");
        CacheRunnerPart("RightShortLeg");
        CacheRunnerPart("LeftLeg");
        CacheRunnerPart("RightLeg");
        CacheRunnerPart("LeftKnee");
        CacheRunnerPart("RightKnee");
        CacheRunnerPart("LeftShin");
        CacheRunnerPart("RightShin");
        CacheRunnerPart("LeftQuadHighlight");
        CacheRunnerPart("RightQuadHighlight");
        CacheRunnerPart("LeftCalfHighlight");
        CacheRunnerPart("RightCalfHighlight");
        CacheRunnerPart("LeftShoe");
        CacheRunnerPart("RightShoe");
        CacheRunnerPart("LeftSpikePlate");
        CacheRunnerPart("RightSpikePlate");
        CacheRunnerPart("LeftShoeLace");
        CacheRunnerPart("RightShoeLace");
        CacheRunnerPart("LeftToeSpike");
        CacheRunnerPart("RightToeSpike");
        CacheRunnerPart("LeftAnkle");
        CacheRunnerPart("RightAnkle");
    }

    private void CacheRunnerPart(string name)
    {
        var part = RunCyra.Athlete.AthleteRigBuilder.FindDeep(runnerRoot, name);
        if (part != null)
        {
            _runnerParts[name] = part;
            _runnerPartBaseScales[name] = part.localScale;
        }
    }

    private void UpdateHudLabels()
    {
        var state = _state ?? WorldGameStateStore.Load();
        var discipline = _currentDiscipline ?? FindDisciplineProfile(state.focusEvent);
        if (_eventText != null)
        {
            _hudController?.SetEvent(RaceDisciplinePresentationService.BuildHudEventLine(state, GetCurrentDisciplineData(), _weatherLabel, _windMetersPerSecond, IsCurrentRunWindLegal()));
        }
        UpdateBroadcastHud(state, discipline);
        string preRaceBadge = WeatherController.Instance != null ? $"  |  {WeatherController.Instance.GetPreRaceBadgeText()}" : "";
        SetStatus($"{state.athleteName} ready for {discipline.Name} | Lane {state.laneAssignment}{preRaceBadge}");
    }

    private void UpdateBroadcastHud(WorldGameState state, DisciplineProfile discipline)
    {
        if (_broadcastText != null)
        {
            var meet = GameDataProvider.FindMeet(state.activeMeetId);
            var meetName = meet != null ? meet.displayName.ToUpperInvariant() : (string.IsNullOrEmpty(state.activeMeetId) ? "LOCAL OPENER" : state.activeMeetId.Replace('_', ' ').ToUpperInvariant());
            var disciplineLabel = discipline != null ? discipline.Label : state.focusEvent;
            string weatherHud = WeatherController.Instance != null
                ? WeatherController.Instance.GetRaceHudCompact()
                : $"{FormatWeather(_weatherLabel)}  {FormatWindForBroadcast()}";
            _broadcastText.text = $"{meetName}  |  {disciplineLabel}  |  LANE {state.laneAssignment}  |  {weatherHud}";
        }

        if (_rivalText != null)
        {
            _rivalText.text = BuildRivalBroadcastLine();
        }

        if (_lineupText != null)
        {
            if (_running || _replayPlaying)
            {
                string discNmBrd = (discipline?.Name ?? string.Empty).ToUpperInvariant();
                bool isMidBrd    = discNmBrd == "800M" || discNmBrd == "1500M";
                bool isFieldBrd  = IsFieldDiscipline(discNmBrd);
                string liveCue   = isMidBrd  ? "Broadcast focus  |  Lap pace phase  |  Hold rhythm under pressure"
                                 : isFieldBrd ? "Broadcast focus  |  Field attempt  |  Focus and rhythm"
                                 : "Broadcast focus  |  Top speed phase  |  Hold form under pressure";
                _lineupText.text = liveCue;
            }
            else
            {
                _lineupText.text = BuildLineupText(state, discipline);
            }
        }

        if (_broadcastHudLayout.rootPanel != null)
        {
            var meet = GameDataProvider.FindMeet(state.activeMeetId);
            var meetName = meet != null ? meet.displayName.ToUpperInvariant() : (string.IsNullOrEmpty(state.activeMeetId) ? "LOCAL OPENER" : state.activeMeetId.Replace('_', ' ').ToUpperInvariant());
            var disciplineLabel = discipline != null ? discipline.Name : state.focusEvent;
            var tier = meet != null ? meet.tier : "local";
            RaceBroadcastHudService.UpdateMeetIdentityStrip(ref _broadcastHudLayout, meetName, disciplineLabel, tier, "FINAL");

            bool isFldStrip = IsFieldDiscipline(disciplineLabel);
            var pbVal = _eventPersonalBest > 0f ? (isFldStrip ? $"{_eventPersonalBest:0.00}m" : $"{_eventPersonalBest:0.00}s") : "—";
            string[] rivals = GetRivalNamesForBroadcast();
            RaceBroadcastHudService.UpdateLaneStrip(ref _broadcastHudLayout, state.laneAssignment, state.athleteName, pbVal, rivals);

            bool isWindLegal = IsCurrentRunWindLegal();
            if (WeatherController.Instance != null && _broadcastHudLayout.weatherText != null)
            {
                _broadcastHudLayout.weatherText.text = WeatherController.Instance.GetRaceHudText();
            }
            else
            {
                RaceBroadcastHudService.UpdateWeatherStrip(ref _broadcastHudLayout, _weatherLabel, _windMetersPerSecond, isWindLegal);
            }
        }
    }

    private string[] GetRivalNamesForBroadcast()
    {
        var profiles = GameDataProvider.Catalog?.opponents;
        if (profiles == null || profiles.Length == 0) return new string[0];
        var list = new List<string>();
        foreach (var op in profiles)
        {
            if (op != null) list.Add(op.displayName);
        }
        return list.ToArray();
    }

    private string BuildRivalBroadcastLine()
    {
        var profiles = GameDataProvider.Catalog?.opponents;
        if (profiles == null || profiles.Length == 0)
        {
            return $"Broadcast: {_state?.athleteName ?? "Athlete"} vs clock";
        }

        var left = profiles.Length > 0 && profiles[0] != null ? profiles[0].displayName : "Rival A";
        var right = profiles.Length > 1 && profiles[1] != null ? profiles[1].displayName : "Rival B";
        var phase = _running ? "Race live" : _raceFinished ? "Official review" : "Finalists introduced";
        return $"{left}  |  {_state?.athleteName ?? "Athlete"}  |  {right}  |  {phase}";
    }

    private string FormatWindForBroadcast()
    {
        var anemometer = RunCyra.Stadium.TracksideBroadcastEquipmentOrchestrator.EvaluateWindGauge(_windMetersPerSecond);
        return anemometer.digitalLedDisplayString;
    }

    private string BuildLineupText(WorldGameState state, DisciplineProfile discipline)
    {
        var disciplineLabel = discipline != null ? discipline.Label : state.focusEvent;
        var body = string.IsNullOrEmpty(state.runnerBodyType) ? "sprinter" : state.runnerBodyType;
        var contract = string.IsNullOrEmpty(state.currentContractId) ? "academy entry" : state.currentContractId.Replace('_', ' ');
        int spLv  = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed);
        int techLv = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique);
        return $"{state.athleteName}  |  LANE {state.laneAssignment}  |  {disciplineLabel} finalist\n{body} profile  |  Speed Lv{spLv}/100  Tech Lv{techLv}/100  Form {state.form}/100\n{contract}  |  {FormatWeather(_weatherLabel)} {FormatWindForBroadcast()}";
    }

    private void UpdateHudMetrics(float elapsed, float distanceCovered, string cue)
    {
        if (elapsed > 0f && _running)
        {
            _hudRefreshTimer -= Time.deltaTime;
            if (_hudRefreshTimer > 0f && Mathf.Abs(elapsed - _lastHudElapsed) < 0.08f)
            {
                return;
            }

            _hudRefreshTimer = 0.10f;
        }

        if (Mathf.Abs(elapsed - _lastHudElapsed) < 0.005f &&
            Mathf.Abs(distanceCovered - _lastHudDistance) < 0.005f &&
            cue == _lastHudCue)
        {
            return;
        }

        _lastHudElapsed = elapsed;
        _lastHudDistance = distanceCovered;
        _lastHudCue = cue;

        var displayTarget = _currentDiscipline?.DisplayDistance ?? runDistance;
        var displayDistance = runDistance > 0.01f ? Mathf.Clamp01(distanceCovered / runDistance) * displayTarget : distanceCovered;
        var pace = elapsed > 0.01f ? displayDistance / elapsed : 0f;
        if (_metricsText != null)
        {
            var target = Mathf.Max(0f, displayTarget);

            // Live telemetry: instant speed + cadence + gap + mini leaderboard.
            float gap = 0f;
            bool hasGap = false;
            string standings = null;
            if (_running && _raceEngine != null && distanceCovered > 0.5f)
            {
                float bestRival = float.MinValue;
                var rivalDistances = new List<float>();
                var rivalNames = new List<string>();
                for (int i = 0; i < Mathf.Min(RivalCount, _opponentCountsForPlace.Count); i++)
                {
                    if (_opponentCountsForPlace[i])
                    {
                        float oppDist = _raceEngine.GetOpponentDistance(i);
                        bestRival = Mathf.Max(bestRival, oppDist);
                        rivalDistances.Add(oppDist);
                        rivalNames.Add(i < _opponentDisplayNames.Count ? _opponentDisplayNames[i] : null);
                        hasGap = true;
                    }
                }
                if (hasGap)
                {
                    gap = distanceCovered - bestRival;
                    standings = RunCyra.Race.RaceTelemetryService.BuildStandingsLine(
                        distanceCovered, rivalDistances, rivalNames);
                    CrowdReactionManager.Instance?.OnAthleteLeadChanged(gap > 0.5f, gap);
                }
            }

            float liveSpeed = _running ? _lastInstantSpeed : pace;
            float dragCd = -1f;
            float dragForce = -1f;
            float aeroEfficiency = -1f;
            if (RunCyra.Stadium.WindTunnelDragSolver.Instance != null && _running)
            {
                dragCd = RunCyra.Stadium.WindTunnelDragSolver.Instance.currentDragCoefficient;
                dragForce = RunCyra.Stadium.WindTunnelDragSolver.Instance.calculatedDragForce;
                aeroEfficiency = RunCyra.Stadium.WindTunnelDragSolver.Instance.aerodynamicEfficiencyScore;
            }

            float leftPower = -1f;
            float rightPower = -1f;
            float tendonElasticity = -1f;
            if (_proceduralAnimation != null && _running)
            {
                var muscleSolver = _proceduralAnimation.GetComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>();
                if (muscleSolver != null)
                {
                    leftPower = muscleSolver.leftLegPower;
                    rightPower = muscleSolver.rightLegPower;
                    tendonElasticity = muscleSolver.tendonElasticity;
                }
            }

            _hudController?.SetMetrics(RunCyra.Race.RaceTelemetryService.BuildMetricsBlock(
                displayDistance, target, liveSpeed, _tapCombo, cue, gap, hasGap, standings,
                dragCd, dragForce, aeroEfficiency, leftPower, rightPower, tendonElasticity));
        }
        if (_timerText != null)
        {
            string timerStr;
            if (elapsed <= 0f)
            {
                timerStr = "00.00";
            }
            else if (elapsed >= 60f)
            {
                // Middle-distance events: display as m:ss.xx
                int timerMins = Mathf.FloorToInt(elapsed / 60f);
                float timerSecs = elapsed - timerMins * 60f;
                timerStr = $"{timerMins}:{timerSecs:00.00}";
            }
            else
            {
                timerStr = elapsed.ToString("00.00");
            }
            _hudController?.SetTimer(timerStr);
        }
        UpdateRhythmHud();
        UpdateSplitsText();

        // Live PB pace delta — track events only (field event delta shown per-attempt via SetFieldSessionBest)
        if (_eventPersonalBest > 0f)
        {
            string discNmU = (_currentDiscipline?.Name ?? _state?.focusEvent ?? string.Empty).ToUpperInvariant();
            bool isFieldHud = IsFieldDiscipline(discNmU);
            if (!isFieldHud && elapsed > 0.5f && runDistance > 0.01f)
            {
                // During the race: compare current elapsed against the projected PB pace at the same progress point.
                // After the race (distanceCovered == runDistance): show the full finish delta vs PB.
                float t = Mathf.Clamp01(distanceCovered / runDistance);
                float expectedAtPace = t >= 0.995f
                    ? _eventPersonalBest                       // race finished — compare final times
                    : _eventPersonalBest * t;                  // in-race projected pace
                _hudController?.SetPBDelta(elapsed - expectedAtPace, false);

                if (_broadcastHudLayout.rootPanel != null)
                {
                    RaceBroadcastHudService.UpdatePBDelta(ref _broadcastHudLayout, elapsed, expectedAtPace, false);
                }
            }
        }

        if (_broadcastHudLayout.rootPanel != null)
        {
            RaceBroadcastHudService.UpdateTimerPanel(ref _broadcastHudLayout, elapsed, _running, _running ? "running" : "idle");
        }
    }

    private void ResetSplitTimes()
    {
        for (var i = 0; i < _splitTimes.Length; i++)
        {
            _splitTimes[i] = -1f;
        }

        UpdateSplitsText();
    }

    private void RecordSplits(float progress)
    {
        for (var i = 0; i < _splitFractions.Length; i++)
        {
            if (_splitTimes[i] < 0f && progress >= _splitFractions[i])
            {
                _splitTimes[i] = _elapsed;
                // Lap-split VFX flash on LED ribbon — skip the finish-line split
                if (i < _splitFractions.Length - 1)
                    RunCyra.VFX.RaceVFXController.Instance?.OnLapSplit();

                // At 50m (index 1 = 0.50 fraction) — snapshot whether any opponent is ahead.
                // Opponent at time t has done fraction: progress / durationFactor.
                // If durationFactor < 1.0 the opponent is faster → they are ahead of the player.
                if (i == 1)
                {
                    for (int oi = 0; oi < _opponentDurations.Count; oi++)
                    {
                        bool counts = oi < _opponentCountsForPlace.Count && _opponentCountsForPlace[oi];
                        if (counts && _opponentDurations[oi] < 1.0f)
                        {
                            _wasBehindAt50m = true;
                            break;
                        }
                    }
                }
            }
        }
    }

    private void UpdateSplitsText()
    {
        if (_splitsText == null)
        {
            return;
        }

        var displayTarget = _currentDiscipline?.DisplayDistance ?? runDistance;
        _hudController?.SetSplits(
            $"{displayTarget * 0.25f:0.#}m {FormatSplit(_splitTimes[0])} | " +
            $"{displayTarget * 0.50f:0.#}m {FormatSplit(_splitTimes[1])}\n" +
            $"{displayTarget * 0.75f:0.#}m {FormatSplit(_splitTimes[2])} | " +
            $"Finish {FormatSplit(_splitTimes[3])}{FormatPersonalBestDelta(_splitTimes[3])}"
        );
    }

    private static string FormatSplit(float value)
    {
        if (value < 0f) return "--";
        if (value >= 60f)
        {
            int m = UnityEngine.Mathf.FloorToInt(value / 60f);
            float s = value - m * 60f;
            return $"{m}:{s:00.00}";
        }
        return value.ToString("00.00");
    }

    private string FormatPersonalBestDelta(float finishSplit)
    {
        if (finishSplit < 0f || _eventPersonalBest <= 0f)
        {
            return string.Empty;
        }

        string discNm = _currentDiscipline?.Name ?? _state?.focusEvent ?? string.Empty;
        string discNmU = discNm.ToUpperInvariant();
        bool isFieldDelta = IsFieldDiscipline(discNmU);
        string unit = isFieldDelta ? "m" : "s";

        // Track: delta ≤ 0 means faster (PR). Field: delta ≥ 0 means farther (PR).
        var delta = finishSplit - _eventPersonalBest;
        bool isPR = isFieldDelta ? delta >= 0f : delta <= 0f;
        return isPR ? $" | PR {delta:0.00}{unit}" : $" | {delta:+0.00;-0.00}{unit} vs PR";
    }

    private void UpdatePerformanceBars(float progress, float speed, float fatigueMultiplier)
    {
        var displayTarget = _currentDiscipline?.DisplayDistance ?? runDistance;
        var expectedPeak = displayTarget / Mathf.Max(1f, runDurationSeconds) * 1.30f;
        float speed01 = expectedPeak > 0f ? speed / expectedPeak : 0f;
        float fatigue01 = Mathf.Clamp01(fatigueMultiplier - progress * 0.08f);
        float rhythmQuality = Mathf.Clamp01(_tapQuality);

        if (_speedFill != null)
        {
            _hudController?.SetSpeed(speed01);
        }
        if (_fatigueFill != null)
        {
            _hudController?.SetFatigue(fatigue01);
        }
        UpdateRhythmHud();

        if (_broadcastHudLayout.rootPanel != null)
        {
            RaceBroadcastHudService.UpdateSpeedFatigue(ref _broadcastHudLayout, speed01, fatigue01, rhythmQuality);
        }
    }

    private void UpdateRhythmHud()
    {
        if (_rhythmFill != null)
        {
            var rect = _rhythmFill.rectTransform;
            rect.anchorMin = Vector2.zero;
            rect.anchorMax = new Vector2(Mathf.Clamp01(_tapQuality), 1f);
            rect.offsetMin = Vector2.zero;
            rect.offsetMax = Vector2.zero;
            _rhythmFill.color = _tapQuality >= 0.82f
                ? new Color(0.42f, 0.92f, 0.36f, 0.95f)
                : _tapQuality >= 0.58f
                    ? new Color(0.95f, 0.72f, 0.20f, 0.95f)
                    : new Color(0.96f, 0.22f, 0.18f, 0.95f);
        }

        if (_rhythmText != null)
        {
            _rhythmText.text = RaceDisciplinePresentationService.BuildRhythmLabel(_tapQuality, _tapCombo);
        }
    }


    private string BuildRaceCue(float t, float forward)
    {
        // Emergency lactate cramp alert
        if (_proceduralAnimation != null)
        {
            var bioSolver = _proceduralAnimation.GetComponent<RunCyra.Athlete.MetabolicBioSolver>();
            if (bioSolver != null && bioSolver.hasLactateCramp)
            {
                return "CRAMP!";
            }
        }

        if (_isHurdleEvent && TryGetNearestHurdleDelta(forward, out var hurdleDelta) && Mathf.Abs(hurdleDelta) < 2.7f)
        {
            return hurdleDelta < -0.25f ? "Attack hurdle" : "Snap down";
        }

        // Middle-distance, endurance, relay, field, and hurdle event cues
        string disc = (_currentDiscipline?.Name ?? string.Empty).ToUpperInvariant();

        // 1. Relays (4x100m, 4x400m, Mixed 4x400m)
        if (disc.Contains("RELAY") || disc.Contains("4X100") || disc.Contains("4X400"))
        {
            float legProgress = Mathf.Repeat(t * 4f, 1f);
            if (legProgress >= 0.82f && legProgress < 0.94f) return "Zone approach: CALL HOP!";
            if (legProgress >= 0.94f || legProgress < 0.06f) return "BATON HANDOFF!";
            if (legProgress >= 0.06f && legProgress < 0.25f) return "Accelerate away!";
            if (t > 0.88f) return "Anchor sprint to tape!";
            return "Hold legal lane!";
        }

        // 2. Steeplechase
        if (disc.Contains("STEEPLECHASE") || disc.Contains("3000SC"))
        {
            if (t < 0.15f) return "Settle barrier rhythm";
            if (t < 0.70f) return "Step barrier & dry landing";
            if (t < 0.85f) return "Water jump attack!";
            return "Final water barrier surge!";
        }

        // 3. Race Walk
        if (disc.Contains("WALK") || disc.Contains("20KW"))
        {
            if (t < 0.20f) return "Locked knee contact";
            if (t < 0.75f) return "Ground contact & cadence";
            if (t < 0.90f) return "Check card warnings!";
            return "Legal cadence sprint!";
        }

        // 4. Road Marathon / Half Marathon
        if (disc.Contains("MARATHON") || disc.Contains("21K") || disc.Contains("42K"))
        {
            if (t < 0.15f) return "Aerobic threshold pacing";
            if (t < 0.50f) return "Pack drafting & economy";
            if (t < 0.75f) return "Hydration & 5km split";
            if (t < 0.90f) return "Break away from pack!";
            return "Drive through the wall!";
        }

        // 5. Middle-distance events (800m/1500m)
        if (disc == "800M" || disc == "1500M")
        {
            if (t < 0.10f) return "Position early";
            if (t < 0.35f) return "Settle rhythm";
            if (t < 0.65f) return "Hold even splits";
            if (t < 0.82f) return "Conserve — bell coming";
            return "KICK!";
        }

        // 6. Field Events (LJ, TJ, HJ, PV, JT, SP, DT, HT)
        if (IsFieldDiscipline(disc))
        {
            if (disc.Contains("HIGH") || disc.Contains("VAULT") || disc == "HJ" || disc == "PV")
            {
                if (t < 0.40f) return "Accelerate curve";
                if (t < 0.80f) return "Tall takeoff plant!";
                return "Arch & clear bar!";
            }
            if (disc.Contains("JAVELIN") || disc.Contains("SHOT") || disc.Contains("DISCUS") || disc.Contains("HAMMER") || disc == "JT" || disc == "SP" || disc == "DT" || disc == "HT")
            {
                if (t < 0.50f) return "Rotational build-up";
                if (t < 0.85f) return "Brace & lock angle!";
                return "EXPLOSIVE RELEASE!";
            }
            // Long Jump / Triple Jump
            if (t < 0.50f) return "Build runway velocity";
            if (t < 0.85f) return "Attack takeoff board!";
            return "Hang & land deep in pit!";
        }

        // 7. Sprints (60m, 100m, 200m, 300m, 400m)
        if (t < 0.18f)
        {
            return "Drive";
        }
        if (t < 0.48f)
        {
            return "Build";
        }
        if (t < 0.82f)
        {
            return "Relax fast";
        }
        return "Finish dip!";
    }

    private void HandleRaceInput()
    {
        if (_startInputConsumed)
        {
            _startInputConsumed = false;
            return;
        }

        if (WasRaceInputPressed())
        {
            RegisterStrideInput();
        }
    }

    private static bool WasRaceInputPressed()
    {
        if (Input.GetKeyDown(KeyCode.Space) || Input.GetMouseButtonDown(0))
        {
            return true;
        }

        for (var i = 0; i < Input.touchCount; i++)
        {
            if (Input.GetTouch(i).phase == TouchPhase.Began)
            {
                return true;
            }
        }

        return false;
    }

    private void RegisterStrideInput()
    {
        if (_isHurdleEvent && TryGetNearestHurdleIndex(_playerDistance, out int hurdleIndex, out float hurdleDelta))
        {
            float detMin = -2.2f;
            float detMax = -0.6f;
            float perfMin = -1.9f;
            float perfMax = -1.1f;

            if (RunCyra.Athlete.AthleteProceduralAnimation.IsStroboscopicFocusActive)
            {
                detMin = -2.52f;
                detMax = -0.28f;
                perfMin = -2.06f;
                perfMax = -0.94f;
            }

            if (hurdleDelta >= detMin && hurdleDelta <= detMax)
            {
                if (!_playerHurdleJumped[hurdleIndex])
                {
                    _playerHurdleJumped[hurdleIndex] = true;
                    float quality = 0.7f;
                    string timingText = "Dobrý skok";
                    
                    if (hurdleDelta >= perfMin && hurdleDelta <= perfMax)
                    {
                        quality = 1.0f;
                        timingText = "Perfektní skok!";
                        _tapCombo++;
                        _bestTapCombo = Mathf.Max(_bestTapCombo, _tapCombo);
                        _boostTimer = 0.55f;
                        TriggerHaptic("medium");
                        _audioSvc?.Play(AudioEventService.AudioEventType.ButtonTap);
                    }
                    else if (hurdleDelta < perfMin)
                    {
                        timingText = "Předčasný odraz!";
                        if (_raceEngine != null) _raceEngine.ApplyHurdleStumble(0.91f);
                        TriggerHaptic("heavy");
                        _audioSvc?.Play(AudioEventService.AudioEventType.CrampSpasm);
                    }
                    else
                    {
                        timingText = "Pozdní odraz!";
                        if (_raceEngine != null) _raceEngine.ApplyHurdleStumble(0.91f);
                        TriggerHaptic("heavy");
                        _audioSvc?.Play(AudioEventService.AudioEventType.CrampSpasm);
                    }

                    _tapQuality = quality;
                    SetStatus(timingText);
                    UpdateRhythmHud();
                    
                    if (_raceAudio != null)
                    {
                        _raceAudio.AnnounceCue("Jump");
                    }
                    return;
                }
            }
        }

        var activeModel = GetActiveInputModel();
        _raceInput.RegisterStrideInput(_elapsed, activeModel);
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

    private void UpdateProgressFill(float value)
    {
        if (_progressFill == null)
        {
            return;
        }

        _hudController?.SetProgress(value);
    }

    private void UpdateRaceCamera(bool snap)
    {
        _raceCamera ??= Camera.main;
        if (runnerRoot == null || _raceCamera == null)
        {
            return;
        }

        // Broadcast basis: the direction the athlete is travelling, yaw only. Using
        // runnerRoot's own axes would roll the camera with the athlete's bend lean,
        // which no trackside camera does — the horizon has to stay level.
        var camFwd = TrackPathForward(_playerLane, _playerDistance, runDistance);
        if (camFwd.sqrMagnitude < 1e-6f) camFwd = Vector3.forward;
        camFwd = camFwd.normalized;
        var camRight = Vector3.Cross(Vector3.up, camFwd);

        var lineupFocus = GetLineupFocusPoint();
        var focus = runnerRoot.position + Vector3.up * 1.35f + camFwd * 0.85f;
        var raceT = Mathf.Clamp01(_raceProgress);
        Vector3 targetPosition = Vector3.zero;
        float targetFov = 45f;

        if (TryApplyCinematicDirectorPose(snap, camFwd, camRight, ref targetPosition, ref focus, ref targetFov))
        {
            // Dynamically driven by CinematicCameraDirector
        }
        else if (_replayPlaying)
        {
            switch (_currentReplayCameraView)
            {
                case ReplayCameraView.AthleteFollow:
                    targetPosition = runnerRoot.position + camFwd * -2.4f + camRight * 0.8f + Vector3.up * 1.45f;
                    focus = runnerRoot.position + camFwd * 1.8f + Vector3.up * 1.25f;
                    targetFov = 35f;
                    break;
                case ReplayCameraView.TracksideRail:
                    targetPosition = runnerRoot.position + camRight * -3.8f + camFwd * 1.8f + Vector3.up * 0.28f;
                    focus = runnerRoot.position + camFwd * 0.5f + Vector3.up * 0.95f;
                    targetFov = 48f;
                    break;
                case ReplayCameraView.BroadcastTV:
                default:
                    targetPosition = focus + camRight * -6.5f + camFwd * -7.5f + Vector3.up * 4.2f;
                    targetFov = 42f;
                    break;
            }
        }
        else if (_raceFinished)
        {
            var settle = Mathf.Clamp01(_finishPresentationTime / 1.2f);
            var heroSide = Mathf.Lerp(-2.4f, -5.2f, settle);
            var heroForward = Mathf.Lerp(-4.2f, -10.2f, settle);
            targetPosition = focus + camRight * heroSide + camFwd * heroForward + Vector3.up * Mathf.Lerp(2.4f, 3.7f, settle);
            focus += Vector3.up * 0.18f + camFwd * 0.52f;
            targetFov = Mathf.Lerp(40f, 44f, settle);
        }
        else if (_raceSequenceActive && !_running)
        {
            var introPhase = Mathf.Repeat(_countdownPresentationTime, 3f);
            if (introPhase < 0.95f)
            {
                focus = lineupFocus + Vector3.up * 1.82f + camFwd * 0.18f;
                targetPosition = focus - camRight * 5.8f - camFwd * 3.7f + Vector3.up * 0.85f;
                targetFov = 37f;
            }
            else if (introPhase < 1.9f)
            {
                focus = lineupFocus + Vector3.up * 1.58f + camFwd * 0.56f;
                targetPosition = focus - camFwd * 9.4f + Vector3.up * 1.4f;
                targetFov = 34f;
            }
            else
            {
                focus = runnerRoot.position + Vector3.up * 1.18f + camFwd * 0.74f;
                targetPosition = focus + camRight * -2.5f + camFwd * -3.8f + Vector3.up * 0.92f;
                targetFov = 32f;
            }
        }
        else if (_running && raceT < 0.18f)
        {
            targetPosition = focus + camRight * -3.8f + camFwd * -5.2f + Vector3.up * 1.8f;
            targetFov = 42f;
        }
        else if (_running && raceT < 0.52f)
        {
            var sideRail = Mathf.Lerp(-3.4f, -2.8f, raceT / 0.52f);
            var lookAhead = Mathf.Lerp(-5.8f, -7.2f, raceT / 0.52f);
            targetPosition = focus + camRight * sideRail + camFwd * lookAhead + Vector3.up * 2.0f;
            targetFov = 45f;
        }
        else if (_running && raceT > 0.82f)
        {
            targetPosition = focus + camRight * -2.2f + camFwd * -8.8f + Vector3.up * 2.3f;
            targetFov = 44f;
        }
        else
        {
            var side = camRight * -3.0f;
            var behind = camFwd * (_running ? -6.6f : -7.4f);
            var height = Vector3.up * (_running ? 2.2f : 2.8f);
            targetPosition = focus + side + behind + height;
            targetFov = _running ? 47f : 42f;
        }
        var cameraTransform = _raceCamera.transform;

        if (snap)
        {
            cameraTransform.position = targetPosition;
        }
        else
        {
            var smoothTime = CinematicCameraDirector.GetSmoothingTime(AdaptiveQualityScaler.ActiveTier, _running);
            cameraTransform.position = Vector3.SmoothDamp(
                cameraTransform.position,
                targetPosition,
                ref _cameraVelocity,
                smoothTime
            );
        }

        cameraTransform.rotation = Quaternion.Slerp(
            cameraTransform.rotation,
            Quaternion.LookRotation(focus - cameraTransform.position, Vector3.up),
            snap ? 1f : (_running && raceT > 0.82f ? 0.18f : _raceSequenceActive && !_running ? 0.10f : 0.12f)
        );
        _raceCamera.fieldOfView = Mathf.Lerp(_raceCamera.fieldOfView, targetFov, snap ? 1f : 0.08f);
    }

    private Vector3 GetLineupFocusPoint()
    {
        var total = runnerRoot.position;
        var count = 1f;
        for (var i = 0; i < _opponentRoots.Count; i++)
        {
            if (_opponentRoots[i] == null || (i < _opponentCountsForPlace.Count && !_opponentCountsForPlace[i]))
            {
                continue;
            }

            total += _opponentRoots[i].position;
            count += 1f;
        }

        return total / Mathf.Max(1f, count);
    }

    private void EnsureAudioClips()
    {
        _countdownClip ??= presentationAssets != null && presentationAssets.audioBank != null && presentationAssets.audioBank.countdownClip != null
            ? presentationAssets.audioBank.countdownClip
            : RacePresentationService.CreateToneClip("CountdownTone", 880f, 0.09f, 0.18f);
        _startClip ??= presentationAssets != null && presentationAssets.audioBank != null && presentationAssets.audioBank.startClip != null
            ? presentationAssets.audioBank.startClip
            : RacePresentationService.CreateToneClip("StartGunTone", 150f, 0.18f, 0.42f);
        _finishClip ??= presentationAssets != null && presentationAssets.audioBank != null && presentationAssets.audioBank.finishClip != null
            ? presentationAssets.audioBank.finishClip
            : RacePresentationService.CreateToneClip("FinishTone", 660f, 0.22f, 0.24f);
    }

    private void ApplyPresentationAssets()
    {
        if (presentationAssets == null)
        {
            return;
        }

        var stadiumRoot = StadiumRoot;
        TryInstantiateSetPiece(stadiumRoot, presentationAssets.crowdSetPrefab, "CrowdSetInstance");
        TryInstantiateSetPiece(stadiumRoot, presentationAssets.scoreboardSetPrefab, "ScoreboardSetInstance");
        TryAttachAthletePresentationModel();
        ApplyGhostPresentationMaterial();
    }

    private void TryInstantiateSetPiece(Transform parent, GameObject prefab, string instanceName)
    {
        if (parent == null || prefab == null || parent.Find(instanceName) != null)
        {
            return;
        }

        var instance = Instantiate(prefab, parent);
        instance.name = instanceName;
        instance.transform.localPosition = Vector3.zero;
        instance.transform.localRotation = Quaternion.identity;
        instance.transform.localScale = Vector3.one;
    }

    private void TryAttachAthletePresentationModel()
    {
        if (presentationAssets == null || presentationAssets.athleteModelPrefab == null || runnerRoot == null)
        {
            return;
        }

        var existing = runnerRoot.Find("AthletePresentationModel");
        if (existing != null)
        {
            return;
        }

        var instance = Instantiate(presentationAssets.athleteModelPrefab, runnerRoot);
        instance.name = "AthletePresentationModel";
        instance.transform.localPosition = Vector3.zero;
        instance.transform.localRotation = Quaternion.identity;
        instance.transform.localScale = Vector3.one;

        var renderers = runnerRoot.GetComponentsInChildren<Renderer>(true);
        for (var i = 0; i < renderers.Length; i++)
        {
            if (renderers[i] != null && !renderers[i].transform.IsChildOf(instance.transform))
            {
                renderers[i].enabled = false;
            }
        }
    }

    private void ApplyGhostPresentationMaterial()
    {
        if (_replayGhostRoot == null || presentationAssets == null || presentationAssets.ghostMaterial == null)
        {
            return;
        }

        var renderers = _replayGhostRoot.GetComponentsInChildren<Renderer>(true);
        for (var i = 0; i < renderers.Length; i++)
        {
            renderers[i].sharedMaterial = presentationAssets.ghostMaterial;
        }
    }

    private void PlayClip(AudioClip clip)
    {
        if (_audioSource == null || clip == null)
        {
            return;
        }

        _audioSource.PlayOneShot(clip, 0.55f);
    }

    // ── Field VFX + Camera anchor wiring ─────────────────────────────────────
    /// <summary>
    /// After WorldRuntimeEnhancer builds the field event geometry, locate the
    /// TakeoffBoard and SandPit GameObjects by name and hand their transforms to
    /// RaceVFXController so particle effects spawn at the correct world positions,
    /// and to BroadcastCameraController for proper field-event cinematic framing.
    ///
    /// A synthetic "RunwayMid" anchor is created at the geometric midpoint between
    /// the runway start and the takeoff board, used for the approach-tracking shot.
    ///
    /// All anchors fall back gracefully when geometry objects are absent.
    /// </summary>
    private static void WireFieldVFXAnchors(string focusEvent)
    {
        string evN   = (focusEvent ?? string.Empty).ToUpperInvariant();
        bool isField = IsFieldDiscipline(evN);
        if (!isField) return;

        bool isTJ = evN == "TJ" || evN.Contains("TRIPLE");
        bool isHJ = evN == "HJ" || evN.Contains("HIGH JUMP");
        bool isPV = evN == "PV" || evN.Contains("POLE VAULT");
        bool isJT = evN == "JT" || evN.Contains("JAVELIN");
        bool isSP = evN == "SP" || evN.Contains("SHOT PUT");

        // Names produced by WorldRuntimeEnhancer and SpawnFieldApparatus
        string boardName = isTJ ? "TJBoardHop" : "TakeoffBoard";
        string pitName   = isTJ ? "TJSandPit"  : "SandPit";

        var boardGO = GameObject.Find(boardName);
        var pitGO   = GameObject.Find(pitName);

        // Apparatus objects for vertical jumps and throws
        GameObject appGO = null;
        GameObject secGO = null;
        if (isHJ)
        {
            appGO = GameObject.Find("FieldApparatus_HighJump/Crossbar") ?? GameObject.Find("FieldApparatus_HighJump");
            secGO = GameObject.Find("FieldApparatus_HighJump/LandingMat") ?? appGO;
        }
        else if (isPV)
        {
            appGO = GameObject.Find("FieldApparatus_PoleVault/Crossbar") ?? GameObject.Find("FieldApparatus_PoleVault");
            secGO = GameObject.Find("FieldApparatus_PoleVault/LandingMat") ?? appGO;
        }
        else if (isJT)
        {
            appGO = GameObject.Find("FieldApparatus_Javelin/ThrowArc") ?? GameObject.Find("FieldApparatus_Javelin");
            secGO = GameObject.Find("FieldApparatus_Javelin/Sector") ?? appGO;
        }
        else if (isSP)
        {
            appGO = GameObject.Find("FieldApparatus_ShotPut/Stopboard") ?? GameObject.Find("FieldApparatus_ShotPut");
            secGO = GameObject.Find("FieldApparatus_ShotPut/Sector") ?? appGO;
        }

        // ── 1. VFX anchors ────────────────────────────────────────────────────
        var vfx = RunCyra.VFX.RaceVFXController.Instance;
        if (vfx != null)
        {
            if (boardGO != null) vfx.takeoffBoardTransform   = boardGO.transform;
            if (pitGO   != null) vfx.sandPitCenterTransform  = pitGO.transform;
        }

        // ── 2. Broadcast camera anchors ───────────────────────────────────────
        var cam = RunCyra.Camera.BroadcastCameraController.Instance
                  ?? UnityEngine.Object.FindAnyObjectByType<RunCyra.Camera.BroadcastCameraController>();
        if (cam != null)
        {
            if (boardGO != null) cam.boardAnchor      = boardGO.transform;
            if (pitGO   != null) cam.pitCentreAnchor  = pitGO.transform;
            if (appGO   != null) cam.apparatusAnchor  = appGO.transform;
            if (secGO   != null) cam.sectorAnchor     = secGO.transform;

            // Runway midpoint: halfway between runway start and the board/circle.
            // LJ runway starts ~7.1 m before the board; TJ runway starts ~9.8 m before.
            float runwayHalfLen = isTJ ? 9.8f : (isJT ? 12.0f : (isPV ? 15.0f : 7.1f));
            var anchorBase = boardGO != null ? boardGO.transform : (appGO != null ? appGO.transform : null);
            if (anchorBase != null)
            {
                Vector3 boardPos  = anchorBase.position;
                // Runway runs along -Z from the board
                Vector3 midPos    = boardPos + new Vector3(0f, 0.5f, -runwayHalfLen * 0.5f);
                var midGO = new GameObject("RunwayMidAnchor");
                midGO.transform.position = midPos;
                cam.runwayMidAnchor = midGO.transform;
            }
        }

        GameLog.Log($"[StadiumRace] Field anchors wired — board={boardGO != null} " +
                  $"pit={pitGO != null} app={appGO != null} cam={cam != null}");
    }

    private void ApplyStadiumVisuals()
    {
        RenderSettings.fog = true;
        RenderSettings.fogMode = FogMode.ExponentialSquared;
        RenderSettings.fogDensity = 0.0045f;
        RenderSettings.fogColor = new Color(0.64f, 0.79f, 0.86f);
        RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
        RenderSettings.ambientLight = new Color(0.56f, 0.60f, 0.64f);

        _raceCamera ??= Camera.main;
        if (_raceCamera != null)
        {
            _raceCamera.clearFlags = CameraClearFlags.SolidColor;
            _raceCamera.backgroundColor = new Color(0.38f, 0.58f, 0.76f);
            _raceCamera.fieldOfView = 50f;
        }

        var mainLight = FindAnyObjectByType<Light>();
        if (mainLight != null)
        {
            mainLight.type = LightType.Directional;
            mainLight.color = new Color(1f, 0.92f, 0.78f);
            mainLight.intensity = 1.22f;
            mainLight.transform.rotation = Quaternion.Euler(46f, -32f, 0f);
        }
    }

    private IEnumerator LoadCampusAsync()
    {
        if (_primaryButton != null)
        {
            _primaryButton.interactable = false;
        }

        SetStatus("Loading campus");
        var operation = SceneManager.LoadSceneAsync("MainMapScene", LoadSceneMode.Single);
        if (operation != null)
        {
            while (!operation.isDone)
            {
                yield return null;
            }
        }
    }

    private void SetStatus(string value)
    {
        if (_statusText != null)
        {
            _hudController?.SetStatus(value);
        }
    }

    private static Color IntToColor(int value)
    {
        var bytes = System.BitConverter.GetBytes(value);
        return new Color32(bytes[2], bytes[1], bytes[0], bytes[3] == 0 ? (byte)255 : bytes[3]);
    }

    private static int ColorToArgb(Color color)
    {
        var color32 = (Color32)color;
        return (color32.a << 24) | (color32.r << 16) | (color32.g << 8) | color32.b;
    }

    private static Image CreatePanel(Transform parent, string name, Color color)
    {
        return RuntimeUiFactory.CreatePanel(parent, name, color);
    }

    private static Button CreateButton(Transform parent, string name, string label, Color color, int fontSize = 20)
    {
        return RuntimeUiFactory.CreateButton(parent, name, label, color, fontSize);
    }

    private static TextMeshProUGUI CreateText(Transform parent, string name, string value, int fontSize, TextAnchor alignment)
    {
        return RuntimeUiFactory.CreateText(parent, name, value, fontSize, alignment);
    }

    private static void Stretch(RectTransform rect, float left, float right, float top, float bottom)
    {
        RuntimeUiFactory.Stretch(rect, left, right, top, bottom);
    }

    /// <summary>
    /// Derives the canonical tier string from a meetId for use in ranking-points,
    /// fan-gain, and challenge-evaluation.
    ///
    /// Order matters: "continental" must be tested before "national" because
    /// "continental_*" strings contain "national" as a substring.
    /// </summary>
    private static string GetMeetTierFromId(string meetId)
    {
        if (string.IsNullOrEmpty(meetId)) return "local";
        if (meetId.StartsWith("diamond",     System.StringComparison.OrdinalIgnoreCase)) return "diamond";
        if (meetId.StartsWith("world",       System.StringComparison.OrdinalIgnoreCase)) return "world";
        if (meetId.StartsWith("continental", System.StringComparison.OrdinalIgnoreCase)) return "continental";
        if (meetId.StartsWith("national",    System.StringComparison.OrdinalIgnoreCase)) return "national";
        if (meetId.StartsWith("regional",    System.StringComparison.OrdinalIgnoreCase)) return "regional";
        return "local";
    }

    public void UpdateProceduralAnimationReference(RunCyra.Athlete.AthleteProceduralAnimation anim)
    {
        _proceduralAnimation = anim;
        if (_proceduralAnimation != null)
        {
            var go = _proceduralAnimation.gameObject;
            var bioSolver = go.GetComponent<RunCyra.Athlete.MetabolicBioSolver>();
            if (bioSolver == null)
            {
                bioSolver = go.AddComponent<RunCyra.Athlete.MetabolicBioSolver>();
            }
            bioSolver.LoadGeneticProfile(_state);

            var muscleSolver = go.GetComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>();
            if (muscleSolver == null)
            {
                muscleSolver = go.AddComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>();
            }
            muscleSolver.LoadGeneticProfile(_state);

            var synergySolver = go.GetComponent<RunCyra.Athlete.GearSynergySolver>();
            if (synergySolver == null)
            {
                synergySolver = go.AddComponent<RunCyra.Athlete.GearSynergySolver>();
            }
            synergySolver.EvaluateSynergies(_state);

            var dragSolver = go.GetComponent<RunCyra.Stadium.WindTunnelDragSolver>();
            if (dragSolver == null)
            {
                dragSolver = go.AddComponent<RunCyra.Stadium.WindTunnelDragSolver>();
            }
        }
    }
}
