import '../../services/crash_reporting_service.dart';
import '../../services/feedback/feedback_history_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import '../../utils/numeric_form_validators.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import '../../widgets/common/feedback_history_sheet.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:latlong2/latlong.dart' as ll;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/user_zones.dart';
import '../../services/nutrition/smart_hydration_service.dart';
import '../../services/training/activity_recording_service.dart';
import '../../services/training/guided_route_tracker.dart';
import '../../services/training/live_interval_controller.dart';
import '../../widgets/common/single_pointer_zoom_controls.dart';
import '../../services/training/race_pacing_strategizer_service.dart';
import '../../services/training/recording_checkpoint_store.dart';
import '../../services/training/session_heart_rate_backfill_service.dart';
import '../../services/training/shoe_wear_alert_evaluator.dart';
import '../../services/app_refresh_service.dart';
import '../../services/training/training_plan_service.dart';
import '../../services/training/training_service.dart';
import '../../services/wellness/platform_health_reader.dart';
import '../../widgets/map/map_tile_presets.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../models/segment_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/map/live_segment_service.dart';
import '../../services/map/saved_routes_service.dart';
import '../../services/map/territory_capture_service.dart';
import '../../services/map_service.dart';
import '../../models/map/territory_models.dart';
import '../../widgets/map/mini_route_silhouette.dart';
import '../../widgets/map/segment_finish_celebration_dialog.dart';
import '../../services/haptic_service.dart';
import '../../services/accessibility_announcer.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/map/live_segment_duel_hud.dart';
import '../../widgets/training/live_split_hud_banner.dart';
import '../../models/live/live_models.dart';
import '../../services/live/live_beacon_service.dart';
import '../../services/sensors/ble_heart_rate_service.dart';
import '../../services/privacy/privacy_geofence_service.dart';
import 'tactical_race_pacing_screen.dart';
import 'training_session_detail_screen.dart';
import '../../services/audio/ai_pace_audio_coach_service.dart';
import '../../services/native/watch_connectivity_service.dart';
import '../../widgets/common/accessible_map_scope.dart';
import '../../widgets/common/map_directional_pan_overlay.dart';

Future<SavedRoute?> _parseGpxRouteIsolate(
  ({
    String? path,
    Uint8List? bytes,
    String fallbackName,
    ActivityType activityType,
  })
  args,
) async {
  final xmlContent = args.bytes != null
      ? utf8.decode(args.bytes!, allowMalformed: true)
      : await File(args.path!).readAsString();
  return SavedRoutesService.parseGpxRoute(
    xmlContent,
    fallbackName: args.fallbackName,
    activityType: args.activityType,
  );
}

class ActivityRecordingScreen extends StatefulWidget {
  static bool isScreenOpen = false;
  final bool returnSessionOnly;
  final double? initialTargetPace;
  final LiveSegment? initialSegmentDuel;
  final GhostPacerType? initialGhostType;
  final ActivityType? initialActivityType;
  final List<LatLng>? initialGuidedRoute;
  final String? initialGuidedRouteName;
  final String? initialEquipmentId;
  final bool openIntervalPickerOnStart;
  final int? initialCadenceSpm;
  final String? plannedPlanId;
  final String? plannedWorkoutId;
  final IntervalWorkoutPreset? initialIntervalPreset;
  final bool autoStart;

  const ActivityRecordingScreen({
    super.key,
    this.returnSessionOnly = false,
    this.initialTargetPace,
    this.initialSegmentDuel,
    this.initialGhostType,
    this.initialActivityType,
    this.initialGuidedRoute,
    this.initialGuidedRouteName,
    this.initialEquipmentId,
    this.openIntervalPickerOnStart = false,
    this.initialCadenceSpm,
    this.plannedPlanId,
    this.plannedWorkoutId,
    this.initialIntervalPreset,
    this.autoStart = false,
  });

  @override
  State<ActivityRecordingScreen> createState() =>
      _ActivityRecordingScreenState();
}

class _ActivityRecordingScreenState extends State<ActivityRecordingScreen>
    with WidgetsBindingObserver {
  final ActivityRecordingService _recordingService =
      ActivityRecordingService.shared;
  final TrainingService _trainingService = TrainingService();
  static const SessionHeartRateBackfillService _heartRateBackfill =
      SessionHeartRateBackfillService();
  static const SmartHydrationService _hydrationService =
      SmartHydrationService();
  static const RacePacingStrategizerService _pacingStrategizer =
      RacePacingStrategizerService();

  static const String _mapDarkModePrefKey = 'recording_map_dark_mode';
  static const String _autoPausePrefKey = 'recording_auto_pause_enabled';

  ActivityType _selectedType = ActivityType.running;
  bool _isSaving = false;
  late final MapController _mapController;
  final LiveIntervalController _intervalController = LiveIntervalController();
  bool _followUser = true;
  bool _showMap = true;
  bool _isDarkMap = true;
  bool _autoPauseEnabled = true;
  bool _isScreenLocked = false;
  RecordingCheckpoint? _pendingCheckpoint;
  GuidedRouteTracker? _guidedRouteTracker;
  GuidedRouteProgress? _guidedRouteProgress;
  List<EquipmentItem> _availableGear = const <EquipmentItem>[];
  EquipmentItem? _selectedGear;
  double? _selectedGhostPace;
  LiveSegment? _activeSegment;
  GhostPacerTarget? _activeGhostTarget;
  final ValueNotifier<LiveSegmentDuelState?> _activeSegmentDuelNotifier =
      ValueNotifier<LiveSegmentDuelState?>(null);
  late final ValueNotifier<({bool isRecording, bool isPaused})>
  _recordingStateNotifier;
  double? _lastCameraLat;
  double? _lastCameraLng;
  double? _lastTelemetryLat;
  double? _lastTelemetryLng;
  double? _lastTelemetryDistanceMeters;
  int? _lastTelemetryElapsedSec;
  List<LiveSegment> _allSegments = [];
  DateTime? _segmentStartTime;
  double _segmentUserDistanceMeters = 0.0;
  StreamSubscription<BeaconCheer>? _beaconCheerSub;
  bool _autoStartLiveBeacon = false;
  bool _isVoiceCoachEnabled = AiPaceAudioCoachService.instance.isEnabled;
  int _announcedSplitsCount = 0;
  DateTime? _lastPaceCorrectionTime;
  String? _activeCoachCueMessage;
  Timer? _coachCueDismissTimer;
  StreamSubscription<AudioCoachEvent>? _audioCoachSub;
  LiveSplitBannerData? _activeSplitBanner;
  Timer? _splitBannerDismissTimer;
  int _lastSeenSplitsCount = 0;
  int? _activeMetronomeSpm;
  StreamSubscription<WatchIncomingCommand>? _watchCommandSub;
  TerritorySnapshot? _territorySnapshot;
  LiveLoopPreview _cachedLiveLoopPreview = LiveLoopPreview.empty;
  int _cachedLiveLoopPointCount = 0;
  DateTime? _cachedLiveLoopAt;
  TerritorySnapshot? _cachedLiveLoopSnapshot;
  bool _isEvaluatingLiveLoop = false;
  int _liveLoopEvalToken = 0;
  List<Polygon> _cachedBaseTerritoryPolygons = const <Polygon>[];
  TerritorySnapshot? _cachedBaseTerritorySnapshot;

  List<ll.LatLng> _cachedLiveRoutePoints = <ll.LatLng>[];
  int _cachedLiveRouteLen = 0;
  double? _cachedLiveRouteLastLat;
  double? _cachedLiveRouteLastLng;

  GuidedRouteTracker? _cachedGuidedTracker;
  List<ll.LatLng> _cachedGuidedRoutePoints = const <ll.LatLng>[];

  List<ll.LatLng> _getCachedLiveRoutePoints() {
    final source = _recordingService.route;
    final len = source.length;
    if (len == 0) {
      if (_cachedLiveRouteLen != 0) {
        _cachedLiveRoutePoints = <ll.LatLng>[];
        _cachedLiveRouteLen = 0;
        _cachedLiveRouteLastLat = null;
        _cachedLiveRouteLastLng = null;
      }
      return _cachedLiveRoutePoints;
    }

    final prevLen = _cachedLiveRouteLen;
    final canAppend =
        len >= prevLen &&
        prevLen > 0 &&
        source[prevLen - 1].latitude == _cachedLiveRouteLastLat &&
        source[prevLen - 1].longitude == _cachedLiveRouteLastLng;

    if (canAppend) {
      if (len > prevLen) {
        for (int i = prevLen; i < len; i++) {
          final p = source[i];
          _cachedLiveRoutePoints.add(ll.LatLng(p.latitude, p.longitude));
        }
        _cachedLiveRouteLen = len;
        final last = source.last;
        _cachedLiveRouteLastLat = last.latitude;
        _cachedLiveRouteLastLng = last.longitude;
      }
      return _cachedLiveRoutePoints;
    }

    _cachedLiveRoutePoints = source
        .map((p) => ll.LatLng(p.latitude, p.longitude))
        .toList(growable: true);
    _cachedLiveRouteLen = len;
    final last = source.last;
    _cachedLiveRouteLastLat = last.latitude;
    _cachedLiveRouteLastLng = last.longitude;
    return _cachedLiveRoutePoints;
  }

  List<ll.LatLng> _getCachedGuidedRoutePoints() {
    final tracker = _guidedRouteTracker;
    if (identical(tracker, _cachedGuidedTracker)) {
      return _cachedGuidedRoutePoints;
    }
    _cachedGuidedTracker = tracker;
    if (tracker == null) {
      _cachedGuidedRoutePoints = const <ll.LatLng>[];
    } else {
      _cachedGuidedRoutePoints = tracker.route
          .map((p) => ll.LatLng(p.latitude, p.longitude))
          .toList(growable: false);
    }
    return _cachedGuidedRoutePoints;
  }

  void _scheduleLiveLoopEvaluation(
    List<ll.LatLng> liveRoutePoints,
    List<CapturedTerritory> rivals,
  ) {
    if (!_recordingService.isRecording || liveRoutePoints.length < 4) {
      if (_cachedLiveLoopPointCount != 0 ||
          _cachedLiveLoopAt != null ||
          _cachedLiveLoopPreview.isClosable ||
          _cachedLiveLoopPreview.previewPolygon.isNotEmpty) {
        _liveLoopEvalToken++;
        _isEvaluatingLiveLoop = false;
        _cachedLiveLoopPreview = LiveLoopPreview.empty;
        _cachedLiveLoopPointCount = 0;
        _cachedLiveLoopAt = null;
        _cachedLiveLoopSnapshot = _territorySnapshot;
      }
      return;
    }

    if (_isEvaluatingLiveLoop) return;

    final now = DateTime.now();
    final shouldRecompute =
        _cachedLiveLoopAt == null ||
        !identical(_territorySnapshot, _cachedLiveLoopSnapshot) ||
        (liveRoutePoints.length - _cachedLiveLoopPointCount).abs() >= 3 ||
        now.difference(_cachedLiveLoopAt!) >= const Duration(seconds: 3);

    if (!shouldRecompute) return;

    final token = ++_liveLoopEvalToken;
    final pointCount = liveRoutePoints.length;
    final snapshot = _territorySnapshot;
    final routeCopy = List<ll.LatLng>.of(liveRoutePoints, growable: false);
    final rivalsCopy = List<CapturedTerritory>.of(rivals, growable: false);

    _isEvaluatingLiveLoop = true;
    _cachedLiveLoopPointCount = pointCount;
    _cachedLiveLoopAt = now;
    _cachedLiveLoopSnapshot = snapshot;

    unawaited(
      compute(TerritoryCaptureService.evaluateLiveLoopIsolate, (
            currentRoute: routeCopy,
            rivals: rivalsCopy,
          ))
          .then((preview) {
            if (!mounted ||
                token != _liveLoopEvalToken ||
                !_recordingService.isRecording) {
              return;
            }
            setState(() {
              _cachedLiveLoopPreview = preview;
            });
          })
          .catchError((_) {})
          .whenComplete(() {
            if (token == _liveLoopEvalToken) {
              _isEvaluatingLiveLoop = false;
            }
          }),
    );
  }

  List<Polygon> _getBaseTerritoryPolygons() {
    final snap = _territorySnapshot;
    if (identical(snap, _cachedBaseTerritorySnapshot)) {
      return _cachedBaseTerritoryPolygons;
    }
    _cachedBaseTerritorySnapshot = snap;
    if (snap == null) {
      _cachedBaseTerritoryPolygons = const <Polygon>[];
      return _cachedBaseTerritoryPolygons;
    }
    _cachedBaseTerritoryPolygons = <Polygon>[
      for (final r in snap.rivalTerritories)
        if (r.polygon.length >= 3)
          Polygon(
            points: r.polygon,
            color: r.color.withValues(alpha: 0.12),
            borderColor: r.color.withValues(alpha: 0.55),
            borderStrokeWidth: 1.5,
          ),
      for (final p in snap.playerTerritories)
        if (p.polygon.length >= 3) ...[
          Polygon(
            points: p.polygon,
            color: Colors.transparent,
            borderColor: p.color.withValues(alpha: 0.34),
            borderStrokeWidth: 6.5,
          ),
          Polygon(
            points: p.polygon,
            color: p.color.withValues(alpha: 0.22),
            borderColor: p.color.withValues(alpha: 0.90),
            borderStrokeWidth: 2.0,
          ),
        ],
    ];
    return _cachedBaseTerritoryPolygons;
  }

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
    ActivityRecordingScreen.isScreenOpen = true;
    WidgetsBinding.instance.addObserver(this);
    _watchCommandSub = WatchConnectivityService.instance.commands.listen(
      _handleWatchCommand,
    );
    if (widget.initialActivityType != null) {
      _selectedType = widget.initialActivityType!;
    }
    if (widget.initialGuidedRoute != null &&
        widget.initialGuidedRoute!.length >= 2) {
      final tracker = GuidedRouteTracker(
        route: widget.initialGuidedRoute!,
        routeName: widget.initialGuidedRouteName,
      );
      if (tracker.isValid) {
        _guidedRouteTracker = tracker;
        _guidedRouteProgress = tracker.initialProgress();
      }
    }
    _mapController = MapController();
    _recordingService.onAutoPauseStateChanged = _handleAutoPauseStateChanged;
    _intervalController.onCountdownTick = (secondsRemaining, upcoming) {
      HapticFeedback.selectionClick();
      _showCoachCue(
        'Za $secondsRemaining s…',
        duration: const Duration(milliseconds: 950),
      );
      if (_isVoiceCoachEnabled) {
        unawaited(
          AiPaceAudioCoachService.instance.speakWithDucking(
            '$secondsRemaining',
            eventType: AudioCoachEventType.intervalCountdown,
            speechDuration: const Duration(milliseconds: 650),
          ),
        );
      }
    };
    _intervalController.onDistanceWarning = (metersRemaining) {
      HapticFeedback.mediumImpact();
      final distText = UnitPreferencesService.instance
          .formatShortDistanceMeters(metersRemaining.toDouble());
      _showCoachCue(
        '{dist} left in interval'.trWith({'dist': distText}),
        duration: const Duration(seconds: 2),
      );
      if (_isVoiceCoachEnabled) {
        unawaited(
          AiPaceAudioCoachService.instance.speakWithDucking(
            '{dist} remaining!'.trWith({'dist': distText}),
            eventType: AudioCoachEventType.midIntervalMilestone,
            speechDuration: const Duration(milliseconds: 1400),
          ),
        );
      }
    };
    _recordingStateNotifier =
        ValueNotifier<({bool isRecording, bool isPaused})>((
          isRecording: _recordingService.isRecording,
          isPaused: _recordingService.isPaused,
        ));
    _recordingService.addListener(_onRecordingServiceUpdate);
    _beaconCheerSub = LiveBeaconService.instance.cheerStream.listen((cheer) {
      if (!mounted) return;
      _showIncomingCheerBanner(
        LiveCheerEvent(
          id: cheer.id,
          type: LiveCheerType.clap,
          senderId: 'beacon_${cheer.id}',
          senderName: cheer.senderName,
          recipientId: 'runner',
          timestamp: cheer.createdAt,
          message: cheer.message,
        ),
      );
    });
    _audioCoachSub = AiPaceAudioCoachService.instance.events.listen((event) {
      if (!mounted) return;
      if (event.type != AudioCoachEventType.duckingStarted &&
          event.type != AudioCoachEventType.duckingEnded) {
        FeedbackHistoryService.instance.record(
          event.text,
          source: FeedbackSource.coachCue,
        );
        setState(() {
          _activeCoachCueMessage = event.text;
        });
        _coachCueDismissTimer?.cancel();
        _coachCueDismissTimer = Timer(const Duration(seconds: 5), () {
          if (mounted) setState(() => _activeCoachCueMessage = null);
        });
      }
    });
    if (widget.initialTargetPace != null) {
      _selectedGhostPace = widget.initialTargetPace;
      _recordingService.setGhostTargetPace(widget.initialTargetPace);
    }
    if (widget.initialSegmentDuel != null) {
      _activeSegment = widget.initialSegmentDuel;
      _activeGhostTarget = LiveSegmentService.instance.createGhostTarget(
        segment: widget.initialSegmentDuel!,
        type: widget.initialGhostType ?? GhostPacerType.personalRecordPR,
      );
    }
    unawaited(_loadSegmentsCatalog());
    unawaited(_loadTerritorySnapshot());
    unawaited(_loadMapDarkModePreference());
    unawaited(_loadAutoPausePreference());
    unawaited(_loadVoiceCoachPreferences());
    unawaited(_checkPendingCheckpoint());
    unawaited(_loadGearCatalog());
    if (widget.initialCadenceSpm != null && widget.initialCadenceSpm! > 0) {
      final clamped = widget.initialCadenceSpm!.clamp(140, 220);
      _activeMetronomeSpm = clamped;
      AiPaceAudioCoachService.instance.startCadenceMetronome(
        targetSpm: clamped,
      );
    } else if (AiPaceAudioCoachService.instance.isMetronomeRunning) {
      _activeMetronomeSpm = AiPaceAudioCoachService.instance.currentBpm;
    }
    if (widget.initialIntervalPreset != null) {
      _intervalController.selectPreset(widget.initialIntervalPreset);
    } else if (widget.openIntervalPickerOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_recordingService.isRecording) {
          _showIntervalPresetSheet();
        }
      });
    }
    if (widget.autoStart && !_recordingService.isRecording) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_recordingService.isRecording) {
          unawaited(_startRecording());
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive ||
            state == AppLifecycleState.detached) &&
        _recordingService.isRecording) {
      unawaited(_recordingService.saveCheckpointNow());
    }
  }

  Future<void> _loadTerritorySnapshot() async {
    try {
      final snap = await TerritoryCaptureService.instance.loadSnapshot();
      if (!mounted) return;
      setState(() => _territorySnapshot = snap);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'activity_recording_screen_error',
        ),
      );
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text('Could not load territory overview.'.tr(context)),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(days: 1),
            showCloseIcon: true,
            action: SnackBarAction(
              label: 'Retry'.tr(context),
              onPressed: () => unawaited(_loadTerritorySnapshot()),
            ),
          ),
        );
      }
    }
  }

  Future<void> _checkPendingCheckpoint() async {
    final checkpoint = await const RecordingCheckpointStore().load();
    if (!mounted || checkpoint == null || _recordingService.isRecording) {
      return;
    }
    setState(() => _pendingCheckpoint = checkpoint);
  }

  Future<void> _restorePendingCheckpoint() async {
    final checkpoint = _pendingCheckpoint;
    if (checkpoint == null) return;
    HapticFeedback.mediumImpact();
    await _recordingService.restoreFromCheckpoint(
      checkpoint,
      startPaused: true,
    );
    if (!mounted) return;
    setState(() {
      _selectedType = checkpoint.activityType;
      _pendingCheckpoint = null;
      _lastSeenSplitsCount = checkpoint.splits.length;
      _activeSplitBanner = null;
    });
    unawaited(_loadGearCatalog(forType: checkpoint.activityType));
    _showCoachCue(
      'Resumed unfinished workout ({dist}). Tap Resume.'.trWith({
        'dist': UnitPreferencesService.instance.formatDistance(
          checkpoint.distanceKm,
        ),
      }),
    );
  }

  Future<void> _discardPendingCheckpoint() async {
    HapticFeedback.selectionClick();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Discard recovery checkpoint?'.tr(dialogContext)),
        content: Text(
          'This permanently deletes the interrupted workout checkpoint and cannot be undone.'
              .tr(dialogContext),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel'.tr(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB91C1C),
            ),
            child: Text('Discard'.tr(dialogContext)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await const RecordingCheckpointStore().clear();
    if (mounted) {
      setState(() => _pendingCheckpoint = null);
    }
  }

  Future<void> _loadGearCatalog({ActivityType? forType}) async {
    final targetType = forType ?? _selectedType;
    if (!targetType.isRunningLike && !targetType.isCyclingLike) {
      if (mounted) {
        setState(() {
          _availableGear = const <EquipmentItem>[];
          _selectedGear = null;
        });
      }
      return;
    }

    try {
      final profileService = UserProfileService();
      final profile = await profileService.getProfile();
      final defaultGear = await profileService
          .getDefaultEquipmentForActivityAsync(targetType);
      final matching = profile.equipment
          .where((item) {
            if (item.isRetired) return false;
            return targetType.isCyclingLike
                ? item.category == EquipmentCategory.bike
                : item.category != EquipmentCategory.bike;
          })
          .toList(growable: false);

      EquipmentItem? resolvedSelection;
      final preferredId = widget.initialEquipmentId;
      if (_selectedGear == null &&
          preferredId != null &&
          matching.any((item) => item.id == preferredId)) {
        resolvedSelection = matching.firstWhere(
          (item) => item.id == preferredId,
        );
      } else if (defaultGear != null &&
          matching.any((item) => item.id == defaultGear.id)) {
        resolvedSelection = matching.firstWhere(
          (item) => item.id == defaultGear.id,
        );
      } else if (_selectedGear != null &&
          matching.any((item) => item.id == _selectedGear!.id)) {
        resolvedSelection = matching.firstWhere(
          (item) => item.id == _selectedGear!.id,
        );
      } else if (matching.isNotEmpty) {
        resolvedSelection = matching.first;
      }

      if (mounted) {
        setState(() {
          _availableGear = matching;
          _selectedGear = resolvedSelection;
        });
      }
    } catch (_) {
      // Gracefully skip gear selection when profile storage is unavailable.
    }
  }

  Future<void> _loadAutoPausePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_autoPausePrefKey);
      final enabled = saved ?? true;
      _recordingService.setAutoPauseEnabled(enabled);
      if (mounted && enabled != _autoPauseEnabled) {
        setState(() => _autoPauseEnabled = enabled);
      }
    } catch (_) {
      _recordingService.setAutoPauseEnabled(true);
    }
  }

  Future<void> _toggleAutoPause() async {
    HapticFeedback.selectionClick();
    final nextValue = !_autoPauseEnabled;
    setState(() => _autoPauseEnabled = nextValue);
    _recordingService.setAutoPauseEnabled(nextValue);
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        'Auto-Pause ${nextValue ? 'zapnuto' : 'vypnuto'}',
      ),
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_autoPausePrefKey, nextValue);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'activity_recording_screen_error',
        ),
      );
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text('Could not save auto-pause preference.'.tr(context)),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _handleAutoPauseStateChanged(bool isAutoPaused) {
    if (!mounted) return;
    HapticFeedback.lightImpact();
    _showCoachCue(
      isAutoPaused
          ? 'Auto-Pause active — waiting for movement'.tr()
          : 'Movement resumed — tracking continues'.tr(),
      duration: const Duration(seconds: 5),
    );
  }

  void _showCoachCue(
    String message, {
    Duration duration = const Duration(seconds: 5),
  }) {
    if (!mounted) return;
    FeedbackHistoryService.instance.record(
      message,
      source: FeedbackSource.coachCue,
    );
    setState(() {
      _activeCoachCueMessage = message;
    });
    _coachCueDismissTimer?.cancel();
    _coachCueDismissTimer = Timer(duration, () {
      if (mounted) setState(() => _activeCoachCueMessage = null);
    });
  }

  void _showLiveSplitBanner(LiveSplitBannerData data) {
    if (!mounted) return;
    final splitPrefix = UnitPreferencesService.instance.isImperial
        ? 'MI'
        : 'KM';
    final splitSummary =
        '$splitPrefix ${data.kilometerNumber}: ${data.splitPaceText}'
        '${data.avgHeartRateBpm != null ? ' • ${data.avgHeartRateBpm} bpm' : ''}';
    FeedbackHistoryService.instance.record(
      splitSummary,
      source: FeedbackSource.split,
    );
    HapticFeedback.mediumImpact();
    setState(() => _activeSplitBanner = data);
    _splitBannerDismissTimer?.cancel();
    _splitBannerDismissTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _activeSplitBanner = null);
    });
  }

  Future<void> _loadMapDarkModePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDarkMode = prefs.getBool(_mapDarkModePrefKey);
      if (savedDarkMode != null && mounted && savedDarkMode != _isDarkMap) {
        setState(() => _isDarkMap = savedDarkMode);
      }
    } catch (_) {
      // Fall back to default obsidian map styling.
    }
  }

  Future<void> _toggleMapDarkMode() async {
    HapticFeedback.selectionClick();
    final nextValue = !_isDarkMap;
    setState(() => _isDarkMap = nextValue);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_mapDarkModePrefKey, nextValue);
    } catch (_) {
      // Ignore persistence errors during live toggle.
    }
  }

  String _localizedActivityTitle(ActivityType type) {
    switch (type) {
      case ActivityType.running:
        return 'Run'.tr();
      case ActivityType.trailRunning:
        return 'Trail Run'.tr();
      case ActivityType.treadmill:
        return 'Treadmill'.tr();
      case ActivityType.walking:
        return 'Walk'.tr();
      case ActivityType.hiking:
        return 'Hike'.tr();
      case ActivityType.cycling:
        return 'Ride'.tr();
      case ActivityType.mountainBiking:
        return 'Mountain Bike'.tr();
      case ActivityType.swimming:
        return 'Swim'.tr();
      case ActivityType.rowing:
        return 'Rowing'.tr();
      case ActivityType.elliptical:
        return 'Elliptical'.tr();
      case ActivityType.skiing:
        return 'Skiing'.tr();
      case ActivityType.snowboarding:
        return 'Snowboarding'.tr();
      case ActivityType.skating:
        return 'Skating'.tr();
      case ActivityType.soccer:
        return 'Football'.tr();
      case ActivityType.strengthTraining:
        return 'Strength Training'.tr();
      case ActivityType.yoga:
        return 'Yoga'.tr();
      case ActivityType.workout:
        return 'Workout'.tr();
      case ActivityType.other:
        return 'Activity'.tr();
    }
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    ActivityRecordingScreen.isScreenOpen = false;
    WidgetsBinding.instance.removeObserver(this);
    _watchCommandSub?.cancel();
    _beaconCheerSub?.cancel();
    _audioCoachSub?.cancel();
    _coachCueDismissTimer?.cancel();
    _splitBannerDismissTimer?.cancel();
    AiPaceAudioCoachService.instance.stopCadenceMetronome();
    unawaited(AiPaceAudioCoachService.instance.stopSpeaking());
    _recordingService.onAutoPauseStateChanged = null;
    _intervalController.onCountdownTick = null;
    _intervalController.onDistanceWarning = null;
    if (!_recordingService.isRecording) {
      LiveBeaconService.instance.stopBeacon();
    }
    _recordingService.removeListener(_onRecordingServiceUpdate);
    _activeSegmentDuelNotifier.dispose();
    _recordingStateNotifier.dispose();
    _intervalController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _handleWatchCommand(WatchIncomingCommand command) {
    if (!mounted) return;
    switch (command.type) {
      case WatchCommandType.startRun:
        if (!_recordingService.isRecording && !_isSaving) {
          unawaited(_startRecording());
        }
        break;
      case WatchCommandType.pause:
        if (_recordingService.isRecording && !_recordingService.isPaused) {
          _recordingService.pause();
        }
        break;
      case WatchCommandType.resume:
        if (_recordingService.isRecording && _recordingService.isPaused) {
          _recordingService.resume();
        }
        break;
      case WatchCommandType.lap:
        if (_recordingService.isRecording) {
          _recordingService.recordManualLap();
        }
        break;
      case WatchCommandType.stopRun:
        if (_recordingService.isRecording && !_isSaving) {
          unawaited(_finishRecording());
        }
        break;
      case WatchCommandType.completedWorkout:
        break;
    }
  }

  void _toggleVoiceCoach() {
    HapticService.selection();
    final nextEnabled = !_isVoiceCoachEnabled;
    setState(() {
      _isVoiceCoachEnabled = nextEnabled;
    });
    unawaited(AiPaceAudioCoachService.instance.setEnabled(nextEnabled));
    final snackBg = _isVoiceCoachEnabled
        ? const Color(0xFF38BDF8)
        : const Color(0xFF8E8E93);
    final snackFg = AppTheme.onSurfaceForBackground(snackBg);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isVoiceCoachEnabled
              ? 'Voice AI coach enabled (splits & pace cues)'.tr(context)
              : 'Voice AI coach disabled'.tr(context),
          style: TextStyle(color: snackFg, fontWeight: FontWeight.w600),
        ),
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
        closeIconColor: snackFg,
        backgroundColor: snackBg,
      ),
    );
  }

  Future<void> _loadVoiceCoachPreferences() async {
    await AiPaceAudioCoachService.instance.loadPreferences(
      appLocaleCode: AppLocaleController.instance.currentCode,
    );
    if (!mounted) return;
    setState(() {
      _isVoiceCoachEnabled = AiPaceAudioCoachService.instance.isEnabled;
    });
  }

  void _resetTelemetryDedup() {
    _lastCameraLat = null;
    _lastCameraLng = null;
    _lastTelemetryLat = null;
    _lastTelemetryLng = null;
    _lastTelemetryDistanceMeters = null;
    _lastTelemetryElapsedSec = null;
  }

  void _onRecordingServiceUpdate() {
    final nextState = (
      isRecording: _recordingService.isRecording,
      isPaused: _recordingService.isPaused,
    );
    if (_recordingStateNotifier.value != nextState) {
      _recordingStateNotifier.value = nextState;
    }

    final route = _recordingService.route;
    final lastPos = route.isNotEmpty ? route.last : null;
    final coordChanged =
        lastPos != null &&
        (_lastCameraLat != lastPos.latitude ||
            _lastCameraLng != lastPos.longitude);
    if (_followUser && coordChanged && mounted) {
      _lastCameraLat = lastPos.latitude;
      _lastCameraLng = lastPos.longitude;
      _mapController.move(
        ll.LatLng(lastPos.latitude, lastPos.longitude),
        _mapController.camera.zoom,
      );
    }
    if (nextState.isRecording && !nextState.isPaused && lastPos != null) {
      final totalDistMeters = _recordingService.distanceKm * 1000.0;
      final elapsedSec = _recordingService.elapsed.inSeconds;
      final telemetryChanged =
          _lastTelemetryLat != lastPos.latitude ||
          _lastTelemetryLng != lastPos.longitude ||
          _lastTelemetryDistanceMeters != totalDistMeters ||
          _lastTelemetryElapsedSec != elapsedSec;
      if (telemetryChanged) {
        final posChanged =
            _lastTelemetryLat != lastPos.latitude ||
            _lastTelemetryLng != lastPos.longitude;
        _lastTelemetryLat = lastPos.latitude;
        _lastTelemetryLng = lastPos.longitude;
        _lastTelemetryDistanceMeters = totalDistMeters;
        _lastTelemetryElapsedSec = elapsedSec;

        if (posChanged) {
          _handleSegmentTelemetryUpdate();
          final guidedTracker = _guidedRouteTracker;
          if (guidedTracker != null) {
            final progress = guidedTracker.updatePosition(
              lastPos.latitude,
              lastPos.longitude,
            );
            _guidedRouteProgress = progress;
            if (progress.shouldAlertOffRoute) {
              HapticFeedback.heavyImpact();
              _showCoachCue(
                'Off route ({dist}). Return to line.'.trWith({
                  'dist': UnitPreferencesService.instance
                      .formatShortDistanceMeters(
                        progress.distanceToRouteMeters,
                      ),
                }),
              );
              if (_isVoiceCoachEnabled) {
                unawaited(
                  AiPaceAudioCoachService.instance.speakWithDucking(
                    'Warning, you are off the planned route!'.tr(),
                    eventType: AudioCoachEventType.customCue,
                  ),
                );
              }
            }
          }
        }
        final paceSec = _recordingService.paceBySecond.isNotEmpty
            ? _recordingService.paceBySecond.last
            : (_recordingService.currentSpeedKmh > 0
                  ? (3600.0 / _recordingService.currentSpeedKmh)
                  : 0.0);
        LiveBeaconService.instance.updatePosition(
          lat: lastPos.latitude,
          lng: lastPos.longitude,
          distanceKm: _recordingService.distanceKm,
          elapsed: _recordingService.elapsed,
        );

        if (_recordingService.splits.length > _lastSeenSplitsCount) {
          final newestSplit = _recordingService.splits.last;
          _lastSeenSplitsCount = _recordingService.splits.length;
          _showLiveSplitBanner(
            LiveSplitBannerData.fromSplit(
              newestSplit,
              sessionAveragePaceSeconds:
                  _recordingService.averagePaceSecondsPerKm,
            ),
          );
        }

        // Real-time AI Audio Coach evaluation
        if (_isVoiceCoachEnabled) {
          // A) Nový kilometrový split
          if (_recordingService.splits.length > _announcedSplitsCount) {
            final split = _recordingService.splits.last;
            _announcedSplitsCount = _recordingService.splits.length;
            unawaited(
              AiPaceAudioCoachService.instance.announceKmSplit(
                splitKilometer: split.number,
                splitDurationSeconds: split.time.inSeconds,
                targetPaceSecondsPerKm:
                    _selectedGhostPace?.round() ?? split.time.inSeconds,
                avgHeartRateBpm: split.avgHeartRate?.round(),
              ),
            );
          }

          // B) Taktická korekce tempa
          final targetPace = _selectedGhostPace;
          if (targetPace != null &&
              targetPace > 0 &&
              paceSec > 150.0 &&
              paceSec < 600.0) {
            final now = DateTime.now();
            if (_lastPaceCorrectionTime == null ||
                now.difference(_lastPaceCorrectionTime!).inSeconds >= 90) {
              final diff = (paceSec - targetPace).abs();
              if (diff >= 6.0) {
                _lastPaceCorrectionTime = now;
                unawaited(
                  AiPaceAudioCoachService.instance.announcePaceCorrection(
                    currentPaceSecondsPerKm: paceSec,
                    targetPaceSecondsPerKm: targetPace,
                  ),
                );
              }
            }
          }
        }
      }
    }
    if (_recordingService.isRecording) {
      final transition = _intervalController.updateProgress(
        totalDistanceKm: _recordingService.distanceKm,
        movingElapsed: _recordingService.movingTime,
        isPaused: _recordingService.isPaused,
        isIndoor: _recordingService.isIndoorMode,
      );
      _recordingService.setActiveIntervalLabel(
        _intervalController.hasPreset && !_intervalController.isCompleted
            ? '${_intervalController.phaseTitle} (${_intervalController.phaseCounterLabel})'
            : null,
      );
      if (transition != null) {
        HapticFeedback.heavyImpact();
        if (transition.shouldMarkLap) {
          _recordingService.recordManualLap(
            label: 'Rep {index}/{total}'.trWith({
              'index': '${transition.repetitionIndex}',
              'total': '${transition.totalRepetitions}',
            }),
          );
        }
        _showCoachCue(transition.announcementText);
        if (_isVoiceCoachEnabled) {
          unawaited(
            AiPaceAudioCoachService.instance.speakWithDucking(
              transition.announcementText,
              eventType: transition.newPhase == IntervalPhase.recovery
                  ? AudioCoachEventType.intervalEndRecovery
                  : AudioCoachEventType.intervalStart,
            ),
          );
        }
      }
    }
  }

  Future<void> _loadSegmentsCatalog() async {
    try {
      final segs = await LiveSegmentService.instance.getAllSegments();
      if (mounted) {
        setState(() => _allSegments = segs);
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'activity_recording_screen_error',
        ),
      );
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text('Could not load live segments.'.tr(context)),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(days: 1),
            showCloseIcon: true,
            action: SnackBarAction(
              label: 'Retry'.tr(context),
              onPressed: () => unawaited(_loadSegmentsCatalog()),
            ),
          ),
        );
      }
    }
  }

  void _handleSegmentTelemetryUpdate() {
    if (_recordingService.route.isEmpty) return;

    final userPoint = ll.LatLng(
      _recordingService.route.last.latitude,
      _recordingService.route.last.longitude,
    );

    // If no active segment, check for proximity
    if (_activeSegment == null) {
      final approaching = LiveSegmentService.instance.detectApproachingSegment(
        userPosition: userPoint,
        allSegments: _allSegments,
        proximityThresholdMeters: 60.0,
      );

      if (approaching != null) {
        HapticService.heavy();
        setState(() {
          _activeSegment = approaching;
          _activeGhostTarget = LiveSegmentService.instance.createGhostTarget(
            segment: approaching,
            type: GhostPacerType.personalRecordPR,
          );
          _segmentStartTime = DateTime.now();
          _segmentUserDistanceMeters = 0.0;
        });
      }
    }

    // If currently in a segment duel
    if (_activeSegment != null && _activeGhostTarget != null) {
      _segmentStartTime ??= DateTime.now();
      final elapsed = DateTime.now().difference(_segmentStartTime!);

      // Calculate progress along segment
      final speedMps = _recordingService.currentSpeedKmh > 0
          ? (_recordingService.currentSpeedKmh / 3.6)
          : 3.5;
      final distDelta = speedMps * 1.0;
      final userDist = math.min(
        _activeSegment!.distanceMeters,
        _segmentUserDistanceMeters + distDelta,
      );
      _segmentUserDistanceMeters = userDist;

      final duel = LiveSegmentService.instance.updateDuelTelemetry(
        segment: _activeSegment!,
        ghostTarget: _activeGhostTarget!,
        userMetersCovered: userDist,
        timeElapsed: elapsed,
        currentSpeedMps: speedMps,
        userLocation: userPoint,
      );

      _activeSegmentDuelNotifier.value = duel;

      if (duel.isFinished) {
        _handleSegmentFinished(duel);
      }
    }
  }

  Future<void> _handleSegmentFinished(LiveSegmentDuelState duel) async {
    HapticService.success();
    if (duel.isNewPr) {
      await LiveSegmentService.instance.recordNewPr(
        duel.segment.id,
        duel.timeElapsed,
      );
    }
    if (!mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => SegmentFinishCelebrationDialog(
        duelState: duel,
        onClose: () => Navigator.of(ctx).pop(),
      ),
    );
    if (mounted) {
      _activeSegmentDuelNotifier.value = null;
      setState(() {
        _activeSegment = null;
        _segmentStartTime = null;
        _segmentUserDistanceMeters = 0.0;
      });
    }
  }

  Future<void> _startRecording() async {
    _resetTelemetryDedup();
    _recordingService.setAutoPauseEnabled(_autoPauseEnabled);
    final success = await _recordingService.start(_selectedType);
    if (success) {
      if (mounted) {
        _splitBannerDismissTimer?.cancel();
        setState(() {
          _isScreenLocked = false;
          _lastSeenSplitsCount = 0;
          _activeSplitBanner = null;
        });
      }
      if (_intervalController.hasPreset) {
        _intervalController.start(
          initialDistanceKm: 0.0,
          initialElapsed: Duration.zero,
        );
        _recordingService.setActiveIntervalLabel(
          '${_intervalController.phaseTitle} (${_intervalController.phaseCounterLabel})',
        );
      }
      if (_autoStartLiveBeacon &&
          LiveBeaconService.instance.isBackendReachable &&
          LiveBeaconService.instance.activeBeacon.value == null) {
        try {
          final profile = await UserProfileService().getProfile();
          final rawName = profile.name.trim();
          LiveBeaconService.instance.startBeacon(
            athleteName: rawName.isNotEmpty ? rawName : 'RunCyra Athlete',
            activityType: _selectedType.name,
          );
        } catch (e) {
          debugPrint('Error starting Live Safety Beacon: $e');
        }
      }
      if (_activeSegment != null) {
        _segmentStartTime = DateTime.now();
        _segmentUserDistanceMeters = 0.0;
        _activeGhostTarget ??= LiveSegmentService.instance.createGhostTarget(
          segment: _activeSegment!,
          type: widget.initialGhostType ?? GhostPacerType.personalRecordPR,
        );
        _handleSegmentTelemetryUpdate();
      }
    } else if (mounted) {
      final errorMsg =
          _recordingService.errorMessage ?? 'Unable to start recording.'.tr();
      final lower = errorMsg.toLowerCase();
      final isServiceDisabled =
          lower.contains('services') || lower.contains('turned off');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: const Color(0xFFB91C1C),
          duration: const Duration(days: 1),
          showCloseIcon: true,
          action: SnackBarAction(
            label: 'Settings'.tr(context),
            textColor: Colors.white,
            onPressed: () {
              if (isServiceDisabled) {
                unawaited(Geolocator.openLocationSettings());
              } else {
                unawaited(Geolocator.openAppSettings());
              }
            },
          ),
        ),
      );
    }
  }

  Future<UserZoneConfig?> _resolveZoneConfig() async {
    try {
      final profile = await UserProfileService().getProfile();
      return profile.zoneConfig;
    } catch (_) {
      return null;
    }
  }

  Future<void> _finishRecording({double? calibratedDistanceKm}) async {
    if (_isSaving) return;
    LiveBeaconService.instance.stopBeacon();
    AiPaceAudioCoachService.instance.stopCadenceMetronome();
    unawaited(AiPaceAudioCoachService.instance.stopSpeaking());
    _splitBannerDismissTimer?.cancel();
    setState(() {
      _isSaving = true;
      _isScreenLocked = false;
      _lastSeenSplitsCount = 0;
      _activeSplitBanner = null;
      _activeMetronomeSpm = null;
    });

    final privacyInitFuture = PrivacyGeofenceService.instance.init();
    final zoneConfigFuture = _resolveZoneConfig();
    final profileFuture = UserProfileService().getProfile();

    final recorded = await _recordingService.finish();
    _resetTelemetryDedup();
    _recordingService.setActiveIntervalLabel(null);
    _intervalController.reset();
    if (recorded == null) {
      if (mounted) {
        setState(() => _isSaving = false);
      }
      return;
    }

    // The recorder itself only has GPS. If the athlete's watch or band wrote
    // heart rate to the platform health store during the same window, pull it
    // in so zones, training load and VO2max have something real to work with.
    final zoneConfig = await zoneConfigFuture;
    final backfilledSession = await _heartRateBackfill.backfill(
      recorded,
      zoneConfig: zoneConfig,
    );
    final rawSession = backfilledSession.activityType.isIndoor
        ? ActivityRecordingService.calibrateIndoorSession(
            backfilledSession,
            calibratedDistanceKm:
                calibratedDistanceKm ?? backfilledSession.distance,
            averageInclinePercent: _recordingService.treadmillInclinePercent,
          )
        : backfilledSession;

    // Module 1.3: Apply privacy geofencing only for outdoor GPS routes.
    if (!rawSession.activityType.isIndoor && rawSession.route != null) {
      await privacyInitFuture;
    }
    final safeRoute =
        (!rawSession.activityType.isIndoor && rawSession.route != null)
        ? PrivacyGeofenceService.instance
              .maskPolylineForExport(
                rawSession.route!
                    .map((p) => ll.LatLng(p.latitude, p.longitude))
                    .toList(),
              )
              .map((p) => LatLng(latitude: p.latitude, longitude: p.longitude))
              .toList()
        : null;
    var session = safeRoute != null
        ? rawSession.copyWith(route: safeRoute)
        : rawSession;
    if (session.equipmentId == null && _selectedGear != null) {
      session = session.copyWith(equipmentId: _selectedGear!.id);
    }

    if (widget.returnSessionOnly) {
      if (mounted) {
        Navigator.of(context).pop(session);
      }
    } else {
      await Future.wait([
        _trainingService.saveTrainingSession(session),
        if (widget.plannedWorkoutId != null)
          () async {
            try {
              final planService = TrainingPlanService();
              final bool linked;
              if (widget.plannedPlanId != null) {
                await planService.markWorkoutCompleted(
                  planId: widget.plannedPlanId!,
                  workoutId: widget.plannedWorkoutId!,
                  actualSessionId: session.id,
                );
                linked = true;
              } else {
                linked = await planService.markWorkoutCompletedById(
                  workoutId: widget.plannedWorkoutId!,
                  actualSessionId: session.id,
                );
              }
              if (linked) {
                AppRefreshService.instance.bump(
                  domains: const {RefreshDomain.training},
                );
              }
            } catch (e, st) {
              unawaited(
                CrashReportingService.instance.recordError(
                  e,
                  st,
                  reason: 'activity_recording_mark_workout_completed_error',
                ),
              );
            }
          }(),
        MapService().upsertRouteFromSession(session).catchError((
          Object e,
          StackTrace st,
        ) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'activity_recording_route_upsert_error',
            ),
          );
          if (mounted) {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              SnackBar(
                content: Text(
                  'Session saved locally, but route sync failed.'.tr(context),
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }),
      ]);

      // Run territory capture & geocoding off the navigation critical path so
      // network latency (up to 2.5s) never stalls post-run detail display.
      Future<TerritoryCaptureResult>? pendingTerritoryCapture;
      if (session.route != null && session.route!.length >= 4) {
        final capturePoints = session.route!
            .map((p) => ll.LatLng(p.latitude, p.longitude))
            .toList(growable: false);
        final league = TerritoryLeague.fromActivityType(
          session.activityType.storageKey,
        );
        pendingTerritoryCapture = TerritoryCaptureService.instance
            .processRunCapture(
              routeId: session.id,
              points: capturePoints,
              league: league,
              duration: session.duration,
              paceSecPerKm:
                  session.averagePaceSecondsPerKm != null &&
                      session.averagePaceSecondsPerKm! > 0
                  ? session.averagePaceSecondsPerKm!
                  : null,
              recordedAt: session.dateTime,
            );
      }

      unawaited(PlatformHealthReader.instance.writeWorkoutSession(session));
      UserProfile? preloadedProfile;
      try {
        preloadedProfile = await profileFuture;
      } catch (e) {
        debugPrint('[ActivityRecordingScreen] Preload profile failed: $e');
      }
      await _notifyShoeWearStatusIfApplicable(
        session,
        preloadedProfile: preloadedProfile,
      );
      if (mounted) {
        Navigator.of(context).pushReplacement(
          cyraPageRoute(
            routeName: '/training_session_detail_screen',
            title: 'Training Session Detail',
            builder: (_) => TrainingSessionDetailScreen(
              session: session,
              pendingTerritoryCapture: pendingTerritoryCapture,
            ),
          ),
        );
      }
    }
  }

  Future<void> _notifyShoeWearStatusIfApplicable(
    TrainingSession session, {
    UserProfile? preloadedProfile,
  }) async {
    if (!mounted || session.distance <= 0) return;
    try {
      final profileService = UserProfileService();
      final profile = preloadedProfile ?? await profileService.getProfile();
      EquipmentItem? assigned;
      if (session.equipmentId != null) {
        for (final item in profile.equipment) {
          if (item.id == session.equipmentId) {
            assigned = item;
            break;
          }
        }
      }
      assigned ??= await profileService.getDefaultEquipmentForActivityAsync(
        session.activityType,
      );
      if (assigned == null || !mounted) return;

      final alert = ShoeWearAlertEvaluator.evaluate(assigned);
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;

      if (alert.level == ShoeWearAlertLevel.critical100) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('${alert.headline} • ${alert.detail}'),
            backgroundColor: const Color(0xFFB91C1C),
            duration: const Duration(seconds: 5),
          ),
        );
      } else if (alert.level == ShoeWearAlertLevel.warning85) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('${alert.headline} • ${alert.detail}'),
            backgroundColor: const Color(0xFFB45309),
            duration: const Duration(seconds: 4),
          ),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '+{dist} added to {name}'.trWith({
                'dist': UnitPreferencesService.instance.formatDistance(
                  session.distance,
                ),
                'name': assigned.name,
              }, context),
            ),
            backgroundColor: const Color(0xFF1E1E22),
            duration: const Duration(seconds: 5),
            showCloseIcon: true,
          ),
        );
      }
    } catch (_) {
      // Ignore post-save gear notification errors.
    }
  }

  Future<void> _discardRecording() async {
    final shouldDiscard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Discard recording?'.tr()),
        content: Text(
          'The current activity will be lost and not saved to training log.'
              .tr(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Keep'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Discard'.tr()),
          ),
        ],
      ),
    );

    if (shouldDiscard == true) {
      LiveBeaconService.instance.stopBeacon();
      AiPaceAudioCoachService.instance.stopCadenceMetronome();
      unawaited(AiPaceAudioCoachService.instance.stopSpeaking());
      _splitBannerDismissTimer?.cancel();
      _lastSeenSplitsCount = 0;
      _activeSplitBanner = null;
      _activeMetronomeSpm = null;
      _isScreenLocked = false;
      _intervalController.reset();
      await _recordingService.discard();
      if (mounted) {
        Navigator.of(context).pop(false);
      }
    }
  }

  void _showIncomingCheerBanner(LiveCheerEvent cheer) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        closeIconColor: AppTheme.shellText,
        elevation: 0,
        margin: const EdgeInsets.only(top: 20, left: 24, right: 24),
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xEE1C1C1E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFFF5A36).withValues(alpha: 0.4),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Text(cheer.type.emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '{name} is cheering you on!'.trWith({
                        'name': cheer.senderName,
                      }, context),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      cheer.type.buttonLabel,
                      style: const TextStyle(
                        color: Color(0xFFFF7A59),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAndFinishRecording() async {
    if (_isSaving) return;
    HapticFeedback.heavyImpact();
    if (_recordingService.isIndoorMode) {
      final units = UnitPreferencesService.instance;
      final controller = TextEditingController(
        text: units
            .distanceInPreferredUnit(_recordingService.distanceKm)
            .toStringAsFixed(2),
      );
      final focusNode = FocusNode();
      String? errorText;
      double? calibratedKm;
      try {
        calibratedKm = await showModalBottomSheet<double>(
          context: context,
          isScrollControlled: true,
          barrierLabel: MaterialLocalizations.of(
            context,
          ).modalBarrierDismissLabel,
          backgroundColor: const Color(0xFFF2F2F7),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (ctx) => StatefulBuilder(
            builder: (ctx, setModalState) => ModalSemanticsScope(
              label: 'Calibrate & Save'.tr(ctx),
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(ctx).bottom,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Calibrate & Save'.tr(ctx),
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Enter the exact distance shown on your treadmill console.'
                                .tr(ctx),
                            style: const TextStyle(
                              color: Color(0xFF6C6C70),
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: controller,
                            focusNode: focusNode,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) {
                              if (errorText != null) {
                                setModalState(() => errorText = null);
                              }
                            },
                            decoration: InputDecoration(
                              labelText: 'Console distance ({unit})'.trWith({
                                'unit': units.distanceUnit,
                              }, ctx),
                              errorText: errorText,
                              errorMaxLines: 3,
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: double.infinity,
                              minHeight: 50,
                            ),
                            child: ElevatedButton(
                              onPressed: () {
                                final err =
                                    NumericFormValidators.positiveDecimal(
                                      controller.text,
                                      fieldLabel: 'Console distance'.tr(ctx),
                                      unit: units.distanceUnit,
                                      context: ctx,
                                    );
                                if (err != null) {
                                  setModalState(() => errorText = err);
                                  NumericFormValidators.reportError(
                                    ctx,
                                    err,
                                    focusNode: focusNode,
                                  );
                                  return;
                                }
                                final raw = NumericFormValidators.parseDecimal(
                                  controller.text,
                                );
                                if (raw == null || raw <= 0) return;
                                Navigator.pop(ctx, units.distanceToKm(raw));
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1C1C1E),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ).withDualContrastFocus(),
                              child: Text('Save'.tr(ctx)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      } finally {
        controller.dispose();
        focusNode.dispose();
      }
      if (calibratedKm == null || !mounted) return;
      await _finishRecording(calibratedDistanceKm: calibratedKm);
      return;
    }
    // Accidental touch protection: confirm before stopping if meaningful distance/time recorded
    if (_recordingService.distanceKm > 0.05 ||
        _recordingService.elapsed.inSeconds > 30) {
      final shouldFinish = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        barrierLabel: MaterialLocalizations.of(
          context,
        ).modalBarrierDismissLabel,
        backgroundColor: const Color(0xFFF2F2F7),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => ModalSemanticsScope(
          label: 'Finish recording',
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Finish workout?'.tr(ctx),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Stops GPS recording and saves the workout to your journal ({dist}, {duration}).'
                          .trWith({
                            'dist': UnitPreferencesService.instance
                                .formatDistance(_recordingService.distanceKm),
                            'duration': _formatDuration(
                              _recordingService.elapsed,
                            ),
                          }, ctx),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: double.infinity,
                        minHeight: 52,
                      ),
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFB91C1C),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ).withDualContrastFocus(),
                        child: Text(
                          'Yes, finish & save'.tr(ctx),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: double.infinity,
                        minHeight: 48,
                      ),
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(
                          'Back to workout'.tr(ctx),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      if (shouldFinish != true) return;
    }
    _finishRecording();
  }

  Future<void> _handleBackPress() async {
    if (_recordingService.isRecording) {
      final shouldLeave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(
            'Workout recording in progress'.tr(ctx),
            style: const TextStyle(color: Color(0xFF1C1C1E)),
          ),
          content: Text(
            'Leave this screen? Recording will continue in the background or you can stop it.'
                .tr(ctx),
            style: const TextStyle(color: Color(0xFF6C6C70)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'Stay'.tr(ctx),
                style: const TextStyle(color: AppTheme.accessibleBlue),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'Leave screen'.tr(ctx),
                style: const TextStyle(color: AppTheme.accessibleAmber),
              ),
            ),
          ],
        ),
      );
      if (shouldLeave == true && mounted) {
        Navigator.of(context).pop();
      }
    } else {
      Navigator.of(context).pop();
    }
  }

  void _showAppleOptionsSheet() {
    HapticService.selection();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      backgroundColor: const Color(0xFFF2F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return ModalSemanticsScope(
          label: 'Activity options',
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 8, bottom: 12),
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            'Options'.tr(ctx),
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.water_drop_outlined,
                        color: AppTheme.accessibleBlue,
                      ),
                      title: Text(
                        'Hydration & climate strategy'.tr(ctx),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 16,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _openHydrationAdvisor();
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.flag_rounded,
                        color: AppTheme.accessibleGreen,
                      ),
                      title: Text(
                        'Tactical race plan'.tr(ctx),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 16,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          cyraPageRoute(
                            routeName: '/tactical_race_pacing_screen',
                            title: 'Tactical Race Pacing',
                            builder: (_) => const TacticalRacePacingScreen(),
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.auto_graph_rounded,
                        color: AppTheme.resolveLightStatusTone(
                          const Color(0xFFFF5E3A),
                          surface: AppTheme.shellBackground,
                          isNonText: true,
                        ),
                      ),
                      title: Text(
                        'Race pace strategy'.tr(ctx),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 16,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _openRacePacingStrategizer();
                      },
                    ),
                    if (_recordingService.isRecording) ...[
                      Divider(color: Colors.black.withValues(alpha: 0.08)),
                      ListTile(
                        leading: Icon(
                          Icons.delete_outline_rounded,
                          color: AppTheme.ensureContrast(
                            const Color(0xFFFF3B30),
                            Colors.white,
                            minRatio: 4.5,
                          ),
                        ),
                        title: Text(
                          'Discard workout recording'.tr(ctx),
                          style: TextStyle(
                            color: AppTheme.ensureContrast(
                              const Color(0xFFFF3B30),
                              Colors.white,
                              minRatio: 4.5,
                            ),
                            fontSize: 16,
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _discardRecording();
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatDuration(Duration duration) =>
      RunCyraFormatters.formatDuration(duration, padHours: true);

  String _formatPace(double? paceSecondsPerKm) {
    if (paceSecondsPerKm == null || paceSecondsPerKm <= 0) return '--';
    return UnitPreferencesService.instance.formatPaceSecondsPerKm(
      paceSecondsPerKm,
    );
  }

  ll.LatLng _getInitialCenter() {
    if (_recordingService.route.isNotEmpty) {
      return ll.LatLng(
        _recordingService.route.last.latitude,
        _recordingService.route.last.longitude,
      );
    }
    if (_activeSegment != null) {
      return _activeSegment!.startPoint;
    }
    if (_guidedRouteTracker != null) {
      final first = _guidedRouteTracker!.route.first;
      return ll.LatLng(first.latitude, first.longitude);
    }
    return const ll.LatLng(50.0755, 14.4378);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<({bool isRecording, bool isPaused})>(
      valueListenable: _recordingStateNotifier,
      builder: (context, recState, _) {
        final isRecording = recState.isRecording;
        final isPaused = recState.isPaused;
        final isCycling = _selectedType.isCyclingLike;

        return Stack(
          children: [
            ExcludeFocus(
              excluding: _isScreenLocked && isRecording,
              child: Scaffold(
                backgroundColor: const Color(0xFFF2F2F7),
                appBar: AppBar(
                  backgroundColor: const Color(0xFFF2F2F7),
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  centerTitle: true,
                  leading: IconButton(
                    tooltip: 'Back'.tr(context),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Color(0xFF1C1C1E),
                      size: 20,
                    ),
                    onPressed: _handleBackPress,
                  ),
                  title: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: CyraStatusIndicator(
                            shape: (isRecording && !isPaused)
                                ? VisualGlyphShape.circle
                                : (isPaused
                                      ? null
                                      : VisualGlyphShape.checkCircle),
                            icon: isPaused ? Icons.pause_rounded : null,
                            color: (isRecording && !isPaused)
                                ? const Color(0xFFFF3B30)
                                : (isPaused
                                      ? const Color(0xFFFF9500)
                                      : const Color(0xFF248A3D)),
                            surfaceColor: const Color(0xFFF2F2F7),
                            label: (isRecording && !isPaused)
                                ? 'LIVE'
                                : (isPaused
                                      ? 'PAUSED'.tr(context)
                                      : 'READY'.tr(context)),
                            semanticLabel: (isRecording && !isPaused)
                                ? 'LIVE'
                                : (isPaused
                                      ? 'PAUSED'.tr(context)
                                      : 'READY'.tr(context)),
                            liveRegion: true,
                            pulse: isRecording && !isPaused,
                            pill: true,
                            size: isPaused ? 12 : 8,
                            spacing: 4,
                            fontSize: 9.5,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Semantics(
                          header: true,
                          headingLevel: 1,
                          child: Text(
                            _localizedActivityTitle(_selectedType),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Cues & Splits'.tr(context),
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: const Icon(
                        Icons.history_rounded,
                        color: Color(0xFF1C1C1E),
                        size: 21,
                      ),
                      onPressed: () => FeedbackHistorySheet.show(
                        context,
                        filterSources: const {
                          FeedbackSource.coachCue,
                          FeedbackSource.split,
                          FeedbackSource.training,
                          FeedbackSource.error,
                        },
                      ),
                    ),
                    ValueListenableBuilder<BleHrSensorState>(
                      valueListenable: BleHeartRateService.instance.state,
                      builder: (context, hrState, _) {
                        return IconButton(
                          icon: Icon(
                            hrState.isConnected
                                ? Icons.bluetooth_connected_rounded
                                : Icons.bluetooth_searching_rounded,
                            color: hrState.isConnected
                                ? const Color(0xFFFF453A)
                                : AppTheme.shellMuted,
                            size: 21,
                          ),
                          tooltip: hrState.isConnected
                              ? '${hrState.deviceName ?? 'BLE HR'}: ${hrState.heartRateBpm ?? '--'} BPM'
                              : 'Connect HR chest strap (BLE)'.tr(context),
                          onPressed: () async {
                            HapticService.selection();
                            if (hrState.isConnected) {
                              await BleHeartRateService.instance.disconnect();
                            } else {
                              await BleHeartRateService.instance
                                  .scanAndConnect();
                            }
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  BleHeartRateService
                                      .instance
                                      .state
                                      .value
                                      .statusMessage,
                                ),
                                duration: const Duration(seconds: 5),
                                showCloseIcon: true,
                              ),
                            );
                          },
                        );
                      },
                    ),
                    ValueListenableBuilder<LiveBeaconSession?>(
                      valueListenable: LiveBeaconService.instance.activeBeacon,
                      builder: (context, beacon, _) {
                        final isOn = beacon != null && beacon.isActive;
                        return ValueListenableBuilder<LiveBeaconSyncState>(
                          valueListenable: LiveBeaconService.instance.syncState,
                          builder: (context, beaconSyncState, _) {
                            final Color iconColor;
                            if (!isOn) {
                              iconColor = const Color(0xFF52525B);
                            } else if (beaconSyncState ==
                                LiveBeaconSyncState.synced) {
                              iconColor = AppTheme.accessibleGreen;
                            } else {
                              iconColor = const Color(0xFFB45309);
                            }

                            final String statusText;
                            switch (beaconSyncState) {
                              case LiveBeaconSyncState.synced:
                                statusText = 'Active & synced'.tr(context);
                                break;
                              case LiveBeaconSyncState.syncing:
                                statusText = 'Syncing location...'.tr(context);
                                break;
                              case LiveBeaconSyncState.offline:
                                statusText = 'Offline – location not sent'.tr(
                                  context,
                                );
                                break;
                              case LiveBeaconSyncState.error:
                                statusText = 'Sync error'.tr(context);
                                break;
                              case LiveBeaconSyncState.idle:
                                statusText = 'Ready'.tr(context);
                                break;
                            }

                            return Semantics(
                              liveRegion: true,
                              child: IconButton(
                                icon: Icon(
                                  isOn
                                      ? Icons.share_location_rounded
                                      : Icons.location_searching_rounded,
                                  color: iconColor,
                                  size: 22,
                                ),
                                tooltip: isOn
                                    ? 'Live Beacon ({status})'.trWith({
                                        'status': statusText,
                                      }, context)
                                    : 'Enable Live Beacon'.tr(context),
                                onPressed: () async {
                                  HapticService.selection();
                                  if (isOn) {
                                    final messenger = ScaffoldMessenger.of(
                                      context,
                                    );
                                    final stoppedMsg = 'Live Beacon stopped.'
                                        .tr(context);
                                    await showModalBottomSheet<void>(
                                      context: context,
                                      isScrollControlled: true,
                                      barrierLabel: MaterialLocalizations.of(
                                        context,
                                      ).modalBarrierDismissLabel,
                                      backgroundColor: const Color(0xFFFFFFFF),
                                      shape: const RoundedRectangleBorder(
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(20),
                                        ),
                                      ),
                                      builder: (sheetCtx) => ModalSemanticsScope(
                                        label: 'Live Beacon',
                                        child: SafeArea(
                                          child: ConstrainedBox(
                                            constraints: BoxConstraints(
                                              maxHeight:
                                                  MediaQuery.sizeOf(
                                                    sheetCtx,
                                                  ).height *
                                                  0.85,
                                            ),
                                            child: SingleChildScrollView(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    20,
                                                    16,
                                                    20,
                                                    20,
                                                  ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  Semantics(
                                                    header: true,
                                                    headingLevel: 2,
                                                    child: const Text(
                                                      'Live Safety Beacon',
                                                      style: TextStyle(
                                                        color: Color(
                                                          0xFF1C1C1E,
                                                        ),
                                                        fontSize: 18,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Semantics(
                                                    liveRegion: true,
                                                    child: Text(
                                                      statusText,
                                                      style: TextStyle(
                                                        color: iconColor,
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 16),
                                                  FilledButton.icon(
                                                    onPressed: () async {
                                                      Navigator.pop(sheetCtx);
                                                      final shared =
                                                          await LiveBeaconService
                                                              .instance
                                                              .shareBeaconLink();
                                                      if (!shared &&
                                                          context.mounted) {
                                                        messenger.showSnackBar(
                                                          SnackBar(
                                                            content: Text(
                                                              LiveBeaconService
                                                                      .instance
                                                                      .lastSyncError
                                                                      .value ??
                                                                  'Failed to publish Live Beacon to server. Link was not shared.'
                                                                      .tr(
                                                                        context,
                                                                      ),
                                                            ),
                                                            backgroundColor:
                                                                Color(
                                                                  0xFFB91C1C,
                                                                ),
                                                          ),
                                                        );
                                                      }
                                                    },
                                                    icon: const Icon(
                                                      Icons.ios_share_rounded,
                                                    ),
                                                    label: Text(
                                                      'Share Live Beacon link'
                                                          .tr(sheetCtx),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  OutlinedButton.icon(
                                                    onPressed: () {
                                                      LiveBeaconService.instance
                                                          .stopBeacon();
                                                      Navigator.pop(sheetCtx);
                                                      messenger.showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            stoppedMsg,
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                    style:
                                                        OutlinedButton.styleFrom(
                                                          foregroundColor:
                                                              const Color(
                                                                0xFFB91C1C,
                                                              ),
                                                          side:
                                                              const BorderSide(
                                                                color: Color(
                                                                  0xFFB91C1C,
                                                                ),
                                                              ),
                                                        ).withFocusRingSide(),
                                                    icon: const Icon(
                                                      Icons
                                                          .stop_circle_outlined,
                                                    ),
                                                    label: Text(
                                                      'Stop Live Beacon'.tr(
                                                        sheetCtx,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  } else if (!LiveBeaconService
                                      .instance
                                      .isBackendReachable) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Live Beacon requires an active backend and internet connection.'
                                              .tr(context),
                                        ),
                                      ),
                                    );
                                  } else {
                                    final profile = await UserProfileService()
                                        .getProfile();
                                    final rawName = profile.name.trim();
                                    if (_recordingService.route.isNotEmpty) {
                                      final start =
                                          _recordingService.route.first;
                                      LiveBeaconService.instance
                                          .setHomeGeofence(
                                            lat: start.latitude,
                                            lng: start.longitude,
                                            radiusMeters: 200.0,
                                          );
                                    }
                                    LiveBeaconService.instance.startBeacon(
                                      athleteName: rawName.isNotEmpty
                                          ? rawName
                                          : 'RunCyra Athlete',
                                      activityType: _selectedType.name,
                                    );
                                    final shared = await LiveBeaconService
                                        .instance
                                        .shareBeaconLink();
                                    if (!shared && context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            LiveBeaconService
                                                    .instance
                                                    .lastSyncError
                                                    .value ??
                                                'Failed to publish Live Beacon to server. Link was not shared.'
                                                    .tr(context),
                                          ),
                                          backgroundColor: const Color(
                                            0xFFB91C1C,
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                              ),
                            );
                          },
                        );
                      },
                    ),
                    Semantics(
                      toggled: _isVoiceCoachEnabled,
                      child: IconButton(
                        icon: Icon(
                          _isVoiceCoachEnabled
                              ? Icons.headphones_rounded
                              : Icons.headphones_outlined,
                          color: _isVoiceCoachEnabled
                              ? AppTheme.accessibleBlue
                              : const Color(0xFF52525B),
                          size: 22,
                        ),
                        tooltip: _isVoiceCoachEnabled
                            ? 'Voice AI coach on'.tr(context)
                            : 'Voice AI coach off'.tr(context),
                        onPressed: _toggleVoiceCoach,
                      ),
                    ),
                    CyraDisclosureToggle(
                      isExpanded: _showMap,
                      child: IconButton(
                        icon: Icon(
                          _showMap ? Icons.map_rounded : Icons.map_outlined,
                          color: _showMap
                              ? const Color(0xFFC93B1A)
                              : const Color(0xFF52525B),
                          size: 22,
                        ),
                        tooltip: _showMap
                            ? 'Hide map'.tr(context)
                            : 'Show map'.tr(context),
                        onPressed: () {
                          HapticService.selection();
                          setState(() => _showMap = !_showMap);
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.more_horiz_rounded,
                        color: Color(0xFF52525B),
                        size: 24,
                      ),
                      tooltip: 'Workout options'.tr(context),
                      onPressed: _showAppleOptionsSheet,
                    ),
                  ],
                ),
                body: Column(
                  children: [
                    if (_activeCoachCueMessage != null)
                      _buildActiveCoachCueBanner(_activeCoachCueMessage!),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Recovery prompt if an interrupted session was saved
                            if (!isRecording && _pendingCheckpoint != null) ...[
                              _buildCheckpointRecoveryBanner(
                                _pendingCheckpoint!,
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Activity Selector & Pre-Run Tools (only before starting)
                            if (!isRecording) ...[
                              _AppleActivityTypeSelector(
                                selectedType: _selectedType,
                                onSelect: (type) {
                                  setState(() => _selectedType = type);
                                  unawaited(_loadGearCatalog(forType: type));
                                },
                              ),
                              const SizedBox(height: 12),
                              _LiveSafetyBeaconToggle(
                                autoStart: _autoStartLiveBeacon,
                                onChanged: (enabled) => setState(
                                  () => _autoStartLiveBeacon = enabled,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _buildPreRunToolsRow(),
                              if (_selectedType.isRunningLike ||
                                  _selectedType.isCyclingLike) ...[
                                const SizedBox(height: 10),
                                _buildGearSelectorPill(),
                              ],
                              const SizedBox(height: 10),
                              _buildGuidedRoutePickerPill(),
                              const SizedBox(height: 16),
                            ],

                            if (_guidedRouteTracker != null &&
                                _guidedRouteProgress != null) ...[
                              _buildGuidedRouteBanner(_guidedRouteProgress!),
                              const SizedBox(height: 12),
                            ],

                            // Live Map (if enabled) — rebuilds only on GPS route updates
                            if (_showMap) ...[
                              ValueListenableBuilder<int>(
                                valueListenable:
                                    _recordingService.routeVersionNotifier,
                                builder: (context, _, _) =>
                                    _buildAppleMapView(),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Scoped live telemetry block (rebuilds without root Scaffold/AppBar/Dock)
                            ListenableBuilder(
                              listenable: _recordingService,
                              builder: (context, _) {
                                final pace = _formatPace(
                                  _recordingService.averagePaceSecondsPerKm,
                                );
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Cockpit Hero Distance & Pace Card
                                    _buildCockpitHeroCard(
                                      isRecording,
                                      isPaused,
                                      pace,
                                      isCycling,
                                    ),
                                    if (_intervalController.hasPreset) ...[
                                      const SizedBox(height: 12),
                                      _buildLiveIntervalCard(isRecording),
                                    ],
                                    const SizedBox(height: 12),

                                    // Primary 2x2 Metrics Grid
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _MetricCard(
                                            label: 'TIME'.tr(context),
                                            value: _formatDuration(
                                              _recordingService.elapsed,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: _MetricCard(
                                            label:
                                                (isCycling
                                                        ? 'SPEED'
                                                        : 'AVG PACE')
                                                    .tr(context),
                                            value: isCycling
                                                ? '${UnitPreferencesService.instance.speedInPreferredUnit(_recordingService.averageSpeedKmh ?? 0).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}'
                                                : pace,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _MetricCard(
                                            label: 'ELEVATION'.tr(context),
                                            value:
                                                '+${_recordingService.elevationGain.toStringAsFixed(0)} m',
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: _MetricCard(
                                            label:
                                                (isCycling
                                                        ? 'CADENCE'
                                                        : 'RUN CADENCE')
                                                    .tr(context),
                                            value:
                                                '${_recordingService.currentCadence} ${isCycling ? 'rpm' : 'spm'}',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 12),

                            // Heart Rate & 5-Zone Indicator (BLE-scoped, skips 1 Hz ticks)
                            _buildHeartRateSection(),
                            const SizedBox(height: 12),

                            // Pacing Target (Virtual Pacer) — rebuilds only when delta changes
                            ValueListenableBuilder<int>(
                              valueListenable:
                                  _recordingService.pacerStateNotifier,
                              builder: (context, _, _) =>
                                  _buildPacingTargetCard(),
                            ),
                            const SizedBox(height: 12),
                            _buildCadenceMetronomeCard(),

                            // Kilometer Splits (Laps)
                            if (isRecording) ...[
                              ValueListenableBuilder<LiveSegmentDuelState?>(
                                valueListenable: _activeSegmentDuelNotifier,
                                builder: (context, duel, _) {
                                  if (duel == null) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: LiveSegmentDuelHud(
                                      duelState: duel,
                                      onDismiss: () {
                                        _activeSegmentDuelNotifier.value = null;
                                        setState(() {
                                          _activeSegment = null;
                                          _activeGhostTarget = null;
                                          _segmentStartTime = null;
                                          _segmentUserDistanceMeters = 0.0;
                                        });
                                      },
                                      onSwitchGhost: () {
                                        final seg = _activeSegment;
                                        final ghost = _activeGhostTarget;
                                        if (seg == null || ghost == null) {
                                          return;
                                        }
                                        const types = GhostPacerType.values;
                                        final nextIdx =
                                            (types.indexOf(ghost.type) + 1) %
                                            types.length;
                                        setState(() {
                                          _activeGhostTarget =
                                              LiveSegmentService.instance
                                                  .createGhostTarget(
                                                    segment: seg,
                                                    type: types[nextIdx],
                                                  );
                                        });
                                      },
                                      onToggleStarred: () async {
                                        await LiveSegmentService.instance
                                            .toggleStarred(duel.segment.id);
                                        if (!mounted) return;
                                        final updatedList =
                                            await LiveSegmentService.instance
                                                .getAllSegments();
                                        if (!mounted) return;
                                        final updated = updatedList.firstWhere(
                                          (s) => s.id == duel.segment.id,
                                          orElse: () => duel.segment,
                                        );
                                        setState(() {
                                          _allSegments = updatedList;
                                          _activeSegment = updated;
                                        });
                                        _activeSegmentDuelNotifier
                                            .value = LiveSegmentDuelState(
                                          segment: updated,
                                          ghostTarget: duel.ghostTarget,
                                          status: duel.status,
                                          userDistanceCoveredM:
                                              duel.userDistanceCoveredM,
                                          ghostDistanceCoveredM:
                                              duel.ghostDistanceCoveredM,
                                          timeElapsed: duel.timeElapsed,
                                          leadDeltaSeconds:
                                              duel.leadDeltaSeconds,
                                          leadDeltaMeters: duel.leadDeltaMeters,
                                          currentPaceMinKm:
                                              duel.currentPaceMinKm,
                                          estimatedFinishTime:
                                              duel.estimatedFinishTime,
                                          isNewPr: duel.isNewPr,
                                          currentUserPoint:
                                              duel.currentUserPoint,
                                          currentGhostPoint:
                                              duel.currentGhostPoint,
                                        );
                                      },
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              ValueListenableBuilder<int>(
                                valueListenable:
                                    _recordingService.splitsVersionNotifier,
                                builder: (context, _, _) =>
                                    _buildKilometerSplitsCard(),
                              ),
                            ],

                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),

                    // Bottom Apple Dock
                    _buildAppleBottomDock(isRecording, isPaused),
                  ],
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + kToolbarHeight + 6,
              left: 16,
              right: 16,
              child: IgnorePointer(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, animation) => SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, -0.35),
                      end: Offset.zero,
                    ).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: _activeSplitBanner != null
                      ? Center(
                          key: ValueKey<int>(
                            _activeSplitBanner!.kilometerNumber,
                          ),
                          child: LiveSplitHudBanner(data: _activeSplitBanner!),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
            if (_isScreenLocked && isRecording)
              ListenableBuilder(
                listenable: _recordingService,
                builder: (context, _) => _ScreenLockOverlay(
                  distanceKm: _recordingService.distanceKm,
                  elapsed: _recordingService.elapsed,
                  pace: _formatPace(_recordingService.averagePaceSecondsPerKm),
                  isAutoPaused: _recordingService.isAutoPaused,
                  onUnlock: () {
                    HapticFeedback.heavyImpact();
                    setState(() => _isScreenLocked = false);
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildCheckpointRecoveryBanner(RecordingCheckpoint checkpoint) {
    final elapsedStr = _formatDuration(
      Duration(seconds: checkpoint.activeElapsedSeconds),
    );
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFE86A42).withValues(alpha: 0.45),
            width: 0.9,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.restore_rounded,
                  color: Color(0xFFE86A42),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Interrupted run found'.tr(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${_localizedActivityTitle(checkpoint.activityType)} • ${UnitPreferencesService.instance.formatDistance(checkpoint.distanceKm)} • $elapsedStr',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 12,
                fontWeight: FontWeight.w500,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _restorePendingCheckpoint,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE86A42),
                      foregroundColor: AppTheme.onSurfaceForBackground(
                        const Color(0xFFE86A42),
                      ),
                      iconColor: AppTheme.onSurfaceForBackground(
                        const Color(0xFFE86A42),
                      ),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ).withDualContrastFocus(),
                    child: Text(
                      'Resume'.tr(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _discardPendingCheckpoint,
                    style:
                        OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF48484A),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ).copyWith(
                          side: AppTheme.focusableBorderSide(
                            AppTheme.outlinedButtonBorderColor,
                          ),
                        ),
                    child: Text(
                      'Discard'.tr(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGearSelectorPill() {
    final isEmpty = _availableGear.isEmpty;
    final gear = _selectedGear;
    final isCycling = _selectedType.isCyclingLike;
    final wearAlert = gear != null
        ? ShoeWearAlertEvaluator.evaluate(gear)
        : null;
    final Color accentColor;
    if (wearAlert?.level == ShoeWearAlertLevel.critical100) {
      accentColor = const Color(0xFFFF453A);
    } else if (wearAlert?.level == ShoeWearAlertLevel.warning85) {
      accentColor = const Color(0xFFFF9F0A);
    } else {
      accentColor = const Color(0xFF38BDF8);
    }

    final emptyLabel = (isCycling ? 'Add bike' : 'Add active shoes').tr(
      context,
    );
    final visibleGearLabel = isEmpty
        ? emptyLabel
        : (gear?.name ?? 'No gear selected'.tr(context));

    final gearWearSummary = gear != null
        ? '${UnitPreferencesService.instance.distanceInPreferredUnit(gear.totalDistance).toStringAsFixed(0)} / ${UnitPreferencesService.instance.formatDistance(gear.effectiveMaxDistanceKm, decimals: 0)}'
        : null;

    return CyraFocusableTap(
      semanticLabel: isEmpty
          ? visibleGearLabel
          : cyraJoinSemanticParts([
              visibleGearLabel,
              gearWearSummary,
              'Select active shoes or bike for recording'.tr(context),
            ]),
      excludeSemantics: true,
      borderRadius: BorderRadius.circular(12),
      onTap: isEmpty ? _showQuickAddGearSheet : _showGearPickerSheet,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: gear != null
                ? accentColor.withValues(alpha: 0.35)
                : (isEmpty
                      ? const Color(0xFF007AFF).withValues(alpha: 0.25)
                      : Colors.black.withValues(alpha: 0.06)),
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            isEmpty
                ? const Icon(
                    Icons.add_circle_outline_rounded,
                    size: 16,
                    color: AppTheme.accessibleBlue,
                  )
                : IconlyIcon(
                    glyph: isCycling ? IconlyGlyph.route : IconlyGlyph.shoe,
                    style: IconlyStyle.bulk,
                    size: 16,
                    color: AppTheme.resolveLightStatusTone(
                      accentColor,
                      surface: AppTheme.shellSurface,
                      isNonText: true,
                    ),
                  ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                visibleGearLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isEmpty
                      ? AppTheme.accessibleBlue
                      : const Color(0xFF1C1C1E),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (gear != null) ...[
              const SizedBox(width: 8),
              Text(
                '${UnitPreferencesService.instance.distanceInPreferredUnit(gear.totalDistance).toStringAsFixed(0)} / ${UnitPreferencesService.instance.formatDistance(gear.effectiveMaxDistanceKm, decimals: 0)}',
                style: TextStyle(
                  color: AppTheme.resolveLightStatusTone(
                    accentColor,
                    surface: AppTheme.shellSurface,
                  ),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
          ],
        ),
      ),
    );
  }

  void _showGearPickerSheet() {
    HapticService.selection();
    final isCycling = _selectedType.isCyclingLike;
    showModalBottomSheet<void>(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF2F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final selectedId = _selectedGear?.id;
        return ModalSemanticsScope(
          label: 'Select gear',
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      (isCycling
                              ? 'Active bike for ride'
                              : 'Active shoes for run')
                          .tr(ctx),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    (isCycling
                            ? 'Distance will be automatically added to the selected bike after saving.'
                            : 'Distance will be automatically added to the selected shoes after saving.')
                        .tr(ctx),
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final item in _availableGear)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: IconlyIcon(
                        glyph: item.category == EquipmentCategory.bike
                            ? IconlyGlyph.route
                            : IconlyGlyph.shoe,
                        style: IconlyStyle.bulk,
                        size: 20,
                        color: const Color(0xFF007AFF),
                      ),
                      title: Text(
                        item.name,
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${UnitPreferencesService.instance.distanceInPreferredUnit(item.totalDistance).toStringAsFixed(0)} / ${UnitPreferencesService.instance.formatDistance(item.effectiveMaxDistanceKm, decimals: 0)}${item.isDefault ? ' • ${'Default'.tr(ctx)}' : ''}',
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                        ),
                      ),
                      trailing: selectedId == item.id
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AppTheme.accessibleGreen,
                            )
                          : null,
                      onTap: () {
                        setState(() => _selectedGear = item);
                        Navigator.of(ctx).pop();
                      },
                    ),
                  Divider(
                    color: Colors.black.withValues(alpha: 0.08),
                    height: 20,
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: AppTheme.accessibleBlue,
                      size: 20,
                    ),
                    title: Text(
                      (isCycling ? 'Add a new bike' : 'Add new shoes').tr(ctx),
                      style: const TextStyle(
                        color: AppTheme.accessibleBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _showQuickAddGearSheet();
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showQuickAddGearSheet() async {
    HapticService.selection();
    final isCycling = _selectedType.isCyclingLike;
    final added = await showModalBottomSheet<EquipmentItem>(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF2F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ModalSemanticsScope(
        label: isCycling ? 'Add bike' : 'Add running shoes',
        child: _QuickAddGearSheet(isCycling: isCycling),
      ),
    );
    if (added != null && mounted) {
      await _loadGearCatalog(forType: _selectedType);
      if (!mounted) return;
      setState(() => _selectedGear = added);
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: '{name} saved and set for this workout'.trWith({
            'name': added.name,
          }, context),
          backgroundColor: const Color(0xFF30D158),
          duration: const Duration(seconds: 5),
          showCloseIcon: true,
        ),
      );
    }
  }

  Widget _buildGuidedRoutePickerPill() {
    final activeTracker = _guidedRouteTracker;
    final hasActiveRoute = activeTracker != null && activeTracker.isValid;
    final routeName = (activeTracker?.routeName?.trim().isNotEmpty ?? false)
        ? activeTracker!.routeName!.trim()
        : 'Planned route'.tr(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasActiveRoute
              ? const Color(0xFF007AFF).withValues(alpha: 0.45)
              : Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: CyraFocusableTap(
              semanticLabel: hasActiveRoute
                  ? cyraJoinSemanticParts([
                      routeName,
                      UnitPreferencesService.instance.formatDistance(
                        activeTracker.totalKm,
                        decimals: 1,
                      ),
                      'Active guided route {name}'.trWith({
                        'name': routeName,
                      }, context),
                    ])
                  : '${'Select route / GPX'.tr(context)} — ${'Select saved route or import GPX'.tr(context)}',
              excludeSemantics: true,
              onTap: _showSavedRoutesSheet,
              behavior: HitTestBehavior.opaque,
              child: Row(
                children: [
                  Icon(
                    hasActiveRoute ? Icons.route_rounded : Icons.map_outlined,
                    size: 16,
                    color: hasActiveRoute
                        ? const Color(0xFF007AFF)
                        : const Color(0xFF6C6C70),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasActiveRoute
                          ? routeName
                          : 'Select route / GPX'.tr(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasActiveRoute
                            ? const Color(0xFF1C1C1E)
                            : const Color(0xFF6C6C70),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (hasActiveRoute) ...[
                    const SizedBox(width: 6),
                    Text(
                      UnitPreferencesService.instance.formatDistance(
                        activeTracker.totalKm,
                        decimals: 1,
                      ),
                      style: const TextStyle(
                        color: AppTheme.accessibleBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ] else ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: Color(0xFF8E8E93),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (hasActiveRoute) ...[
            const SizedBox(width: 6),
            CyraFocusableTap(
              semanticLabel: 'Clear route'.tr(context),
              borderRadius: BorderRadius.circular(22),
              onTap: _clearGuidedRoute,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: Color(0xFF8E8E93),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _clearGuidedRoute() {
    HapticService.selection();
    setState(() {
      _guidedRouteTracker = null;
      _guidedRouteProgress = null;
    });
  }

  void _activateSavedRoute(SavedRoute route) {
    final tracker = GuidedRouteTracker(
      route: route.points,
      routeName: route.name,
    );
    if (!tracker.isValid) return;

    setState(() {
      _guidedRouteTracker = tracker;
      _guidedRouteProgress = tracker.initialProgress();
      if (route.activityType != _selectedType) {
        _selectedType = route.activityType;
      }
    });
    unawaited(_loadGearCatalog(forType: route.activityType));

    if (_showMap && route.points.isNotEmpty) {
      try {
        _mapController.move(
          ll.LatLng(route.points.first.latitude, route.points.first.longitude),
          14.5,
        );
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'activity_recording_screen_error',
          ),
        );
      }
    }
    _showCoachCue(
      'Guided route "{name}" active ({dist})'.trWith({
        'name': route.name,
        'dist': UnitPreferencesService.instance.formatDistance(
          tracker.totalKm,
          decimals: 1,
        ),
      }),
    );
  }

  Future<void> _importGpxAsGuidedRoute() async {
    HapticService.selection();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const <String>['gpx'],
        withData: kIsWeb,
      );
      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      if (file.size > SavedRoutesService.maxGpxBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'GPX file exceeds maximum supported size (25 MB).',
            backgroundColor: const Color(0xFFFF453A),
          ),
        );
        return;
      }

      String? localPath;
      Uint8List? bytes;
      if (file.bytes != null) {
        if (file.bytes!.length > SavedRoutesService.maxGpxBytes) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            CyraSnackBar.build(
              message: 'GPX file exceeds maximum supported size (25 MB).',
              backgroundColor: const Color(0xFFFF453A),
            ),
          );
          return;
        }
        bytes = file.bytes;
      } else if (!kIsWeb && file.path != null) {
        final localFile = File(file.path!);
        if (await localFile.length() > SavedRoutesService.maxGpxBytes) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            CyraSnackBar.build(
              message: 'GPX file exceeds maximum supported size (25 MB).',
              backgroundColor: const Color(0xFFFF453A),
            ),
          );
          return;
        }
        localPath = file.path;
      } else {
        return;
      }

      final fallbackTitle = file.name.replaceAll(
        RegExp(r'\.gpx$', caseSensitive: false),
        '',
      );
      final parsed = await compute(_parseGpxRouteIsolate, (
        path: localPath,
        bytes: bytes,
        fallbackName: fallbackTitle,
        activityType: _selectedType,
      ));
      if (parsed == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'GPX file does not contain a valid route.'.tr(context),
            backgroundColor: const Color(0xFFFF453A),
          ),
        );
        return;
      }

      final saved = await const SavedRoutesService().save(parsed);
      if (!mounted) return;
      _activateSavedRoute(saved);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'GPX import failed: {error}'.trWith({
            'error': '$e',
          }, context),
          backgroundColor: const Color(0xFFFF453A),
        ),
      );
    }
  }

  Future<void> _showSavedRoutesSheet() async {
    HapticService.selection();
    const service = SavedRoutesService();
    var routes = await service.loadAll();
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF2F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ModalSemanticsScope(
          label: 'Saved routes',
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              return SafeArea(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            'Saved Routes & GPX'.tr(ctx),
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Select a route for live map navigation or upload your own GPX.'
                              .tr(ctx),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.accessibleBlue,
                              backgroundColor: Colors.white,
                              side: BorderSide(
                                color: AppTheme.accentBorderColor(
                                  AppTheme.accessibleBlue,
                                  surface: Colors.white,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ).withFocusRingSide(),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              unawaited(_importGpxAsGuidedRoute());
                            },
                            icon: const Icon(
                              Icons.upload_file_rounded,
                              size: 18,
                            ),
                            label: Text(
                              'Import GPX file'.tr(ctx),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (routes.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              'No saved routes yet. Save one in Route Planner or upload a GPX file above.'
                                  .tr(ctx),
                              style: const TextStyle(
                                color: Color(0xFF6C6C70),
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                          )
                        else
                          Flexible(
                            child: SizedBox(
                              height: (routes.length * 82.0).clamp(
                                0.0,
                                MediaQuery.sizeOf(ctx).height * 0.55,
                              ),
                              child: ListView.separated(
                                itemCount: routes.length,
                                separatorBuilder: (_, _) => Divider(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  height: 12,
                                ),
                                itemBuilder: (_, index) {
                                  final item = routes[index];
                                  return Row(
                                    children: [
                                      Expanded(
                                        child: CyraFocusableTap(
                                          useMaterialInk: true,
                                          expand: true,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          onTap: () {
                                            Navigator.of(ctx).pop();
                                            _activateSavedRoute(item);
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 8,
                                            ),
                                            child: Row(
                                              children: [
                                                MiniRouteSilhouette(
                                                  route: item.points,
                                                  accentColor: const Color(
                                                    0xFF007AFF,
                                                  ),
                                                ),
                                                const SizedBox(width: 14),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        item.name,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          color: Color(
                                                            0xFF1C1C1E,
                                                          ),
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                      Text(
                                                        '${UnitPreferencesService.instance.formatDistance(item.distanceKm, decimals: 1)} • +${UnitPreferencesService.instance.formatElevation(item.elevationGainMeters)}',
                                                        style: const TextStyle(
                                                          color: Color(
                                                            0xFF6C6C70,
                                                          ),
                                                          fontSize: 12,
                                                          fontFeatures: [
                                                            ui.FontFeature.tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      PopupMenuButton<String>(
                                        tooltip: 'Saved route options'.tr(
                                          context,
                                        ),
                                        color: Colors.white,
                                        icon: const Icon(
                                          Icons.more_horiz_rounded,
                                          color: Color(0xFF6C6C70),
                                          size: 20,
                                        ),
                                        onSelected: (action) async {
                                          if (action == 'rename') {
                                            final renamed =
                                                await _promptRenameSavedRoute(
                                                  service,
                                                  item,
                                                );
                                            if (renamed != null) {
                                              routes = routes
                                                  .map(
                                                    (r) => r.id == renamed.id
                                                        ? renamed
                                                        : r,
                                                  )
                                                  .toList(growable: false);
                                              if (ctx.mounted) {
                                                setSheetState(() {});
                                              }
                                            }
                                          } else if (action == 'export_gpx') {
                                            await _exportSavedRouteGpx(item);
                                          } else if (action == 'delete') {
                                            final confirmed = await showDialog<bool>(
                                              context: ctx,
                                              builder: (dialogCtx) =>
                                                  AlertDialog(
                                                    title: Semantics(
                                                      header: true,
                                                      headingLevel: 2,
                                                      child: Text(
                                                        'Delete route?'.tr(
                                                          dialogCtx,
                                                        ),
                                                      ),
                                                    ),
                                                    content: Text(item.name),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.of(
                                                              dialogCtx,
                                                            ).pop(false),
                                                        child: Text(
                                                          'Cancel'.tr(
                                                            dialogCtx,
                                                          ),
                                                        ),
                                                      ),
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.of(
                                                              dialogCtx,
                                                            ).pop(true),
                                                        style:
                                                            TextButton.styleFrom(
                                                              foregroundColor:
                                                                  const Color(
                                                                    0xFFC81E1E,
                                                                  ),
                                                            ),
                                                        child: Text(
                                                          'Delete'.tr(
                                                            dialogCtx,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                            );
                                            if (confirmed != true) return;
                                            await service.delete(item.id);
                                            routes = routes
                                                .where((r) => r.id != item.id)
                                                .toList(growable: false);
                                            if (ctx.mounted) {
                                              setSheetState(() {});
                                            }
                                          }
                                        },
                                        itemBuilder: (menuCtx) => [
                                          PopupMenuItem<String>(
                                            value: 'rename',
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.edit_outlined,
                                                  size: 18,
                                                  color: Color(0xFF48484A),
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  'Rename'.tr(menuCtx),
                                                  style: const TextStyle(
                                                    color: Color(0xFF1C1C1E),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          PopupMenuItem<String>(
                                            value: 'export_gpx',
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.ios_share_rounded,
                                                  size: 18,
                                                  color:
                                                      AppTheme.accessibleBlue,
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  'Export GPX'.tr(menuCtx),
                                                  style: const TextStyle(
                                                    color: Color(0xFF1C1C1E),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          PopupMenuItem<String>(
                                            value: 'delete',
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 18,
                                                  color: Color(0xFFC81E1E),
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  'Delete'.tr(menuCtx),
                                                  style: const TextStyle(
                                                    color: Color(0xFFC81E1E),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<SavedRoute?> _promptRenameSavedRoute(
    SavedRoutesService service,
    SavedRoute route,
  ) async {
    final controller = TextEditingController(text: route.name);
    String? errorText;
    try {
      final newName = await showDialog<String>(
        context: context,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (dialogCtx, setDialogState) => AlertDialog(
            scrollable: true,
            backgroundColor: Colors.white,
            title: Text(
              'Rename route'.tr(dialogCtx),
              style: const TextStyle(color: Color(0xFF1C1C1E)),
            ),
            content: TextField(
              controller: controller,
              autofocus: true,
              style: const TextStyle(color: Color(0xFF1C1C1E)),
              decoration: InputDecoration(
                labelText: 'Route name'.tr(dialogCtx),
                hintText: 'Route name'.tr(dialogCtx),
                hintStyle: const TextStyle(color: AppTheme.shellMuted),
                errorText: errorText,
                filled: true,
                fillColor: const Color(0xFFF2F2F7),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (_) {
                if (errorText != null) {
                  setDialogState(() => errorText = null);
                }
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: Text(
                  'Cancel'.tr(dialogCtx),
                  style: const TextStyle(color: Color(0xFF6C6C70)),
                ),
              ),
              TextButton(
                onPressed: () {
                  final trimmed = controller.text.trim();
                  if (trimmed.isEmpty) {
                    final msg = 'Please enter a route name.'.tr(dialogCtx);
                    setDialogState(() => errorText = msg);
                    AccessibilityAnnouncer.announce(dialogCtx, msg);
                    return;
                  }
                  Navigator.of(dialogCtx).pop(trimmed);
                },
                child: Text(
                  'Save'.tr(dialogCtx),
                  style: const TextStyle(
                    color: AppTheme.accessibleBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      if (newName == null || newName.trim().isEmpty) return null;
      return await service.rename(route.id, newName);
    } finally {
      controller.dispose();
    }
  }

  Future<void> _exportSavedRouteGpx(SavedRoute route) async {
    try {
      await PrivacyGeofenceService.instance.init();
      final gpxXml = await SavedRoutesService.toGpxXmlAsync(route);
      final safeBase = route.name
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final filename = '${safeBase.isEmpty ? 'runcyra_trasa' : safeBase}.gpx';
      final tempDir = await getTemporaryDirectory();
      final gpxFile = File('${tempDir.path}/$filename');
      await gpxFile.writeAsString(gpxXml, flush: true);

      try {
        await SharePlus.instance.share(
          ShareParams(
            files: <XFile>[
              XFile(gpxFile.path, mimeType: 'application/gpx+xml'),
            ],
            subject: 'GPX route: {name}'.trWith({'name': route.name}),
            text: 'Route export {name} ({dist}) from RUNCYRA.'.trWith({
              'name': route.name,
              'dist': UnitPreferencesService.instance.formatDistance(
                route.distanceKm,
                decimals: 1,
              ),
            }),
          ),
        );
      } finally {
        try {
          if (await gpxFile.exists()) {
            await gpxFile.delete();
          }
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'activity_recording_gpx_temp_cleanup',
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'GPX export failed: {error}'.trWith({
            'error': '$e',
          }, context),
          backgroundColor: const Color(0xFFFF453A),
        ),
      );
    }
  }

  Widget _buildCadenceMetronomeCard() {
    const purple = Color(0xFFA855F7);
    final options = <int?>[null, 175, 180, 185];
    final activeSpm = _activeMetronomeSpm;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: activeSpm != null
              ? purple.withValues(alpha: 0.45)
              : Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.graphic_eq_rounded, size: 16, color: purple),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'CADENCE METRONOME'.tr(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Text(
                activeSpm == null ? 'OFF'.tr(context) : '$activeSpm SPM',
                style: TextStyle(
                  color: activeSpm == null
                      ? const Color(0xFF6C6C70)
                      : AppTheme.resolveLightForeground(
                          purple,
                          AppTheme.shellSurface,
                        ),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: options
                  .asMap()
                  .entries
                  .map((entry) {
                    final spm = entry.value;
                    final isSelected = activeSpm == spm;
                    final label = spm == null ? 'Bez' : '$spm';
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: entry.key < options.length - 1 ? 6 : 0,
                        ),
                        child: CyraFocusableTap(
                          selected: isSelected,
                          inMutuallyExclusiveGroup: true,
                          onTap: () {
                            HapticService.selection();
                            setState(() => _activeMetronomeSpm = spm);
                            if (spm == null) {
                              AiPaceAudioCoachService.instance
                                  .stopCadenceMetronome();
                            } else {
                              AiPaceAudioCoachService.instance
                                  .startCadenceMetronome(targetSpm: spm);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? purple.withValues(alpha: 0.14)
                                  : const Color(0xFFF2F2F7),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? purple.withValues(alpha: 0.6)
                                    : Colors.black.withValues(alpha: 0.06),
                                width: 0.8,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: isSelected
                                      ? AppTheme.resolveLightForeground(
                                          purple,
                                          AppTheme.shellSurface,
                                          tintAlpha: 0.14,
                                        )
                                      : const Color(0xFF6C6C70),
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  })
                  .toList(growable: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreRunToolsRow() {
    final preset = _intervalController.selectedPreset;
    return Row(
      children: [
        Expanded(
          child: CyraFocusableTap(
            expand: true,
            semanticLabel:
                'Auto-Pause ${_autoPauseEnabled ? "zapnuto" : "vypnuto"}',
            toggled: _autoPauseEnabled,
            excludeSemantics: true,
            onTap: () => unawaited(_toggleAutoPause()),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _autoPauseEnabled
                      ? const Color(0xFF34C759).withValues(alpha: 0.40)
                      : Colors.black.withValues(alpha: 0.06),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _autoPauseEnabled
                        ? Icons.pause_circle_filled_rounded
                        : Icons.pause_circle_outline_rounded,
                    size: 16,
                    color: _autoPauseEnabled
                        ? const Color(0xFF248A3D)
                        : const Color(0xFF6C6C70),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Auto-Pause',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _autoPauseEnabled ? 'Zap' : 'Vyp',
                    style: TextStyle(
                      color: _autoPauseEnabled
                          ? AppTheme.accessibleGreen
                          : const Color(0xFF6C6C70),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: CyraFocusableTap(
            semanticLabel:
                '${preset?.name ?? 'Intervals'.tr(context)} — ${'Select interval workout'.tr(context)}',
            excludeSemantics: true,
            onTap: _showIntervalPresetSheet,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: preset != null
                      ? const Color(0xFFE86A42).withValues(alpha: 0.45)
                      : Colors.black.withValues(alpha: 0.06),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 16,
                    color: preset != null
                        ? const Color(0xFFE86A42)
                        : const Color(0xFF6C6C70),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      preset?.name ?? 'Intervals'.tr(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: Color(0xFF8E8E93),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLiveIntervalCard(bool isRecording) {
    return ListenableBuilder(
      listenable: _intervalController,
      builder: (context, _) {
        final preset = _intervalController.selectedPreset;
        if (preset == null) return const SizedBox.shrink();
        final accent = _intervalController.phaseAccentColor;

        return TopLitSurface(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.35),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      '${_intervalController.phaseTitle} ${_intervalController.phaseCounterLabel}',
                      style: TextStyle(
                        color: AppTheme.resolveLightStatusTone(
                          accent,
                          surface: AppTheme.shellSurface,
                          tintAlpha: 0.16,
                        ),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      preset.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isRecording && !_intervalController.isCompleted)
                    TextButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        final event = _intervalController.skipToNextPhase(
                          totalDistanceKm: _recordingService.distanceKm,
                          movingElapsed: _recordingService.movingTime,
                        );
                        if (event != null) {
                          _showCoachCue(event.announcementText);
                        }
                      },
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 28),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                      ),
                      child: Text(
                        'Next'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.accessibleBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      isRecording
                          ? _intervalController.remainingLabel
                          : preset.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xFF1C1C1E),
                        fontSize: isRecording ? 28 : 14,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (isRecording && preset.targetPaceLabel != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Target {pace}'.trWith({
                          'pace': '${preset.targetPaceLabel}',
                        }, context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (isRecording) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _intervalController.phaseProgress,
                    backgroundColor: AppTheme.progressTrackColor,
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                    minHeight: 6,
                    semanticsLabel: 'Interval phase progress'.tr(),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _showIntervalPresetSheet() {
    HapticService.selection();
    showModalBottomSheet<void>(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF2F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final selected = _intervalController.selectedPreset?.id;
        return ModalSemanticsScope(
          label: 'Interval workout',
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Interval guide'.tr(ctx),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Select a structured workout with automatic work and recovery countdown.'
                        .tr(ctx),
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.directions_run_rounded,
                      color: Color(0xFF6C6C70),
                    ),
                    title: Text(
                      'Free run (no intervals)'.tr(ctx),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: selected == null
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppTheme.accessibleGreen,
                          )
                        : null,
                    onTap: () {
                      setState(() => _intervalController.selectPreset(null));
                      Navigator.of(ctx).pop();
                    },
                  ),
                  for (final preset in IntervalWorkoutPreset.builtInPresets)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.timer_outlined,
                        color: Color(0xFFE86A42),
                      ),
                      title: Text(
                        preset.name,
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        preset.subtitle,
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                        ),
                      ),
                      trailing: selected == preset.id
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: Color(0xFFE86A42),
                            )
                          : null,
                      onTap: () {
                        setState(
                          () => _intervalController.selectPreset(preset),
                        );
                        Navigator.of(ctx).pop();
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGuidedRouteBanner(GuidedRouteProgress progress) {
    final isOffRoute = progress.isOffRoute;
    final accent = isOffRoute
        ? const Color(0xFFFF3B30)
        : const Color(0xFF007AFF);
    final routeTitle =
        (_guidedRouteTracker?.routeName?.trim().isNotEmpty ?? false)
        ? _guidedRouteTracker!.routeName!.trim()
        : 'Planned route'.tr(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accent.withValues(alpha: isOffRoute ? 0.65 : 0.32),
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isOffRoute ? Icons.warning_amber_rounded : Icons.route_rounded,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  routeTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isOffRoute
                      ? 'Off +{m} m'.trWith({
                          'm': '${progress.distanceToRouteMeters.round()}',
                        }, context)
                      : '${(progress.progressFraction * 100).round()} %',
                  style: TextStyle(
                    color: AppTheme.resolveLightStatusTone(
                      accent,
                      surface: AppTheme.shellSurface,
                      tintAlpha: 0.14,
                    ),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.progressFraction,
              minHeight: 5,
              backgroundColor: AppTheme.progressTrackColor,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
              semanticsLabel: routeTitle,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Remaining {rem} of {tot}'.trWith({
              'rem': UnitPreferencesService.instance.formatDistance(
                progress.remainingKm,
              ),
              'tot': UnitPreferencesService.instance.formatDistance(
                progress.totalKm,
              ),
            }, context),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIndoorTreadmillDeck() {
    final units = UnitPreferencesService.instance;
    final speedKmh = _recordingService.treadmillSpeedKmh;
    final speedDisplay = units.isImperial
        ? '${(speedKmh / UnitPreferencesService.milesToKm).toStringAsFixed(1)} mph'
        : '${speedKmh.toStringAsFixed(1)} km/h';
    final incline = _recordingService.treadmillInclinePercent;
    final step = units.isImperial
        ? 0.5 * UnitPreferencesService.milesToKm
        : 0.5;
    return Container(
      constraints: const BoxConstraints(minHeight: 220),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fitness_center_rounded,
                color: Color(0xFFFF5E3A),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Treadmill'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'Belt speed'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      liveRegion: true,
                      label: '${'Belt speed'.tr(context)}: $speedDisplay',
                      excludeSemantics: true,
                      child: Text(
                        speedDisplay,
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          tooltip: '${'Belt speed'.tr(context)} -',
                          onPressed: () =>
                              _recordingService.adjustTreadmillSpeed(-step),
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: '${'Belt speed'.tr(context)} +',
                          onPressed: () =>
                              _recordingService.adjustTreadmillSpeed(step),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 84,
                color: Colors.black.withValues(alpha: 0.08),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'Incline'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      liveRegion: true,
                      label:
                          '${'Incline'.tr(context)}: ${incline.toStringAsFixed(1)} %',
                      excludeSemantics: true,
                      child: Text(
                        '${incline.toStringAsFixed(1)} %',
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          tooltip: '${'Incline'.tr(context)} -',
                          onPressed: () =>
                              _recordingService.adjustTreadmillIncline(-0.5),
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: '${'Incline'.tr(context)} +',
                          onPressed: () =>
                              _recordingService.adjustTreadmillIncline(0.5),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAppleMapView() {
    if (_recordingService.isIndoorMode) {
      return _buildIndoorTreadmillDeck();
    }
    final liveRoutePoints = _getCachedLiveRoutePoints();
    final guidedRoutePoints = _getCachedGuidedRoutePoints();
    final rivals = _territorySnapshot?.rivalTerritories ?? const [];
    _scheduleLiveLoopEvaluation(liveRoutePoints, rivals);
    final livePreview = _cachedLiveLoopPreview;

    final basePolygons = _getBaseTerritoryPolygons();
    final territoryPolygons =
        (livePreview.isClosable && livePreview.previewPolygon.length >= 3)
        ? <Polygon>[
            ...basePolygons,
            Polygon(
              points: livePreview.previewPolygon,
              color:
                  (livePreview.isClosed
                          ? const Color(0xFF10B981)
                          : (livePreview.overlappingRivalNames.isNotEmpty
                                ? const Color(0xFFEF4444)
                                : const Color(0xFF38BDF8)))
                      .withValues(alpha: 0.24),
              borderColor: livePreview.isClosed
                  ? const Color(0xFF10B981)
                  : (livePreview.overlappingRivalNames.isNotEmpty
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF38BDF8)),
              borderStrokeWidth: 2.0,
            ),
          ]
        : basePolygons;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          color: const Color(0xFFE5E5EA),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        child: Stack(
          children: [
            RepaintBoundary(
              child: AccessibleMapScope(
                label: 'Live run recording map'.tr(context),
                mapController: _mapController,
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _getInitialCenter(),
                    initialZoom: 16.0,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onPositionChanged: (position, hasGesture) {
                      if (hasGesture && _followUser) {
                        setState(() => _followUser = false);
                      }
                    },
                  ),
                  children: [
                    MapTilePresets.outdoor(darkMode: _isDarkMap),
                    if (territoryPolygons.isNotEmpty)
                      PolygonLayer(polygons: territoryPolygons),
                    PolylineLayer(
                      polylines: [
                        if (guidedRoutePoints.length >= 2)
                          Polyline(
                            points: guidedRoutePoints,
                            color: const Color(
                              0xFF38BDF8,
                            ).withValues(alpha: 0.72),
                            strokeWidth: 4.5,
                            borderColor: const Color(
                              0xFF0A84FF,
                            ).withValues(alpha: 0.25),
                            borderStrokeWidth: 2.0,
                          ),
                        Polyline(
                          points: liveRoutePoints,
                          color: const Color(0xFFFF5E3A),
                          strokeWidth: 4.5,
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        if (guidedRoutePoints.length >= 2) ...[
                          Marker(
                            point: guidedRoutePoints.first,
                            width: 22,
                            height: 22,
                            child: Semantics(
                              excludeSemantics: true,
                              label: 'Start',
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF30D158),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Text(
                                  'S',
                                  style: TextStyle(
                                    color: Colors.black,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Marker(
                            point: guidedRoutePoints.last,
                            width: 22,
                            height: 22,
                            child: Semantics(
                              excludeSemantics: true,
                              label: 'Finish',
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF38BDF8),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Text(
                                  'F',
                                  style: TextStyle(
                                    color: Colors.black,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (_recordingService.route.isNotEmpty)
                          Marker(
                            point: ll.LatLng(
                              _recordingService.route.last.latitude,
                              _recordingService.route.last.longitude,
                            ),
                            width: 24,
                            height: 24,
                            child: const _AppleLocationPuck(),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (livePreview.isClosable)
              Positioned(
                top: 10,
                left: 12,
                right: 12,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.76),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color:
                            (livePreview.isClosed
                                    ? const Color(0xFF10B981)
                                    : (livePreview
                                              .overlappingRivalNames
                                              .isNotEmpty
                                          ? const Color(0xFFEF4444)
                                          : const Color(0xFF38BDF8)))
                                .withValues(alpha: 0.75),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          livePreview.isClosed
                              ? Icons.shield_rounded
                              : Icons.track_changes_rounded,
                          size: 13,
                          color: livePreview.isClosed
                              ? const Color(0xFF10B981)
                              : (livePreview.overlappingRivalNames.isNotEmpty
                                    ? const Color(0xFFEF4444)
                                    : const Color(0xFF38BDF8)),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            livePreview.isClosed
                                ? 'Loop closed • +{area}'.trWith({
                                    'area': formatTerritoryArea(
                                      livePreview.estimatedAreaM2,
                                    ),
                                  }, context)
                                : (livePreview.overlappingRivalNames.isNotEmpty
                                      ? 'Stealing from rival +{area}'.trWith({
                                          'area': formatTerritoryArea(
                                            livePreview.estimatedStealM2,
                                          ),
                                        }, context)
                                      : 'To close: {m} m • ~{area}'.trWith({
                                          'm':
                                              '${livePreview.distanceToStartMeters.round()}',
                                          'area': formatTerritoryArea(
                                            livePreview.estimatedAreaM2,
                                          ),
                                        }, context)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Positioned(
              top: 10,
              left: 8,
              child: MapDirectionalPanOverlay(
                mapController: _mapController,
                darkMode: _isDarkMap,
                onBeforePan: () {
                  if (_followUser) setState(() => _followUser = false);
                },
              ),
            ),
            Positioned(
              bottom: 10,
              left: 8,
              child: SinglePointerZoomControls(
                dark: _isDarkMap,
                onZoomIn: () {
                  setState(() => _followUser = false);
                  SinglePointerZoomControls.zoomMapBy(_mapController, 1.0);
                },
                onZoomOut: () {
                  setState(() => _followUser = false);
                  SinglePointerZoomControls.zoomMapBy(_mapController, -1.0);
                },
              ),
            ),
            Positioned(
              bottom: 60,
              right: 8,
              child: CyraFocusableTap(
                semanticLabel: _isDarkMap
                    ? 'Switch map to light mode'.tr(context)
                    : 'Switch map to dark mode'.tr(context),
                toggled: _isDarkMap,
                borderRadius: BorderRadius.circular(22),
                onTap: () => unawaited(_toggleMapDarkMode()),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.10),
                        ),
                      ),
                      child: Icon(
                        _isDarkMap
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        size: 18,
                        color: _isDarkMap
                            ? const Color(0xFFC93B1A)
                            : const Color(0xFF1C1C1E),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 10,
              right: 8,
              child: CyraFocusableTap(
                semanticLabel: 'Center map on location'.tr(context),
                borderRadius: BorderRadius.circular(22),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _followUser = true);
                  if (_recordingService.route.isNotEmpty) {
                    _mapController.move(
                      ll.LatLng(
                        _recordingService.route.last.latitude,
                        _recordingService.route.last.longitude,
                      ),
                      16.0,
                    );
                  }
                },
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.10),
                        ),
                      ),
                      child: Icon(
                        Icons.near_me_rounded,
                        size: 18,
                        color: _followUser
                            ? const Color(0xFFC93B1A)
                            : const Color(0xFF1C1C1E),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCockpitHeroCard(
    bool isRecording,
    bool isPaused,
    String pace,
    bool isCycling,
  ) {
    final hasGhost = _recordingService.hasGhostRunner;
    final isAhead = _recordingService.ghostDeltaSeconds > 0;
    final deltaSeconds = _recordingService.ghostDeltaSeconds.abs();

    return ValueListenableBuilder<BleHrSensorState>(
      valueListenable: BleHeartRateService.instance.state,
      builder: (context, hrState, _) {
        final int hr = hrState.heartRateBpm ?? 0;
        return TopLitSurface(
          borderRadius: 24,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Status pill and live HR 5-zone ribbon
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isRecording
                            ? (isPaused
                                  ? const Color(
                                      0xFFFF9500,
                                    ).withValues(alpha: 0.15)
                                  : const Color(
                                      0xFF34C759,
                                    ).withValues(alpha: 0.15))
                            : const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isRecording
                              ? (isPaused
                                    ? const Color(
                                        0xFFFF9500,
                                      ).withValues(alpha: 0.3)
                                    : const Color(
                                        0xFF34C759,
                                      ).withValues(alpha: 0.3))
                              : Colors.black.withValues(alpha: 0.06),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isRecording
                                  ? (isPaused
                                        ? AppTheme.resolveLightForeground(
                                            const Color(0xFFFF9F0A),
                                            AppTheme.shellSurface,
                                            tintAlpha: 0.16,
                                            minRatio: 3.0,
                                          )
                                        : AppTheme.resolveLightForeground(
                                            const Color(0xFF30D158),
                                            AppTheme.shellSurface,
                                            tintAlpha: 0.16,
                                            minRatio: 3.0,
                                          ))
                                  : AppTheme.shellMuted,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Semantics(
                            liveRegion: true,
                            container: true,
                            child: Text(
                              isRecording
                                  ? (_recordingService.isAutoPaused
                                        ? 'AUTO-PAUSE'
                                        : (isPaused
                                              ? 'PAUSED'.tr(context)
                                              : 'RECORDING RUN'.tr(context)))
                                  : 'READY'.tr(context),
                              style: TextStyle(
                                color: isRecording
                                    ? (isPaused
                                          ? AppTheme.ensureContrastOnTint(
                                              const Color(0xFFFF9F0A),
                                              const Color(0xFFFF9500),
                                              AppTheme.shellSurface,
                                              alpha: 0.15,
                                              minRatio: 4.5,
                                            )
                                          : AppTheme.ensureContrastOnTint(
                                              const Color(0xFF30D158),
                                              const Color(0xFF34C759),
                                              AppTheme.shellSurface,
                                              alpha: 0.15,
                                              minRatio: 4.5,
                                            ))
                                    : AppTheme.shellMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      container: true,
                      excludeSemantics: true,
                      label: hr <= 0
                          ? 'Heart rate zone unavailable'
                          : 'Heart rate zone ${hr < 120 ? 1 : (hr < 140 ? 2 : (hr < 160 ? 3 : (hr < 175 ? 4 : 5)))}',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildZoneMiniChip(
                            'Z1',
                            const Color(0xFF38BDF8),
                            hr > 0 && hr < 120,
                          ),
                          const SizedBox(width: 3),
                          _buildZoneMiniChip(
                            'Z2',
                            const Color(0xFF30D158),
                            hr >= 120 && hr < 140,
                          ),
                          const SizedBox(width: 3),
                          _buildZoneMiniChip(
                            'Z3',
                            const Color(0xFFFFD60A),
                            hr >= 140 && hr < 160,
                          ),
                          const SizedBox(width: 3),
                          _buildZoneMiniChip(
                            'Z4',
                            const Color(0xFFFF9F0A),
                            hr >= 160 && hr < 175,
                          ),
                          const SizedBox(width: 3),
                          _buildZoneMiniChip(
                            'Z5',
                            const Color(0xFFFF453A),
                            hr >= 175,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Primary Readout: Distance and Pace side by side in massive tabular figures
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DISTANCE'.tr(context),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 4),
                        DimmedFractionMetric.fromNumber(
                          UnitPreferencesService.instance
                              .distanceInPreferredUnit(
                                _recordingService.distanceKm,
                              ),
                          fractionDigits: 2,
                          unit:
                              ' ${UnitPreferencesService.instance.distanceUnit}',
                          fontSize: 38,
                          dimmedScale: 0.56,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 0.8,
                    height: 48,
                    color: Colors.black.withValues(alpha: 0.08),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (isCycling ? 'SPEED' : 'PACE').tr(context),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 4),
                        isCycling
                            ? DimmedFractionMetric.fromNumber(
                                UnitPreferencesService.instance
                                    .speedInPreferredUnit(
                                      _recordingService.averageSpeedKmh ?? 0,
                                    ),
                                fractionDigits: 1,
                                unit:
                                    ' ${UnitPreferencesService.instance.speedUnit}',
                                fontSize: 38,
                                dimmedScale: 0.56,
                              )
                            : DimmedFractionMetric(
                                integerPart: pace.split(' ').first,
                                fractionOrUnitPart:
                                    ' ${UnitPreferencesService.instance.paceUnit}',
                                fontSize: 38,
                                dimmedScale: 0.56,
                              ),
                      ],
                    ),
                  ),
                ],
              ),

              if (isRecording &&
                  !isCycling &&
                  _recordingService.currentGapSecondsPerKm != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.28),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _recordingService.currentGradePercent > 0.5
                            ? Icons.trending_up_rounded
                            : (_recordingService.currentGradePercent < -0.5
                                  ? Icons.trending_down_rounded
                                  : Icons.trending_flat_rounded),
                        color: AppTheme.accessibleBlue,
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'GAP ${UnitPreferencesService.instance.formatPaceSecondsPerKm(_recordingService.currentGapSecondsPerKm ?? 0)}',
                        style: const TextStyle(
                          color: AppTheme.accessibleBlue,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '({sign}{grade}% grade)'.trWith({
                          'sign': _recordingService.currentGradePercent >= 0
                              ? '+'
                              : '',
                          'grade': _recordingService.currentGradePercent
                              .toStringAsFixed(1),
                        }, context),
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (hasGhost) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isAhead
                        ? const Color(0xFF30D158).withValues(alpha: 0.12)
                        : const Color(0xFFFF9F0A).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isAhead
                          ? const Color(0xFF30D158).withValues(alpha: 0.3)
                          : const Color(0xFFFF9F0A).withValues(alpha: 0.3),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isAhead
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        color: isAhead
                            ? AppTheme.resolveLightForeground(
                                const Color(0xFF30D158),
                                AppTheme.shellSurface,
                                tintAlpha: 0.12,
                                minRatio: 3.0,
                              )
                            : AppTheme.resolveLightForeground(
                                const Color(0xFFFF9F0A),
                                AppTheme.shellSurface,
                                tintAlpha: 0.12,
                                minRatio: 3.0,
                              ),
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAhead
                            ? '{s}s ahead of target pace'.trWith({
                                's': '$deltaSeconds',
                              }, context)
                            : '{s}s behind target pace'.trWith({
                                's': '$deltaSeconds',
                              }, context),
                        style: TextStyle(
                          color: isAhead
                              ? AppTheme.resolveLightForeground(
                                  const Color(0xFF30D158),
                                  AppTheme.shellSurface,
                                  tintAlpha: 0.12,
                                  minRatio: 4.5,
                                )
                              : AppTheme.resolveLightForeground(
                                  const Color(0xFFFF9F0A),
                                  AppTheme.shellSurface,
                                  tintAlpha: 0.12,
                                  minRatio: 4.5,
                                ),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildZoneMiniChip(String label, Color color, bool isActive) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: isActive ? color : color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isActive ? color : color.withValues(alpha: 0.25),
          width: 0.6,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isActive
              ? AppTheme.onSurfaceForBackground(color)
              : AppTheme.resolveLightForeground(
                  color,
                  AppTheme.shellSurface,
                  tintAlpha: 0.15,
                ),
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildHeartRateSection() {
    return ValueListenableBuilder<BleHrSensorState>(
      valueListenable: BleHeartRateService.instance.state,
      builder: (context, hrState, _) {
        final int hr = hrState.heartRateBpm ?? 0;
        final hrText = hr > 0 ? '$hr' : '—';

        return TopLitSurface(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const IconlySquircleBadge(
                        glyph: IconlyGlyph.heart,
                        style: IconlyStyle.bulk,
                        color: Color(0xFFFF453A),
                        size: 28,
                        iconSize: 15,
                        radius: 9,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'HEART RATE'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  DimmedFractionMetric(
                    integerPart: hrText,
                    fractionOrUnitPart: ' BPM',
                    fontSize: 22,
                    dimmedScale: 0.56,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildZonePill(
                    'Z1',
                    const Color(0xFF5E5CE6),
                    hr > 0 && hr < 120,
                  ),
                  const SizedBox(width: 4),
                  _buildZonePill(
                    'Z2',
                    const Color(0xFF0A84FF),
                    hr >= 120 && hr < 140,
                  ),
                  const SizedBox(width: 4),
                  _buildZonePill(
                    'Z3',
                    const Color(0xFF30D158),
                    hr >= 140 && hr < 160,
                  ),
                  const SizedBox(width: 4),
                  _buildZonePill(
                    'Z4',
                    const Color(0xFFFF9F0A),
                    hr >= 160 && hr < 175,
                  ),
                  const SizedBox(width: 4),
                  _buildZonePill('Z5', const Color(0xFFFF453A), hr >= 175),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildZonePill(String label, Color color, bool isActive) {
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: isActive ? 8 : 6,
        decoration: BoxDecoration(
          color: isActive ? color : color.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(4),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.45),
                    blurRadius: 6,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
      ),
    );
  }

  Widget _buildPacingTargetCard() {
    final hasPacer = _recordingService.hasGhostRunner;
    final isAhead = _recordingService.ghostDeltaSeconds > 0;
    final deltaColor = isAhead
        ? const Color(0xFF30D158)
        : const Color(0xFFFF9F0A);

    return TopLitSurface(
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TARGET PACE (PACER)'.tr(context),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              if (hasPacer)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: deltaColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: deltaColor.withValues(alpha: 0.3),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    (isAhead ? 'AHEAD' : 'BEHIND').tr(context),
                    style: TextStyle(
                      color: AppTheme.resolveLightStatusTone(
                        deltaColor,
                        surface: AppTheme.shellSurface,
                        tintAlpha: 0.15,
                      ),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (hasPacer) ...[
            Text(
              _recordingService.ghostPacingFeedback,
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: CyraSelectorGroup.radio(
                semanticLabel: 'Target pace'.tr(context),
                child: Row(
                  children: UnitPreferencesService.instance.isImperial
                      ? [
                          _buildApplePacerChip('Off'.tr(context), null),
                          _buildApplePacerChip(
                            '7:00 /mi',
                            7 * 60 / UnitPreferencesService.milesToKm,
                          ),
                          _buildApplePacerChip(
                            '7:30 /mi',
                            7.5 * 60 / UnitPreferencesService.milesToKm,
                          ),
                          _buildApplePacerChip(
                            '8:00 /mi',
                            8 * 60 / UnitPreferencesService.milesToKm,
                          ),
                          _buildApplePacerChip(
                            '8:30 /mi',
                            8.5 * 60 / UnitPreferencesService.milesToKm,
                          ),
                          _buildApplePacerChip(
                            '9:00 /mi',
                            9 * 60 / UnitPreferencesService.milesToKm,
                          ),
                        ]
                      : [
                          _buildApplePacerChip('Off'.tr(context), null),
                          _buildApplePacerChip('4:30 /km', 270),
                          _buildApplePacerChip('4:45 /km', 285),
                          _buildApplePacerChip('5:00 /km', 300),
                          _buildApplePacerChip('5:30 /km', 330),
                          _buildApplePacerChip('6:00 /km', 360),
                        ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildApplePacerChip(String label, double? paceSec) {
    final isSelected = _selectedGhostPace == paceSec;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: CyraFocusableTap(
        selected: isSelected,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _selectedGhostPace = isSelected ? null : paceSec;
            _recordingService.setGhostTargetPace(_selectedGhostPace);
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFFC93B1A)
                : const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFC93B1A)
                  : Colors.black.withValues(alpha: 0.06),
              width: 0.8,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : const Color(0xFF6C6C70),
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKilometerSplitsCard() {
    final splits = _recordingService.splits;
    final distance = _recordingService.distanceKm;

    return TopLitSurface(
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                UnitPreferencesService.instance.isImperial
                    ? 'SPLITS (KM)'.tr(context).replaceAll('KM', 'MI')
                    : 'SPLITS (KM)'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              if (splits.isNotEmpty)
                Text(
                  '{count} splits'.trWith({
                    'count': '${splits.length}',
                  }, context),
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (splits.isEmpty) ...[
            Builder(
              builder: (context) {
                final isImperial = UnitPreferencesService.instance.isImperial;
                final splitIntervalKm = isImperial
                    ? UnitPreferencesService.milesToKm
                    : 1.0;
                final progress =
                    (distance.remainder(splitIntervalKm) / splitIntervalKm)
                        .clamp(0.0, 1.0);
                final label = isImperial
                    ? 'Next 1.0 mi: ${(distance.remainder(splitIntervalKm) * UnitPreferencesService.kmToMiles).toStringAsFixed(2)} / 1.00 mi'
                    : 'Next 1.0 km split: {m} / 1000 m'.trWith({
                        'm': '${(distance.remainder(1.0) * 1000).toInt()}',
                      }, context);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: AppTheme.progressTrackColor,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFFFF5E3A),
                        ),
                        minHeight: 6,
                        semanticsLabel: label,
                      ),
                    ),
                  ],
                );
              },
            ),
          ] else ...[
            Column(
              children: splits.reversed.take(5).map((s) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F2F7),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.06),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          (s.label != null && s.label!.isNotEmpty)
                              ? s.label!
                              : '${UnitPreferencesService.instance.isImperial ? 'MI' : 'KM'} ${s.number}',
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _formatPace(s.computedPaceSecondsPerKm),
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Text(
                        _formatDuration(s.time),
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAppleBottomDock(bool isRecording, bool isPaused) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        border: Border(
          top: BorderSide(
            color: Colors.black.withValues(alpha: 0.08),
            width: 0.6,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: !isRecording
            ? ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: 54,
                ),
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    _startRecording();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE86A42),
                    foregroundColor: AppTheme.onSurfaceForBackground(
                      const Color(0xFFE86A42),
                    ),
                    iconColor: AppTheme.onSurfaceForBackground(
                      const Color(0xFFE86A42),
                    ),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ).withDualContrastFocus(),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.play_arrow_rounded, size: 24),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Start workout'.tr(context),
                          maxLines:
                              MediaQuery.textScalerOf(context).scale(1) > 1.3
                              ? 2
                              : 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() => _isScreenLocked = true);
                          },
                          icon: const Icon(
                            Icons.lock_outline_rounded,
                            size: 16,
                            color: Color(0xFF6C6C70),
                          ),
                          label: Text(
                            'Lock'.tr(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style:
                              OutlinedButton.styleFrom(
                                backgroundColor: const Color(0xFFF2F2F7),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ).copyWith(
                                side: AppTheme.focusableBorderSide(
                                  AppTheme.outlinedButtonBorderColor,
                                ),
                              ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            HapticFeedback.mediumImpact();
                            final split = _recordingService.recordManualLap();
                            if (split != null && mounted) {
                              _showCoachCue(
                                'Lap {label} recorded'.trWith({
                                  'label': '${split.label ?? split.number}',
                                }, context),
                                duration: const Duration(seconds: 2),
                              );
                            }
                          },
                          icon: const Icon(
                            Icons.flag_rounded,
                            size: 16,
                            color: Color(0xFFE86A42),
                          ),
                          label: Text(
                            'Lap (LAP)'.tr(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            side: BorderSide(
                              color: AppTheme.accentBorderColor(
                                const Color(0xFFE86A42),
                                surface: Colors.white,
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 9,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ).withFocusRingSide(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 54),
                          child: ElevatedButton(
                            onPressed: () {
                              HapticFeedback.mediumImpact();
                              if (isPaused) {
                                _recordingService.resume();
                              } else {
                                _recordingService.pause();
                              }
                            },
                            style: AppTheme.elevatedButtonStyleFor(
                              isPaused
                                  ? const Color(0xFF30D158)
                                  : const Color(0xFFFF9F0A),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  isPaused
                                      ? Icons.play_arrow_rounded
                                      : Icons.pause_rounded,
                                  size: 22,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    (isPaused ? 'Resume' : 'Pause').tr(context),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _HoldToFinishButton(
                          onFinish: _confirmAndFinishRecording,
                          isSaving: _isSaving,
                        ),
                      ),
                    ],
                  ),
                  if (isPaused) ...[
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: double.infinity,
                        minHeight: 44,
                      ),
                      child: OutlinedButton.icon(
                        onPressed: _isSaving ? null : _discardRecording,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: AppTheme.ensureContrast(
                            const Color(0xFFFF3B30),
                            Colors.white,
                            minRatio: 4.5,
                          ),
                        ),
                        label: Text(
                          'Discard'.tr(context),
                          style: TextStyle(
                            color: AppTheme.ensureContrast(
                              const Color(0xFFFF3B30),
                              Colors.white,
                              minRatio: 4.5,
                            ),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: AppTheme.ensureContrast(
                              const Color(0xFFFF3B30),
                              Colors.white,
                              minRatio: 3.0,
                            ),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ).withFocusRingSide(),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  void _openHydrationAdvisor() {
    double tempC = 22.0;
    double humidity = 55.0;
    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      backgroundColor: const Color(0xFFF2F2F7),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ModalSemanticsScope(
          label: 'Hydration advisor',
          child: StatefulBuilder(
            builder: (context, setModalState) {
              final plan = _hydrationService.calculateHydrationPlan(
                bodyWeightKg: _recordingService.runnerWeightKg,
                estimatedDuration: _recordingService.isRecording
                    ? (_recordingService.elapsed.inMinutes > 20
                          ? _recordingService.elapsed
                          : const Duration(minutes: 60))
                    : const Duration(minutes: 60),
                averageSpeedKmh: math.max(
                  8.0,
                  _recordingService.averageSpeedKmh ?? 10.0,
                ),
                ambientTemperatureC: tempC,
                relativeHumidityPercent: humidity,
              );

              Color riskColor = const Color(0xFF248A3D);
              if (plan.heatRisk == HeatIndexRisk.caution) {
                riskColor = const Color(0xFFD97706);
              } else if (plan.heatRisk == HeatIndexRisk.extremeCaution) {
                riskColor = const Color(0xFFEA580C);
              } else if (plan.heatRisk == HeatIndexRisk.danger) {
                riskColor = const Color(0xFFD70015);
              }

              return Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 20,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.water_drop,
                                color: AppTheme.accessibleBlue,
                                size: 24,
                              ),
                              const SizedBox(width: 8),
                              Semantics(
                                header: true,
                                headingLevel: 2,
                                child: Text(
                                  'Smart Hydration & Climate'.tr(),
                                  style: const TextStyle(
                                    color: Color(0xFF1C1C1E),
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            tooltip: 'Close'.tr(context),
                            icon: const Icon(
                              Icons.close,
                              color: Color(0xFF6C6C70),
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ambient: ${UnitPreferencesService.instance.formatTemperature(tempC)}',
                                  style: const TextStyle(
                                    color: Color(0xFF6C6C70),
                                    fontSize: 12,
                                  ),
                                ),
                                Semantics(
                                  label: 'Ambient temperature',
                                  child: Slider(
                                    semanticFormatterCallback: (double v) =>
                                        '${v.toStringAsFixed(1)}°',
                                    value: tempC,
                                    min: 5,
                                    max: 42,
                                    activeColor: const Color(0xFFFF5A36),
                                    onChanged: (v) =>
                                        setModalState(() => tempC = v),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Humidity: ${humidity.toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                    color: Color(0xFF6C6C70),
                                    fontSize: 12,
                                  ),
                                ),
                                Semantics(
                                  label: 'Humidity',
                                  child: Slider(
                                    semanticFormatterCallback: (double v) =>
                                        v <= 1.0
                                        ? '${(v * 100).round()}%'
                                        : '${v.round()}%',
                                    value: humidity,
                                    min: 20,
                                    max: 95,
                                    activeColor: const Color(0xFF007AFF),
                                    onChanged: (v) =>
                                        setModalState(() => humidity = v),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: riskColor.withValues(alpha: 0.12),
                          border: Border.all(
                            color: riskColor.withValues(alpha: 0.35),
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.thermostat_outlined,
                              color: AppTheme.resolveLightStatusTone(
                                riskColor,
                                surface: AppTheme.shellBackground,
                                tintAlpha: 0.12,
                                isNonText: true,
                              ),
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'NOAA Heat Index: ${UnitPreferencesService.instance.formatTemperature(plan.effectiveTemperatureC, decimals: 1)} (${plan.heatRisk.label})',
                                    style: TextStyle(
                                      color: AppTheme.resolveLightStatusTone(
                                        riskColor,
                                        surface: AppTheme.shellBackground,
                                        tintAlpha: 0.12,
                                      ),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    plan.heatRisk.guidance,
                                    style: const TextStyle(
                                      color: Color(0xFF48484A),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _MetricCard(
                              label: 'Sweat Rate',
                              value: '${plan.sweatRateMlPerHour.round()} ml/h',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricCard(
                              label: 'Sodium Loss',
                              value: '${plan.sodiumLossMgPerHour.round()} mg/h',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _MetricCard(
                              label: 'Sip Interval',
                              value:
                                  '${plan.sipVolumeMl.round()} ml / ${plan.drinkingIntervalMinutes}m',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricCard(
                              label: 'Carb Target',
                              value: '${plan.carbsPerHourGrams.round()} g/h',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Actionable Nutrition Cues'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...plan.actionableTips.map(
                        (tip) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: AppTheme.accessibleBlue,
                                  fontSize: 14,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  tip,
                                  style: const TextStyle(
                                    color: Color(0xFF48484A),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _openRacePacingStrategizer() {
    double distanceKm = 10.0;
    int targetMinutes = 50;
    RacePacingStrategyType strategy = RacePacingStrategyType.negativeSplit;

    showModalBottomSheet(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      backgroundColor: const Color(0xFFF2F2F7),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ModalSemanticsScope(
          label: 'Race pacing strategist',
          child: StatefulBuilder(
            builder: (context, setModalState) {
              final plan = _pacingStrategizer.generatePlan(
                raceDistanceKm: distanceKm,
                targetTime: Duration(minutes: targetMinutes),
                strategy: strategy,
              );

              return Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 20,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.auto_graph,
                                color: Color(0xFFC93B1A),
                                size: 24,
                              ),
                              const SizedBox(width: 8),
                              Semantics(
                                header: true,
                                headingLevel: 2,
                                child: Text(
                                  'Race Pacing Strategizer'.tr(),
                                  style: const TextStyle(
                                    color: Color(0xFF1C1C1E),
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            tooltip: 'Close'.tr(context),
                            icon: const Icon(
                              Icons.close,
                              color: Color(0xFF6C6C70),
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Select Distance'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        role: SemanticsRole.radioGroup,
                        container: true,
                        explicitChildNodes: true,
                        child: Row(
                          children: [
                            _buildDistanceChoice(
                              label: UnitPreferencesService.instance.isImperial
                                  ? '3.1 mi'
                                  : '5 km',
                              km: 5.0,
                              selected: distanceKm == 5.0,
                              onTap: () => setModalState(() {
                                distanceKm = 5.0;
                                targetMinutes = 24;
                              }),
                            ),
                            const SizedBox(width: 8),
                            _buildDistanceChoice(
                              label: UnitPreferencesService.instance.isImperial
                                  ? '6.2 mi'
                                  : '10 km',
                              km: 10.0,
                              selected: distanceKm == 10.0,
                              onTap: () => setModalState(() {
                                distanceKm = 10.0;
                                targetMinutes = 50;
                              }),
                            ),
                            const SizedBox(width: 8),
                            _buildDistanceChoice(
                              label: UnitPreferencesService.instance.isImperial
                                  ? '13.1 mi'
                                  : '21.1 km',
                              km: 21.0975,
                              selected: (distanceKm - 21.0975).abs() < 0.1,
                              onTap: () => setModalState(() {
                                distanceKm = 21.0975;
                                targetMinutes = 110;
                              }),
                            ),
                            const SizedBox(width: 8),
                            _buildDistanceChoice(
                              label: UnitPreferencesService.instance.isImperial
                                  ? '26.2 mi'
                                  : '42.2 km',
                              km: 42.195,
                              selected: (distanceKm - 42.195).abs() < 0.1,
                              onTap: () => setModalState(() {
                                distanceKm = 42.195;
                                targetMinutes = 230;
                              }),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Target Time'.tr(),
                            style: const TextStyle(
                              color: Color(0xFF6C6C70),
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '${(targetMinutes ~/ 60) > 0 ? '${targetMinutes ~/ 60}h ' : ''}${targetMinutes % 60}m',
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      Semantics(
                        label: 'Target race time',
                        child: Slider(
                          semanticFormatterCallback: (double v) =>
                              '${v.round()} min',
                          value: targetMinutes.toDouble(),
                          min: (distanceKm * 3.0).clamp(12.0, 300.0),
                          max: (distanceKm * 9.0).clamp(30.0, 420.0),
                          activeColor: const Color(0xFFFF5A36),
                          onChanged: (v) =>
                              setModalState(() => targetMinutes = v.round()),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Strategy Blueprint'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        label: 'Strategy Blueprint'.tr(),
                        child: DropdownButtonFormField<RacePacingStrategyType>(
                          initialValue: strategy,
                          dropdownColor: Colors.white,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppTheme.inputBorderColor,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppTheme.inputBorderColor,
                              ),
                            ),
                          ),
                          items: RacePacingStrategyType.values.map((s) {
                            return DropdownMenuItem(
                              value: s,
                              child: Text(
                                s.title,
                                style: const TextStyle(
                                  color: AppTheme.shellText,
                                  fontSize: 13,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => strategy = v);
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        strategy.description,
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.shellSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.shellBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Avg Pace: ${plan.formattedAveragePace}',
                                  style: const TextStyle(
                                    color: AppTheme.shellText,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'Total: ${plan.formattedTargetTime}',
                                  style: const TextStyle(
                                    color: AppTheme.accessibleCyan,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '1st Half: ${plan.firstHalfTime.inMinutes}m ${plan.firstHalfTime.inSeconds % 60}s  •  2nd Half: ${plan.secondHalfTime.inMinutes}m ${plan.secondHalfTime.inSeconds % 60}s',
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.check_circle_outline),
                          label: Text(
                            'Set as Virtual Ghost Pacer ({pace})'.trWith({
                              'pace': plan.formattedAveragePace,
                            }),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF5A36),
                            foregroundColor: AppTheme.onSurfaceForBackground(
                              const Color(0xFFFF5A36),
                            ),
                            iconColor: AppTheme.onSurfaceForBackground(
                              const Color(0xFFFF5A36),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ).withDualContrastFocus(),
                          onPressed: () {
                            setState(() {
                              _selectedGhostPace = plan.averagePaceSecondsPerKm;
                              _recordingService.setGhostTargetPace(
                                plan.averagePaceSecondsPerKm,
                              );
                            });
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              CyraSnackBar.build(
                                message: 'Virtual Ghost Pacer locked at {pace}!'
                                    .trWith({
                                      'pace': plan.formattedAveragePace,
                                    }),
                                backgroundColor: const Color(0xFF10B981),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildDistanceChoice({
    required String label,
    required double km,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Semantics(
        button: false,
        selected: selected,
        checked: selected,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFFFF5A36).withValues(alpha: 0.25)
                  : AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected
                    ? const Color(0xFFC93B1A)
                    : AppTheme.shellBorder,
                width: 1.5,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: selected
                    ? AppTheme.resolveLightForeground(
                        const Color(0xFFFF5A36),
                        AppTheme.shellBackground,
                        tintAlpha: 0.25,
                      )
                    : AppTheme.shellText,
                fontSize: 12,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveCoachCueBanner(String message) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF007AFF).withValues(alpha: 0.35),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.headphones_rounded,
                color: AppTheme.accessibleBlue,
                size: 16,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'VOICE AI COACH'.tr(context),
                    style: const TextStyle(
                      color: AppTheme.accessibleBlue,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Text(
                    message,
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;

  const _MetricCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AppleActivityTypeSelector extends StatelessWidget {
  final ActivityType selectedType;
  final ValueChanged<ActivityType> onSelect;

  const _AppleActivityTypeSelector({
    required this.selectedType,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final types = [
      (ActivityType.running, 'Run'.tr(context), Icons.directions_run_rounded),
      (ActivityType.trailRunning, 'Trail', Icons.terrain_rounded),
      (
        ActivityType.treadmill,
        'Treadmill'.tr(context),
        Icons.fitness_center_rounded,
      ),
      (ActivityType.walking, 'Walk'.tr(context), Icons.directions_walk_rounded),
      (ActivityType.cycling, 'Ride'.tr(context), Icons.directions_bike_rounded),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE5E5EA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.04),
          width: 0.8,
        ),
      ),
      child: Semantics(
        role: SemanticsRole.radioGroup,
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: types.map((item) {
            final isSelected = selectedType == item.$1;
            return Expanded(
              child: CyraFocusableTap(
                selected: isSelected,
                inMutuallyExclusiveGroup: true,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelect(item.$1);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.$3,
                        size: 20,
                        color: isSelected
                            ? const Color(0xFFFF5E3A)
                            : const Color(0xFF6C6C70),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.$2,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: isSelected
                              ? const Color(0xFF1C1C1E)
                              : const Color(0xFF6C6C70),
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _AppleLocationPuck extends StatelessWidget {
  const _AppleLocationPuck();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0A84FF),
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A84FF).withValues(alpha: 0.4),
            blurRadius: 8,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }
}

class _LiveSafetyBeaconToggle extends StatelessWidget {
  const _LiveSafetyBeaconToggle({
    required this.autoStart,
    required this.onChanged,
  });

  final bool autoStart;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<LiveBeaconSession?>(
      valueListenable: LiveBeaconService.instance.activeBeacon,
      builder: (context, activeBeacon, _) {
        final isOn = autoStart || activeBeacon != null;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.06),
              width: 0.8,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.sensors_rounded,
                size: 16,
                color: isOn ? const Color(0xFFD70015) : AppTheme.shellMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Live sharing on route'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                (isOn ? 'On' : 'Off').tr(context),
                style: TextStyle(
                  color: isOn ? const Color(0xFFD70015) : AppTheme.shellMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: 'Live sharing on route'.tr(context),
                child: Switch.adaptive(
                  value: isOn,
                  activeTrackColor: AppTheme.accessibleGreen,
                  onChanged: (next) {
                    HapticFeedback.selectionClick();
                    onChanged(next);
                    if (!next && activeBeacon != null) {
                      LiveBeaconService.instance.stopBeacon();
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Tactile Hold-To-Finish Button with Progress Fill
class _HoldToFinishButton extends StatefulWidget {
  final VoidCallback onFinish;
  final bool isSaving;

  const _HoldToFinishButton({required this.onFinish, required this.isSaving});

  @override
  State<_HoldToFinishButton> createState() => _HoldToFinishButtonState();
}

class _HoldToFinishButtonState extends State<_HoldToFinishButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isHolding = false;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1200),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            HapticFeedback.heavyImpact();
            widget.onFinish();
          }
        });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isSaving) {
      return Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF2C1010),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: Semantics(
              liveRegion: true,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: 'Loading'.tr(),
                color: Colors.white,
              ),
            ),
          ),
        ),
      );
    }

    return CyraFocusableTap(
      semanticLabel: 'Hold to finish'.tr(context),
      excludeSemantics: true,
      borderRadius: BorderRadius.circular(16),
      onActivate: () {
        HapticFeedback.heavyImpact();
        widget.onFinish();
      },
      onTapDown: (_) {
        setState(() => _isHolding = true);
        HapticFeedback.mediumImpact();
        _controller.forward();
      },
      onTapUp: (_) {
        setState(() => _isHolding = false);
        if (_controller.status != AnimationStatus.completed) {
          _controller.reverse();
          HapticFeedback.selectionClick();
        }
      },
      onTapCancel: () {
        setState(() => _isHolding = false);
        _controller.reverse();
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final double progress = AppMotion.reduced(context)
              ? (_isHolding ? 1.0 : 0.0)
              : _controller.value;
          return Container(
            constraints: const BoxConstraints(minHeight: 54),
            decoration: BoxDecoration(
              color: const Color(
                0xFFFF3B30,
              ).withValues(alpha: 0.12 + (progress * 0.88)),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFF3B30), width: 1.2),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progress,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFC81E1E),
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _controller.value > 0.8
                            ? Icons.check_circle_rounded
                            : Icons.stop_rounded,
                        color: _controller.value > 0.45
                            ? Colors.white
                            : const Color(0xFFD70015),
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _isHolding
                              ? 'Hold to finish ({s}s)'.trWith({
                                  's': ((1 - _controller.value) * 1.2)
                                      .toStringAsFixed(1),
                                }, context)
                              : 'Hold to finish'.tr(context),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _controller.value > 0.45
                                ? Colors.white
                                : const Color(0xFFD70015),
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ScreenLockOverlay extends StatefulWidget {
  const _ScreenLockOverlay({
    required this.distanceKm,
    required this.elapsed,
    required this.pace,
    required this.isAutoPaused,
    required this.onUnlock,
  });

  final double distanceKm;
  final Duration elapsed;
  final String pace;
  final bool isAutoPaused;
  final VoidCallback onUnlock;

  @override
  State<_ScreenLockOverlay> createState() => _ScreenLockOverlayState();
}

class _ScreenLockOverlayState extends State<_ScreenLockOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _unlockController;

  @override
  void initState() {
    super.initState();
    _unlockController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 850),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            widget.onUnlock();
          }
        });
  }

  @override
  void dispose() {
    _unlockController.dispose();
    super.dispose();
  }

  String _formatElapsed(Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) return '$hours:$mins:$secs';
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: AccessibleInTreeOverlayScope(
        semanticLabel: 'Lock'.tr(context),
        onDismiss: null,
        child: Material(
          color: Colors.black.withValues(alpha: 0.88),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1C1C1F),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lock_rounded,
                              size: 14,
                              color: widget.isAutoPaused
                                  ? const Color(0xFFFF9F0A)
                                  : const Color(0xFF30D158),
                            ),
                            const SizedBox(width: 6),
                            Semantics(
                              liveRegion: true,
                              container: true,
                              child: Text(
                                widget.isAutoPaused
                                    ? 'LOCKED • AUTO-PAUSE'.tr(context)
                                    : 'SCREEN LOCKED'.tr(context),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(
                        UnitPreferencesService.instance.formatDistance(
                          widget.distanceKm,
                          decimals: 2,
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${_formatElapsed(widget.elapsed)}  •  ${widget.pace}',
                        style: const TextStyle(
                          color: Color(0xFFAEAEB2),
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  CyraFocusableTap(
                    semanticLabel: 'Hold to unlock'.tr(context),
                    excludeSemantics: true,
                    borderRadius: BorderRadius.circular(24),
                    onActivate: () {
                      HapticFeedback.mediumImpact();
                      widget.onUnlock();
                    },
                    onTapDown: (_) {
                      HapticFeedback.selectionClick();
                      _unlockController.forward(from: 0.0);
                    },
                    onTapUp: (_) {
                      if (!_unlockController.isCompleted) {
                        _unlockController.reverse();
                      }
                    },
                    onTapCancel: () {
                      if (!_unlockController.isCompleted) {
                        _unlockController.reverse();
                      }
                    },
                    child: AnimatedBuilder(
                      animation: _unlockController,
                      builder: (context, _) {
                        return Column(
                          children: [
                            SizedBox(
                              width: 82,
                              height: 82,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox(
                                    width: 82,
                                    height: 82,
                                    child: CircularProgressIndicator(
                                      value: AppMotion.reduced(context)
                                          ? (_unlockController.value > 0
                                                ? 1.0
                                                : 0.0)
                                          : _unlockController.value,
                                      semanticsLabel: 'Progress'.tr(),
                                      strokeWidth: 4,
                                      backgroundColor: AppTheme.progressTrack,
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                            Color(0xFFE86A42),
                                          ),
                                    ),
                                  ),
                                  Container(
                                    width: 64,
                                    height: 64,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF1C1C1F),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.lock_open_rounded,
                                      color: Colors.white,
                                      size: 26,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Hold to unlock'.tr(context),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAddGearSheet extends StatefulWidget {
  const _QuickAddGearSheet({required this.isCycling});

  final bool isCycling;

  @override
  State<_QuickAddGearSheet> createState() => _QuickAddGearSheetState();
}

class _QuickAddGearSheetState extends State<_QuickAddGearSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _limitController;
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _limitFocus = FocusNode();
  bool _setAsDefault = true;
  bool _isSaving = false;
  DateTime _addedAt = DateTime.now();
  String? _errorText;
  String? _limitError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    final defaultKm = widget.isCycling ? 5000.0 : 650.0;
    final defaultDisplay = UnitPreferencesService.instance
        .distanceInPreferredUnit(defaultKm)
        .round();
    _limitController = TextEditingController(text: '$defaultDisplay');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _limitController.dispose();
    _nameFocus.dispose();
    _limitFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      final err = 'Please enter gear name.'.tr(context);
      setState(() => _errorText = err);
      NumericFormValidators.reportError(context, err, focusNode: _nameFocus);
      return;
    }

    final unit = UnitPreferencesService.instance.distanceUnit;
    final minDisplay = UnitPreferencesService.instance
        .distanceInPreferredUnit(50.0)
        .ceil();
    final parsedLimit = NumericFormValidators.parseDecimal(
      _limitController.text,
    );
    final parsedKm = parsedLimit != null
        ? UnitPreferencesService.instance.distanceToKm(parsedLimit)
        : null;
    if (parsedKm == null ||
        !parsedKm.isFinite ||
        parsedKm < 50.0 ||
        parsedKm > 100000.0) {
      final maxDisplay = UnitPreferencesService.instance
          .distanceInPreferredUnit(100000.0)
          .round();
      final err = 'Enter a value between {min} and {max} for {field}{unit}.'
          .trWith({
            'min': '$minDisplay',
            'max': '$maxDisplay',
            'field': 'Recommended lifespan ({unit})'.trWith({
              'unit': unit,
            }, context),
            'unit': ' $unit',
          }, context);
      setState(() {
        _errorText = null;
        _limitError = err;
      });
      NumericFormValidators.reportError(context, err, focusNode: _limitFocus);
      return;
    }
    final maxKm = parsedKm;

    setState(() {
      _isSaving = true;
      _errorText = null;
      _limitError = null;
    });

    final item = EquipmentItem(
      id: 'gear_${DateTime.now().millisecondsSinceEpoch}',
      name: trimmedName,
      category: widget.isCycling
          ? EquipmentCategory.bike
          : EquipmentCategory.runningShoes,
      addedAt: _addedAt,
      isDefault: _setAsDefault,
      defaultFor: _setAsDefault
          ? (widget.isCycling
                ? EquipmentDefaultFor.cycling
                : EquipmentDefaultFor.running)
          : EquipmentDefaultFor.none,
      maxDistanceKm: maxKm,
    );

    try {
      await UserProfileService().addEquipment(item);
      unawaited(TrainingService().recalculateEquipmentMileage());
      if (mounted) {
        Navigator.of(context).pop(item);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorText = 'Failed to save gear: {error}'.trWith({
            'error': '$e',
          }, context);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                (widget.isCycling ? 'Add bike' : 'Add running shoes').tr(
                  context,
                ),
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Automatically links to recording and wear tracking.'.tr(context),
              style: const TextStyle(color: Color(0xFF6C6C70), fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              focusNode: _nameFocus,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(color: Color(0xFF1C1C1E)),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              decoration: InputDecoration(
                labelText: (widget.isCycling ? 'Bike name' : 'Shoe model').tr(
                  context,
                ),
                hintText:
                    (widget.isCycling
                            ? 'e.g. Canyon Aeroad CF'
                            : 'e.g. Nike Pegasus 41')
                        .tr(context),
                labelStyle: const TextStyle(color: Color(0xFF6C6C70)),
                hintStyle: const TextStyle(color: AppTheme.shellMuted),
                errorText: _errorText,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppTheme.inputBorderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppTheme.inputBorderColor),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _limitController,
              focusNode: _limitFocus,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const TextStyle(color: Color(0xFF1C1C1E)),
              onChanged: (_) {
                if (_limitError != null) setState(() => _limitError = null);
              },
              decoration: InputDecoration(
                labelText: 'Recommended lifespan ({unit})'.trWith({
                  'unit': UnitPreferencesService.instance.distanceUnit,
                }, context),
                errorText: _limitError,
                labelStyle: const TextStyle(color: Color(0xFF6C6C70)),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppTheme.inputBorderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppTheme.inputBorderColor),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.calendar_today_rounded,
                color: AppTheme.accessibleBlue,
                size: 20,
              ),
              title: Text(
                'Start date'.tr(context),
                style: const TextStyle(color: Color(0xFF1C1C1E), fontSize: 14),
              ),
              subtitle: Text(
                '${_addedAt.year}-${_addedAt.month.toString().padLeft(2, '0')}-${_addedAt.day.toString().padLeft(2, '0')}',
                style: const TextStyle(color: Color(0xFF6C6C70), fontSize: 12),
              ),
              trailing: TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _addedAt,
                    firstDate: DateTime(2010),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null && mounted) {
                    setState(() => _addedAt = picked);
                  }
                },
                child: Text('Change'.tr(context)),
              ),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Set as default'.tr(context),
                style: const TextStyle(color: Color(0xFF1C1C1E), fontSize: 14),
              ),
              value: _setAsDefault,
              activeTrackColor: const Color(0xFF007AFF),
              onChanged: (val) => setState(() => _setAsDefault = val),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF007AFF),
                  foregroundColor: AppTheme.onSurfaceForBackground(
                    const Color(0xFF007AFF),
                  ),
                  iconColor: AppTheme.onSurfaceForBackground(
                    const Color(0xFF007AFF),
                  ),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ).withDualContrastFocus(),
                onPressed: _isSaving ? null : _submit,
                child: Text(
                  (_isSaving ? 'Saving...' : 'Save gear').tr(context),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
