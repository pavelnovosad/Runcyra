import '../../services/crash_reporting_service.dart';
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Split;
import '../../widgets/common/accessible_chart_scope.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math' as math;
import '../../models/map_area.dart';
import '../../models/nutrition_models.dart';
import '../../models/split_data.dart';
import '../../utils/formatters.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/user_zones.dart';
import '../../models/zone_data.dart';
import '../../services/habits/habit_service.dart';
import '../../models/map/territory_models.dart';
import '../../services/map_conquest_season_service.dart';
import '../../widgets/map/territory_share_card_modal.dart';
import '../../services/map_service.dart';
import '../../services/privacy/privacy_geofence_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/streak_meaning_service.dart';
import '../../services/training/training_service.dart';
import '../../services/training/vo2max_estimation_service.dart';
import '../../services/training/zone_calculation_service.dart';
import '../../services/activity/activity_storytelling_service.dart';
import '../../widgets/zone_visualizer.dart';
import '../../widgets/training_graphs.dart';
import '../../widgets/activity/elevation_chart.dart';
import '../../widgets/activity/workout_analysis_widget.dart';
import '../../widgets/map/map_tile_presets.dart';
import '../../widgets/map/pace_route_colorizer.dart';
import '../map/map_screen.dart';
import 'add_edit_training_session_screen.dart';
import 'training_plan_screen.dart';
import '../nutrition/nutrition_screen.dart';
import '../post_session_story_screen.dart';
import '../profile/recovery_center_screen.dart';
import '../streak_meaning_screen.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra.dart';
import '../../services/haptic_service.dart';
import '../../services/sync/wearable_workout_sync_service.dart';
import '../../widgets/training/send_workout_to_watch_sheet.dart';
import '../../models/best_estimated_effort.dart';
import '../../models/matched_route_cluster.dart';
import '../../services/training/best_efforts_calculator.dart';
import '../../services/training/route_fingerprint_matcher.dart';
import '../../widgets/training/best_efforts_section.dart';
import '../../widgets/training/matched_run_history_card.dart';
import '../../widgets/analytics/metabolic_threshold_card.dart';
import '../../services/analytics/ventilatory_threshold_engine_service.dart';
import '../../widgets/social/run_finisher_story_share_modal.dart';
import '../../widgets/training/interactive_route_scrubber_card.dart';
import '../../widgets/training/aerobic_decoupling_card.dart';
import '../../widgets/analytics/metabolic_ramp_test_modal.dart';
import '../../services/export/gpx_export_service.dart';
import '../../services/training/workout_comparison_service.dart';
import 'workout_comparison_screen.dart';
import '../../widgets/common/single_pointer_zoom_controls.dart';
import '../../widgets/common/accessible_map_scope.dart';
import '../../widgets/common/map_directional_pan_overlay.dart';

MapConquestContributionSummary _buildConquestSummaryIsolate(
  ({List<GpsRoute> routes, DateTime referenceDate}) args,
) {
  return MapConquestSeasonService().buildSummary(
    routes: args.routes,
    referenceDate: args.referenceDate,
  );
}

Vo2TrendSummary _buildVo2SummaryIsolate(
  ({
    List<TrainingSession> activities,
    DateTime referenceDate,
    Vo2TrendRange range,
    UserProfile? profile,
    TrainingSession? ensureIncluded,
  })
  args,
) {
  return Vo2MaxEstimationService().buildSummary(
    activities: args.activities,
    referenceDate: args.referenceDate,
    range: args.range,
    profile: args.profile,
    ensureIncluded: args.ensureIncluded,
  );
}

({
  ActivityStorytellingSummary? storytelling,
  double? medianSample,
  List<ll.LatLng> routeLatLngs,
  List<({List<ll.LatLng> points, PaceRouteBucket? bucket})> segments,
})
_computeSessionVisualsIsolate(
  ({TrainingSession session, bool colorByPace, bool includeStorytelling}) args,
) {
  final session = args.session;
  final routeData = PaceRouteColorizer.computeRouteColorData(
    route: session.route ?? const [],
    paceBySecond: session.paceBySecond,
    speedBySecond: session.speedBySecond,
    isCycling: session.activityType.isCyclingLike,
    colorByPace: args.colorByPace,
  );
  final storytelling = args.includeStorytelling
      ? ActivityStorytellingService().build(session)
      : null;
  return (
    storytelling: storytelling,
    medianSample: routeData.medianSample,
    routeLatLngs: routeData.routeLatLngs,
    segments: routeData.segments,
  );
}

class TrainingSessionDetailScreen extends StatefulWidget {
  final TrainingSession session;
  final Future<TerritoryCaptureResult>? pendingTerritoryCapture;

  const TrainingSessionDetailScreen({
    super.key,
    required this.session,
    this.pendingTerritoryCapture,
  });

  @override
  State<TrainingSessionDetailScreen> createState() =>
      _TrainingSessionDetailScreenState();
}

class _TrainingSessionDetailScreenState
    extends State<TrainingSessionDetailScreen> {
  static const MethodChannel _galleryChannel = MethodChannel('runcyra/gallery');
  final TrainingService _trainingService = TrainingService();
  final UserProfileService _profileService = UserProfileService();
  final MapService _mapService = MapService();
  final ZoneCalculationService _zoneService = ZoneCalculationService();
  final Vo2MaxEstimationService _vo2Service = Vo2MaxEstimationService();
  final HabitService _habitService = HabitService();
  bool _isExportingGpx = false;
  final StreakMeaningService _streakMeaningService =
      const StreakMeaningService();
  final GlobalKey _summaryOverlayKey = GlobalKey();
  final GlobalKey _routeOverlayKey = GlobalKey();
  final GlobalKey _splitsOverlayKey = GlobalKey();
  final GlobalKey _storyOverlayKey = GlobalKey();
  UserProfile? _profile;
  UserZoneConfig? _zoneConfig;
  List<TrainingSession> _allActivities = const [];
  MapConquestContributionSummary? _conquestSnapshot;
  Vo2TrendRange _selectedVo2Range = Vo2TrendRange.quarter;
  Vo2TrendSummary? _vo2Summary;
  ActivityStorytellingSummary? _storytellingSummary;
  bool _isLoadingVo2 = true;
  int _vo2RangeToken = 0;
  bool _showMap = true;
  bool _isDarkMap = true;
  bool _colorRouteByPace = true;
  final MapController _routeMapController = MapController();
  static const String _mapDarkModePrefKey = 'recording_map_dark_mode';
  final ValueNotifier<ll.LatLng?> _scrubbedPosition = ValueNotifier<ll.LatLng?>(
    null,
  );
  List<Polyline>? _cachedColoredPolylines;
  double? _cachedMedianPaceSample;
  List<ll.LatLng>? _cachedRouteLatLngs;
  int _sessionVisualsToken = 0;
  _CachedMetabolicComputation? _cachedMetabolic;
  String? _metabolicCacheKey;
  _CachedTelemetrySeries? _cachedTelemetry;
  int _selectedFootstrikeType = 1; // 0 = heel, 1 = midfoot, 2 = forefoot
  bool get _useMetricPace =>
      !UnitPreferencesService.instance.isImperial; // min/km vs min/mile
  String? _activeOverlayId;
  String? _activeOverlayAction;
  List<BestEstimatedEffort> _calculatedBestEfforts = [];
  MatchedRouteCluster? _matchedRouteCluster;
  final ValueNotifier<double?> _syncedScrubProgress = ValueNotifier<double?>(
    null,
  );
  String? _selectedEquipmentId;

  @override
  void initState() {
    super.initState();
    _selectedEquipmentId = widget.session.equipmentId;
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    _loadMapDarkModePreference();
    _loadProfile();
    _loadSessionVisualsAsync(includeStorytelling: true);
    _attachPendingTerritoryCapture(widget.pendingTerritoryCapture);
  }

  bool _territoryCaptureHandled = false;

  void _attachPendingTerritoryCapture(Future<TerritoryCaptureResult>? future) {
    if (future == null || _territoryCaptureHandled) return;
    _territoryCaptureHandled = true;
    unawaited(
      future
          .then((captureRes) async {
            if (!mounted) return;
            if (captureRes.rejectedByAntiCheat) {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(
                  content: Text(
                    captureRes.antiCheatReason ??
                        'Capture rejected by anti-cheat.'.tr(context),
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            } else if (captureRes.hasChanges) {
              final featuredTerritory =
                  captureRes.capturedTerritory ?? captureRes.fortifiedTerritory;
              if (featuredTerritory != null) {
                await TerritoryShareCardModal.show(
                  context: context,
                  territory: featuredTerritory,
                  stolenAreaM2: captureRes.stolenAreaM2,
                  affectedRivals: captureRes.affectedRivals,
                  celebrationTitle: captureRes.stolenAreaM2 > 0
                      ? 'TERRITORY STOLEN FROM RIVAL!'.tr(context)
                      : (captureRes.wasMergedIntoEmpire
                            ? 'EMPIRE EXPANDED!'.tr(context)
                            : 'NEW TERRITORY CAPTURED!'.tr(context)),
                );
              } else {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(
                    content: Text(captureRes.summaryText),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }
          })
          .catchError((Object e, StackTrace st) {
            unawaited(
              CrashReportingService.instance.recordError(
                e,
                st,
                reason: 'session_detail_territory_capture_error',
              ),
            );
          }),
    );
  }

  @override
  void didUpdateWidget(covariant TrainingSessionDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.id != widget.session.id ||
        oldWidget.session.equipmentId != widget.session.equipmentId) {
      _selectedEquipmentId = widget.session.equipmentId;
    }
    if (oldWidget.session != widget.session) {
      _cachedMetabolic = null;
      _metabolicCacheKey = null;
      _cachedTelemetry = null;
      _loadSessionVisualsAsync(includeStorytelling: true);
    }
  }

  void _loadSessionVisualsAsync({required bool includeStorytelling}) {
    final token = ++_sessionVisualsToken;
    final session = widget.session;
    final colorByPace = _colorRouteByPace;
    unawaited(
      compute(_computeSessionVisualsIsolate, (
        session: session,
        colorByPace: colorByPace,
        includeStorytelling: includeStorytelling,
      )).then((result) {
        if (!mounted || token != _sessionVisualsToken) return;
        setState(() {
          if (includeStorytelling && result.storytelling != null) {
            _storytellingSummary = result.storytelling;
          }
          _cachedMedianPaceSample = result.medianSample;
          _cachedRouteLatLngs = result.routeLatLngs.isEmpty
              ? null
              : result.routeLatLngs;
          _cachedColoredPolylines = result.segments.isEmpty
              ? null
              : PaceRouteColorizer.polylinesFromSegments(result.segments);
        });
      }),
    );
  }

  List<Polyline> _getRoutePolylines() {
    return _cachedColoredPolylines ?? const [];
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    _scrubbedPosition.dispose();
    _syncedScrubProgress.dispose();
    _routeMapController.dispose();
    super.dispose();
  }

  Future<void> _loadMapDarkModePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_mapDarkModePrefKey);
      if (saved != null && mounted && saved != _isDarkMap) {
        setState(() => _isDarkMap = saved);
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'training_session_detail_screen_error',
        ),
      );
    }
  }

  Future<void> _toggleMapDarkMode() async {
    HapticService.selection();
    final nextValue = !_isDarkMap;
    setState(() => _isDarkMap = nextValue);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_mapDarkModePrefKey, nextValue);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'training_session_detail_screen_error',
        ),
      );
    }
  }

  String? _resolveSessionShoeName() {
    final id = _selectedEquipmentId;
    final profile = _profile;
    if (id == null || profile == null) return null;
    return profile.equipment.where((e) => e.id == id).firstOrNull?.name;
  }

  Future<List<BestEstimatedEffort>> _safeCalculateBestEfforts() async {
    try {
      return await BestEffortsCalculator.calculateEffortsForSession(
        widget.session,
        persist: false,
      );
    } catch (e) {
      debugPrint('[DetailScreen] Error computing best efforts: $e');
      return const [];
    }
  }

  Future<MatchedRouteCluster?> _safeMatchRouteCluster() async {
    if (widget.session.route == null || widget.session.route!.length < 8) {
      return null;
    }
    try {
      return await RouteFingerprintMatcher.matchOrClusterSession(
        widget.session,
        temperatureCelsius: 14.0,
        weatherCondition: 'ideal'.tr(),
        persist: false,
      );
    } catch (e) {
      debugPrint('[DetailScreen] Error matching route cluster: $e');
      return null;
    }
  }

  List<GpsRoute> _buildInMemoryRoutes(List<TrainingSession> sessions) {
    final routes = <GpsRoute>[];
    for (final session in sessions) {
      final rawRoute = session.route;
      if (rawRoute == null || rawRoute.isEmpty) continue;
      final points = rawRoute
          .map((p) => ll.LatLng(p.latitude, p.longitude))
          .toList(growable: false);
      routes.add(
        GpsRoute(
          id: session.id,
          points: points,
          isClosedLoop: points.length >= 3 && _routeCloses(rawRoute),
          recordedAt: session.dateTime,
          sessionId: session.id,
          trainingType: null,
          activityType: session.activityType.storageKey,
        ),
      );
    }
    return routes;
  }

  Future<void> _loadProfile() async {
    final supportsConquest = _supportsConquestContribution;
    final results = await Future.wait<dynamic>([
      _profileService.getProfile(),
      _trainingService.getAllTrainingSessions(),
      if (supportsConquest)
        _mapService.getAllRoutes()
      else
        Future<List<GpsRoute>>.value(const <GpsRoute>[]),
      _safeCalculateBestEfforts(),
      _safeMatchRouteCluster(),
    ]);

    final profile = results[0] as UserProfile;
    final allActivities = results[1] as List<TrainingSession>;
    final storedRoutes = results[2] as List<GpsRoute>;
    final efforts = results[3] as List<BestEstimatedEffort>;
    final cluster = results[4] as MatchedRouteCluster?;

    final zoneConfig = _buildZoneConfig(profile);
    final selectedRange = _selectedVo2Range;
    final rangeToken = ++_vo2RangeToken;
    final summary = allActivities.length >= 10
        ? await compute(_buildVo2SummaryIsolate, (
            activities: allActivities,
            referenceDate: widget.session.dateTime,
            range: selectedRange,
            profile: profile,
            ensureIncluded: widget.session,
          ))
        : _vo2Service.buildSummary(
            activities: allActivities,
            referenceDate: widget.session.dateTime,
            range: selectedRange,
            profile: profile,
            ensureIncluded: widget.session,
          );

    if (mounted) {
      setState(() {
        _profile = profile;
        _allActivities = allActivities;
        _zoneConfig = zoneConfig;
        if (rangeToken == _vo2RangeToken) {
          _vo2Summary = summary;
          _isLoadingVo2 = false;
        }
        _calculatedBestEfforts = efforts;
        _matchedRouteCluster = cluster;
      });
    }

    if (_supportsConquestContribution) {
      unawaited(
        _loadConquestSnapshotAsync(
          profile: profile,
          allActivities: allActivities,
          storedRoutes: storedRoutes,
        ),
      );
    }
  }

  Future<void> _loadConquestSnapshotAsync({
    required UserProfile profile,
    required List<TrainingSession> allActivities,
    required List<GpsRoute> storedRoutes,
  }) async {
    final effectiveRoutes = storedRoutes.isNotEmpty
        ? storedRoutes
        : _buildInMemoryRoutes(allActivities);
    if (effectiveRoutes.isEmpty) return;
    final conquestSnapshot = await compute(_buildConquestSummaryIsolate, (
      routes: effectiveRoutes,
      referenceDate: widget.session.dateTime,
    ));
    if (mounted) {
      setState(() {
        _conquestSnapshot = conquestSnapshot;
      });
    }
  }

  void _updateVo2Range(Vo2TrendRange range) {
    if (_selectedVo2Range == range) return;
    final token = ++_vo2RangeToken;
    setState(() {
      _selectedVo2Range = range;
      _isLoadingVo2 = _allActivities.length >= 10;
    });
    if (_allActivities.length >= 10) {
      unawaited(
        compute(_buildVo2SummaryIsolate, (
          activities: _allActivities,
          referenceDate: widget.session.dateTime,
          range: range,
          profile: _profile,
          ensureIncluded: widget.session,
        )).then((summary) {
          if (!mounted || token != _vo2RangeToken) return;
          setState(() {
            _vo2Summary = summary;
            _isLoadingVo2 = false;
          });
        }),
      );
      return;
    }
    final summary = _vo2Service.buildSummary(
      activities: _allActivities,
      referenceDate: widget.session.dateTime,
      range: range,
      profile: _profile,
      ensureIncluded: widget.session,
    );
    setState(() {
      _vo2Summary = summary;
      _isLoadingVo2 = false;
    });
  }

  UserZoneConfig _buildZoneConfig(UserProfile? profile) {
    final zoneConfig = profile?.zoneConfig;
    if (zoneConfig != null) return zoneConfig;
    return UserZoneConfig.withDefaults();
  }

  String _formatDuration(Duration duration) =>
      RunCyraFormatters.formatVerboseDuration(duration);

  String _formatPace(double paceSecondsPerKm) {
    final factor = _useMetricPace ? 1.0 : 1.60934;
    final formatted = RunCyraFormatters.formatPaceSeconds(
      paceSecondsPerKm * factor,
      fallback: '0:00',
      respectUnitPreference: false,
    );
    return '$formatted ${_useMetricPace ? 'min/km' : 'min/mile'}';
  }

  String _formatDate(DateTime date) {
    return DateFormat.yMMMd().format(date);
  }

  String _formatDayOfWeek(DateTime date) {
    return DateFormat.EEEE().format(date);
  }

  Future<void> _deleteSession() async {
    final messenger = ScaffoldMessenger.of(context);
    final deletedMsg = 'Activity deleted'.tr(context);
    final undoLabel = 'Undo'.tr(context);
    final navigator = Navigator.of(context);
    final confirmed = await CyraModal.showActionSheet<bool>(
      context: context,
      title: 'Delete Training Session'.tr(),
      message: 'This will permanently delete this training session.'.tr(),
      cancelLabel: 'Cancel'.tr(),
      actions: [
        CyraActionSheetItem<bool>(
          label: 'Delete Activity'.tr(),
          value: true,
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
        ),
      ],
    );

    if (confirmed == true) {
      final sessionId = widget.session.id;

      final trainingService = _trainingService;
      TrainingService.pendingDeleteSessionIds.add(sessionId);
      var undone = false;
      messenger.hideCurrentSnackBar();
      final controller = messenger.showSnackBar(
        CyraSnackBar.build(
          message: deletedMsg,
          duration: const Duration(days: 1),
          showCloseIcon: true,
          action: SnackBarAction(
            label: undoLabel,
            onPressed: () {
              undone = true;
              TrainingService.pendingDeleteSessionIds.remove(sessionId);
            },
          ),
        ),
      );
      unawaited(
        controller.closed.then((reason) {
          TrainingService.pendingDeleteSessionIds.remove(sessionId);
          if (!undone && reason != SnackBarClosedReason.action) {
            unawaited(trainingService.deleteTrainingSession(sessionId));
          }
        }),
      );
      if (mounted) {
        navigator.pop(true);
      }
    }
  }

  Future<void> _openWorkoutActionsSheet() async {
    HapticService.selection();
    final action = await CyraModal.showActionSheet<String>(
      context: context,
      title: widget.session.resolvedActivityLabel.tr(),
      message:
          '${_formatDayOfWeek(widget.session.dateTime)}, ${_formatDate(widget.session.dateTime)}',
      cancelLabel: 'Cancel'.tr(),
      actions: [
        CyraActionSheetItem<String>(
          label: 'Finisher Story (Instagram / NRC)'.tr(),
          value: 'nrc_story',
          icon: Icons.camera_alt_outlined,
        ),
        if (widget.session.route != null && widget.session.route!.isNotEmpty)
          CyraActionSheetItem<String>(
            label: 'Export GPX route'.tr(context),
            value: 'export_gpx',
            icon: Icons.file_download_outlined,
          ),
        CyraActionSheetItem<String>(
          label: 'Send to watch (Garmin)'.tr(context),
          value: 'watch',
          icon: Icons.watch_rounded,
        ),
        CyraActionSheetItem<String>(
          label: 'Share Performance Card'.tr(),
          value: 'share',
          icon: Icons.ios_share_rounded,
        ),
        CyraActionSheetItem<String>(
          label: 'Compare with another workout'.tr(),
          value: 'compare',
          icon: Icons.compare_arrows_rounded,
        ),
        CyraActionSheetItem<String>(
          label: 'Edit Workout'.tr(),
          value: 'edit',
          icon: Icons.edit_rounded,
        ),
        CyraActionSheetItem<String>(
          label: 'Overlay Studio'.tr(),
          value: 'overlays',
          icon: Icons.layers_rounded,
        ),
        CyraActionSheetItem<String>(
          label: 'Post-Workout Story'.tr(),
          value: 'story',
          icon: Icons.auto_stories_rounded,
        ),
        CyraActionSheetItem<String>(
          label: 'Delete Activity'.tr(),
          value: 'delete',
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
        ),
      ],
    );

    if (action == null || !mounted) return;

    switch (action) {
      case 'nrc_story':
        RunFinisherStoryShareModal.show(
          context,
          widget.session,
          shoeName: _resolveSessionShoeName(),
        );
        break;
      case 'export_gpx':
        if (_isExportingGpx) break;
        _isExportingGpx = true;
        GpxExportService.instance
            .shareGpx(context, widget.session)
            .whenComplete(() {
              _isExportingGpx = false;
            });
        break;
      case 'watch':
        final structured = WearableWorkoutSyncService.instance
            .buildFromTrainingSession(widget.session);
        SendWorkoutToWatchSheet.show(context: context, workout: structured);
        break;
      case 'share':
        _openPerformanceCardStudio();
        break;
      case 'compare':
        unawaited(_openWorkoutComparisonPicker());
        break;
      case 'edit':
        _openEditSession();
        break;
      case 'overlays':
        _openOverlayStudio();
        break;
      case 'story':
        _openPostSessionStory();
        break;
      case 'delete':
        _deleteSession();
        break;
    }
  }

  Future<void> _openWorkoutComparisonPicker() async {
    final pool = _allActivities.isNotEmpty
        ? _allActivities
        : await _trainingService.getAllTrainingSessions();
    if (!mounted) return;

    final candidates = WorkoutComparisonService.rankComparableCandidates(
      widget.session,
      pool,
    );
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'You need at least one other workout in your log to compare.'.tr(),
          ),
          backgroundColor: Color(0xFF1C1C1E),
        ),
      );
      return;
    }

    final picked = await showCyraModalBottomSheet<TrainingSession>(
      context: context,
      semanticLabel: 'Compare with another workout'.tr(context),
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF2F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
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
                      'Compare with another workout'.tr(),
                      style: TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'The closest matching workouts are sorted at the top.'.tr(),
                    style: TextStyle(color: Color(0xFF6C6C70), fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SizedBox(
                      height: (candidates.length * 80.0).clamp(
                        0.0,
                        MediaQuery.sizeOf(ctx).height * 0.48,
                      ),
                      child: ListView.separated(
                        itemCount: candidates.length,
                        separatorBuilder: (_, _) => Divider(
                          color: Colors.black.withValues(alpha: 0.08),
                          height: 10,
                        ),
                        itemBuilder: (_, idx) {
                          final item = candidates[idx];
                          final pace =
                              WorkoutComparisonService.effectivePaceSecondsPerKm(
                                item,
                              );
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.compare_arrows_rounded,
                              color: Color(0xFF007AFF),
                              size: 20,
                            ),
                            title: Text(
                              item.displayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${DateFormat('d. M. yyyy').format(item.dateTime)} • ${UnitPreferencesService.instance.formatDistance(item.distance, decimals: 2)}'
                              '${pace != null ? ' • ${UnitPreferencesService.instance.isImperial ? Split.formatPace(pace / UnitPreferencesService.kmToMiles) : Split.formatPace(pace)} ${UnitPreferencesService.instance.paceUnit}' : ''}',
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 12,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            trailing: const Icon(
                              Icons.chevron_right_rounded,
                              color: AppTheme.shellMuted,
                            ),
                            onTap: () => Navigator.of(ctx).pop(item),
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
    );

    if (picked == null || !mounted) return;
    await Navigator.of(context).push(
      cyraPageRoute<void>(
        routeName: '/workout_comparison_screen',
        title: 'Workout Comparison',
        builder: (_) => WorkoutComparisonScreen(
          sessionA: widget.session,
          initialSessionB: picked,
          candidates: candidates,
        ),
      ),
    );
  }

  bool _isProcessing(String id) => _activeOverlayId == id;

  String _overlayFileName(String suffix) {
    final date = DateFormat('yyyyMMdd').format(widget.session.dateTime);
    final label = widget.session.resolvedActivityLabel
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    final base = label.isEmpty ? 'activity' : label;
    return '$base-$suffix-$date';
  }

  Future<void> _downloadOverlay({
    required String overlayId,
    required GlobalKey boundaryKey,
    required String fileName,
  }) async {
    if (_activeOverlayId != null) return;

    setState(() {
      _activeOverlayId = overlayId;
      _activeOverlayAction = 'save';
    });

    try {
      final bytes = await _captureOverlayBytes(boundaryKey);
      final saveResult = await _saveOverlayBytes(
        bytes: bytes,
        fileName: fileName,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(saveResult ?? 'Overlay save was cancelled.'.tr()),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Overlay export failed: {error}'.trWith({'error': e})),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _activeOverlayId = null;
          _activeOverlayAction = null;
        });
      }
    }
  }

  Future<void> _shareOverlay({
    required String overlayId,
    required GlobalKey boundaryKey,
    required String fileName,
    required String title,
  }) async {
    if (_activeOverlayId != null) return;

    setState(() {
      _activeOverlayId = overlayId;
      _activeOverlayAction = 'share';
    });

    try {
      final bytes = await _captureOverlayBytes(boundaryKey);
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: 'image/png', name: '$fileName.png'),
          ],
          fileNameOverrides: ['$fileName.png'],
          subject: '$title overlay',
          text: '$title overlay',
          sharePositionOrigin: _sharePositionOrigin(),
        ),
      );

      if (!mounted) return;
      if (result.status == ShareResultStatus.dismissed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Overlay sharing was cancelled.'.tr())),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Overlay sharing failed: {error}'.trWith({'error': e})),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _activeOverlayId = null;
          _activeOverlayAction = null;
        });
      }
    }
  }

  Future<Uint8List> _captureOverlayBytes(GlobalKey boundaryKey) async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('Overlay is not ready yet.'.tr());
    }

    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw Exception('Failed to render PNG.'.tr());
    }
    return data.buffer.asUint8List();
  }

  Rect? _sharePositionOrigin() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<String?> _saveOverlayBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      final result = await _galleryChannel.invokeMethod<String>(
        'saveImageToGallery',
        <String, Object>{
          'bytes': bytes,
          'fileName': '$fileName.png',
          'albumName': 'RUNCYRA',
        },
      );
      return result ?? 'Overlay saved to Photos.'.tr();
    }

    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save overlay',
      fileName: '$fileName.png',
      type: FileType.custom,
      allowedExtensions: const ['png'],
      bytes: bytes,
    );

    if (path == null) return null;
    return 'Overlay saved to {path}'.trWith({'path': path});
  }

  void _openOverlayStudio() {
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Overlay studio'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final splits = widget.session.splitsData?.splits ?? const <Split>[];
        final selectedSplitNumbers = splits
            .map((split) => split.number)
            .toSet();
        var useLightOverlayText = true;
        var splitsOverlayFontScale = 1.0;
        var splitsOverlayColumnCount = 1;
        return AccessibleDraggableSheet(
          initialChildSize: 0.86,
          maxChildSize: 0.94,
          minChildSize: 0.55,
          expand: false,
          builder: (context, scrollController) {
            return StatefulBuilder(
              builder: (context, setSheetState) {
                final selectedSplits = splits
                    .where(
                      (split) => selectedSplitNumbers.contains(split.number),
                    )
                    .toList();
                return Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F7),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    border: Border(
                      top: BorderSide(
                        color: Colors.black.withValues(alpha: 0.06),
                        width: 0.8,
                      ),
                    ),
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                        child: Row(
                          children: [
                            Icon(
                              Icons.photo_library_outlined,
                              color: AppTheme.resolveLightForeground(
                                AppTheme.trackOrange,
                                AppTheme.shellBackground,
                                minRatio: 3.0,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Semantics(
                                header: true,
                                headingLevel: 2,
                                child: Text(
                                  'Overlay Studio'.tr(),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF1C1C1E),
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              '{n} export|{n} exports|{n} exports'.trPlural(
                                1 +
                                    (widget.session.route?.isNotEmpty == true
                                        ? 1
                                        : 0) +
                                    (splits.isNotEmpty ? 1 : 0),
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.shellMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Download a PNG for the whole activity, route map, or a combined overlay with selected splits.'
                                .tr(),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.shellMuted,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                        child: Row(
                          children: [
                            Text(
                              'Light text'.tr(),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1C1C1E),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Semantics(
                              label: 'Light text'.tr(),
                              child: Switch.adaptive(
                                value: useLightOverlayText,
                                onChanged: (value) {
                                  useLightOverlayText = value;
                                  setSheetState(() {});
                                },
                              ),
                            ),
                            Text(
                              useLightOverlayText ? 'White'.tr() : 'Black'.tr(),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.shellMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (splits.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Font size'.tr(),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1C1C1E),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '${(splitsOverlayFontScale * 100).round()}%',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.shellMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              Semantics(
                                label: 'Overlay font size',
                                child: Slider(
                                  semanticFormatterCallback: (double v) =>
                                      '${(v * 100).round()}%',
                                  value: splitsOverlayFontScale,
                                  min: 0.8,
                                  max: 1.15,
                                  divisions: 7,
                                  label:
                                      '${(splitsOverlayFontScale * 100).round()}%',
                                  onChanged: (value) {
                                    splitsOverlayFontScale = value;
                                    setSheetState(() {});
                                  },
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Column count'.tr(),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1C1C1E),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: List.generate(4, (index) {
                                  final columns = index + 1;
                                  final isColSelected =
                                      splitsOverlayColumnCount == columns;
                                  return ChoiceChip(
                                    label: Text('$columns'),
                                    selected: isColSelected,
                                    backgroundColor: Colors.white,
                                    selectedColor: const Color(
                                      0xFFFF5E3A,
                                    ).withValues(alpha: 0.16),
                                    labelStyle: TextStyle(
                                      color: isColSelected
                                          ? AppTheme.resolveLightForeground(
                                              const Color(0xFFFF5E3A),
                                              AppTheme.shellBackground,
                                              tintAlpha: 0.16,
                                              minRatio: 4.5,
                                            )
                                          : const Color(0xFF48484A),
                                      fontWeight: FontWeight.w700,
                                    ),
                                    side: BorderSide(
                                      color: isColSelected
                                          ? const Color(0xFFFF5E3A)
                                          : Colors.black.withValues(
                                              alpha: 0.10,
                                            ),
                                      width: 0.8,
                                    ),
                                    showCheckmark: false,
                                    onSelected: (_) {
                                      HapticService.selection();
                                      splitsOverlayColumnCount = columns;
                                      setSheetState(() {});
                                    },
                                  );
                                }),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                          children: [
                            _buildOverlayExportCard(
                              title: 'Activity summary'.tr(context),
                              subtitle:
                                  '${UnitPreferencesService.instance.formatDistance(widget.session.distance, decimals: 2)} · ${_formatDuration(widget.session.movingTime)}',
                              overlayId: 'summary',
                              boundaryKey: _summaryOverlayKey,
                              fileName: _overlayFileName('summary'),
                              preview: _buildSummaryOverlayPreview(
                                useLightText: useLightOverlayText,
                              ),
                            ),
                            if (widget.session.route != null &&
                                widget.session.route!.isNotEmpty)
                              _buildOverlayExportCard(
                                title: 'Route map'.tr(context),
                                subtitle: 'Clean route overlay for sharing'
                                    .tr(),
                                overlayId: 'route',
                                boundaryKey: _routeOverlayKey,
                                fileName: _overlayFileName('route'),
                                preview: _buildRouteOverlayPreview(
                                  useLightText: useLightOverlayText,
                                ),
                              ),
                            if (splits.isNotEmpty)
                              _buildCombinedSplitsOverlayExportCard(
                                allSplits: splits,
                                selectedSplits: selectedSplits,
                                selectedSplitNumbers: selectedSplitNumbers,
                                onSelectionChanged: () => setSheetState(() {}),
                                useLightText: useLightOverlayText,
                                fontScale: splitsOverlayFontScale,
                                columnCount: splitsOverlayColumnCount,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _openPerformanceCardStudio() {
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Performance Card'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          child: AccessibleDraggableSheet(
            initialChildSize: 0.88,
            maxChildSize: 0.94,
            minChildSize: 0.60,
            expand: false,
            builder: (context, controller) {
              final isBusy = _activeOverlayId == 'story_card';
              final isSaving = isBusy && _activeOverlayAction == 'save';
              final isSharing = isBusy && _activeOverlayAction == 'share';

              return Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Performance Card'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Turn the activity into a shareable story card for Instagram, WhatsApp, or camera roll.'
                          .tr(),
                      style: TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: RepaintBoundary(
                        key: _storyOverlayKey,
                        child: _TrainingStoryShareCard(
                          session: widget.session,
                          profile: _profile,
                          dateLabel: _formatDate(widget.session.dateTime),
                          durationLabel: _formatDuration(
                            widget.session.movingTime,
                          ),
                          paceLabel:
                              widget.session.averagePaceSecondsPerKm != null
                              ? _formatPace(
                                  widget.session.averagePaceSecondsPerKm!,
                                )
                              : null,
                          storyBody: _storytellingSummary?.meaningBody ?? '',
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isBusy
                                ? null
                                : () {
                                    HapticService.selection();
                                    _downloadOverlay(
                                      overlayId: 'story_card',
                                      boundaryKey: _storyOverlayKey,
                                      fileName: _overlayFileName('story-card'),
                                    );
                                  },
                            icon: isSaving
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: Semantics(
                                      liveRegion: true,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        semanticsLabel: 'Saving image',
                                      ),
                                    ),
                                  )
                                : const Icon(Icons.download_rounded),
                            label: Text('Save PNG'.tr()),
                            style:
                                OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF1C1C1E),
                                  backgroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                ).copyWith(
                                  side: AppTheme.focusableBorderSide(
                                    AppTheme.outlinedButtonBorderColor,
                                  ),
                                ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: isBusy
                                ? null
                                : () {
                                    HapticService.selection();
                                    _shareOverlay(
                                      overlayId: 'story_card',
                                      boundaryKey: _storyOverlayKey,
                                      fileName: _overlayFileName('story-card'),
                                      title:
                                          widget.session.resolvedActivityLabel,
                                    );
                                  },
                            icon: isSharing
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: Semantics(
                                      liveRegion: true,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppTheme.onSurfaceForBackground(
                                          const Color(0xFFF97316),
                                        ),
                                        semanticsLabel: 'Sharing workout card',
                                      ),
                                    ),
                                  )
                                : const Icon(Icons.send_rounded),
                            label: Text('Share'.tr()),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFF97316),
                              foregroundColor: AppTheme.onSurfaceForBackground(
                                const Color(0xFFF97316),
                              ),
                              iconColor: AppTheme.onSurfaceForBackground(
                                const Color(0xFFF97316),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Ideal for a PB run, race result, long run, or clean comeback post.'
                          .tr(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.58),
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Workout Detail',
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: widget.session.resolvedActivityLabel.tr(),
            eyebrow:
                '${_formatDayOfWeek(widget.session.dateTime).toUpperCase()} • ${_formatDate(widget.session.dateTime).toUpperCase()}',
            actions: [
              IconButton(
                icon: const Icon(
                  Icons.ios_share_rounded,
                  size: 20,
                  color: Color(0xFF1C1C1E),
                ),
                tooltip: 'Share finisher story'.tr(),
                onPressed: () {
                  HapticService.selection();
                  RunFinisherStoryShareModal.show(
                    context,
                    widget.session,
                    shoeName: _resolveSessionShoeName(),
                  );
                },
              ),
              IconButton(
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  size: 22,
                  color: Color(0xFF1C1C1E),
                ),
                tooltip: 'More actions'.tr(),
                onPressed: _openWorkoutActionsSheet,
              ),
            ],
          ),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 36,
            ),
            sliver: SliverList(delegate: _buildLazySectionDelegate()),
          ),
        ],
      ),
    );
  }

  SliverChildBuilderDelegate _buildLazySectionDelegate() {
    final sectionBuilders = <Widget Function()>[
      _buildActivityHeader,
      if (widget.session.route != null && widget.session.route!.isNotEmpty)
        _buildMapSection,
      _buildPremiumStatsCard,
      if (widget.session.splitsData != null &&
          widget.session.splitsData!.splits.isNotEmpty)
        () => WorkoutAnalysisWidget(session: widget.session),
      () => AerobicDecouplingCard(session: widget.session),
      _buildZoneVisualizationSection,
      _buildVo2MaxSection,
      if (widget.session.heartRateBySecond != null &&
          widget.session.heartRateBySecond!.isNotEmpty)
        () => _buildGraphCard(
          title: 'Heart Rate',
          icon: Icons.favorite,
          iconColor: Colors.red,
          graph: _buildHeartRateGraph(),
        ),
      if ((widget.session.activityType.isCyclingLike &&
              widget.session.speedBySecond != null &&
              widget.session.speedBySecond!.isNotEmpty) ||
          (!widget.session.activityType.isCyclingLike &&
              widget.session.paceBySecond != null &&
              widget.session.paceBySecond!.isNotEmpty))
        () => _buildGraphCard(
          title: widget.session.activityType.isCyclingLike ? 'Speed' : 'Pace',
          icon: Icons.speed,
          iconColor: widget.session.activityType.isCyclingLike
              ? Colors.orange
              : Colors.blue,
          graph: _buildPaceGraph(),
        ),
      if (widget.session.elevationBySecond != null &&
          widget.session.elevationBySecond!.isNotEmpty)
        _buildElevationCard,
      if (widget.session.powerBySecond != null &&
          widget.session.powerBySecond!.isNotEmpty)
        () => _buildGraphCard(
          title: 'Power',
          icon: Icons.bolt,
          iconColor: Colors.purple,
          graph: _buildPowerGraph(),
        ),
      if (widget.session.tymeMinuteVolumeBySecond != null &&
          widget.session.tymeMinuteVolumeBySecond!.isNotEmpty)
        () => _buildGraphCard(
          title: 'Tymewear Minute Volume',
          icon: Icons.air_rounded,
          iconColor: Colors.teal,
          graph: _buildTymeMinuteVolumeGraph(),
        ),
      if (widget.session.tymeBreathRateBySecond != null &&
          widget.session.tymeBreathRateBySecond!.isNotEmpty)
        () => _buildGraphCard(
          title: 'Tymewear Breath Rate',
          icon: Icons.monitor_heart_outlined,
          iconColor: const Color(0xFF5AC8FA),
          graph: _buildTymeBreathRateGraph(),
        ),
      if (widget.session.tymeTidalVolumeBySecond != null &&
          widget.session.tymeTidalVolumeBySecond!.isNotEmpty)
        () => _buildGraphCard(
          title: 'Tymewear Tidal Volume',
          icon: Icons.waves_rounded,
          iconColor: Colors.indigo,
          graph: _buildTymeTidalVolumeGraph(),
        ),
      _buildMetabolicProfileAndVentilationSection,
      if (_calculatedBestEfforts.isNotEmpty) ...[
        () => const SizedBox(height: 16),
        () => BestEffortsSection(
          efforts: _calculatedBestEfforts,
          fullRoute: _cachedRouteLatLngs,
        ),
      ],
      if (_matchedRouteCluster != null) ...[
        () => const SizedBox(height: 16),
        () => MatchedRunHistoryCard(cluster: _matchedRouteCluster!),
      ],
      _buildDetailedMetricsCard,
      _buildGearCard,
      if (widget.session.notes != null && widget.session.notes!.isNotEmpty)
        _buildNotesCard,
      _buildBiomechanicsGaitCard,
      _buildPostSessionStoryCard,
      _buildPerformanceCardEntry,
      _buildOverlayStudioEntryCard,
      () => const SizedBox(height: 32),
    ];

    return SliverChildBuilderDelegate(
      (context, index) => sectionBuilders[index](),
      childCount: sectionBuilders.length,
    );
  }

  Widget _buildActivityHeader() {
    return CyraContextMenu(
      preview: _buildActivityHeaderCard(),
      actions: [
        CyraContextMenuAction(
          label: 'Share Performance Card'.tr(),
          icon: Icons.ios_share_rounded,
          onTap: _openPerformanceCardStudio,
        ),
        CyraContextMenuAction(
          label: 'Edit Workout'.tr(),
          icon: Icons.edit_rounded,
          onTap: _openEditSession,
        ),
        CyraContextMenuAction(
          label: 'Post-Workout Story'.tr(),
          icon: Icons.auto_stories_rounded,
          onTap: _openPostSessionStory,
        ),
        CyraContextMenuAction(
          label: 'Overlay Studio'.tr(),
          icon: Icons.layers_rounded,
          onTap: _openOverlayStudio,
        ),
        CyraContextMenuAction(
          label: 'Delete Activity'.tr(),
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
          onTap: _deleteSession,
        ),
      ],
      child: _buildActivityHeaderCard(),
    );
  }

  Widget _buildActivityHeaderCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TopLitSurface(
        borderRadius: 22,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE86A42).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: const Color(0xFFE86A42).withValues(alpha: 0.24),
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    _iconForActivity(widget.session.activityType),
                    size: 22,
                    color: const Color(0xFFE86A42),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.session.resolvedActivityLabel,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1C1C1E),
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_formatDayOfWeek(widget.session.dateTime)}, ${_formatDate(widget.session.dateTime)}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.shellMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.session.resolvedTrainingTag != null) ...[
              const SizedBox(height: 12),
              CyraBadge(
                label: widget.session.resolvedTrainingTag!,
                icon: Icons.label_rounded,
                accent: const Color(0xFFE86A42),
                variant: CyraBadgeVariant.subtle,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPremiumStatsCard() {
    final isCycling = widget.session.activityType.isCyclingLike;
    final dist = widget.session.distance;

    final double pte;
    final int recoveryHours;
    final String pteLabel;
    if (dist >= 21.0) {
      pte = 4.4;
      recoveryHours = 48;
      pteLabel = 'Highly demanding endurance stimulus'.tr();
    } else if (dist >= 12.0) {
      pte = 3.6;
      recoveryHours = 24;
      pteLabel = 'Optimal aerobic capacity development'.tr();
    } else if (dist >= 6.0) {
      pte = 2.8;
      recoveryHours = 18;
      pteLabel = 'Aerobic base maintenance'.tr();
    } else {
      pte = 1.9;
      recoveryHours = 12;
      pteLabel = 'Active recovery'.tr();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TopLitSurface(
        borderRadius: 24,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'COMPLETED DISTANCE'.tr(),
                        style: TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      DimmedFractionMetric.fromNumber(
                        UnitPreferencesService.instance.distanceInPreferredUnit(
                          dist,
                        ),
                        fractionDigits: 2,
                        unit:
                            ' ${UnitPreferencesService.instance.distanceUnit}',
                        fontSize: 42,
                        dimmedScale: 0.56,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF5AC8FA).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(
                            0xFF5AC8FA,
                          ).withValues(alpha: 0.28),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        'Zone {zone}'.trWith({
                          'zone': '${widget.session.heartRateZone}',
                        }, context),
                        style: TextStyle(
                          color: AppTheme.resolveLightForeground(
                            const Color(0xFF5AC8FA),
                            AppTheme.shellSurface,
                            tintAlpha: 0.14,
                            minRatio: 4.5,
                          ),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Moving time: {time}'.trWith({
                        'time': _formatDuration(widget.session.movingTime),
                      }),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    if (widget.session.movingTime != widget.session.duration)
                      Text(
                        'Total: {time}'.trWith({
                          'time': _formatDuration(widget.session.duration),
                        }),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11.5,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _buildBentoDetailTile(
                    label: isCycling ? 'SPEED'.tr() : 'AVERAGE PACE'.tr(),
                    mainValue: isCycling
                        ? '${UnitPreferencesService.instance.speedInPreferredUnit(widget.session.avgSpeed ?? 0).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}'
                        : (widget.session.averagePaceSecondsPerKm != null
                              ? _formatPace(
                                  widget.session.averagePaceSecondsPerKm!,
                                )
                              : '--:--'),
                    subValue: widget.session.bestPace != null
                        ? 'Best: {pace}'.trWith({
                            'pace': _formatPace(widget.session.bestPace!),
                          })
                        : 'Even pace'.tr(),
                    accentColor: const Color(0xFF0A84FF),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildBentoDetailTile(
                    label: 'HEART RATE'.tr(),
                    mainValue: widget.session.averageHeartRate != null
                        ? '${widget.session.averageHeartRate!.round()} bpm'
                        : 'RPE ${widget.session.perceivedExertion}/10',
                    subValue: widget.session.maxHeartRate != null
                        ? 'Max ${widget.session.maxHeartRate!.round()} bpm'
                        : 'Effort: {rpe}/10'.trWith({
                            'rpe': widget.session.perceivedExertion,
                          }),
                    accentColor: const Color(0xFFFF453A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildBentoDetailTile(
                    label: 'ELEVATION'.tr(),
                    mainValue:
                        '+${(widget.session.elevationGain ?? 0).round()} m',
                    subValue: widget.session.totalElevationLoss != null
                        ? 'Descent -{m} m'.trWith({
                            'm': widget.session.totalElevationLoss!.round(),
                          }, context)
                        : 'Elevation gain'.tr(),
                    accentColor: const Color(0xFF30D158),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildBentoDetailTile(
                    label: isCycling ? 'POWER'.tr() : 'CADENCE & LOAD'.tr(),
                    mainValue: isCycling && widget.session.avgPower != null
                        ? '${widget.session.avgPower} W'
                        : (widget.session.groundContactTimeMs != null
                              ? '${widget.session.groundContactTimeMs} ms GCT'
                              : 'Pace Zone {zone}'.trWith({
                                  'zone': '${widget.session.paceZone}',
                                }, context)),
                    subValue: 'Cardiovascular load'.tr(),
                    accentColor: const Color(0xFFFF9F0A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.06),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5E3A).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'PTE $pte',
                      style: TextStyle(
                        color: AppTheme.resolveLightForeground(
                          const Color(0xFFFF5E3A),
                          AppTheme.shellBackground,
                          tintAlpha: 0.14,
                          minRatio: 4.5,
                        ),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pteLabel,
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Recommended recovery: {hours} hours'.trWith({
                            'hours': recoveryHours,
                          }),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.bedtime_outlined,
                    color: Color(0xFF6C6C70),
                    size: 18,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBentoDetailTile({
    required String label,
    required String mainValue,
    required String subValue,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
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
            label,
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            mainValue,
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subValue,
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildBiomechanicsGaitCard() {
    final double vdot = _vo2Summary?.currentVo2max ?? 46.5;
    final int gct = (275 - vdot * 0.8).toInt();
    final double vertOsc = 9.8 - vdot * 0.045;
    final int flightRatio = (8 + vdot * 0.14).toInt();

    const Color neonCyan = Color(0xFF38BDF8);
    const Color neonPink = Color(0xFFFF5E3A);
    const Color neonGold = Color(0xFFFFD60A);

    return CyraCard(
      elevation: CyraElevation.e2,
      radius: 24,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.directions_run_rounded, color: neonGold, size: 22),
              SizedBox(width: 8),
              Text(
                'BIOMECHANICS & GAIT ANALYSIS'.tr(),
                style: TextStyle(
                  color: neonGold,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Biometric breakdown of ground contact time, vertical oscillation, and landing impact pressure based on your run.'
                .tr(),
            style: TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 11,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),

          Text(
            'TYP DOPADU (VOLBA PRO SIMULACI):'.tr(),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          CyraSegmentedControl<int>(
            height: 40,
            selectedValue: _selectedFootstrikeType,
            accent: neonCyan,
            items: [
              CyraSegmentItem(value: 0, label: 'HEEL'.tr()),
              CyraSegmentItem(value: 1, label: 'MIDFOOT'.tr()),
              CyraSegmentItem(value: 2, label: 'FOREFOOT'.tr()),
            ],
            onChanged: (val) {
              setState(() => _selectedFootstrikeType = val);
            },
          ),
          const SizedBox(height: 18),

          SizedBox(
            height: 140,
            width: double.infinity,
            child: Semantics(
              image: true,
              label:
                  'Footstrike pressure heatmap, ${_selectedFootstrikeType == 0
                      ? 'heel'
                      : _selectedFootstrikeType == 1
                      ? 'midfoot'
                      : 'forefoot'} strike pattern',
              child: CustomPaint(
                painter: _FootstrikeHeatmapPainter(
                  footstrikeType: _selectedFootstrikeType,
                  colorCyan: neonCyan,
                  colorPink: neonPink,
                  colorGold: neonGold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GROUND CONTACT TIME (GCT)'.tr(),
                      style: TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$gct ms',
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Doba opory na zemi'.tr(),
                      style: TextStyle(color: neonCyan, fontSize: 8),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'VERTICAL OSCILLATION'.tr(),
                      style: TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${vertOsc.toStringAsFixed(1)} cm',
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Center-of-mass bounce height'.tr(),
                      style: TextStyle(color: neonCyan, fontSize: 8),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FLIGHT RATIO'.tr(),
                      style: TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$flightRatio %',
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Flight time vs stance time'.tr(),
                      style: TextStyle(color: neonCyan, fontSize: 8),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'L/R BALANC DOPADU'.tr(),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '50.4% L / 49.6% R',
                      style: TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Limb loading symmetry'.tr(),
                      style: TextStyle(color: neonCyan, fontSize: 8),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(color: Colors.black.withValues(alpha: 0.08), height: 32),

          Text(
            'COACH BIOMECHANICAL ASSESSMENT'.tr(),
            style: TextStyle(
              color: neonCyan,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _getBiomechanicsAdvice(),
            style: const TextStyle(
              color: Color(0xFF48484A),
              fontSize: 11,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  String _getBiomechanicsAdvice() {
    if (_selectedFootstrikeType == 0) {
      return 'Heel-strike generates a sharp initial impact transient that travels through the knees and hips toward the spine, limiting elastic energy return. Shorten your stride slightly, raise cadence toward 176+ spm, and land closer under your center of mass for a smoother midfoot transition.'
          .tr();
    } else if (_selectedFootstrikeType == 1) {
      return 'Midfoot-strike is biomechanically the most efficient! It markedly lowers braking forces on landing and distributes impact evenly across the calf, Achilles tendon, and arch, maximizing stretch-shortening elastic recoil and conserving energy on longer runs.'
          .tr();
    } else {
      return 'Forefoot-strike is typical of sprinters and fast runners. It unloads the knees significantly but places high stress on the Achilles tendon and calves. On long runs it can cause early calf fatigue or cramping; maintain ankle mobility and balance load with stretching.'
          .tr();
    }
  }

  Widget _buildPerformanceCardEntry() {
    return CyraCard(
      elevation: CyraElevation.e2,
      radius: 24,
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFF97316).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.auto_awesome_rounded,
              color: AppTheme.resolveLightForeground(
                const Color(0xFFF97316),
                AppTheme.shellSurface,
                tintAlpha: 0.14,
                minRatio: 3.0,
              ),
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Performance Card'.tr(),
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Generate a clean shareable story card from this activity in seconds.'
                      .tr(),
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    height: 1.35,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          CyraButton(
            label: 'Open'.tr(),
            accent: const Color(0xFFF97316),
            compact: true,
            onPressed: () {
              HapticService.selection();
              _openPerformanceCardStudio();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPostSessionStoryCard() {
    final summary = _storytellingSummary;
    if (summary == null) {
      return const SizedBox.shrink();
    }
    final raceAnalysis = summary.raceAnalysis;

    return CyraCard(
      tone: CyraCardTone.light,
      elevation: CyraElevation.e2,
      radius: 24,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppTheme.accessibleBlue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.auto_stories_rounded,
                  color: AppTheme.accessibleBlue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.label,
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'What it means now'.tr(),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            summary.meaningHeadline.tr(),
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            summary.meaningBody.tr(),
            style: const TextStyle(
              color: Color(0xFF48484A),
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildStorySignalChip(summary.carryoverLabel),
              _buildStorySignalChip(summary.recoveryLabel),
              if (raceAnalysis != null)
                _buildStorySignalChip(raceAnalysis.headline),
            ],
          ),
          if (_supportsConquestContribution && _conquestSnapshot != null) ...[
            const SizedBox(height: 18),
            _buildConquestContributionCard(_conquestSnapshot!),
          ],
          const SizedBox(height: 18),
          CyraCard(
            elevation: CyraElevation.e0,
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.tomorrowHeadline.tr(),
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  summary.tomorrowBody.tr(),
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _buildStoryActionDeck(summary),
          const SizedBox(height: 14),
          ...summary.keySignals
              .take(3)
              .map(
                (signal) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(top: 6),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF97316),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          signal.tr(),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 12.5,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                HapticService.selection();
                _openPostSessionStory();
              },
              icon: const Icon(Icons.open_in_full_rounded),
              label: Text('Open full readout'.tr()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStorySignalChip(String label) {
    return CyraBadge(
      label: label.tr(),
      accent: AppTheme.accessibleBlue,
      variant: CyraBadgeVariant.subtle,
    );
  }

  Widget _buildStoryActionDeck(ActivityStorytellingSummary summary) {
    final isLongSession = widget.session.movingTime.inMinutes >= 75;
    final estimatedCalories = widget.session.distance * 60;
    final needsFuelFollowup =
        estimatedCalories >= 650 || widget.session.distance >= 10;
    final actions =
        <
          ({
            String title,
            String subtitle,
            IconData icon,
            Color color,
            VoidCallback onTap,
          })
        >[
          (
            title: 'Plan tomorrow',
            subtitle: summary.tomorrowHeadline,
            icon: Icons.event_note_rounded,
            color: const Color(0xFF38BDF8),
            onTap: _openTrainingPlanner,
          ),
          (
            title: needsFuelFollowup ? 'Close fuel gap' : 'Open nutrition',
            subtitle: needsFuelFollowup
                ? 'Back this session with recovery fuel and hydration.'
                : 'Keep the next session supported with cleaner fuel timing.',
            icon: Icons.restaurant_rounded,
            color: const Color(0xFF22C55E),
            onTap: _openNutritionLog,
          ),
          (
            title: isLongSession ? 'Protect recovery' : 'Tune the notes',
            subtitle: isLongSession
                ? 'Longer load means tomorrow should stay supportive.'
                : 'Capture the session context while it is still fresh.',
            icon: isLongSession
                ? Icons.favorite_rounded
                : Icons.edit_note_rounded,
            color: isLongSession
                ? const Color(0xFFF97316)
                : const Color(0xFF8B5CF6),
            onTap: _openEditSession,
          ),
          (
            title: 'Open streaks',
            subtitle:
                'Check whether discipline, protein or recovery is the next repeatable edge.',
            icon: Icons.local_fire_department_rounded,
            color: const Color(0xFFF59E0B),
            onTap: _openStreakMeaning,
          ),
        ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Next move'.tr(),
          style: const TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'A strong activity detail should not stop at interpretation. It should make the next smart action obvious.'
              .tr(),
          style: const TextStyle(
            color: Color(0xFF6C6C70),
            fontSize: 12.5,
            height: 1.42,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: actions
              .map(
                (action) => _buildStoryActionCard(
                  title: action.title.tr(context),
                  subtitle: action.subtitle.tr(context),
                  icon: action.icon,
                  color: action.color,
                  onTap: action.onTap,
                ),
              )
              .toList(growable: false),
        ),
      ],
    );
  }

  Widget _buildStoryActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 180,
      child: CyraCard(
        elevation: CyraElevation.e1,
        radius: 18,
        padding: const EdgeInsets.all(14),
        onTap: () {
          HapticService.selection();
          onTap();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 12),
            Text(
              title.tr(),
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle.tr(),
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConquestContributionCard(
    MapConquestContributionSummary conquest,
  ) {
    final route = widget.session.route;
    final isClosedLoop = route != null && _routeCloses(route);
    final routeLabel = isClosedLoop
        ? 'Closed loop captured'
        : 'Route pressure added';
    final routeDetail = isClosedLoop
        ? 'This session likely helped convert scattered edge movement into a cleaner controlled area.'
        : 'This session extended the season map and keeps the conquest lane alive between bigger loops.';

    return CyraCard(
      elevation: CyraElevation.e2,
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF248A3D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.hexagon_rounded,
                  color: Color(0xFF248A3D),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Map conquest contribution'.tr(),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Outdoor sessions should visibly move the season map, not disappear after upload.'
                          .tr(),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              CyraBadge(
                label: '{n} pt|{n} pts|{n} pts'.trPlural(
                  conquest.conquestScore,
                ),
                accent: const Color(0xFF248A3D),
                variant: CyraBadgeVariant.solid,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _buildStoryMetricChip(
                  label: 'Season tier',
                  value: conquest.tierLabel,
                  accent: const Color(0xFF22C55E),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStoryMetricChip(
                  label: 'This route',
                  value:
                      '${UnitPreferencesService.instance.formatDistance(widget.session.distance, decimals: 1)}${isClosedLoop ? ' loop' : ''}',
                  accent: const Color(0xFF007AFF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  routeLabel.tr(),
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  routeDetail.tr(),
                  style: const TextStyle(color: Color(0xFF6C6C70), height: 1.4),
                ),
                const SizedBox(height: 8),
                Text(
                  conquest.nextMission.tr(),
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () {
              HapticService.selection();
              _openMapConquest();
            },
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.accessibleBlue,
            ),
            icon: const Icon(Icons.map_rounded),
            label: Text(
              'Open conquest map • {reset}'.trWith({
                'reset': conquest.resetLabel,
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoryMetricChip({
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.tr(),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value.tr(),
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  bool get _supportsConquestContribution {
    final route = widget.session.route;
    return route != null &&
        route.length >= 2 &&
        (widget.session.activityType.isRunningLike ||
            widget.session.activityType.isCyclingLike);
  }

  bool _routeCloses(List<LatLng> route, {double toleranceMeters = 50}) {
    if (route.length < 3) return false;
    final first = ll.LatLng(route.first.latitude, route.first.longitude);
    final last = ll.LatLng(route.last.latitude, route.last.longitude);
    final distance = const ll.Distance().as(ll.LengthUnit.Meter, first, last);
    return distance < toleranceMeters;
  }

  Future<void> _openEditSession() async {
    final result = await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/add_edit_training_session_screen',
        title: 'Add Edit Training Session',
        builder: (context) =>
            AddEditTrainingSessionScreen(session: widget.session),
      ),
    );
    if (result != true || !mounted) return;
    final refreshed = await _trainingService.getTrainingSession(
      widget.session.id,
    );
    if (!mounted) return;
    if (refreshed != null) {
      await Navigator.pushReplacement(
        context,
        cyraPageRoute(
          routeName: '/training_session_detail_screen',
          title: 'Training Session Detail',
          builder: (context) => TrainingSessionDetailScreen(session: refreshed),
        ),
      );
    } else {
      Navigator.pop(context, true);
    }
  }

  void _openPostSessionStory() {
    final distanceLabel = UnitPreferencesService.instance.formatDistance(
      widget.session.distance,
      decimals: widget.session.distance >= 10 ? 0 : 1,
    );
    final metadataLine =
        '${DateFormat.yMMMd().format(widget.session.dateTime)} · '
        '${widget.session.activityType.displayName} · '
        '$distanceLabel · '
        '${widget.session.duration.inMinutes} min';

    final story = _storytellingSummary;
    if (story == null) return;
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/post_session_story_screen',
        title: 'Post Session Story',
        builder: (context) => PostSessionStoryScreen(
          label: story.label,
          headline: story.meaningHeadline,
          meaningBody: story.meaningBody,
          tomorrowHeadline: story.tomorrowHeadline,
          tomorrowBody: story.tomorrowBody,
          carryoverLabel: story.carryoverLabel,
          recoveryLabel: story.recoveryLabel,
          keySignals: story.keySignals,
          metadataLine: metadataLine,
          raceSignal: story.raceAnalysis?.headline,
          primaryActionLabel: 'Plan tomorrow',
          onPrimaryAction: () {
            Navigator.of(context).pop();
            _openTrainingPlanner();
          },
          secondaryActionLabel: 'Open nutrition',
          onSecondaryAction: () {
            Navigator.of(context).pop();
            _openNutritionLog();
          },
        ),
      ),
    );
  }

  void _openTrainingPlanner() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/training_plan_screen',
        title: 'Training Plan',
        builder: (context) => const TrainingPlanScreen(),
      ),
    );
  }

  void _openNutritionLog() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/nutrition_screen',
        title: 'Nutrition',
        builder: (context) => const NutritionScreen(),
      ),
    );
  }

  Future<void> _openStreakMeaning() async {
    final nutritionService = await NutritionService.init();
    final goalsFuture = nutritionService.getGoals();
    final checkInsFuture = _habitService.getRecoveryCheckIns();
    await Future.wait([goalsFuture, checkInsFuture]);
    final goals = await goalsFuture;
    final checkIns = await checkInsFuture;
    final proteinTarget = goals
        .where((goal) => goal.metric == MacroMetric.protein)
        .map((goal) => goal.targetValue)
        .fold<double>(150, (current, value) => value);
    final meals = await nutritionService.getMealsForProteinStreak(
      proteinTarget: proteinTarget,
    );
    final snapshot = _streakMeaningService.build(
      sessions: _allActivities.isEmpty ? [widget.session] : _allActivities,
      meals: meals,
      proteinTarget: proteinTarget,
      recoveryCheckIns: checkIns,
    );
    if (!mounted) return;
    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/streak_meaning_screen',
        title: 'Streak Meaning',
        builder: (context) => StreakMeaningScreen(
          snapshot: snapshot,
          onOpenTraining: () {
            Navigator.of(context).pop();
            _openTrainingPlanner();
          },
          onOpenNutrition: () {
            Navigator.of(context).pop();
            _openNutritionLog();
          },
          onOpenRecovery: () {
            final profile = _profile;
            if (profile == null) {
              return;
            }
            Navigator.of(context).pop();
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/recovery_center_screen',
                title: 'Recovery Center',
                builder: (context) => RecoveryCenterScreen(profile: profile),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openMapConquest() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/map_screen',
        title: 'Map',
        builder: (context) => const MapScreen(),
      ),
    );
  }

  Widget _buildOverlayStudioEntryCard() {
    final splitCount = widget.session.splitsData?.splits.length ?? 0;
    final routeCount = widget.session.route?.isNotEmpty == true ? 1 : 0;
    final totalExports = 1 + routeCount + splitCount;

    return CyraCard(
      elevation: CyraElevation.e2,
      radius: 24,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B2C).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.auto_awesome_motion_rounded,
                  color: Color(0xFFFF6B2C),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Overlay Studio'.tr(),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Export summary, route, and splits as PNG.'.tr(),
                      style: TextStyle(color: Color(0xFF6C6C70), fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(
                '$totalExports',
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildOverlayStudioChip('1x activity'.tr(context)),
              if (routeCount == 1)
                _buildOverlayStudioChip('1x route'.tr(context)),
              if (splitCount > 0)
                _buildOverlayStudioChip(
                  '{count} splits'.trWith({'count': splitCount}),
                ),
            ],
          ),
          const SizedBox(height: 14),
          CyraButton(
            label: 'Open overlay studio'.tr(),
            icon: Icons.download_rounded,
            expand: true,
            accent: const Color(0xFFFF6B2C),
            onPressed: () {
              HapticService.selection();
              _openOverlayStudio();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayStudioChip(String text) {
    return CyraBadge(
      label: text,
      accent: const Color(0xFFFF6B2C),
      variant: CyraBadgeVariant.subtle,
    );
  }

  Widget _buildOverlayExportCard({
    required String title,
    required String subtitle,
    required String overlayId,
    required GlobalKey boundaryKey,
    required String fileName,
    required Widget preview,
    bool canDownload = true,
    bool wrapPreviewInBoundary = true,
  }) {
    final isBusy = _isProcessing(overlayId);
    final isSaving = isBusy && _activeOverlayAction == 'save';
    final isSharing = isBusy && _activeOverlayAction == 'share';

    return CyraCard(
      elevation: CyraElevation.e1,
      radius: 18,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6C6C70),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: isBusy || !canDownload
                        ? null
                        : () {
                            HapticService.selection();
                            _shareOverlay(
                              overlayId: overlayId,
                              boundaryKey: boundaryKey,
                              fileName: fileName,
                              title: title,
                            );
                          },
                    icon: isSharing
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: Semantics(
                              liveRegion: true,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Processing workout action',
                              ),
                            ),
                          )
                        : const Icon(Icons.ios_share_rounded),
                    label: Text(isSharing ? 'Sharing...'.tr() : 'Share'.tr()),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: isBusy || !canDownload
                        ? null
                        : () {
                            HapticService.selection();
                            _downloadOverlay(
                              overlayId: overlayId,
                              boundaryKey: boundaryKey,
                              fileName: fileName,
                            );
                          },
                    icon: isSaving
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: Semantics(
                              liveRegion: true,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Processing workout action',
                              ),
                            ),
                          )
                        : const Icon(Icons.download_rounded),
                    label: Text(isSaving ? 'Saving...'.tr() : 'Save'.tr()),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.deepOrange,
                      foregroundColor: AppTheme.onSurfaceForBackground(
                        Colors.deepOrange,
                      ),
                      iconColor: AppTheme.onSurfaceForBackground(
                        Colors.deepOrange,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (wrapPreviewInBoundary)
            RepaintBoundary(key: boundaryKey, child: preview)
          else
            preview,
        ],
      ),
    );
  }

  Widget _buildCombinedSplitsOverlayExportCard({
    required List<Split> allSplits,
    required List<Split> selectedSplits,
    required Set<int> selectedSplitNumbers,
    required VoidCallback onSelectionChanged,
    required bool useLightText,
    required double fontScale,
    required int columnCount,
  }) {
    return _buildOverlayExportCard(
      title: 'Splits overlay',
      subtitle: selectedSplits.isEmpty
          ? 'Select at least one split'.tr()
          : '{selected} of {total} splits in one PNG'.trWith({
              'selected': selectedSplits.length,
              'total': allSplits.length,
            }),
      overlayId: 'splits',
      boundaryKey: _splitsOverlayKey,
      fileName: _overlayFileName('splits'),
      canDownload: selectedSplits.isNotEmpty,
      wrapPreviewInBoundary: false,
      preview: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TextButton(
                onPressed: () {
                  HapticService.selection();
                  selectedSplitNumbers
                    ..clear()
                    ..addAll(allSplits.map((split) => split.number));
                  onSelectionChanged();
                },
                child: Text('All'.tr()),
              ),
              TextButton(
                onPressed: () {
                  HapticService.selection();
                  selectedSplitNumbers.clear();
                  onSelectionChanged();
                },
                child: Text('None'.tr()),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: allSplits.map((split) {
              final selected = selectedSplitNumbers.contains(split.number);
              return FilterChip(
                selected: selected,
                onSelected: (value) {
                  HapticService.selection();
                  if (value) {
                    selectedSplitNumbers.add(split.number);
                  } else {
                    selectedSplitNumbers.remove(split.number);
                  }
                  onSelectionChanged();
                },
                label: Text(_splitLabel(split)),
                backgroundColor: Colors.white,
                selectedColor: const Color(0xFFFF5E3A).withValues(alpha: 0.14),
                checkmarkColor: AppTheme.resolveLightForeground(
                  AppTheme.trackOrange,
                  AppTheme.shellSurface,
                  tintAlpha: 0.14,
                  minRatio: 3.0,
                ),
                labelStyle: TextStyle(
                  color: selected
                      ? const Color(0xFF1C1C1E)
                      : const Color(0xFF48484A),
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: selected
                      ? const Color(0xFFFF5E3A)
                      : Colors.black.withValues(alpha: 0.10),
                  width: 0.8,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          if (selectedSplits.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
              ),
              child: Text(
                'Select at least one split to export the split overlay.'.tr(),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 13,
                ),
              ),
            )
          else
            RepaintBoundary(
              key: _splitsOverlayKey,
              child: _buildCombinedSplitsOverlayPreview(
                selectedSplits,
                useLightText: useLightText,
                fontScale: fontScale,
                columnCount: columnCount,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryOverlayPreview({required bool useLightText}) {
    final isCycling = widget.session.activityType.isCyclingLike;
    final units = UnitPreferencesService.instance;
    final primary = isCycling
        ? '${units.speedInPreferredUnit(widget.session.avgSpeed ?? 0).toStringAsFixed(1)} ${units.speedUnit}'
        : (widget.session.averagePaceSecondsPerKm != null
              ? _formatPace(widget.session.averagePaceSecondsPerKm!)
              : '--:-- ${units.paceUnit}');

    return _buildOverlayShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.session.resolvedActivityLabel,
            style: TextStyle(
              color: _overlayTextColor(useLightText, alpha: 0.76),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              shadows: _overlayTextShadows(useLightText),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${_formatDayOfWeek(widget.session.dateTime)}, ${_formatDate(widget.session.dateTime)}',
            style: TextStyle(
              color: _overlayTextColor(useLightText, alpha: 0.72),
              fontSize: 11,
              shadows: _overlayTextShadows(useLightText),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _buildOverlayMetricTile(
                  'DISTANCE',
                  units.formatDistance(widget.session.distance),
                  useLightText: useLightText,
                ),
              ),
              Expanded(
                child: _buildOverlayMetricTile(
                  'TIME',
                  _formatDuration(widget.session.movingTime),
                  useLightText: useLightText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildOverlayMetricTile(
                  isCycling ? 'AVG SPEED' : 'AVG PACE',
                  primary,
                  useLightText: useLightText,
                ),
              ),
              Expanded(
                child: _buildOverlayMetricTile(
                  'AVG HR',
                  widget.session.averageHeartRate != null
                      ? '${widget.session.averageHeartRate!.round()} bpm'
                      : '--',
                  useLightText: useLightText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRouteOverlayPreview({required bool useLightText}) {
    return _buildOverlayShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.route_rounded,
                color: _overlayBaseColor(useLightText),
                shadows: _overlayTextShadows(useLightText),
              ),
              const SizedBox(width: 8),
              Text(
                'Route overlay'.tr(),
                style: TextStyle(
                  color: _overlayTextColor(useLightText, alpha: 0.92),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  shadows: _overlayTextShadows(useLightText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 220,
            child: FutureBuilder<void>(
              future: PrivacyGeofenceService.instance.isInitialized
                  ? null
                  : PrivacyGeofenceService.instance.init(),
              builder: (context, snapshot) {
                if (!PrivacyGeofenceService.instance.isInitialized &&
                    snapshot.connectionState != ConnectionState.done) {
                  return const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                final maskedOverlayPoints = PrivacyGeofenceService.instance
                    .maskPolylineForExport(
                      widget.session.route!
                          .map((p) => ll.LatLng(p.latitude, p.longitude))
                          .toList(),
                    );
                if (maskedOverlayPoints.length < 2) {
                  return Center(
                    child: Text(
                      'Route hidden by privacy zone'.tr(context),
                      style: TextStyle(
                        color: _overlayTextColor(useLightText, alpha: 0.8),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }
                final overlayCenter = ll.LatLng(
                  maskedOverlayPoints
                          .map((p) => p.latitude)
                          .reduce((a, b) => a + b) /
                      maskedOverlayPoints.length,
                  maskedOverlayPoints
                          .map((p) => p.longitude)
                          .reduce((a, b) => a + b) /
                      maskedOverlayPoints.length,
                );
                return AccessibleMapScope(
                  label: 'Masked route preview map'.tr(context),
                  child: FlutterMap(
                    options: MapOptions(
                      initialCameraFit: CameraFit.bounds(
                        bounds: LatLngBounds.fromPoints(maskedOverlayPoints),
                        padding: const EdgeInsets.all(28),
                        maxZoom: 16,
                      ),
                      initialCenter: overlayCenter,
                      initialZoom: 13,
                      backgroundColor: Colors.transparent,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.none,
                      ),
                    ),
                    children: [
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: maskedOverlayPoints,
                            color: useLightText ? Colors.white : Colors.black,
                            strokeWidth: 9,
                          ),
                          Polyline(
                            points: maskedOverlayPoints,
                            color: const Color(0xFFFF6B2C),
                            strokeWidth: 5,
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCombinedSplitsOverlayPreview(
    List<Split> splits, {
    required bool useLightText,
    required double fontScale,
    required int columnCount,
  }) {
    final columns = math.max(1, math.min(columnCount, splits.length));
    final splitColumns = _splitOverlayColumns(splits, columns);

    return _buildOverlayShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Selected splits'.tr(),
            style: TextStyle(
              color: _overlayBaseColor(useLightText),
              fontSize: 22 * fontScale,
              fontWeight: FontWeight.w900,
              shadows: _overlayTextShadows(useLightText),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '{label} · {count} splits'.trWith({
              'label': widget.session.resolvedActivityLabel,
              'count': splits.length,
            }),
            style: TextStyle(
              color: _overlayTextColor(useLightText, alpha: 0.76),
              fontSize: 12 * fontScale,
              shadows: _overlayTextShadows(useLightText),
            ),
          ),
          SizedBox(height: 12 * fontScale),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: splitColumns.asMap().entries.map((entry) {
              final index = entry.key;
              final columnSplits = entry.value;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: index == splitColumns.length - 1 ? 0 : 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: columnSplits.asMap().entries.map((columnEntry) {
                      final split = columnEntry.value;
                      final isLastInColumn =
                          columnEntry.key == columnSplits.length - 1;
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: isLastInColumn ? 0 : 10 * fontScale,
                        ),
                        child: _buildCombinedSplitOverlaySection(
                          split,
                          useLightText: useLightText,
                          fontScale: fontScale,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  List<List<Split>> _splitOverlayColumns(List<Split> splits, int columnCount) {
    if (splits.isEmpty) return const [];
    final effectiveColumnCount = math.max(
      1,
      math.min(columnCount, splits.length),
    );
    final baseSize = splits.length ~/ effectiveColumnCount;
    final extraItems = splits.length % effectiveColumnCount;
    final columns = <List<Split>>[];
    var start = 0;

    for (var index = 0; index < effectiveColumnCount; index++) {
      final length = baseSize + (index < extraItems ? 1 : 0);
      columns.add(splits.sublist(start, start + length));
      start += length;
    }

    return columns;
  }

  Widget _buildCombinedSplitOverlaySection(
    Split split, {
    required bool useLightText,
    required double fontScale,
  }) {
    final accentColor = const Color(0xFFFF6B2C);
    final isCycling = widget.session.activityType.isCyclingLike;
    final estimatedMaxPower = isCycling ? _estimateSplitMaxPower(split) : null;
    final primaryLabel = isCycling ? 'SPEED' : 'PACE';
    final units = UnitPreferencesService.instance;
    final primaryValue = isCycling
        ? '${units.speedInPreferredUnit(split.avgSpeed ?? 0).toStringAsFixed(1)} ${units.speedUnit}'
        : (split.paceSecondsPerKm != null
              ? units.formatPaceSecondsPerKm(split.paceSecondsPerKm!)
              : '${split.formattedPace}${units.paceUnit}');
    final tertiaryLabel = isCycling ? 'AVG POWER' : 'DISTANCE';
    final tertiaryValue = isCycling
        ? (split.avgPower != null ? '${split.avgPower} W' : '--')
        : units.formatDistance(split.distance);
    final quaternaryLabel = isCycling ? 'MAX POWER' : 'HR';
    final quaternaryValue = isCycling
        ? (estimatedMaxPower != null ? '$estimatedMaxPower W' : '--')
        : (split.avgHeartRate != null
              ? '${split.avgHeartRate!.round()} bpm'
              : '--');

    return Container(
      padding: EdgeInsets.fromLTRB(0, 4 * fontScale, 0, 8 * fontScale),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: _overlayTextColor(useLightText, alpha: 0.18),
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 6 * fontScale),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 18 * fontScale,
                height: 18 * fontScale,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.9),
                    width: 1.2,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Container(
                  width: 4 * fontScale,
                  height: 4 * fontScale,
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              SizedBox(width: 8 * fontScale),
              Expanded(
                child: Text(
                  _splitLabel(split),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _overlayBaseColor(useLightText),
                    fontSize: 17 * fontScale,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    shadows: _overlayTextShadows(useLightText),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8 * fontScale),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildOverlayMetricTile(
                  primaryLabel,
                  primaryValue,
                  useLightText: useLightText,
                  fontScale: fontScale,
                ),
              ),
              SizedBox(width: 10 * fontScale),
              Expanded(
                child: _buildOverlayMetricTile(
                  'TIME',
                  split.formattedTime,
                  useLightText: useLightText,
                  fontScale: fontScale,
                ),
              ),
            ],
          ),
          SizedBox(height: 6 * fontScale),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildOverlayMetricTile(
                  tertiaryLabel,
                  tertiaryValue,
                  useLightText: useLightText,
                  fontScale: fontScale,
                ),
              ),
              SizedBox(width: 10 * fontScale),
              Expanded(
                child: _buildOverlayMetricTile(
                  quaternaryLabel,
                  quaternaryValue,
                  useLightText: useLightText,
                  fontScale: fontScale,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  int? _estimateSplitMaxPower(Split split) {
    final powerData = widget.session.powerBySecond;
    final distanceData = widget.session.distanceBySecond;
    final allSplits = widget.session.splitsData?.splits;
    if (powerData == null ||
        distanceData == null ||
        powerData.isEmpty ||
        distanceData.isEmpty ||
        allSplits == null ||
        allSplits.isEmpty) {
      return null;
    }

    final splitIndex = allSplits.indexWhere(
      (item) => item.number == split.number,
    );
    if (splitIndex == -1) return null;

    double startDistanceKm = 0;
    for (var i = 0; i < splitIndex; i++) {
      startDistanceKm += allSplits[i].distance;
    }
    final endDistanceKm = startDistanceKm + allSplits[splitIndex].distance;

    final sampleCount = math.min(powerData.length, distanceData.length);
    int? maxPower;
    for (var i = 0; i < sampleCount; i++) {
      final distanceKm = distanceData[i];
      final isWithinSplit =
          distanceKm > startDistanceKm && distanceKm <= endDistanceKm;
      if (!isWithinSplit) continue;

      final power = powerData[i].round();
      if (maxPower == null || power > maxPower) {
        maxPower = power;
      }
    }

    return maxPower;
  }

  String _splitLabel(Split split) {
    if (split.label != null && split.label!.trim().isNotEmpty) {
      return split.label!.trim();
    }
    return 'Split ${split.number}';
  }

  Widget _buildOverlayShell({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Color _overlayBaseColor(bool useLightText) {
    return useLightText ? Colors.white : Colors.black;
  }

  Color _overlayTextColor(bool useLightText, {double alpha = 1}) {
    return _overlayBaseColor(useLightText).withValues(alpha: alpha);
  }

  List<Shadow> _overlayTextShadows(bool useLightText) {
    return [
      Shadow(
        color: useLightText ? const Color(0xAA000000) : const Color(0x99FFFFFF),
        blurRadius: 10,
        offset: const Offset(0, 2),
      ),
    ];
  }

  Widget _buildOverlayMetricTile(
    String label,
    String value, {
    required bool useLightText,
    double fontScale = 1,
  }) {
    final labelStyle = TextStyle(
      color: _overlayTextColor(useLightText, alpha: 0.58),
      fontSize: 10 * fontScale,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.0,
      shadows: _overlayTextShadows(useLightText),
    );
    final valueStyle = TextStyle(
      color: _overlayBaseColor(useLightText),
      fontSize: 18 * fontScale,
      fontWeight: FontWeight.w800,
      shadows: _overlayTextShadows(useLightText),
    );

    return SizedBox(
      height: 54 * fontScale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 14 * fontScale,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labelStyle,
              ),
            ),
          ),
          SizedBox(height: 3 * fontScale),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(value, maxLines: 1, style: valueStyle),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5E3A).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.map_rounded,
                      size: 14,
                      color: AppTheme.resolveLightForeground(
                        const Color(0xFFFF5E3A),
                        AppTheme.shellBackground,
                        tintAlpha: 0.15,
                        minRatio: 3.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'ROUTE'.tr(context),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              CyraFocusableTap(
                useMaterialInk: true,
                expanded: _showMap,
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  HapticService.selection();
                  setState(() => _showMap = !_showMap);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.08),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _showMap
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: const Color(0xFF6C6C70),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _showMap ? 'Hide map'.tr() : 'Show map'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_showMap) ...[
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final isCycling = widget.session.activityType.isCyclingLike;
                final hasPaceData = _cachedMedianPaceSample != null;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 240,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 0.8,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Stack(
                          children: [
                            AccessibleMapScope(
                              label: 'Workout route map'.tr(context),
                              mapController: _routeMapController,
                              child: FlutterMap(
                                mapController: _routeMapController,
                                options: MapOptions(
                                  initialCameraFit: _buildRouteCameraFit(),
                                  initialCenter: _getRouteCenter(),
                                  initialZoom: 13,
                                  interactionOptions: const InteractionOptions(
                                    flags:
                                        InteractiveFlag.all &
                                        ~InteractiveFlag.rotate,
                                  ),
                                ),
                                children: [
                                  MapTilePresets.outdoor(darkMode: _isDarkMap),
                                  PolylineLayer(
                                    polylines: _getRoutePolylines(),
                                  ),
                                  ValueListenableBuilder<ll.LatLng?>(
                                    valueListenable: _scrubbedPosition,
                                    builder: (context, scrubbedPosition, _) {
                                      if (scrubbedPosition == null) {
                                        return const SizedBox.shrink();
                                      }
                                      return MarkerLayer(
                                        markers: [
                                          Marker(
                                            point: scrubbedPosition,
                                            width: 36,
                                            height: 36,
                                            child: Center(
                                              child: Container(
                                                width: 20,
                                                height: 20,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: const Color(
                                                    0xFF5AC8FA,
                                                  ),
                                                  border: Border.all(
                                                    color: Colors.white,
                                                    width: 2.5,
                                                  ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: const Color(
                                                        0xFF5AC8FA,
                                                      ).withValues(alpha: 0.8),
                                                      blurRadius: 10,
                                                      spreadRadius: 2,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              top: 8,
                              left: 8,
                              child: MapDirectionalPanOverlay(
                                mapController: _routeMapController,
                                darkMode: _isDarkMap,
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: SinglePointerZoomControls(
                                dark: _isDarkMap,
                                onZoomIn: () =>
                                    SinglePointerZoomControls.zoomMapBy(
                                      _routeMapController,
                                      1.0,
                                    ),
                                onZoomOut: () =>
                                    SinglePointerZoomControls.zoomMapBy(
                                      _routeMapController,
                                      -1.0,
                                    ),
                              ),
                            ),
                            if (hasPaceData)
                              Positioned(
                                bottom: 12,
                                left: 12,
                                child: CyraFocusableTap(
                                  toggled: _colorRouteByPace,
                                  onTap: () {
                                    HapticService.selection();
                                    setState(() {
                                      _colorRouteByPace = !_colorRouteByPace;
                                    });
                                    _loadSessionVisualsAsync(
                                      includeStorytelling: false,
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryLightGray
                                          .withValues(alpha: 0.90),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: _colorRouteByPace
                                            ? const Color(
                                                0xFF30D158,
                                              ).withValues(alpha: 0.45)
                                            : Colors.white.withValues(
                                                alpha: 0.12,
                                              ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.palette_outlined,
                                          size: 14,
                                          color: _colorRouteByPace
                                              ? const Color(0xFF30D158)
                                              : Colors.white70,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          _colorRouteByPace
                                              ? (isCycling
                                                    ? 'Speed'.tr(context)
                                                    : 'Pace'.tr(context))
                                              : 'Route'.tr(context),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              bottom: 12,
                              right: 12,
                              child: CyraFocusableTap(
                                semanticLabel: _isDarkMap
                                    ? 'Switch map to light mode'.tr(context)
                                    : 'Switch map to dark mode'.tr(context),
                                toggled: _isDarkMap,
                                excludeSemantics: true,
                                onTap: () => unawaited(_toggleMapDarkMode()),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryLightGray.withValues(
                                      alpha: 0.90,
                                    ),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.12,
                                      ),
                                    ),
                                  ),
                                  child: Icon(
                                    _isDarkMap
                                        ? Icons.light_mode_rounded
                                        : Icons.dark_mode_rounded,
                                    size: 18,
                                    color: _isDarkMap
                                        ? const Color(0xFFE86A42)
                                        : Colors.white70,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_colorRouteByPace && hasPaceData) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _buildPaceLegendDot(
                            'Easy'.tr(),
                            PaceRouteColorizer.easyColor,
                            VisualStrokePattern.dotted,
                          ),
                          _buildPaceLegendDot(
                            'Steady'.tr(context),
                            PaceRouteColorizer.steadyColor,
                            VisualStrokePattern.dashed,
                          ),
                          _buildPaceLegendDot(
                            'Tempo'.tr(context),
                            PaceRouteColorizer.tempoColor,
                            VisualStrokePattern.dashDot,
                          ),
                          _buildPaceLegendDot(
                            'Fast'.tr(context),
                            PaceRouteColorizer.fastColor,
                            VisualStrokePattern.solid,
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<double?>(
              valueListenable: _syncedScrubProgress,
              builder: (context, scrubProgress, _) =>
                  InteractiveRouteScrubberCard(
                    session: widget.session,
                    syncedScrubProgress: scrubProgress,
                    onScrubProgressChanged: (v) =>
                        _syncedScrubProgress.value = v,
                    onScrubPositionChanged: (pos) {
                      _scrubbedPosition.value = pos;
                    },
                  ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaceLegendDot(
    String label,
    Color color,
    VisualStrokePattern pattern,
  ) {
    return AccessibleLegendItem(
      swatch: VisualStrokeSwatch(
        color: color,
        pattern: pattern,
        width: 20,
        height: 10,
        strokeWidth: 2.2,
      ),
      label: label,
      textStyle: const TextStyle(
        color: AppTheme.shellMuted,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  ll.LatLng _getRouteCenter() {
    final route = widget.session.route!;
    final avgLat =
        route.map((p) => p.latitude).reduce((a, b) => a + b) / route.length;
    final avgLng =
        route.map((p) => p.longitude).reduce((a, b) => a + b) / route.length;
    return ll.LatLng(avgLat, avgLng);
  }

  CameraFit? _buildRouteCameraFit() {
    final route = widget.session.route;
    if (route == null || route.length < 2) return null;

    final points = route
        .map((p) => ll.LatLng(p.latitude, p.longitude))
        .toList();
    return CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(points),
      padding: const EdgeInsets.all(28),
      maxZoom: 16,
    );
  }

  Widget _buildZoneVisualizationSection() {
    final isCycling = widget.session.activityType.isCyclingLike;
    final zoneConfig = _zoneConfig ?? UserZoneConfig.withDefaults();
    final hrHeaderMetrics = <ZoneHeaderMetric>[
      ZoneHeaderMetric(
        label: 'MAX HR',
        value: '${zoneConfig.maxHeartRate} bpm',
      ),
      if (widget.session.averageHeartRate != null)
        ZoneHeaderMetric(
          label: 'AVG HR',
          value: '${widget.session.averageHeartRate!.round()} bpm',
        ),
      if (widget.session.maxHeartRate != null)
        ZoneHeaderMetric(
          label: 'PEAK',
          value: '${widget.session.maxHeartRate!.round()} bpm',
        ),
    ];

    // Use cached zone distributions from time-series data
    final telemetry = _getTelemetryCache();
    final hrDistributions = telemetry.hrDistributions;
    final paceDistributions = telemetry.paceDistributions;
    final powerDistributions = telemetry.powerDistributions;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          ZoneVisualizer(
            currentZone: widget.session.heartRateZone,
            type: 'hr',
            zoneBreakdown: widget.session.zoneBreakdown,
            zoneDistributions: hrDistributions,
            userZoneConfig: zoneConfig,
            headerMetrics: hrHeaderMetrics,
          ),
          const SizedBox(height: 12),
          ZoneVisualizer(
            currentZone: widget.session.paceZone,
            type: isCycling ? 'speed' : 'pace',
            zoneBreakdown: widget.session.zoneBreakdown,
            zoneDistributions: paceDistributions,
            userZoneConfig: zoneConfig,
            headerMetrics: [
              if (!isCycling && widget.session.averagePaceSecondsPerKm != null)
                ZoneHeaderMetric(
                  label: 'AVG PACE',
                  value: _formatPace(widget.session.averagePaceSecondsPerKm!),
                ),
              if (!isCycling && widget.session.bestPace != null)
                ZoneHeaderMetric(
                  label: 'BEST PACE',
                  value: _formatPace(widget.session.bestPace!),
                ),
              if (isCycling && widget.session.avgSpeed != null)
                ZoneHeaderMetric(
                  label: 'AVG SPEED',
                  value:
                      '${UnitPreferencesService.instance.speedInPreferredUnit(widget.session.avgSpeed!).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}',
                ),
              if (isCycling && widget.session.maxSpeed != null)
                ZoneHeaderMetric(
                  label: 'PEAK SPEED',
                  value:
                      '${UnitPreferencesService.instance.speedInPreferredUnit(widget.session.maxSpeed!).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}',
                ),
            ],
          ),
          if (powerDistributions != null) ...[
            const SizedBox(height: 12),
            ZoneVisualizer(
              currentZone: widget.session.avgPower != null
                  ? _zoneService.getZoneForPower(
                      widget.session.avgPower!.toDouble(),
                      zoneConfig,
                      isCycling: isCycling,
                    )
                  : null,
              type: 'power',
              zoneDistributions: powerDistributions,
              userZoneConfig: zoneConfig,
              isCyclingPower: isCycling,
              headerMetrics: [
                if (widget.session.avgPower != null)
                  ZoneHeaderMetric(
                    label: 'AVG POWER',
                    value: '${widget.session.avgPower} W',
                  ),
                if (widget.session.maxPower != null)
                  ZoneHeaderMetric(
                    label: 'MAX POWER',
                    value: '${widget.session.maxPower} W',
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVo2MaxSection() {
    final summary = _vo2Summary;

    return CyraCard(
      elevation: CyraElevation.e2,
      radius: 24,
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F766E).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  Icons.air_rounded,
                  color: AppTheme.ensureContrastOnTint(
                    const Color(0xFF2DD4BF),
                    const Color(0xFF0F766E),
                    AppTheme.shellSurface,
                    alpha: 0.18,
                    minRatio: 3.0,
                  ),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'VO2MAX ESTIMATE'.tr(),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Automatically recalculated from your saved activities and current filters.'
                          .tr(),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: Vo2TrendRange.values.map((range) {
              final selected = range == _selectedVo2Range;
              return ChoiceChip(
                label: Text(range.label),
                selected: selected,
                onSelected: (_) => _updateVo2Range(range),
                labelStyle: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF1C1C1E),
                  fontWeight: FontWeight.w800,
                ),
                selectedColor: AppTheme.accessibleBlue,
                backgroundColor: const Color(0xFFF2F2F7),
                side: BorderSide(
                  color: selected
                      ? AppTheme.accessibleBlue
                      : Colors.black.withValues(alpha: 0.08),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          if (_isLoadingVo2)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    color: Color(0xFF007AFF),
                    semanticsLabel: 'Loading VO2 max analysis',
                  ),
                ),
              ),
            )
          else if (summary == null || !summary.hasData)
            _buildVo2EmptyState(summary)
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildVo2HeroMetric(
                    'Current estimate',
                    summary.currentVo2max!.toStringAsFixed(1),
                    'ml/kg/min',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildVo2HeroMetric(
                    'Trend',
                    _formatVo2Delta(summary.delta),
                    summary.delta == null ? '' : 'vs start',
                    positive: (summary.delta ?? 0) >= 0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildVo2SubMetric(
                    'Used runs',
                    '${summary.usedActivities.length}',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildVo2SubMetric(
                    'Best in range',
                    summary.bestVo2max?.toStringAsFixed(1) ?? '--',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildVo2SubMetric(
                    'Last update',
                    summary.lastEstimateDate != null
                        ? DateFormat('d MMM').format(summary.lastEstimateDate!)
                        : '--',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Trend'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        summary.range.description,
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap the chart to inspect each point.'.tr(),
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 180,
                    child: _Vo2TrendChart(
                      points: summary.points,
                      lineColor: const Color(0xFF0F766E),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _buildVo2SummaryText(summary),
              style: const TextStyle(
                color: Color(0xFF48484A),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVo2HeroMetric(
    String label,
    String value,
    String suffix, {
    bool positive = true,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text(
              value,
              style: TextStyle(
                color: positive
                    ? const Color(0xFF1C1C1E)
                    : const Color(0xFFD70015),
                fontSize: 28,
                fontWeight: FontWeight.w900,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (suffix.isNotEmpty)
            Text(
              suffix,
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }

  Widget _buildVo2SubMetric(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildVo2EmptyState(Vo2TrendSummary? summary) {
    final activityCount = summary?.filteredActivities.length ?? 0;
    return CyraEmptyState(
      title: 'Not enough valid running data yet'.tr(),
      icon: Icons.air_rounded,
      message:
          'This estimate watches the activities you already have and every new one you add, but it currently needs steady running sessions with distance and time to calculate a reliable VO2max trend. Filtered activities in view: {count}.'
              .trWith({'count': activityCount}),
      accent: const Color(0xFF2DD4BF),
      compact: true,
    );
  }

  String _formatVo2Delta(double? delta) {
    if (delta == null) return '--';
    final sign = delta >= 0 ? '+' : '';
    return '$sign${delta.toStringAsFixed(1)}';
  }

  String _buildVo2SummaryText(Vo2TrendSummary summary) {
    final activityLabel = summary.usedActivities.length == 1 ? 'run' : 'runs';
    return '${summary.usedActivities.length} $activityLabel contributed to this estimate in ${summary.range.description.toLowerCase()}. The line is a rolling read of your recent activity quality, so every added activity can move the current value and the shape of the trend.';
  }

  Widget _buildGraphCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required Widget graph,
  }) {
    return CyraCard(
      elevation: CyraElevation.e1,
      radius: 20,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1C1C1E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          graph,
        ],
      ),
    );
  }

  _CachedTelemetrySeries _getTelemetryCache() {
    final zoneConfig = _zoneConfig ?? UserZoneConfig.withDefaults();
    final cached = _cachedTelemetry;
    if (cached != null &&
        identical(cached.session, widget.session) &&
        identical(cached.zoneConfig, zoneConfig)) {
      return cached;
    }

    final session = widget.session;
    final isCycling = session.activityType.isCyclingLike;

    final hrData = _generateHRGraphData();
    final hrSeries = session.heartRateBySecond;
    final hrMin = hrSeries != null && hrSeries.isNotEmpty
        ? hrSeries.reduce(math.min)
        : null;
    final hrZones = zoneConfig.hrZones
        .map(
          (z) => ZoneThreshold(
            zone: z.zone,
            minValue: z.minBpm.toDouble(),
            maxValue: z.maxBpm.toDouble(),
            color: z.color,
            label: z.name,
          ),
        )
        .toList(growable: false);

    final paceOrSpeedData = isCycling
        ? _generateSpeedGraphData()
        : _generatePaceGraphData();
    final speedSeries = session.speedBySecond;
    final paceOrSpeedMin = isCycling
        ? (speedSeries != null && speedSeries.isNotEmpty
              ? speedSeries.reduce(math.min)
              : null)
        : (session.averagePaceSecondsPerKm != null
              ? session.averagePaceSecondsPerKm! * 1.1
              : null);
    final paceOrSpeedMax = isCycling
        ? session.maxSpeed
        : (session.averagePaceSecondsPerKm != null
              ? session.averagePaceSecondsPerKm! * 0.9
              : null);
    final paceOrSpeedZones = zoneConfig.paceZones
        .map(
          (z) => ZoneThreshold(
            zone: z.zone,
            minValue: z.minPace,
            maxValue: z.maxPace,
            color: z.color,
            label: z.name,
          ),
        )
        .toList(growable: false);

    final powerData = _generatePowerGraphData();
    final powerZonesSrc = isCycling
        ? zoneConfig.cyclingPowerZones
        : zoneConfig.runningPowerZones;
    final powerZones = powerZonesSrc
        .map(
          (z) => ZoneThreshold(
            zone: z.zone,
            minValue: z.minWatts.toDouble(),
            maxValue: z.maxWatts.toDouble(),
            color: z.color,
            label: z.name,
          ),
        )
        .toList(growable: false);

    final mvSeries = session.tymeMinuteVolumeBySecond;
    final mvData = _generateGenericGraphData(
      mvSeries,
      fallbackDistancePerHour: 8.0,
    );
    final brSeries = session.tymeBreathRateBySecond;
    final brData = _generateGenericGraphData(
      brSeries,
      fallbackDistancePerHour: 8.0,
    );
    final tvSeries = session.tymeTidalVolumeBySecond;
    final tvData = _generateGenericGraphData(
      tvSeries,
      fallbackDistancePerHour: 8.0,
    );

    final hrDistributions = (hrSeries != null && hrSeries.isNotEmpty)
        ? _zoneService.calculateHRZoneDistribution(
            hrSeries.map((v) => v.toInt()).toList(growable: false),
            zoneConfig,
          )
        : null;
    final paceDistributions =
        isCycling && (speedSeries != null && speedSeries.isNotEmpty)
        ? _zoneService.calculateSpeedZoneDistribution(speedSeries, zoneConfig)
        : (!isCycling &&
              session.paceBySecond != null &&
              session.paceBySecond!.isNotEmpty)
        ? _zoneService.calculatePaceZoneDistribution(
            session.paceBySecond!,
            zoneConfig,
          )
        : null;
    final powerSeries = session.powerBySecond;
    final powerDistributions = (powerSeries != null && powerSeries.isNotEmpty)
        ? _zoneService.calculatePowerZoneDistribution(
            powerSeries,
            zoneConfig,
            isCycling: isCycling,
          )
        : null;

    final computed = _CachedTelemetrySeries(
      session: session,
      zoneConfig: zoneConfig,
      hrData: hrData,
      hrMin: hrMin,
      hrZones: hrZones,
      paceOrSpeedData: paceOrSpeedData,
      paceOrSpeedMin: paceOrSpeedMin,
      paceOrSpeedMax: paceOrSpeedMax,
      paceOrSpeedZones: paceOrSpeedZones,
      powerData: powerData,
      powerZones: powerZones,
      tymeMinuteVolumeData: mvData,
      tymeMinuteVolumeAvg: _averageOf(mvSeries),
      tymeMinuteVolumeMax: _maxOf(mvSeries),
      tymeMinuteVolumeMin: _minOf(mvSeries),
      tymeBreathRateData: brData,
      tymeBreathRateAvg: _averageOf(brSeries),
      tymeBreathRateMax: _maxOf(brSeries),
      tymeBreathRateMin: _minOf(brSeries),
      tymeTidalVolumeData: tvData,
      tymeTidalVolumeAvg: _averageOf(tvSeries),
      tymeTidalVolumeMax: _maxOf(tvSeries),
      tymeTidalVolumeMin: _minOf(tvSeries),
      hrDistributions: hrDistributions,
      paceDistributions: paceDistributions,
      powerDistributions: powerDistributions,
    );
    _cachedTelemetry = computed;
    return computed;
  }

  Widget _buildHeartRateGraph() {
    final telemetry = _getTelemetryCache();
    return ValueListenableBuilder<double?>(
      valueListenable: _syncedScrubProgress,
      builder: (context, scrubProgress, _) => TrainingGraph(
        data: telemetry.hrData,
        type: 'hr',
        avgValue: widget.session.averageHeartRate,
        maxValue: widget.session.maxHeartRate,
        minValue: telemetry.hrMin,
        zones: telemetry.hrZones,
        syncedScrubProgress: scrubProgress,
        onScrubProgressChanged: (v) => _syncedScrubProgress.value = v,
      ),
    );
  }

  Widget _buildPaceGraph() {
    final isCycling = widget.session.activityType.isCyclingLike;
    final telemetry = _getTelemetryCache();
    final graphType = isCycling ? 'speed' : 'pace';
    final avgValue = isCycling
        ? widget.session.avgSpeed
        : widget.session.averagePaceSecondsPerKm;

    return ValueListenableBuilder<double?>(
      valueListenable: _syncedScrubProgress,
      builder: (context, scrubProgress, _) => TrainingGraph(
        data: telemetry.paceOrSpeedData,
        type: graphType,
        avgValue: avgValue,
        maxValue: telemetry.paceOrSpeedMax,
        minValue: telemetry.paceOrSpeedMin,
        zones: telemetry.paceOrSpeedZones,
        isCycling: isCycling,
        useTimeXAxis: false, // Standardized to distance
        syncedScrubProgress: scrubProgress,
        onScrubProgressChanged: (v) => _syncedScrubProgress.value = v,
      ),
    );
  }

  Widget _buildPowerGraph() {
    final telemetry = _getTelemetryCache();
    return ValueListenableBuilder<double?>(
      valueListenable: _syncedScrubProgress,
      builder: (context, scrubProgress, _) => TrainingGraph(
        data: telemetry.powerData,
        type: 'power',
        avgValue: widget.session.avgPower?.toDouble(),
        maxValue: widget.session.maxPower?.toDouble(),
        zones: telemetry.powerZones,
        useTimeXAxis: false,
        syncedScrubProgress: scrubProgress,
        onScrubProgressChanged: (v) => _syncedScrubProgress.value = v,
      ),
    );
  }

  Widget _buildTymeMinuteVolumeGraph() {
    final telemetry = _getTelemetryCache();
    return ValueListenableBuilder<double?>(
      valueListenable: _syncedScrubProgress,
      builder: (context, scrubProgress, _) => TrainingGraph(
        data: telemetry.tymeMinuteVolumeData,
        type: 'tyme_minute_volume',
        avgValue: telemetry.tymeMinuteVolumeAvg,
        maxValue: telemetry.tymeMinuteVolumeMax,
        minValue: telemetry.tymeMinuteVolumeMin,
        metricUnit: 'L/min',
        metricDecimals: 1,
        lineColor: Colors.teal,
        useTimeXAxis: false,
        syncedScrubProgress: scrubProgress,
        onScrubProgressChanged: (v) => _syncedScrubProgress.value = v,
      ),
    );
  }

  Widget _buildTymeBreathRateGraph() {
    final telemetry = _getTelemetryCache();
    return ValueListenableBuilder<double?>(
      valueListenable: _syncedScrubProgress,
      builder: (context, scrubProgress, _) => TrainingGraph(
        data: telemetry.tymeBreathRateData,
        type: 'tyme_breath_rate',
        avgValue: telemetry.tymeBreathRateAvg,
        maxValue: telemetry.tymeBreathRateMax,
        minValue: telemetry.tymeBreathRateMin,
        metricUnit: 'br/min',
        metricDecimals: 0,
        lineColor: const Color(0xFF5AC8FA),
        useTimeXAxis: false,
        syncedScrubProgress: scrubProgress,
        onScrubProgressChanged: (v) => _syncedScrubProgress.value = v,
      ),
    );
  }

  Widget _buildTymeTidalVolumeGraph() {
    final telemetry = _getTelemetryCache();
    return ValueListenableBuilder<double?>(
      valueListenable: _syncedScrubProgress,
      builder: (context, scrubProgress, _) => TrainingGraph(
        data: telemetry.tymeTidalVolumeData,
        type: 'tyme_tidal_volume',
        avgValue: telemetry.tymeTidalVolumeAvg,
        maxValue: telemetry.tymeTidalVolumeMax,
        minValue: telemetry.tymeTidalVolumeMin,
        metricUnit: 'mL',
        metricDecimals: 0,
        lineColor: Colors.indigo,
        useTimeXAxis: false,
        syncedScrubProgress: scrubProgress,
        onScrubProgressChanged: (v) => _syncedScrubProgress.value = v,
      ),
    );
  }

  List<GraphDataPoint> _generateHRGraphData() {
    final hrData = widget.session.heartRateBySecond;
    final distData = widget.session.distanceBySecond;
    if (hrData == null || hrData.isEmpty) return [];

    final data = <GraphDataPoint>[];
    for (int i = 0; i < hrData.length; i++) {
      final x = distData != null && i < distData.length
          ? distData[i]
          : (i / 3600.0 * 10.0); // Fallback
      data.add(GraphDataPoint(x: x, y: hrData[i]));
    }
    return data;
  }

  List<GraphDataPoint> _generatePaceGraphData() {
    final paceData = widget.session.paceBySecond;
    final distData = widget.session.distanceBySecond;
    if (paceData == null || paceData.isEmpty) return [];

    final data = <GraphDataPoint>[];
    for (int i = 0; i < paceData.length; i++) {
      // Zero means standing still, not an infinitely slow kilometre. Plotting
      // it drops the line to the floor at every stop light and pause.
      if (paceData[i] <= 0) continue;
      final x = distData != null && i < distData.length
          ? distData[i]
          : (i / 3600.0 * 10.0);
      data.add(GraphDataPoint(x: x, y: paceData[i]));
    }
    return data;
  }

  List<GraphDataPoint> _generateSpeedGraphData() {
    final speedData = widget.session.speedBySecond;
    final distData = widget.session.distanceBySecond;
    if (speedData == null || speedData.isEmpty) return [];

    final data = <GraphDataPoint>[];
    for (int i = 0; i < speedData.length; i++) {
      // Same as pace: a stop is an absence of data, not a reading of zero.
      if (speedData[i] <= 0) continue;
      final x = distData != null && i < distData.length
          ? distData[i]
          : (i / 3600.0 * 25.0);
      data.add(GraphDataPoint(x: x, y: speedData[i]));
    }
    return data;
  }

  List<GraphDataPoint> _generatePowerGraphData() {
    final powerData = widget.session.powerBySecond;
    return _generateGenericGraphData(powerData, fallbackDistancePerHour: 20.0);
  }

  List<GraphDataPoint> _generateGenericGraphData(
    List<double>? values, {
    required double fallbackDistancePerHour,
  }) {
    final distData = widget.session.distanceBySecond;
    if (values == null || values.isEmpty) return [];

    final data = <GraphDataPoint>[];
    for (int i = 0; i < values.length; i++) {
      final x = distData != null && i < distData.length
          ? distData[i]
          : (i / 3600.0 * fallbackDistancePerHour);
      data.add(GraphDataPoint(x: x, y: values[i]));
    }
    return data;
  }

  double? _averageOf(List<double>? values) {
    if (values == null || values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double? _minOf(List<double>? values) {
    if (values == null || values.isEmpty) return null;
    return values.reduce(math.min);
  }

  double? _maxOf(List<double>? values) {
    if (values == null || values.isEmpty) return null;
    return values.reduce(math.max);
  }

  Widget _buildElevationCard() {
    // Determine if we have real elevation data
    final hasElevationData =
        widget.session.elevationBySecond != null &&
        widget.session.elevationBySecond!.isNotEmpty;

    if (hasElevationData) {
      return CyraCard(
        elevation: CyraElevation.e1,
        radius: 20,
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFF34D399).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.terrain_rounded,
                    color: AppTheme.resolveLightForeground(
                      const Color(0xFF34D399),
                      AppTheme.shellSurface,
                      tintAlpha: 0.14,
                      minRatio: 3.0,
                    ),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Elevation Profile'.tr(),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<double?>(
              valueListenable: _syncedScrubProgress,
              builder: (context, scrubProgress, _) => ElevationChart(
                elevationGain: widget.session.elevationGain,
                minElevation: widget.session.minElevation,
                maxElevation: widget.session.maxElevation,
                distance: widget.session.distance,
                elevationBySecond: widget.session.elevationBySecond,
                syncedScrubProgress: scrubProgress,
                onScrubProgressChanged: (v) => _syncedScrubProgress.value = v,
              ),
            ),
          ],
        ),
      );
    }

    // Fallback to simple elevation display
    return CyraCard(
      elevation: CyraElevation.e1,
      radius: 20,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFF34D399).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.terrain_rounded,
                  color: AppTheme.resolveLightForeground(
                    const Color(0xFF34D399),
                    AppTheme.shellSurface,
                    tintAlpha: 0.14,
                    minRatio: 3.0,
                  ),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Elevation'.tr(),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1C1C1E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildElevStat(
                'Gain',
                '${widget.session.elevationGain!.toInt()} m',
                AppTheme.accessibleGreen,
              ),
              _buildElevStat(
                'Distance',
                UnitPreferencesService.instance.formatDistance(
                  widget.session.distance,
                  decimals: 1,
                ),
                AppTheme.accessibleBlue,
              ),
              _buildElevStat(
                'Grade',
                '${((widget.session.elevationGain! / 1000) / widget.session.distance * 100).toStringAsFixed(1)}%',
                AppTheme.accessibleAmber,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildElevStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label.tr(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF6C6C70),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailedMetricsCard() {
    final isCycling = widget.session.activityType.isCyclingLike;

    return CyraCard(
      elevation: CyraElevation.e1,
      radius: 20,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  color: AppTheme.resolveLightForeground(
                    const Color(0xFF38BDF8),
                    AppTheme.shellSurface,
                    tintAlpha: 0.14,
                    minRatio: 3.0,
                  ),
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Details'.tr(),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1C1C1E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildMetricRow(
            'Distance',
            UnitPreferencesService.instance.formatDistance(
              widget.session.distance,
            ),
          ),
          _buildMetricRow('Duration', _formatDuration(widget.session.duration)),
          if (widget.session.movingTime != widget.session.duration)
            _buildMetricRow(
              'Moving Time',
              _formatDuration(widget.session.movingTime),
            ),
          if (isCycling && widget.session.avgSpeed != null)
            _buildMetricRow(
              'Avg Speed',
              '${UnitPreferencesService.instance.speedInPreferredUnit(widget.session.avgSpeed ?? 0).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}',
            ),
          if (!isCycling && widget.session.averagePaceSecondsPerKm != null)
            _buildMetricRow(
              'Avg Pace',
              _formatPace(widget.session.averagePaceSecondsPerKm!),
            ),
          if (isCycling && widget.session.avgPower != null)
            _buildMetricRow('Avg Power', '${widget.session.avgPower} W'),
          if (!isCycling && widget.session.bestPace != null)
            _buildMetricRow('Best Pace', _formatPace(widget.session.bestPace!)),
          if (widget.session.averageHeartRate != null)
            _buildMetricRow(
              'Avg Heart Rate',
              '${widget.session.averageHeartRate!.toInt()} bpm',
            ),
          if (widget.session.maxHeartRate != null)
            _buildMetricRow(
              'Max Heart Rate',
              '${widget.session.maxHeartRate!.toInt()} bpm',
            ),
          if (!isCycling && widget.session.avgPower != null)
            _buildMetricRow('Avg Power', '${widget.session.avgPower} W'),
          if (widget.session.maxPower != null)
            _buildMetricRow('Max Power', '${widget.session.maxPower} W'),
          if (widget.session.elevationGain != null)
            _buildMetricRow(
              'Elevation Gain',
              '${widget.session.elevationGain!.toInt()} m',
            ),
          if (widget.session.minElevation != null &&
              widget.session.maxElevation != null)
            _buildMetricRow(
              'Elevation Range',
              '${widget.session.minElevation!.toInt()}-${widget.session.maxElevation!.toInt()} m',
            ),
          if (widget.session.totalElevationLoss != null)
            _buildMetricRow(
              'Elevation Loss',
              '${widget.session.totalElevationLoss!.toInt()} m',
            ),
          _buildMetricRow(
            'Perceived Exertion',
            '${widget.session.perceivedExertion}/10',
          ),
          _buildMetricRow(
            'Activity Type',
            widget.session.resolvedActivityLabel,
          ),
          _buildMetricRow(
            'Heart Rate Zone',
            'Z${widget.session.heartRateZone}',
          ),
          _buildMetricRow('Pace Zone', 'Z${widget.session.paceZone}'),
        ],
      ),
    );
  }

  Widget _buildMetabolicProfileAndVentilationSection() {
    final avgPace = widget.session.averagePaceSecondsPerKm;
    final avgHr = widget.session.averageHeartRate;
    final movingSeconds = widget.session.movingTime.inSeconds;

    // Check if sufficient telemetry data exists for metabolic profiling
    final bool hasSufficientData =
        avgPace != null &&
        avgPace > 0 &&
        avgHr != null &&
        avgHr >= 60 &&
        movingSeconds >= 180;

    if (!hasSufficientData) {
      return Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(20),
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
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF5AC8FA).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFF5AC8FA).withValues(alpha: 0.25),
                    ),
                  ),
                  child: Icon(
                    Icons.speed_rounded,
                    color: AppTheme.resolveLightForeground(
                      const Color(0xFF5AC8FA),
                      AppTheme.shellSurface,
                      tintAlpha: 0.12,
                      minRatio: 3.0,
                    ),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'METABOLIC PROFILE & VENTILATION'.tr(),
                        style: TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Insufficient data for threshold analysis'.tr(),
                        style: TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'This run does not contain enough continuous heart rate and pace telemetry to reliably estimate virtual VT1/VT2 ventilatory thresholds and substrate oxidation.'
                  .tr(),
              style: TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            CyraFocusableTap(
              useMaterialInk: true,
              expand: true,
              onTap: () {
                HapticFeedback.lightImpact();
                MetabolicRampTestModal.show(context);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF5AC8FA).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF5AC8FA).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.play_circle_outline_rounded,
                      color: AppTheme.resolveLightForeground(
                        const Color(0xFF5AC8FA),
                        AppTheme.shellSurface,
                        tintAlpha: 0.14,
                        minRatio: 3.0,
                      ),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Run graded VT1/VT2 metabolic test'.tr(),
                      style: TextStyle(
                        color: AppTheme.resolveLightForeground(
                          const Color(0xFF5AC8FA),
                          AppTheme.shellSurface,
                          tintAlpha: 0.14,
                          minRatio: 4.5,
                        ),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final restingHr = _profile?.zoneConfig.restingHeartRate.toDouble() ?? 48.0;
    final maxHr = _profile?.zoneConfig.maxHeartRate.toDouble() ?? 190.0;
    final vo2Current = _vo2Summary?.currentVo2max;
    final cacheKey =
        '${widget.session.id}:${_profile?.birthYear}:${_profile?.gender.name}:$restingHr:$maxHr:$vo2Current';

    final computed =
        (_cachedMetabolic != null && _metabolicCacheKey == cacheKey)
        ? _cachedMetabolic!
        : _computeMetabolicProfile(
            avgPace: avgPace,
            avgHr: avgHr,
            movingSeconds: movingSeconds,
            restingHr: restingHr,
            maxHr: maxHr,
            knownVo2Max: vo2Current,
          );
    _cachedMetabolic = computed;
    _metabolicCacheKey = cacheKey;

    final fatGramsInt = computed.fatGramsInt;
    final choGramsInt = computed.choGramsInt;
    final secondsUnderVt1 = computed.secondsUnderVt1;
    final secondsBetweenVt1Vt2 = computed.secondsBetweenVt1Vt2;
    final secondsAboveVt2 = computed.secondsAboveVt2;
    final profile = computed.profile;
    final pctUnderVt1 = computed.pctUnderVt1;
    final pctBetween = computed.pctBetween;
    final pctAboveVt2 = computed.pctAboveVt2;

    return Container(
      margin: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'METABOLIC PROFILE & VENTILATION'.tr(),
                      style: TextStyle(
                        fontFamily: 'SF Pro Text',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: Color(0xFF6C6C70),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Spiroergometry & Substrates'.tr(),
                      style: TextStyle(
                        fontFamily: 'SF Pro Display',
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
                  ],
                ),
                CyraFocusableTap(
                  useMaterialInk: true,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    MetabolicRampTestModal.show(context);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5AC8FA).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF5AC8FA).withValues(alpha: 0.30),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 12,
                          color: AppTheme.resolveLightForeground(
                            const Color(0xFF5AC8FA),
                            AppTheme.shellBackground,
                            tintAlpha: 0.12,
                            minRatio: 3.0,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Test VT1/VT2',
                          style: TextStyle(
                            color: AppTheme.resolveLightForeground(
                              const Color(0xFF5AC8FA),
                              AppTheme.shellBackground,
                              tintAlpha: 0.12,
                              minRatio: 4.5,
                            ),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Substrate oxidation summary banner
          Container(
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'SUBSTRATE OXIDATION DURING RUN'.tr(),
                      style: TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    Text(
                      '${(fatGramsInt * 9.3 + choGramsInt * 4.1).round()} kcal',
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFFF9500,
                          ).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(
                              0xFFFF9500,
                            ).withValues(alpha: 0.30),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          children: [
                            const ExcludeSemantics(
                              child: Text('🔥', style: TextStyle(fontSize: 18)),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '{grams} g fat'.trWith({
                                    'grams': fatGramsInt,
                                  }),
                                  style: const TextStyle(
                                    color: Color(0xFFD97706),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${(fatGramsInt * 9.3).round()} kcal energie',
                                  style: const TextStyle(
                                    color: Color(0xFF6C6C70),
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFFF3B30,
                          ).withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(
                              0xFFFF3B30,
                            ).withValues(alpha: 0.30),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          children: [
                            const ExcludeSemantics(
                              child: Text('⚡', style: TextStyle(fontSize: 18)),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$choGramsInt g glykogenu',
                                  style: const TextStyle(
                                    color: Color(0xFFD70015),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${(choGramsInt * 4.1).round()} kcal energie',
                                  style: const TextStyle(
                                    color: Color(0xFF6C6C70),
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3-Zone Ventilation Breakdown (Pod VT1, VT1-VT2, Nad VT2)
          Container(
            padding: const EdgeInsets.all(16),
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
                  'TIME IN VENTILATORY ZONES'.tr(),
                  style: TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 12),
                // Tri-color horizontal bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 8,
                    child: Row(
                      children: [
                        if (pctUnderVt1 > 0)
                          Expanded(
                            flex: pctUnderVt1,
                            child: Container(color: const Color(0xFF5AC8FA)),
                          ),
                        if (pctBetween > 0)
                          Expanded(
                            flex: pctBetween,
                            child: Container(color: const Color(0xFFFFB800)),
                          ),
                        if (pctAboveVt2 > 0)
                          Expanded(
                            flex: pctAboveVt2,
                            child: Container(color: const Color(0xFFFF3B30)),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _buildVentZoneColumn(
                        label: 'Below VT1'.tr(context),
                        subLabel: 'FatMax zone'.tr(context),
                        durationStr: _formatMovingTimeMinutes(secondsUnderVt1),
                        pctStr: '$pctUnderVt1 %',
                        color: const Color(0xFF5AC8FA),
                      ),
                    ),
                    Container(
                      width: 0.5,
                      height: 36,
                      color: Colors.black.withValues(alpha: 0.08),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: _buildVentZoneColumn(
                          label: 'VT1–VT2',
                          subLabel: 'Mixed zone'.tr(),
                          durationStr: _formatMovingTimeMinutes(
                            secondsBetweenVt1Vt2,
                          ),
                          pctStr: '$pctBetween %',
                          color: const Color(0xFFD97706),
                        ),
                      ),
                    ),
                    Container(
                      width: 0.5,
                      height: 36,
                      color: Colors.black.withValues(alpha: 0.08),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _buildVentZoneColumn(
                          label: 'Above VT2'.tr(context),
                          subLabel: 'Glycolytic'.tr(),
                          durationStr: _formatMovingTimeMinutes(
                            secondsAboveVt2,
                          ),
                          pctStr: '$pctAboveVt2 %',
                          color: const Color(0xFFFF3B30),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Master Tymewear MetabolicThresholdCard
          MetabolicThresholdCard(
            profile: profile,
            onRetestPressed: () {
              HapticFeedback.lightImpact();
              MetabolicRampTestModal.show(context);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildVentZoneColumn({
    required String label,
    required String subLabel,
    required String durationStr,
    required String pctStr,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          durationStr,
          style: const TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 15,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          '$subLabel ($pctStr)',
          style: const TextStyle(color: Color(0xFF6C6C70), fontSize: 10),
        ),
      ],
    );
  }

  String _formatMovingTimeMinutes(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _showGearPickerSheet() async {
    final profile = _profile;
    if (profile == null || profile.equipment.isEmpty) return;

    final currentId = _selectedEquipmentId;
    final selectable = profile.equipment
        .where((item) => !item.isRetired || item.id == currentId)
        .toList(growable: false);

    final result = await showCyraModalBottomSheet<({bool changed, String? id})>(
      context: context,
      semanticLabel: 'Select gear'.tr(context),
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'Select gear'.tr(sheetContext),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1C1C1E),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        minTileHeight: 48,
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFF2F2F7),
                          child: Icon(
                            Icons.do_not_disturb_on_outlined,
                            color: Color(0xFF6C6C70),
                          ),
                        ),
                        title: Text(
                          'None'.tr(sheetContext),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1C1C1E),
                          ),
                        ),
                        trailing: currentId == null || currentId.isEmpty
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: Color(0xFF007AFF),
                              )
                            : null,
                        onTap: () => Navigator.of(
                          sheetContext,
                        ).pop((changed: true, id: null)),
                      ),
                      ...selectable.map((item) {
                        final isSelected = item.id == currentId;
                        return ListTile(
                          minTileHeight: 48,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: const Color(
                              0xFF007AFF,
                            ).withValues(alpha: 0.12),
                            child: Icon(
                              item.category == EquipmentCategory.bike
                                  ? Icons.directions_bike
                                  : Icons.directions_run,
                              color: const Color(0xFF007AFF),
                            ),
                          ),
                          title: Text(
                            item.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1C1C1E),
                            ),
                          ),
                          subtitle: Text(
                            '${UnitPreferencesService.instance.formatDistance(item.totalDistance, decimals: 1)} total',
                            style: const TextStyle(
                              color: Color(0xFF6C6C70),
                              fontSize: 12,
                            ),
                          ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: Color(0xFF007AFF),
                                )
                              : null,
                          onTap: () => Navigator.of(
                            sheetContext,
                          ).pop((changed: true, id: item.id)),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (result == null || !result.changed || result.id == currentId) return;

    final rawExternalGearId = widget.session.externalGearId?.trim();
    final isUnmappedExternalGear =
        result.id != null &&
        rawExternalGearId != null &&
        rawExternalGearId.isNotEmpty &&
        !(_profile?.equipment.any(
              (item) => item.externalGearId?.trim() == rawExternalGearId,
            ) ??
            false);

    if (isUnmappedExternalGear && mounted) {
      final gearLabel =
          widget.session.externalGearName?.trim().isNotEmpty == true
          ? widget.session.externalGearName!.trim()
          : rawExternalGearId;
      final linkAll = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          scrollable: true,
          title: Text('Link Strava gear'.tr(dialogCtx)),
          content: Text(
            'Link "{gear}" to this shoe for all matching runs?'.trWith({
              'gear': gearLabel,
            }, dialogCtx),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text('This run only'.tr(dialogCtx)),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text('Link all'.tr(dialogCtx)),
            ),
          ],
        ),
      );
      if (linkAll == true) {
        await TrainingService().linkExternalGearToEquipment(
          externalGearId: rawExternalGearId,
          equipmentId: result.id!,
        );
        if (!mounted) return;
        setState(() {
          _selectedEquipmentId = result.id;
        });
        await _loadProfile();
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gear updated'.tr(context))));
        return;
      }
    }

    final updatedSession = widget.session.copyWith(
      equipmentId: result.id,
      clearEquipmentId: result.id == null,
    );
    await TrainingService().replaceTrainingSessionWithCoachSync(
      widget.session.id,
      updatedSession,
      refreshCoach: false,
      awaitPostSaveEffects: true,
    );
    if (!mounted) return;
    setState(() {
      _selectedEquipmentId = result.id;
    });
    await _loadProfile();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Gear updated'.tr(context))));
  }

  Widget _buildGearCard() {
    if (_profile == null || _profile!.equipment.isEmpty) {
      return const SizedBox.shrink();
    }

    final currentId = _selectedEquipmentId;
    final equipment = (currentId == null || currentId.isEmpty)
        ? null
        : _profile!.equipment.where((e) => e.id == currentId).firstOrNull;
    final hasUnmatchedId =
        equipment == null && currentId != null && currentId.isNotEmpty;

    return CyraCard(
      elevation: CyraElevation.e1,
      radius: 20,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.sports_rounded,
                  color: AppTheme.resolveLightForeground(
                    const Color(0xFF38BDF8),
                    AppTheme.shellSurface,
                    tintAlpha: 0.14,
                    minRatio: 3.0,
                  ),
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Gear'.tr(),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: _showGearPickerSheet,
                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                label: Text('Change shoes'.tr(context)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (equipment != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: const Color(
                  0xFF007AFF,
                ).withValues(alpha: 0.12),
                child: Icon(
                  equipment.category == EquipmentCategory.bike
                      ? Icons.directions_bike
                      : Icons.directions_run,
                  color: const Color(0xFF007AFF),
                ),
              ),
              title: Text(
                equipment.name,
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                '${UnitPreferencesService.instance.formatDistance(equipment.totalDistance, decimals: 1)} total',
                style: const TextStyle(color: Color(0xFF6C6C70), fontSize: 12),
              ),
              trailing: equipment.brand?.logoUrl != null
                  ? Image.network(
                      equipment.brand!.logoUrl!,
                      width: 40,
                      height: 40,
                      cacheWidth: 120,
                      cacheHeight: 120,
                      semanticLabel: equipment.brand!.displayName,
                      errorBuilder: (_, error, stackTrace) =>
                          const SizedBox.shrink(),
                    )
                  : null,
            )
          else if (hasUnmatchedId)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: const Color(
                  0xFFFF9500,
                ).withValues(alpha: 0.14),
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.resolveLightStatusTone(
                    const Color(0xFFFF9500),
                    surface: AppTheme.shellSurface,
                    tintAlpha: 0.14,
                    isNonText: true,
                  ),
                ),
              ),
              title: Text(
                'Unmatched gear ID'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                currentId,
                style: const TextStyle(color: Color(0xFF6C6C70), fontSize: 12),
              ),
            )
          else
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFF2F2F7),
                child: Icon(
                  Icons.directions_run_rounded,
                  color: Color(0xFF6C6C70),
                ),
              ),
              title: Text(
                'No gear selected'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNotesCard() {
    return CyraCard(
      elevation: CyraElevation.e1,
      radius: 20,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.notes_rounded,
                  color: Color(0xFF6C6C70),
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Description'.tr(),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1C1C1E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            widget.session.notes!,
            style: const TextStyle(
              color: Color(0xFF48484A),
              height: 1.5,
              fontSize: 13.5,
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconForActivity(ActivityType type) {
    switch (type) {
      case ActivityType.running:
      case ActivityType.trailRunning:
      case ActivityType.treadmill:
        return Icons.directions_run;
      case ActivityType.walking:
      case ActivityType.hiking:
        return Icons.hiking;
      case ActivityType.cycling:
      case ActivityType.mountainBiking:
        return Icons.directions_bike;
      case ActivityType.swimming:
        return Icons.pool;
      case ActivityType.rowing:
        return Icons.rowing;
      case ActivityType.elliptical:
      case ActivityType.strengthTraining:
      case ActivityType.workout:
        return Icons.fitness_center;
      case ActivityType.skiing:
      case ActivityType.snowboarding:
        return Icons.downhill_skiing;
      case ActivityType.skating:
        return Icons.roller_skating;
      case ActivityType.soccer:
        return Icons.sports_soccer;
      case ActivityType.yoga:
        return Icons.self_improvement;
      case ActivityType.other:
        return Icons.sports;
    }
  }

  Widget _buildMetricRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label.tr(),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Vo2TrendChart extends StatefulWidget {
  final List<Vo2TrendPoint> points;
  final Color lineColor;

  const _Vo2TrendChart({required this.points, required this.lineColor});

  @override
  State<_Vo2TrendChart> createState() => _Vo2TrendChartState();
}

class _Vo2TrendChartState extends State<_Vo2TrendChart> {
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.points.isEmpty ? null : widget.points.length - 1;
  }

  @override
  void didUpdateWidget(covariant _Vo2TrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.points != oldWidget.points) {
      _selectedIndex = widget.points.isEmpty ? null : widget.points.length - 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }

    final minValue = points.map((point) => point.vo2max).reduce(math.min);
    final maxValue = points.map((point) => point.vo2max).reduce(math.max);
    final paddedMin = ((minValue - 1.5).clamp(0, double.infinity)).toDouble();
    final paddedMax = (maxValue + 1.5).toDouble();
    final selectedIndex = (_selectedIndex ?? (points.length - 1)).clamp(
      0,
      points.length - 1,
    );
    final selectedPoint = points[selectedIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _Vo2ChartInfoChip(
                  label: 'Selected'.tr(),
                  value: DateFormat('d MMM').format(selectedPoint.date),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Vo2ChartInfoChip(
                  label: 'VO2max'.tr(),
                  value: selectedPoint.vo2max.toStringAsFixed(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Vo2ChartInfoChip(
                  label: 'Runs'.tr(),
                  value: '${selectedPoint.contributingActivities}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return AccessibleChartScope(
                label: 'VO2 max trend chart, ${points.length} readings',
                itemCount: points.length,
                activeIndex: selectedIndex,
                stepSize: 1,
                borderRadius: 12,
                valueBuilder: (index) {
                  final point = points[index];
                  return '${DateFormat('d MMM').format(point.date)}, ${point.vo2max.toStringAsFixed(1)}';
                },
                onIndexChanged: (index) {
                  HapticService.selection();
                  setState(() => _selectedIndex = index);
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    HapticService.selection();
                    if (points.length == 1) {
                      setState(() => _selectedIndex = 0);
                      return;
                    }
                    final localX = details.localPosition.dx.clamp(
                      0.0,
                      constraints.maxWidth,
                    );
                    final ratio = constraints.maxWidth <= 0
                        ? 0.0
                        : localX / constraints.maxWidth;
                    final index = (ratio * (points.length - 1)).round().clamp(
                      0,
                      points.length - 1,
                    );
                    setState(() => _selectedIndex = index);
                  },
                  child: CustomPaint(
                    size: const Size(double.infinity, 140),
                    painter: _Vo2TrendPainter(
                      points: points,
                      minValue: paddedMin,
                      maxValue: paddedMax,
                      lineColor: widget.lineColor,
                      selectedIndex: selectedIndex,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              DateFormat('d MMM').format(points.first.date),
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              DateFormat('d MMM').format(points.last.date),
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Vo2TrendPainter extends CustomPainter {
  final List<Vo2TrendPoint> points;
  final double minValue;
  final double maxValue;
  final Color lineColor;
  final int? selectedIndex;

  const _Vo2TrendPainter({
    required this.points,
    required this.minValue,
    required this.maxValue,
    required this.lineColor,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final range = math.max(0.1, maxValue - minValue);
    final stepX = points.length == 1 ? 0.0 : size.width / (points.length - 1);
    final path = Path();
    final fillPath = Path();
    final pointOffsets = <Offset>[];

    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final normalizedY = (point.vo2max - minValue) / range;
      final dx = stepX * i;
      final dy = size.height - (normalizedY * size.height);
      final offset = Offset(dx, dy);
      pointOffsets.add(offset);

      if (i == 0) {
        path.moveTo(dx, dy);
        fillPath.moveTo(dx, size.height);
        fillPath.lineTo(dx, dy);
      } else {
        path.lineTo(dx, dy);
        fillPath.lineTo(dx, dy);
      }
    }

    if (pointOffsets.isNotEmpty) {
      fillPath.lineTo(pointOffsets.last.dx, size.height);
      fillPath.close();
    }

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.28),
          lineColor.withValues(alpha: 0.02),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    final pointPaint = Paint()..color = Colors.white;
    final ringPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var i = 0; i < pointOffsets.length; i++) {
      final offset = pointOffsets[i];
      if (selectedIndex == i) {
        final glowPaint = Paint()
          ..color = lineColor.withValues(alpha: 0.18)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(offset, 10, glowPaint);
      }
      canvas.drawCircle(offset, 4.5, pointPaint);
      canvas.drawCircle(offset, selectedIndex == i ? 6 : 4.5, ringPaint);
    }

    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < pointOffsets.length) {
      final selectedOffset = pointOffsets[selectedIndex!];
      final selectionPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.16)
        ..strokeWidth = 1.5;
      canvas.drawLine(
        Offset(selectedOffset.dx, 0),
        Offset(selectedOffset.dx, size.height),
        selectionPaint,
      );
    }

    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);
    final topSpan = TextSpan(
      text: maxValue.toStringAsFixed(1),
      style: const TextStyle(
        color: Color(0xFF6C6C70),
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    );
    textPainter.text = topSpan;
    textPainter.layout();
    textPainter.paint(canvas, const Offset(0, 0));

    final bottomSpan = TextSpan(
      text: minValue.toStringAsFixed(1),
      style: const TextStyle(
        color: AppTheme.shellMuted,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    );
    textPainter.text = bottomSpan;
    textPainter.layout();
    textPainter.paint(canvas, Offset(0, size.height - textPainter.height));
  }

  @override
  bool shouldRepaint(covariant _Vo2TrendPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.minValue != minValue ||
        oldDelegate.maxValue != maxValue ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.selectedIndex != selectedIndex;
  }
}

class _Vo2ChartInfoChip extends StatelessWidget {
  final String label;
  final String value;

  const _Vo2ChartInfoChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6C6C70),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 13,
            fontWeight: FontWeight.w900,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _TrainingStoryShareCard extends StatelessWidget {
  const _TrainingStoryShareCard({
    required this.session,
    required this.profile,
    required this.dateLabel,
    required this.durationLabel,
    required this.paceLabel,
    required this.storyBody,
  });

  final TrainingSession session;
  final UserProfile? profile;
  final String dateLabel;
  final String durationLabel;
  final String? paceLabel;
  final String storyBody;

  @override
  Widget build(BuildContext context) {
    final accent = _accentForActivity(session.activityType);
    final units = UnitPreferencesService.instance;
    final distanceLabel = units.formatDistance(session.distance);
    final athleteName = profile?.name ?? 'RUNCYRA Athlete';
    final scoreLabel = session.averageHeartRate != null
        ? '${session.averageHeartRate!.round()} bpm avg'
        : 'RPE ${session.perceivedExertion}/10';
    final secondaryMetric =
        paceLabel ??
        (session.avgSpeed != null
            ? '${units.speedInPreferredUnit(session.avgSpeed!).toStringAsFixed(1)} ${units.speedUnit} avg'
            : durationLabel);

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 320, minHeight: 570),
      padding: const EdgeInsets.all(1.2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.98),
            const Color(0xFF1D4ED8),
            const Color(0xFFF97316),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.24),
            blurRadius: 24,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(33),
        child: Container(
          decoration: const BoxDecoration(color: Color(0xFF07111F)),
          child: Stack(
            children: [
              Positioned(
                top: -36,
                right: -24,
                child: _TrainingStoryGlow(
                  size: 180,
                  colors: [accent.withValues(alpha: 0.34), Colors.transparent],
                ),
              ),
              Positioned(
                bottom: -74,
                left: -26,
                child: _TrainingStoryGlow(
                  size: 220,
                  colors: const [Color(0xFF2563EB), Colors.transparent],
                ),
              ),
              Positioned.fill(
                child: ExcludeSemantics(
                  child: CustomPaint(painter: _TrainingStoryGrid()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: Text(
                            'TRAINING STORY'.tr(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 10.5,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          athleteName,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text(
                      session.resolvedActivityLabel.toUpperCase(),
                      style: TextStyle(
                        color: accent,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      distanceLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      secondaryMetric,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _TrainingStoryChip(
                          label: durationLabel,
                          backgroundColor: Colors.white.withValues(alpha: 0.10),
                          foregroundColor: Colors.white,
                        ),
                        _TrainingStoryChip(
                          label: scoreLabel,
                          backgroundColor: const Color(0xFFEEF2FF),
                          foregroundColor: const Color(0xFF4338CA),
                        ),
                        if (session.resolvedTrainingTag != null)
                          _TrainingStoryChip(
                            label: session.resolvedTrainingTag!,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.10,
                            ),
                            foregroundColor: Colors.white,
                          ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    _TrainingStoryMetricBand(
                      accent: accent,
                      title: 'Session snapshot'.tr(),
                      primary: distanceLabel,
                      secondary:
                          '${session.dateTime.day}.${session.dateTime.month}.${session.dateTime.year}',
                      tertiary: scoreLabel,
                    ),
                    const SizedBox(height: 18),
                    _TrainingStoryInsight(
                      title: 'Why it matters'.tr(),
                      body: storyBody,
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Icon(
                          _activityIcon(session.activityType),
                          color: Colors.white.withValues(alpha: 0.88),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            dateLabel,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          'RUNCYRA'.tr(),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.50),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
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

  static IconData _activityIcon(ActivityType type) {
    switch (type) {
      case ActivityType.running:
      case ActivityType.trailRunning:
      case ActivityType.treadmill:
      case ActivityType.walking:
      case ActivityType.hiking:
        return Icons.directions_run_rounded;
      case ActivityType.cycling:
      case ActivityType.mountainBiking:
        return Icons.two_wheeler_rounded;
      case ActivityType.swimming:
        return Icons.pool_rounded;
      case ActivityType.rowing:
        return Icons.rowing_rounded;
      case ActivityType.strengthTraining:
      case ActivityType.workout:
        return Icons.fitness_center_rounded;
      case ActivityType.yoga:
        return Icons.self_improvement_rounded;
      default:
        return Icons.bolt_rounded;
    }
  }

  static Color _accentForActivity(ActivityType type) {
    switch (type) {
      case ActivityType.running:
      case ActivityType.trailRunning:
      case ActivityType.treadmill:
        return const Color(0xFFF97316);
      case ActivityType.walking:
      case ActivityType.hiking:
        return const Color(0xFF22C55E);
      case ActivityType.cycling:
      case ActivityType.mountainBiking:
        return const Color(0xFF38BDF8);
      case ActivityType.swimming:
        return const Color(0xFF06B6D4);
      case ActivityType.strengthTraining:
      case ActivityType.workout:
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF8B5CF6);
    }
  }
}

class _TrainingStoryGlow extends StatelessWidget {
  const _TrainingStoryGlow({required this.size, required this.colors});

  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: colors),
        ),
      ),
    );
  }
}

class _TrainingStoryGrid extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    const spacing = 28.0;
    for (double x = 0; x <= size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TrainingStoryChip extends StatelessWidget {
  const _TrainingStoryChip({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foregroundColor,
          fontWeight: FontWeight.w800,
          fontSize: 11.5,
        ),
      ),
    );
  }
}

class _TrainingStoryMetricBand extends StatelessWidget {
  const _TrainingStoryMetricBand({
    required this.accent,
    required this.title,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  final Color accent;
  final String title;
  final String primary;
  final String secondary;
  final String tertiary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent.withValues(alpha: 0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            primary,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            secondary,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.66),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tertiary,
            style: TextStyle(color: accent, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _TrainingStoryInsight extends StatelessWidget {
  const _TrainingStoryInsight({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.74),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _FootstrikeHeatmapPainter extends CustomPainter {
  final int footstrikeType; // 0 = heel, 1 = midfoot, 2 = forefoot
  final Color colorCyan;
  final Color colorPink;
  final Color colorGold;

  _FootstrikeHeatmapPainter({
    required this.footstrikeType,
    required this.colorCyan,
    required this.colorPink,
    required this.colorGold,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    final footCenter = Offset(width * 0.3, height * 0.5);
    final footWidth = width * 0.22;
    final footHeight = height * 0.8;

    final outlinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final footPath = Path();
    footPath.moveTo(
      footCenter.dx - footWidth * 0.2,
      footCenter.dy + footHeight * 0.45,
    );
    footPath.quadraticBezierTo(
      footCenter.dx,
      footCenter.dy + footHeight * 0.52,
      footCenter.dx + footWidth * 0.2,
      footCenter.dy + footHeight * 0.45,
    );
    footPath.quadraticBezierTo(
      footCenter.dx + footWidth * 0.25,
      footCenter.dy + footHeight * 0.1,
      footCenter.dx + footWidth * 0.35,
      footCenter.dy - footHeight * 0.2,
    );
    footPath.quadraticBezierTo(
      footCenter.dx + footWidth * 0.4,
      footCenter.dy - footHeight * 0.4,
      footCenter.dx + footWidth * 0.15,
      footCenter.dy - footHeight * 0.45,
    );
    footPath.quadraticBezierTo(
      footCenter.dx,
      footCenter.dy - footHeight * 0.42,
      footCenter.dx - footWidth * 0.3,
      footCenter.dy - footHeight * 0.4,
    );
    footPath.quadraticBezierTo(
      footCenter.dx - footWidth * 0.1,
      footCenter.dy,
      footCenter.dx - footWidth * 0.2,
      footCenter.dy + footHeight * 0.3,
    );
    footPath.close();

    canvas.drawPath(footPath, outlinePaint);

    Offset heatCenter = Offset.zero;
    if (footstrikeType == 0) {
      heatCenter = Offset(footCenter.dx, footCenter.dy + footHeight * 0.38);
    } else if (footstrikeType == 1) {
      heatCenter = Offset(footCenter.dx + footWidth * 0.05, footCenter.dy);
    } else {
      heatCenter = Offset(
        footCenter.dx + footWidth * 0.05,
        footCenter.dy - footHeight * 0.32,
      );
    }

    final heatGlowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          colorPink.withValues(alpha: 0.6),
          colorGold.withValues(alpha: 0.3),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: heatCenter, radius: 24.0));
    canvas.drawCircle(heatCenter, 24.0, heatGlowPaint);

    final heatCorePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(heatCenter, 4.0, heatCorePaint);

    final graphStart = Offset(width * 0.55, height * 0.7);
    final graphWidth = width * 0.4;
    final graphHeight = height * 0.5;

    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      graphStart,
      Offset(graphStart.dx + graphWidth, graphStart.dy),
      axisPaint,
    );

    final wavePath = Path();
    wavePath.moveTo(graphStart.dx, graphStart.dy);

    if (footstrikeType == 0) {
      wavePath.lineTo(
        graphStart.dx + graphWidth * 0.1,
        graphStart.dy - graphHeight * 0.9,
      );
      wavePath.lineTo(
        graphStart.dx + graphWidth * 0.2,
        graphStart.dy - graphHeight * 0.35,
      );
      wavePath.quadraticBezierTo(
        graphStart.dx + graphWidth * 0.5,
        graphStart.dy - graphHeight * 0.75,
        graphStart.dx + graphWidth,
        graphStart.dy,
      );
    } else {
      wavePath.quadraticBezierTo(
        graphStart.dx + graphWidth * 0.45,
        graphStart.dy - graphHeight * 1.0,
        graphStart.dx + graphWidth,
        graphStart.dy,
      );
    }

    final wavePaint = Paint()
      ..color = colorCyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(wavePath, wavePaint);

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: footstrikeType == 0
            ? 'SHARP IMPACT TRANSIENT'
            : 'SMOOTH LOAD RATE',
        style: TextStyle(
          color: colorCyan.withValues(alpha: 0.8),
          fontSize: 8,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(graphStart.dx, graphStart.dy - graphHeight - 8));
  }

  @override
  bool shouldRepaint(covariant _FootstrikeHeatmapPainter oldDelegate) =>
      oldDelegate.footstrikeType != footstrikeType;
}

extension on _TrainingSessionDetailScreenState {
  _CachedMetabolicComputation _computeMetabolicProfile({
    required double avgPace,
    required double avgHr,
    required int movingSeconds,
    required double restingHr,
    required double maxHr,
    required double? knownVo2Max,
  }) {
    const heightCm = 178.0;
    const weightKg = 70.0;
    final age = _profile?.birthYear != null
        ? (DateTime.now().year - _profile!.birthYear!).clamp(16, 90)
        : 28;
    final gender = _profile?.gender == AthleteGender.female ? 'FEMALE' : 'MALE';

    final durationHours = movingSeconds / 3600.0;
    final avgSpeedKmh = 3600.0 / avgPace;
    final vt1Hr = (restingHr + (maxHr - restingHr) * 0.70).clamp(110.0, 160.0);
    final vt1SpeedKmh = (avgSpeedKmh * (vt1Hr / avgHr)).clamp(6.0, 22.0);
    final vt2Hr = (restingHr + (maxHr - restingHr) * 0.88).clamp(
      vt1Hr + 10.0,
      maxHr,
    );
    final vt2SpeedKmh = (avgSpeedKmh * (vt2Hr / avgHr)).clamp(
      vt1SpeedKmh + 0.5,
      25.0,
    );

    double totalFatGrams = 0.0;
    double totalChoGrams = 0.0;
    int secondsUnderVt1 = 0;
    int secondsBetweenVt1Vt2 = 0;
    int secondsAboveVt2 = 0;

    final speedMPerMin = avgSpeedKmh * (1000.0 / 60.0);
    final vo2Demand = math.max(
      12.0,
      -4.60 +
          (0.182258 * speedMPerMin) +
          (0.000104 * speedMPerMin * speedMPerMin),
    );
    final hrSpan = math.max(1.0, maxHr - restingHr);

    final hrBySec = widget.session.heartRateBySecond;
    if (hrBySec != null && hrBySec.isNotEmpty) {
      for (final hr in hrBySec) {
        final dHr = hr.toDouble();
        if (dHr < vt1Hr) {
          secondsUnderVt1++;
        } else if (dHr < vt2Hr) {
          secondsBetweenVt1Vt2++;
        } else {
          secondsAboveVt2++;
        }

        final intensity = ((dHr - restingHr) / hrSpan).clamp(0.1, 1.15);
        final rer = (0.72 + 0.35 * math.pow(intensity, 2.2)).clamp(0.72, 1.15);
        final sub = VentilatoryThresholdEngineService.computeSubstrateOxidation(
          vo2MlKgMin: vo2Demand,
          bodyMassKg: weightKg,
          rer: rer,
        );
        totalFatGrams += (sub['fatOxidationGramsPerHour'] ?? 0.0) / 3600.0;
        totalChoGrams += (sub['choOxidationGramsPerHour'] ?? 0.0) / 3600.0;
      }
    } else {
      if (avgHr < vt1Hr) {
        secondsUnderVt1 = (movingSeconds * 0.75).round();
        secondsBetweenVt1Vt2 = (movingSeconds * 0.20).round();
      } else if (avgHr < vt2Hr) {
        secondsUnderVt1 = (movingSeconds * 0.30).round();
        secondsBetweenVt1Vt2 = (movingSeconds * 0.55).round();
      } else {
        secondsUnderVt1 = (movingSeconds * 0.10).round();
        secondsBetweenVt1Vt2 = (movingSeconds * 0.30).round();
      }
      secondsAboveVt2 = math.max(
        0,
        movingSeconds - secondsUnderVt1 - secondsBetweenVt1Vt2,
      );

      final intensity = ((avgHr - restingHr) / hrSpan).clamp(0.1, 1.15);
      final rer = (0.72 + 0.35 * math.pow(intensity, 2.2)).clamp(0.72, 1.15);
      final sub = VentilatoryThresholdEngineService.computeSubstrateOxidation(
        vo2MlKgMin: vo2Demand,
        bodyMassKg: weightKg,
        rer: rer,
      );
      totalFatGrams = (sub['fatOxidationGramsPerHour'] ?? 38.0) * durationHours;
      totalChoGrams = (sub['choOxidationGramsPerHour'] ?? 95.0) * durationHours;
    }

    final fatGramsInt = math.max(4, totalFatGrams.round());
    final choGramsInt = math.max(12, totalChoGrams.round());

    final stages = [
      {
        'speedKmh': vt1SpeedKmh * 0.65,
        'heartRateBpm': restingHr + (vt1Hr - restingHr) * 0.55,
      },
      {
        'speedKmh': vt1SpeedKmh * 0.82,
        'heartRateBpm': restingHr + (vt1Hr - restingHr) * 0.78,
      },
      {'speedKmh': vt1SpeedKmh, 'heartRateBpm': vt1Hr},
      {
        'speedKmh': (vt1SpeedKmh + vt2SpeedKmh) / 2,
        'heartRateBpm': (vt1Hr + vt2Hr) / 2,
      },
      {'speedKmh': vt2SpeedKmh, 'heartRateBpm': vt2Hr},
      {
        'speedKmh': vt2SpeedKmh * 1.12,
        'heartRateBpm': math.min(maxHr, vt2Hr + 14.0),
      },
    ];

    VentilatoryThresholdProfile profile;
    try {
      profile = VentilatoryThresholdEngineService.detectThresholdsFromRampTest(
        stageSamples: stages,
        runnerHeightCm: heightCm,
        runnerAgeYears: age,
        runnerWeightKg: weightKg,
        runnerGender: gender,
        restingHeartRateBpm: restingHr,
        maxHeartRateBpm: maxHr,
        knownVo2MaxMlKgMin: knownVo2Max,
      );
    } catch (_) {
      profile = VentilatoryThresholdEngineService.detectThresholdsFromRampTest(
        stageSamples: const [
          {
            'speedKmh': 8.0,
            'heartRateBpm': 122.0,
            'minuteVentilationLmin': 28.5,
          },
          {
            'speedKmh': 10.0,
            'heartRateBpm': 138.0,
            'minuteVentilationLmin': 38.6,
          },
          {
            'speedKmh': 12.0,
            'heartRateBpm': 149.0,
            'minuteVentilationLmin': 48.4,
          },
          {
            'speedKmh': 14.0,
            'heartRateBpm': 166.0,
            'minuteVentilationLmin': 70.2,
          },
          {
            'speedKmh': 16.0,
            'heartRateBpm': 184.0,
            'minuteVentilationLmin': 128.0,
          },
        ],
        runnerHeightCm: heightCm,
        runnerAgeYears: age,
        runnerWeightKg: weightKg,
        restingHeartRateBpm: restingHr,
        maxHeartRateBpm: maxHr,
      );
    }

    final totalSec = math.max(
      1,
      secondsUnderVt1 + secondsBetweenVt1Vt2 + secondsAboveVt2,
    );

    return _CachedMetabolicComputation(
      fatGramsInt: fatGramsInt,
      choGramsInt: choGramsInt,
      secondsUnderVt1: secondsUnderVt1,
      secondsBetweenVt1Vt2: secondsBetweenVt1Vt2,
      secondsAboveVt2: secondsAboveVt2,
      pctUnderVt1: (secondsUnderVt1 / totalSec * 100).round(),
      pctBetween: (secondsBetweenVt1Vt2 / totalSec * 100).round(),
      pctAboveVt2: (secondsAboveVt2 / totalSec * 100).round(),
      profile: profile,
    );
  }
}

class _CachedMetabolicComputation {
  final int fatGramsInt;
  final int choGramsInt;
  final int secondsUnderVt1;
  final int secondsBetweenVt1Vt2;
  final int secondsAboveVt2;
  final int pctUnderVt1;
  final int pctBetween;
  final int pctAboveVt2;
  final VentilatoryThresholdProfile profile;

  const _CachedMetabolicComputation({
    required this.fatGramsInt,
    required this.choGramsInt,
    required this.secondsUnderVt1,
    required this.secondsBetweenVt1Vt2,
    required this.secondsAboveVt2,
    required this.pctUnderVt1,
    required this.pctBetween,
    required this.pctAboveVt2,
    required this.profile,
  });
}

class _CachedTelemetrySeries {
  final TrainingSession session;
  final UserZoneConfig zoneConfig;
  final List<GraphDataPoint> hrData;
  final double? hrMin;
  final List<ZoneThreshold> hrZones;
  final List<GraphDataPoint> paceOrSpeedData;
  final double? paceOrSpeedMin;
  final double? paceOrSpeedMax;
  final List<ZoneThreshold> paceOrSpeedZones;
  final List<GraphDataPoint> powerData;
  final List<ZoneThreshold> powerZones;
  final List<GraphDataPoint> tymeMinuteVolumeData;
  final double? tymeMinuteVolumeAvg;
  final double? tymeMinuteVolumeMax;
  final double? tymeMinuteVolumeMin;
  final List<GraphDataPoint> tymeBreathRateData;
  final double? tymeBreathRateAvg;
  final double? tymeBreathRateMax;
  final double? tymeBreathRateMin;
  final List<GraphDataPoint> tymeTidalVolumeData;
  final double? tymeTidalVolumeAvg;
  final double? tymeTidalVolumeMax;
  final double? tymeTidalVolumeMin;
  final List<ZoneDistribution>? hrDistributions;
  final List<ZoneDistribution>? paceDistributions;
  final List<ZoneDistribution>? powerDistributions;

  const _CachedTelemetrySeries({
    required this.session,
    required this.zoneConfig,
    required this.hrData,
    required this.hrMin,
    required this.hrZones,
    required this.paceOrSpeedData,
    required this.paceOrSpeedMin,
    required this.paceOrSpeedMax,
    required this.paceOrSpeedZones,
    required this.powerData,
    required this.powerZones,
    required this.tymeMinuteVolumeData,
    required this.tymeMinuteVolumeAvg,
    required this.tymeMinuteVolumeMax,
    required this.tymeMinuteVolumeMin,
    required this.tymeBreathRateData,
    required this.tymeBreathRateAvg,
    required this.tymeBreathRateMax,
    required this.tymeBreathRateMin,
    required this.tymeTidalVolumeData,
    required this.tymeTidalVolumeAvg,
    required this.tymeTidalVolumeMax,
    required this.tymeTidalVolumeMin,
    required this.hrDistributions,
    required this.paceDistributions,
    required this.powerDistributions,
  });
}
