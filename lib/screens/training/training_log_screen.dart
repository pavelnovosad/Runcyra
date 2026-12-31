import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import '../../widgets/common/light_surface_accents.dart';
import 'package:flutter/semantics.dart';
import 'package:intl/intl.dart';
import '../../localization/app_locale_controller.dart';
import 'package:collection/collection.dart';
import '../../services/activity/activity_storytelling_service.dart';
import '../../services/habits/habit_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/streak_meaning_service.dart';
import '../../services/native/widgetkit_sync_service.dart';
import '../../services/training/training_log_filter.dart';
import '../../services/training/training_service.dart';
import '../../services/training/volume_goal_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import '../../utils/numeric_form_validators.dart';
import '../../widgets/map/mini_route_silhouette.dart';
import '../../services/training/activity_import_service.dart';
import '../../services/export/bulk_activity_export_service.dart';
import '../../services/strava/strava_auth_service.dart';
import '../../services/strava/strava_service.dart';
import '../../services/sync/activity_sync_service.dart';
import '../../models/nutrition_models.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../nutrition/nutrition_screen.dart';
import '../post_session_story_screen.dart';
import '../profile/weekly_autopilot_command_screen.dart';
import '../profile/recovery_center_screen.dart';
import '../streak_meaning_screen.dart';
import 'training_session_detail_screen.dart';
import 'add_edit_training_session_screen.dart';
import 'activity_recording_screen.dart';
import 'sports_intelligence_reports_screen.dart';
import '../wellness/gym_anatomy_atlas_screen.dart';
import '../../widgets/cyra/cyra.dart';
import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/haptic_service.dart';

class TrainingLogScreen extends StatefulWidget {
  final int refreshRevision;

  const TrainingLogScreen({super.key, this.refreshRevision = 0});

  @override
  State<TrainingLogScreen> createState() => _TrainingLogScreenState();
}

class _TrainingLogScreenState extends State<TrainingLogScreen> {
  final TrainingService _trainingService = TrainingService();
  final ActivityImportService _importService = ActivityImportService();
  final ActivityStorytellingService _activityStorytellingService =
      const ActivityStorytellingService();
  final HabitService _habitService = HabitService();
  final StreakMeaningService _streakMeaningService =
      const StreakMeaningService();
  late final StravaAuthService _stravaAuthService;
  late final ActivitySyncService _syncService;
  DateTime _selectedDate = DateTime.now();
  String _viewMode = 'week';
  bool _isLoading = true;
  bool _isSyncing = false;
  List<TrainingSession> _sessions = [];
  List<TrainingSession> _allSessions = const <TrainingSession>[];
  double _totalDistance = 0;
  Duration _totalDuration = Duration.zero;
  UserProfile? _profile;
  int _loadRequestId = 0;
  final Set<String> _syncedVisibleRangeKeys = <String>{};
  final Set<String> _syncingVisibleRangeKeys = <String>{};
  TrainingSportFilter _sportFilter = TrainingSportFilter.all;
  String _searchQuery = '';
  bool _isSearchExpanded = false;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  List<TrainingSession>? _cachedFilterSource;
  TrainingSportFilter? _cachedSportFilter;
  String? _cachedSearchQuery;
  List<TrainingSession> _cachedFilteredSessions = const <TrainingSession>[];
  Set<String> _pbSessionIds = const <String>{};
  VolumeGoalSettings _volumeGoals = const VolumeGoalSettings();
  final ValueNotifier<double?> _volumeGoalDraftNotifier =
      ValueNotifier<double?>(null);

  @override
  void initState() {
    super.initState();
    _stravaAuthService = StravaAuthService.instance;
    _syncService = ActivitySyncService(
      authService: _stravaAuthService,
      stravaService: StravaService(_stravaAuthService),
      trainingService: _trainingService,
    );
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    _initialize();
  }

  @override
  void didUpdateWidget(covariant TrainingLogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshRevision != widget.refreshRevision) {
      unawaited(_refreshOnRevision());
    }
  }

  Future<void> _refreshOnRevision() async {
    unawaited(_loadVolumeGoals());
    unawaited(_loadSessions(syncVisibleRange: false));
    final profile = await UserProfileService().getProfile();
    if (mounted) {
      setState(() {
        _profile = profile;
      });
    }
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _initialize() async {
    unawaited(
      _stravaAuthService.init().then((_) {
        if (mounted) {
          _syncVisibleRangeToLocalInBackground();
        }
      }),
    );

    unawaited(_loadVolumeGoals());
    final profileFuture = UserProfileService().getProfile();
    final sessionsFuture = _loadSessions(syncVisibleRange: false);

    final profile = await profileFuture;
    if (mounted) {
      setState(() {
        _profile = profile;
      });
    }
    await sessionsFuture;
  }

  (DateTime, DateTime) _visibleRange() {
    switch (_viewMode) {
      case 'day':
        final start = DateTime(
          _selectedDate.year,
          _selectedDate.month,
          _selectedDate.day,
        );
        return (start, start.add(const Duration(days: 1)));
      case 'week':
        final startOfWeek = _selectedDate.subtract(
          Duration(days: _selectedDate.weekday - 1),
        );
        final start = DateTime(
          startOfWeek.year,
          startOfWeek.month,
          startOfWeek.day,
        );
        return (start, start.add(const Duration(days: 7)));
      case 'month':
        final start = DateTime(_selectedDate.year, _selectedDate.month);
        return (start, DateTime(_selectedDate.year, _selectedDate.month + 1));
      default:
        final start = DateTime(_selectedDate.year, _selectedDate.month);
        return (start, start.add(const Duration(days: 1)));
    }
  }

  String _visibleRangeKey() {
    final range = _visibleRange();
    return '$_viewMode:${range.$1.toIso8601String()}:${range.$2.toIso8601String()}';
  }

  Future<List<TrainingSession>> _loadLocalSessionsForView() {
    switch (_viewMode) {
      case 'day':
        return _trainingService.getSessionsForDate(_selectedDate);
      case 'week':
        final startOfWeek = _selectedDate.subtract(
          Duration(days: _selectedDate.weekday - 1),
        );
        return _trainingService.getSessionsForWeek(startOfWeek);
      case 'month':
        return _trainingService.getSessionsForMonth(
          _selectedDate.year,
          _selectedDate.month,
        );
      default:
        return Future.value(const <TrainingSession>[]);
    }
  }

  Future<void> _loadSessions({bool syncVisibleRange = true}) async {
    final requestId = ++_loadRequestId;
    if (_sessions.isEmpty) {
      setState(() => _isLoading = true);
    }

    final sessions = (await _loadLocalSessionsForView())
        .where((s) => !TrainingService.pendingDeleteSessionIds.contains(s.id))
        .toList();
    final allSessions = (await _trainingService.getAllTrainingSessions())
        .where((s) => !TrainingService.pendingDeleteSessionIds.contains(s.id))
        .toList();

    final totalDist = sessions.fold<double>(0, (sum, s) => sum + s.distance);
    final totalDur = sessions.fold<Duration>(
      Duration.zero,
      (sum, s) => sum + s.duration,
    );

    if (!mounted || requestId != _loadRequestId) {
      return;
    }

    setState(() {
      _sessions = sessions;
      _allSessions = allSessions;
      _totalDistance = totalDist;
      _totalDuration = totalDur;
      _isLoading = false;
    });

    if (syncVisibleRange) {
      _syncVisibleRangeToLocalInBackground();
    }
    unawaited(_refreshPersonalBestIds());
  }

  static final DateFormat _shortDateFormat = DateFormat.yMMMd();
  static final DateFormat _timeFormat = DateFormat.Hm();
  static final DateFormat _numericDateFormat = DateFormat('d. M. yyyy');
  int? _lastPbSignature;
  List<Challenge> _cachedStreakChallenges = const [];
  UserProfile? _cachedStreakProfile;

  Future<void> _refreshPersonalBestIds({bool force = false}) async {
    try {
      final all = await _trainingService.getAllTrainingSessions();
      final signature = Object.hashAll(
        all.map(
          (s) => Object.hash(
            s.id,
            s.distance,
            s.duration,
            s.activityType,
            s.dateTime,
          ),
        ),
      );
      if (!force && signature == _lastPbSignature) {
        return;
      }
      _lastPbSignature = signature;
      final pbIds = TrainingLogFilter.findPersonalBestSessionIds(all);
      final changed =
          pbIds.length != _pbSessionIds.length ||
          !pbIds.containsAll(_pbSessionIds);
      if (mounted && changed) {
        setState(() => _pbSessionIds = pbIds);
      }
    } catch (_) {
      // Ignore PB badge lookup failures when local history is unavailable.
    }
  }

  void _syncVisibleRangeToLocalInBackground() {
    if (!_stravaAuthService.isConnected) {
      return;
    }

    final key = _visibleRangeKey();
    if (_syncedVisibleRangeKeys.contains(key) ||
        _syncingVisibleRangeKeys.contains(key)) {
      return;
    }

    final range = _visibleRange();
    _syncingVisibleRangeKeys.add(key);
    unawaited(
      _syncService
          .syncActivitiesForRangeToLocal(startDate: range.$1, endDate: range.$2)
          .then((importedCount) async {
            _syncedVisibleRangeKeys.add(key);
            if (mounted && importedCount > 0 && key == _visibleRangeKey()) {
              await _loadSessions(syncVisibleRange: false);
            }
          })
          .whenComplete(() => _syncingVisibleRangeKeys.remove(key)),
    );
  }

  Future<void> _syncFromStrava() async {
    setState(() => _isSyncing = true);

    try {
      final result = await _syncService.syncActivitiesToLocal();
      await _loadSessions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message:
                'Sync done: {imported} new, {replaced} replaced, {upgraded} upgraded, {skipped} skipped, {duplicates} duplicates removed.'
                    .trWith({
                      'imported': result.importedCount,
                      'replaced': result.replacedCount,
                      'upgraded': result.upgradedCount,
                      'skipped': result.skippedCount,
                      'duplicates': result.removedDuplicatesCount,
                    }),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'Sync failed: {error}'.trWith(<String, Object?>{
              'error': e,
            }),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    _searchDebounce?.cancel();
    _searchController.dispose();
    _volumeGoalDraftNotifier.dispose();
    super.dispose();
  }

  static const _czechMonthsGen = [
    'ledna',
    'února',
    'března',
    'dubna',
    'května',
    'června',
    'července',
    'srpna',
    'září',
    'října',
    'listopadu',
    'prosince',
  ];

  static const _czechMonthsNom = [
    'Leden',
    'Únor',
    'Březen',
    'Duben',
    'Květen',
    'Červen',
    'Červenec',
    'Srpen',
    'Září',
    'Říjen',
    'Listopad',
    'Prosinec',
  ];

  static final Map<String, DateFormat> _monthFormatCache = {};

  String _formatMonthPattern(String pattern, DateTime date) {
    final code = AppLocaleController.instance.currentCode;
    final key = '$pattern|$code';
    var fmt = _monthFormatCache[key];
    if (fmt == null) {
      try {
        fmt = DateFormat(pattern, code);
      } catch (_) {
        fmt = DateFormat(pattern);
      }
      _monthFormatCache[key] = fmt;
    }
    return fmt.format(date);
  }

  String _getPeriodTitle() {
    final code = AppLocaleController.instance.currentCode;
    final isCzech = code == 'cs';
    switch (_viewMode) {
      case 'day':
        if (isCzech) {
          final m = _czechMonthsGen[_selectedDate.month - 1];
          return '${_selectedDate.day}. $m ${_selectedDate.year}';
        }
        return _formatMonthPattern('d MMMM yyyy', _selectedDate);
      case 'week':
        final start = _selectedDate.subtract(
          Duration(days: _selectedDate.weekday - 1),
        );
        final end = start.add(const Duration(days: 6));
        if (isCzech) {
          final mStart = _czechMonthsGen[start.month - 1];
          final mEnd = _czechMonthsGen[end.month - 1];
          if (start.month == end.month) {
            return '${start.day}. – ${end.day}. $mEnd';
          }
          return '${start.day}. $mStart – ${end.day}. $mEnd';
        }
        if (start.month == end.month) {
          return '${start.day}–${end.day} ${_formatMonthPattern('MMMM', end)}';
        }
        return '${_formatMonthPattern('d MMM', start)} – ${_formatMonthPattern('d MMM', end)}';
      case 'month':
        if (isCzech) {
          return '${_czechMonthsNom[_selectedDate.month - 1]} ${_selectedDate.year}';
        }
        return _formatMonthPattern('MMMM yyyy', _selectedDate);
      default:
        return '';
    }
  }

  void _navigatePrevious() {
    setState(() {
      switch (_viewMode) {
        case 'day':
          _selectedDate = _selectedDate.subtract(const Duration(days: 1));
          break;
        case 'week':
          _selectedDate = _selectedDate.subtract(const Duration(days: 7));
          break;
        case 'month':
          _selectedDate = DateTime(
            _selectedDate.year,
            _selectedDate.month - 1,
            1,
          );
          break;
      }
    });
    _loadSessions();
  }

  void _navigateNext() {
    setState(() {
      switch (_viewMode) {
        case 'day':
          _selectedDate = _selectedDate.add(const Duration(days: 1));
          break;
        case 'week':
          _selectedDate = _selectedDate.add(const Duration(days: 7));
          break;
        case 'month':
          _selectedDate = DateTime(
            _selectedDate.year,
            _selectedDate.month + 1,
            1,
          );
          break;
      }
    });
    _loadSessions();
  }

  void _goToToday() {
    setState(() => _selectedDate = DateTime.now());
    _loadSessions();
  }

  Future<void> _exportActivitiesBulk() async {
    if (_sessions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No activities to export yet.'.tr(context))),
      );
      return;
    }
    final format = await CyraModal.showActionSheet<String>(
      context: context,
      title: 'Export activities'.tr(context),
      message: 'Choose an export format for your recorded sessions.'.tr(
        context,
      ),
      actions: [
        CyraActionSheetItem<String>(
          value: 'gpx_zip',
          label: 'GPX Archive (ZIP)'.tr(context),
          icon: Icons.folder_zip_outlined,
        ),
        CyraActionSheetItem<String>(
          value: 'csv',
          label: 'Summary table (CSV)'.tr(context),
          icon: Icons.table_chart_outlined,
        ),
      ],
    );
    if (format == null || !mounted) return;
    final exporter = BulkActivityExportService.instance;
    final ts = DateTime.now().millisecondsSinceEpoch;
    final fileName = format == 'csv'
        ? 'runcyra_activities_$ts.csv'
        : 'runcyra_activities_gpx_$ts.zip';
    final mimeType = format == 'csv' ? 'text/csv' : 'application/zip';
    final bytes = format == 'csv'
        ? utf8.encode(exporter.buildCsv(_sessions))
        : await exporter.buildGpxZipBytesAsync(_sessions);
    if (!mounted) return;
    final file = await exporter.writeTempExportFile(fileName, bytes);
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: mimeType, name: fileName)],
          subject: fileName,
        ),
      );
    } finally {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> _importActivities() async {
    try {
      final activities = await _importService.pickAndParseFiles();

      if (activities.isEmpty) return;

      if (!mounted) return;

      // Show import preview
      showCyraModalBottomSheet(
        context: context,
        semanticLabel: 'Import preview'.tr(context),
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => _ImportPreviewSheet(
          activities: activities,
          existingSessions: _sessions,
          onImport: (selected) async {
            var sheetClosed = false;
            var skippedDuplicates = 0;
            final sessionsToImport = <TrainingSession>[];
            final existingForDedup = List<TrainingSession>.from(_sessions);
            for (final activity in selected) {
              final isDuplicate = existingForDedup.any(
                (existing) => _isDuplicateActivity(activity, existing),
              );
              if (isDuplicate) {
                skippedDuplicates++;
                continue;
              }
              if (activity.requiresManualEntry) {
                // Show form for activities that need manual data
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  sheetClosed = true;
                }
                await _showManualEntryForm(activity);
              } else {
                // Auto-create session for parsed activities
                final session = _importService.parsedToSession(
                  activity,
                  heartRateZone: 3,
                  paceZone: 3,
                  perceivedExertion: 5,
                  zoneConfig: _profile?.zoneConfig,
                );
                sessionsToImport.add(session);
                existingForDedup.add(session);
              }
            }
            if (sessionsToImport.isNotEmpty) {
              await _trainingService.saveTrainingSessionsBatchWithCoachSync(
                sessionsToImport,
                reason: 'Training activities imported',
              );
            }
            if (!mounted) return;
            if (!sheetClosed && ctx.mounted) {
              Navigator.pop(ctx);
            }
            await _loadSessions();
            if (!mounted) return;
            final savedCount = sessionsToImport.length;
            final summaryMsg = skippedDuplicates > 0
                ? 'Imported {n} new ({skipped} duplicates skipped)'.trWith({
                    'n': savedCount,
                    'skipped': skippedDuplicates,
                  })
                : 'Imported {n} activity|Imported {n} activities|Imported {n} activities'
                      .trPlural(savedCount);
            ScaffoldMessenger.of(context).showSnackBar(
              CyraSnackBar.build(
                message: summaryMsg,
                backgroundColor: Colors.green,
              ),
            );
          },
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'Import failed: {error}'.trWith({'error': e}),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showManualEntryForm(ParsedActivity activity) async {
    final result = await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/add_edit_training_session_screen',
        title: 'Add Edit Training Session',
        builder: (context) => AddEditTrainingSessionScreen(
          initialDate: activity.date,
          importedName: activity.name,
        ),
      ),
    );
    if (result == true) _loadSessions();
  }

  Future<void> _openManualEntry() async {
    final result = await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/add_edit_training_session_screen',
        title: 'Add Edit Training Session',
        builder: (context) => const AddEditTrainingSessionScreen(),
      ),
    );
    if (result == true) _loadSessions();
  }

  Future<void> _openActivityRecorder() async {
    final result = await Navigator.push<bool>(
      context,
      cyraPageRoute(
        routeName: '/activity_recording_screen',
        title: 'Activity Recording',
        builder: (context) => const ActivityRecordingScreen(),
      ),
    );
    if (result == true) {
      await _loadSessions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'Activity saved to training log'.tr(),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  Future<void> _showQuickActions() async {
    HapticService.selection();
    final action = await CyraModal.showActionSheet<String>(
      context: context,
      title: 'Log Activity'.tr(),
      message:
          'Choose how you want to add the next training session to your log.'
              .tr(),
      actions: [
        CyraActionSheetItem<String>(
          value: 'record',
          label: 'Record Live Activity'.tr(),
          icon: Icons.radio_button_checked,
        ),
        CyraActionSheetItem<String>(
          value: 'manual',
          label: 'Add Session Manually'.tr(),
          icon: Icons.edit_note_rounded,
        ),
        CyraActionSheetItem<String>(
          value: 'anatomy',
          label: 'Muscles & Strength'.tr(context),
          icon: Icons.fitness_center_rounded,
        ),
        CyraActionSheetItem<String>(
          value: 'import',
          label: 'Import File (GPX, FIT, TCX)'.tr(),
          icon: Icons.file_download_outlined,
        ),
        CyraActionSheetItem<String>(
          value: 'export_bulk',
          label: 'Export activities'.tr(context),
          icon: Icons.file_upload_outlined,
        ),
        CyraActionSheetItem<String>(
          value: 'story',
          label: 'Post-Session Story'.tr(),
          icon: Icons.history_edu_rounded,
        ),
        CyraActionSheetItem<String>(
          value: 'streaks',
          label: 'Streaks & Meaning'.tr(),
          icon: Icons.local_fire_department_rounded,
        ),
        CyraActionSheetItem<String>(
          value: 'autopilot',
          label: 'Weekly Autopilot'.tr(),
          icon: Icons.auto_mode_rounded,
        ),
        CyraActionSheetItem<String>(
          value: 'reports',
          label: 'Sports Intelligence Reports'.tr(),
          icon: Icons.analytics_rounded,
        ),
      ],
    );

    if (action == null || !mounted) return;
    switch (action) {
      case 'record':
        _openActivityRecorder();
        break;
      case 'manual':
        _openManualEntry();
        break;
      case 'anatomy':
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/gym_anatomy_atlas_screen',
            title: 'Gym Anatomy Atlas',
            builder: (_) => const GymAnatomyAtlasScreen(),
          ),
        );
        break;
      case 'import':
        _importActivities();
        break;
      case 'export_bulk':
        unawaited(_exportActivitiesBulk());
        break;
      case 'story':
        _openPostSessionStory();
        break;
      case 'streaks':
        _openStreakMeaning();
        break;
      case 'autopilot':
        _openWeeklyAutopilot();
        break;
      case 'reports':
        _openSportsIntelligenceReports();
        break;
    }
  }

  String _formatDuration(Duration d) =>
      RunCyraFormatters.formatCompactDuration(d);

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context);
    final now = DateTime.now();
    final isToday = switch (_viewMode) {
      'day' => DateUtils.isSameDay(_selectedDate, now),
      'week' => () {
        final startOfWeek = _selectedDate.subtract(
          Duration(days: _selectedDate.weekday - 1),
        );
        final endOfWeek = startOfWeek.add(const Duration(days: 6));
        return !now.isBefore(startOfWeek) &&
            !now.isAfter(endOfWeek.add(const Duration(days: 1)));
      }(),
      'month' =>
        _selectedDate.year == now.year && _selectedDate.month == now.month,
      _ => false,
    };

    return CyraRefreshScope(
      onRefresh: _loadSessions,
      child: Scaffold(
        backgroundColor: AppTheme.shellBackground,
        body: RefreshIndicator(
          onRefresh: _loadSessions,
          color: AppTheme.blueAccent,
          backgroundColor: Colors.white,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header row: Date navigation & Quick Action Buttons
                      Row(
                        children: [
                          _buildNavArrow(
                            Icons.chevron_left_rounded,
                            'Previous',
                            _navigatePrevious,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: CyraFocusableTap(
                              onTap: isToday ? null : _goToToday,
                              semanticLabel: isToday
                                  ? null
                                  : '${_getPeriodTitle()}, ${'Back to today'.tr(context)}',
                              excludeSemantics: !isToday,
                              borderRadius: BorderRadius.circular(10),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Semantics(
                                    header: true,
                                    headingLevel: 1,
                                    child: Text(
                                      _getPeriodTitle(),
                                      style: const TextStyle(
                                        color: AppTheme.shellText,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.2,
                                      ),
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (!isToday)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        'Back to today'.tr(context),
                                        style: const TextStyle(
                                          color: AppTheme.blueAccent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          _buildNavArrow(
                            Icons.chevron_right_rounded,
                            'Next',
                            _navigateNext,
                          ),
                          const SizedBox(width: 8),
                          CyraRefreshButton(
                            onRefresh: _loadSessions,
                            visualSize: 36,
                          ),
                          const SizedBox(width: 4),
                          _buildAppleHeaderButton(
                            icon: Icons.sync_rounded,
                            tooltip: 'Sync Strava',
                            isLoading: _isSyncing,
                            onTap: _syncFromStrava,
                          ),
                          const SizedBox(width: 8),
                          _buildAppleHeaderButton(
                            icon: Icons.add_rounded,
                            tooltip: 'Zaznamenat',
                            isPrimary: true,
                            onTap: _showQuickActions,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildAppleHeroCard(),
                      const SizedBox(height: 10),
                      _buildFilterAndSearchStrip(),
                    ],
                  ),
                ),
              ),
              if (_isSyncing)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ValueListenableBuilder<ActivitySyncProgress>(
                      valueListenable: _syncService.progress,
                      builder: (context, progress, _) =>
                          _buildSyncProgressCard(progress),
                    ),
                  ),
                ),
              ..._buildSessionSliver(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterAndSearchStrip() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Semantics(
                  role: SemanticsRole.radioGroup,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    children: TrainingSportFilter.values
                        .map((filter) {
                          final selected = filter == _sportFilter;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: CyraFocusableTap(
                              selected: selected,
                              inMutuallyExclusiveGroup: true,
                              onTap: () {
                                HapticService.selection();
                                setState(() => _sportFilter = filter);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? const Color(0xFFFF5E3A)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: selected
                                        ? const Color(0xFFFF5E3A)
                                        : Colors.black.withValues(alpha: 0.07),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  filter.label,
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : const Color(0xFF3C3C43),
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          );
                        })
                        .toList(growable: false),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            CyraDisclosureToggle.focusable(
              isExpanded: _isSearchExpanded,
              semanticLabel: (_isSearchExpanded ? 'Close search' : 'Search log')
                  .tr(context),
              excludeSemantics: true,
              onTap: () {
                HapticService.selection();
                setState(() {
                  _isSearchExpanded = !_isSearchExpanded;
                  if (!_isSearchExpanded) {
                    _searchDebounce?.cancel();
                    _searchController.clear();
                    _searchQuery = '';
                  }
                });
              },
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: (_isSearchExpanded || _searchQuery.isNotEmpty)
                      ? AppTheme.blueAccent.withValues(alpha: 0.14)
                      : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: (_isSearchExpanded || _searchQuery.isNotEmpty)
                        ? AppTheme.blueAccent.withValues(alpha: 0.45)
                        : Colors.black.withValues(alpha: 0.08),
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  _isSearchExpanded
                      ? Icons.close_rounded
                      : Icons.search_rounded,
                  size: 16,
                  color: (_isSearchExpanded || _searchQuery.isNotEmpty)
                      ? AppTheme.blueAccent
                      : AppTheme.shellText,
                ),
              ),
            ),
          ],
        ),
        if (_isSearchExpanded) ...[
          const SizedBox(height: 8),
          TextField(
            controller: _searchController,
            onChanged: (value) {
              _searchDebounce?.cancel();
              if (value.isEmpty) {
                setState(() => _searchQuery = '');
                return;
              }
              _searchDebounce = Timer(const Duration(milliseconds: 180), () {
                if (!mounted) return;
                setState(() => _searchQuery = value);
              });
            },
            style: const TextStyle(color: AppTheme.shellText, fontSize: 13.5),
            decoration: InputDecoration(
              labelText: 'Search run or note'.tr(context),
              hintText: 'Search run or note...'.tr(context),
              hintStyle: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 13,
              ),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppTheme.shellMuted,
                size: 18,
              ),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _searchController,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return IconButton(
                    tooltip: 'Clear'.tr(context),
                    icon: const Icon(
                      Icons.clear_rounded,
                      color: AppTheme.shellMuted,
                      size: 16,
                    ),
                    onPressed: () {
                      _searchDebounce?.cancel();
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  );
                },
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: AppTheme.inputBorderColor,
                  width: 0.8,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: AppTheme.inputBorderColor,
                  width: 0.8,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppTheme.blueAccent,
                  width: 1.0,
                ),
              ),
            ),
          ),
        ],
        Semantics(
          liveRegion: true,
          container: true,
          label: 'Filter {filter}: {count} shown'.trWith({
            'filter': _sportFilter.label,
            'count': '{n} activity|{n} activities|{n} activities'.trPlural(
              _filteredSessions.length,
              context,
            ),
          }, context),
          child: const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }

  Widget _buildEmbeddedSegmentedControl() {
    return Container(
      height: 28,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppTheme.shellSurfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.04),
          width: 0.6,
        ),
      ),
      child: Semantics(
        role: SemanticsRole.radioGroup,
        container: true,
        explicitChildNodes: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildEmbeddedSegmentItem('day', 'Day'.tr()),
            _buildEmbeddedSegmentItem('week', 'Week'.tr()),
            _buildEmbeddedSegmentItem('month', 'Month'.tr()),
          ],
        ),
      ),
    );
  }

  Widget _buildEmbeddedSegmentItem(String mode, String label) {
    final selected = _viewMode == mode;
    return CyraFocusableTap(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() => _viewMode = mode);
        _loadSessions();
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppTheme.shellText : AppTheme.shellMuted,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  bool get _hasActiveFilter =>
      _sportFilter != TrainingSportFilter.all || _searchQuery.trim().isNotEmpty;

  List<TrainingSession> get _filteredSessions {
    final source = _searchQuery.trim().isNotEmpty ? _allSessions : _sessions;
    if (identical(_cachedFilterSource, source) &&
        _cachedSportFilter == _sportFilter &&
        _cachedSearchQuery == _searchQuery) {
      return _cachedFilteredSessions;
    }
    final filtered = TrainingLogFilter.apply(
      source,
      sportFilter: _sportFilter,
      query: _searchQuery,
    );
    _cachedFilterSource = source;
    _cachedSportFilter = _sportFilter;
    _cachedSearchQuery = _searchQuery;
    _cachedFilteredSessions = filtered;
    return filtered;
  }

  Widget _buildAppleHeroCard() {
    final displaySessions = _hasActiveFilter ? _filteredSessions : _sessions;
    final displayTotalDistance = _hasActiveFilter
        ? displaySessions.fold<double>(0, (sum, s) => sum + s.distance)
        : _totalDistance;
    final displayTotalDuration = _hasActiveFilter
        ? displaySessions.fold<Duration>(
            Duration.zero,
            (sum, s) => sum + s.duration,
          )
        : _totalDuration;
    final avgDistance = displaySessions.isEmpty
        ? 0.0
        : displayTotalDistance / displaySessions.length;

    return TopLitSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const IconlySquircleBadge(
                      glyph: IconlyGlyph.activity,
                      color: Color(0xFFE86A42),
                      size: 30,
                      iconSize: 16,
                      radius: 10,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'ACTIVITY'.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.shellBackground,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${displaySessions.length}',
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: _buildEmbeddedSegmentedControl(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Distance'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Builder(
                      builder: (context) {
                        final units = UnitPreferencesService.instance;
                        final displayTotal = units.distanceInPreferredUnit(
                          displayTotalDistance,
                        );
                        return Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            DimmedFractionMetric.fromNumber(
                              displayTotal,
                              fractionDigits: displayTotal >= 100 ? 0 : 1,
                              unit: ' ${units.distanceUnit}',
                              fontSize: 26,
                              primaryWeight: FontWeight.w700,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Time'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _formatDuration(displayTotalDuration),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Average'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      avgDistance > 0
                          ? UnitPreferencesService.instance.formatDistance(
                              avgDistance,
                              decimals: 1,
                            )
                          : '—',
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_viewMode == 'week' || _viewMode == 'month') ...[
            const SizedBox(height: 16),
            _buildVolumeGoalStrip(),
          ],
        ],
      ),
    );
  }

  Future<void> _loadVolumeGoals() async {
    final loaded = await const VolumeGoalService().load();
    if (!mounted) return;
    setState(() => _volumeGoals = loaded);
  }

  bool _isViewingCurrentPeriod() {
    final now = DateTime.now();
    if (_viewMode == 'month') {
      return now.year == _selectedDate.year && now.month == _selectedDate.month;
    }
    final nowDay = DateTime(now.year, now.month, now.day);
    final selDay = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    final nowWeekStart = nowDay.subtract(Duration(days: nowDay.weekday - 1));
    final selWeekStart = selDay.subtract(Duration(days: selDay.weekday - 1));
    return nowWeekStart == selWeekStart;
  }

  Widget _buildVolumeGoalStrip() {
    final isMonthly = _viewMode == 'month';
    final goalKm = isMonthly
        ? _volumeGoals.monthlyGoalKm
        : _volumeGoals.weeklyGoalKm;

    if (goalKm == null) {
      return Semantics(
        button: true,
        child: Material(
          color: AppTheme.shellBackground,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => _showEditVolumeGoalSheet(isMonthly: isMonthly),
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  const Icon(
                    Icons.flag_outlined,
                    size: 16,
                    color: AppTheme.blueAccent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      (isMonthly
                              ? 'Set monthly volume goal'
                              : 'Set weekly volume goal')
                          .tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Color(0xFFAEAEB2),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isCurrent = _isViewingCurrentPeriod();
    final units = UnitPreferencesService.instance;

    return ValueListenableBuilder<double?>(
      valueListenable: _volumeGoalDraftNotifier,
      builder: (context, draftGoalKm, _) {
        final activeGoalKm = draftGoalKm ?? goalKm;
        final progress = VolumeGoalService.evaluateProgress(
          completedKm: _totalDistance,
          goalKm: activeGoalKm,
          isMonthly: isMonthly,
        );
        final String paceText;
        final Color paceColor;
        if (progress.remainingKm <= 0) {
          paceText = 'Goal reached!'.tr(context);
          paceColor = const Color(0xFF15803D);
        } else if (isCurrent) {
          if (progress.deltaVsExpectedKm >= 1.0) {
            paceText = 'Ahead +{dist}'.trWith({
              'dist': units.formatDistance(
                progress.deltaVsExpectedKm,
                decimals: 1,
              ),
            }, context);
            paceColor = const Color(0xFF15803D);
          } else if (progress.deltaVsExpectedKm <= -1.0) {
            paceText = 'Behind {dist}'.trWith({
              'dist': units.formatDistance(
                progress.deltaVsExpectedKm.abs(),
                decimals: 1,
              ),
            }, context);
            paceColor = const Color(0xFFB45309);
          } else {
            paceText = 'On goal pace'.tr(context);
            paceColor = const Color(0xFF0056CC);
          }
        } else {
          paceText = '{dist} remaining'.trWith({
            'dist': units.formatDistance(progress.remainingKm, decimals: 1),
          }, context);
          paceColor = AppTheme.shellMuted;
        }

        final barColor = progress.remainingKm <= 0
            ? const Color(0xFF15803D)
            : (isCurrent && progress.deltaVsExpectedKm <= -1.0
                  ? const Color(0xFFB45309)
                  : AppTheme.blueAccent);

        return Semantics(
          container: true,
          child: Material(
            color: AppTheme.shellBackground,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    excludeSemantics: true,
                    semanticLabel: '{goal} {dist}, tap to edit'.trWith({
                      'goal': (isMonthly ? 'Monthly goal' : 'Weekly goal').tr(
                        context,
                      ),
                      'dist':
                          '${units.distanceInPreferredUnit(_totalDistance).toStringAsFixed(1)} / ${units.formatDistance(activeGoalKm, decimals: 0)}',
                    }, context),
                    onTap: () => _showEditVolumeGoalSheet(isMonthly: isMonthly),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Icon(Icons.flag_rounded, size: 15, color: barColor),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              (isMonthly ? 'Monthly goal' : 'Weekly goal').tr(
                                context,
                              ),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${units.distanceInPreferredUnit(_totalDistance).toStringAsFixed(1)} / ${units.formatDistance(activeGoalKm, decimals: 0)}',
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.edit_outlined,
                            size: 14,
                            color: AppTheme.shellMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    label: (isMonthly ? 'Monthly goal' : 'Weekly goal').tr(
                      context,
                    ),
                    value: '${progress.percentInt}%',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 6,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(color: AppTheme.shellSurfaceAlt),
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: progress.progressFraction,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: barColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '{pct}% complete'.trWith({
                            'pct': progress.percentInt,
                          }, context),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          paceText,
                          style: TextStyle(
                            color: paceColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Builder(
                    builder: (context) {
                      final minGoal = isMonthly ? 20.0 : 5.0;
                      final baseMax = isMonthly ? 800.0 : 250.0;
                      final maxGoal = activeGoalKm > baseMax
                          ? activeGoalKm
                          : baseMax;
                      final clampedGoal = activeGoalKm.clamp(minGoal, maxGoal);
                      final isImp = UnitPreferencesService.instance.isImperial;
                      final sliderLabel =
                          (isMonthly
                                  ? (isImp
                                        ? 'Adjust monthly goal in mi'
                                        : 'Adjust monthly goal in km')
                                  : (isImp
                                        ? 'Adjust weekly goal in mi'
                                        : 'Adjust weekly goal in km'))
                              .tr(context);
                      return SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 4,
                          activeTrackColor: barColor,
                          inactiveTrackColor: AppTheme.shellSurfaceAlt,
                          thumbColor: barColor,
                          overlayColor: barColor.withValues(alpha: 0.14),
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 7,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 15,
                          ),
                        ),
                        child: Semantics(
                          label: sliderLabel,
                          value: RunCyraFormatters.formatDistanceKm(
                            clampedGoal,
                            decimals: 0,
                          ),
                          child: Slider(
                            semanticFormatterCallback: (double v) =>
                                v == v.roundToDouble()
                                ? '${v.round()}'
                                : v.toStringAsFixed(1),
                            value: clampedGoal,
                            min: minGoal,
                            max: maxGoal,
                            divisions: ((maxGoal - minGoal) / 5).round().clamp(
                              1,
                              200,
                            ),
                            onChanged: (value) {
                              final nextKm = (value / 5).round() * 5.0;
                              if (_volumeGoalDraftNotifier.value != nextKm) {
                                _volumeGoalDraftNotifier.value = nextKm;
                              }
                            },
                            onChangeEnd: (value) async {
                              final nextKm = (value / 5).round() * 5.0;
                              _volumeGoalDraftNotifier.value = null;
                              if (mounted) {
                                setState(() {
                                  _volumeGoals = VolumeGoalSettings(
                                    weeklyGoalKm: isMonthly
                                        ? _volumeGoals.weeklyGoalKm
                                        : nextKm,
                                    monthlyGoalKm: isMonthly
                                        ? nextKm
                                        : _volumeGoals.monthlyGoalKm,
                                  );
                                });
                              }
                              const service = VolumeGoalService();
                              if (isMonthly) {
                                await service.saveMonthlyGoal(nextKm);
                              } else {
                                await service.saveWeeklyGoal(nextKm);
                              }
                              unawaited(
                                WidgetKitSyncService.instance.syncFromLiveData(
                                  force: true,
                                ),
                              );
                            },
                          ),
                        ),
                      );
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

  Future<void> _showEditVolumeGoalSheet({required bool isMonthly}) async {
    final initialGoalKm = isMonthly
        ? _volumeGoals.monthlyGoalKm
        : _volumeGoals.weeklyGoalKm;
    await showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Edit volume goal'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _EditVolumeGoalSheet(
        isMonthly: isMonthly,
        initialGoalKm: initialGoalKm,
        onSaved: (newGoalKm) async {
          const service = VolumeGoalService();
          if (isMonthly) {
            await service.saveMonthlyGoal(newGoalKm);
          } else {
            await service.saveWeeklyGoal(newGoalKm);
          }
          final refreshed = await service.load();
          if (mounted) {
            setState(() => _volumeGoals = refreshed);
          }
          unawaited(
            WidgetKitSyncService.instance.syncFromLiveData(force: true),
          );
        },
      ),
    );
  }

  Widget _buildAppleHeaderButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool isLoading = false,
    bool isPrimary = false,
  }) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: CyraFocusableTap(
        useMaterialInk: true,
        exposeDisabledSemantics: true,
        semanticLabel: tooltip,
        liveStatusLabel: isLoading ? 'Loading'.tr(context) : null,
        onTap: isLoading
            ? null
            : () {
                HapticService.selection();
                onTap();
              },
        borderRadius: BorderRadius.circular(19),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: isPrimary ? const Color(0xFFFF5E3A) : Colors.white,
            shape: BoxShape.circle,
            border: isPrimary
                ? null
                : Border.all(
                    color: Colors.black.withValues(alpha: 0.08),
                    width: 0.8,
                  ),
            boxShadow: isPrimary
                ? [
                    BoxShadow(
                      color: const Color(0xFFFF5E3A).withValues(alpha: 0.30),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: isLoading
              ? Center(
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: 'Loading'.tr(),
                      color: isPrimary ? Colors.white : AppTheme.shellText,
                    ),
                  ),
                )
              : Icon(
                  icon,
                  color: isPrimary ? Colors.white : AppTheme.shellText,
                  size: isPrimary ? 22 : 18,
                ),
        ),
      ),
    );
  }

  // The icon comes from the caller, so the label has to as well — otherwise
  // both arrows announce as an unnamed button.
  Widget _buildNavArrow(IconData icon, String label, VoidCallback onTap) {
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          onTap();
        },
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.07),
              width: 0.8,
            ),
          ),
          child: Icon(icon, color: AppTheme.shellText, size: 20),
        ),
      ),
    );
  }

  Widget _buildSyncProgressCard(ActivitySyncProgress progress) {
    final hasTotal = progress.total > 0;
    final detail =
        progress.currentActivityName != null &&
            progress.currentActivityName!.trim().isNotEmpty
        ? progress.currentActivityName!
        : progress.stage;
    final etaText = progress.etaSeconds != null && progress.etaSeconds! > 0
        ? _formatEta(progress.etaSeconds!)
        : null;

    return CyraCard(
      elevation: CyraElevation.e2,
      glow: AppTheme.blueAccent.withValues(alpha: 0.10),
      radius: 20,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Loading'.tr(),
                    color: AppTheme.blueAccent,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  hasTotal
                      ? 'Syncing ${progress.processed}/${progress.total} activities'
                      : 'Preparing Strava sync',
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (hasTotal)
                Text(
                  etaText != null
                      ? '${progress.remaining} left • ~$etaText'
                      : '${progress.remaining} left',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.shellMuted,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          CyraProgressBar(
            progress: hasTotal ? progress.fraction.clamp(0.0, 1.0) : 0.0,
            accent: AppTheme.blueAccent,
            height: 6,
          ),
          const SizedBox(height: 10),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppTheme.shellMuted),
          ),
          const SizedBox(height: 6),
          Text(
            'New {imported} • Replaced {replaced} • Upgraded {upgraded} • Removed {removed}'
                .trWith({
                  'imported': progress.imported,
                  'replaced': progress.replaced,
                  'upgraded': progress.upgraded,
                  'removed': progress.removedDuplicates,
                }),
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.shellMuted,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  String _formatEta(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    if (minutes < 60) {
      return remainingSeconds == 0
          ? '${minutes}m'
          : '${minutes}m ${remainingSeconds}s';
    }
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    return remainingMinutes == 0
        ? '${hours}h'
        : '${hours}h ${remainingMinutes}m';
  }

  void _openWeeklyAutopilot() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/weekly_autopilot_command_screen',
        title: 'Weekly Autopilot Command',
        builder: (context) => WeeklyAutopilotCommandScreen(profile: profile),
      ),
    );
  }

  void _openSportsIntelligenceReports() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/sports_intelligence_reports_screen',
        title: 'Sports Intelligence Reports',
        builder: (context) => const SportsIntelligenceReportsScreen(),
      ),
    );
  }

  Future<void> _openPostSessionStory() async {
    if (_sessions.isEmpty) {
      await _openManualEntry();
      return;
    }
    final latestSession = List<TrainingSession>.from(_sessions)
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final session = latestSession.first;
    final summary = _activityStorytellingService.build(session);
    final units = UnitPreferencesService.instance;
    final displayDistance = units.distanceInPreferredUnit(session.distance);
    final distanceLabel = displayDistance.toStringAsFixed(
      displayDistance >= 10 ? 0 : 1,
    );
    final metadataLine =
        '${_shortDateFormat.format(session.dateTime)} · '
        '${session.activityType.displayName} · '
        '$distanceLabel ${units.distanceUnit} · '
        '${session.duration.inMinutes} min';

    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/post_session_story_screen',
        title: 'Post Session Story',
        builder: (context) => PostSessionStoryScreen(
          label: summary.label,
          headline: summary.meaningHeadline,
          meaningBody: summary.meaningBody,
          tomorrowHeadline: summary.tomorrowHeadline,
          tomorrowBody: summary.tomorrowBody,
          carryoverLabel: summary.carryoverLabel,
          recoveryLabel: summary.recoveryLabel,
          keySignals: summary.keySignals,
          metadataLine: metadataLine,
          raceSignal: summary.raceAnalysis?.headline,
          primaryActionLabel: 'Open session detail',
          onPrimaryAction: () {
            Navigator.of(context).pop();
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/training_session_detail_screen',
                title: 'Training Session Detail',
                builder: (context) =>
                    TrainingSessionDetailScreen(session: session),
              ),
            );
          },
          secondaryActionLabel: 'Open nutrition',
          onSecondaryAction: () {
            Navigator.of(context).pop();
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/nutrition_screen',
                title: 'Nutrition',
                builder: (context) => const NutritionScreen(),
              ),
            );
          },
        ),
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
      sessions: _sessions,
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
          },
          onOpenNutrition: () {
            Navigator.of(context).pop();
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/nutrition_screen',
                title: 'Nutrition',
                builder: (context) => const NutritionScreen(),
              ),
            );
          },
          onOpenRecovery: () async {
            final navigator = Navigator.of(context);
            navigator.pop();
            final profile = _profile ?? await UserProfileService().getProfile();
            if (!mounted) return;
            await navigator.push(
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

  List<Widget> _buildSessionSliver() {
    if (_isLoading) {
      return [
        SliverFillRemaining(
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: CircularProgressIndicator(semanticsLabel: 'Loading'.tr()),
            ),
          ),
        ),
      ];
    }

    if (_sessions.isEmpty && _searchQuery.trim().isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.06),
                        width: 0.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.directions_run_rounded,
                      size: 28,
                      color: AppTheme.shellMuted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No activities yet'.tr(context),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap the + button above to log your first run or sync your Strava account.'
                        .tr(context),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    final filteredSessions = _filteredSessions;

    if (filteredSessions.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 96),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.filter_list_off_rounded,
                  size: 34,
                  color: Color(0xFF8E8E93),
                ),
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  container: true,
                  child: Text(
                    'No activities match the filter'.tr(context),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () {
                    HapticService.selection();
                    _searchDebounce?.cancel();
                    _searchController.clear();
                    setState(() {
                      _sportFilter = TrainingSportFilter.all;
                      _searchQuery = '';
                      _isSearchExpanded = false;
                    });
                    unawaited(
                      AccessibilityAnnouncer.announce(
                        context,
                        'Filters cleared: {count} shown'.trWith({
                          'count': '{n} activity|{n} activities|{n} activities'
                              .trPlural(_sessions.length, context),
                        }, context),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.blueAccent,
                    side: BorderSide(
                      color: AppTheme.accentBorderColor(
                        AppTheme.blueAccent,
                        surface: AppTheme.shellSurface,
                      ),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ).withFocusRingSide(),
                  child: Text('Clear filter'.tr(context)),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    if (_viewMode != 'day') {
      final grouped = <String, List<TrainingSession>>{};
      for (final session in filteredSessions) {
        final key = _shortDateFormat.format(session.dateTime);
        grouped[key] ??= [];
        grouped[key]!.add(session);
      }
      final dateKeys = grouped.keys.toList();

      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 124),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final dateKey = dateKeys[index];
              final daySessions = grouped[dateKey]!;
              final dayDist = daySessions.fold<double>(
                0,
                (sum, s) => sum + s.distance,
              );
              final dayDur = daySessions.fold<Duration>(
                Duration.zero,
                (sum, s) => sum + s.duration,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Text(
                          dateKey,
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${UnitPreferencesService.instance.formatDistance(dayDist, decimals: 1)} • ${_formatDuration(dayDur)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.shellMuted,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...daySessions.map((s) => _buildSessionCard(s)),
                ],
              );
            }, childCount: dateKeys.length),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 124),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => _buildSessionCard(filteredSessions[index]),
            childCount: filteredSessions.length,
          ),
        ),
      ),
    ];
  }

  List<Challenge> _getStreakChallenges() {
    final profile = _profile;
    if (profile == null) return const [];
    if (identical(profile, _cachedStreakProfile)) {
      return _cachedStreakChallenges;
    }
    _cachedStreakProfile = profile;
    _cachedStreakChallenges = profile.unlockedChallenges
        .map((id) => AppChallenges.byId[id])
        .whereType<Challenge>()
        .where((c) => c.category == ChallengeCategory.streak)
        .toList(growable: false);
    return _cachedStreakChallenges;
  }

  Future<void> _openSessionDetail(TrainingSession session) async {
    HapticService.selection();
    final result = await Navigator.push<bool>(
      context,
      cyraPageRoute(
        routeName: '/training_session_detail_screen',
        title: 'Training Session Detail',
        builder: (context) => TrainingSessionDetailScreen(session: session),
      ),
    );
    if (result == true) _loadSessions();
  }

  Future<void> _editSession(TrainingSession session) async {
    HapticService.selection();
    final result = await Navigator.push<bool>(
      context,
      cyraPageRoute(
        routeName: '/add_edit_training_session_screen',
        title: 'Add Edit Training Session',
        builder: (context) => AddEditTrainingSessionScreen(session: session),
      ),
    );
    if (result == true) _loadSessions();
  }

  Future<void> _openPostSessionStoryFor(TrainingSession session) async {
    HapticService.selection();
    final summary = _activityStorytellingService.build(session);
    final units = UnitPreferencesService.instance;
    final displayDistance = units.distanceInPreferredUnit(session.distance);
    final distanceLabel = displayDistance.toStringAsFixed(
      displayDistance >= 10 ? 0 : 1,
    );
    final metadataLine =
        '${_shortDateFormat.format(session.dateTime)} · '
        '${session.activityType.displayName} · '
        '$distanceLabel ${units.distanceUnit} · '
        '${session.duration.inMinutes} min';

    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/post_session_story_screen',
        title: 'Post Session Story',
        builder: (context) => PostSessionStoryScreen(
          label: summary.label,
          headline: summary.meaningHeadline,
          meaningBody: summary.meaningBody,
          tomorrowHeadline: summary.tomorrowHeadline,
          tomorrowBody: summary.tomorrowBody,
          carryoverLabel: summary.carryoverLabel,
          recoveryLabel: summary.recoveryLabel,
          keySignals: summary.keySignals,
          metadataLine: metadataLine,
        ),
      ),
    );
  }

  Future<void> _deleteSession(TrainingSession session) async {
    final messenger = ScaffoldMessenger.of(context);
    final deletedMsg = 'Activity deleted'.tr(context);
    final undoLabel = 'Undo'.tr(context);
    final confirmed = await CyraModal.showActionSheet<bool>(
      context: context,
      title: 'Delete Training Session?'.tr(),
      message:
          'This will permanently remove this session and update your training load.'
              .tr(),
      actions: [
        CyraActionSheetItem<bool>(
          label: 'Delete'.tr(),
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
          value: true,
        ),
      ],
    );
    if (confirmed == true) {
      HapticService.medium();
      final sessionId = session.id;

      setState(() {
        _sessions.removeWhere((s) => s.id == sessionId);
        _allSessions.removeWhere((s) => s.id == sessionId);
      });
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
              if (mounted) {
                setState(() {
                  if (!_sessions.any((s) => s.id == sessionId)) {
                    _sessions.add(session);
                    _sessions.sort((a, b) => b.dateTime.compareTo(a.dateTime));
                  }
                  if (!_allSessions.any((s) => s.id == sessionId)) {
                    _allSessions.add(session);
                    _allSessions.sort(
                      (a, b) => b.dateTime.compareTo(a.dateTime),
                    );
                  }
                });
              }
            },
          ),
        ),
      );
      unawaited(
        controller.closed.then((reason) {
          TrainingService.pendingDeleteSessionIds.remove(sessionId);
          if (!undone && reason != SnackBarClosedReason.action) {
            unawaited(_trainingService.deleteTrainingSession(sessionId));
          }
        }),
      );
    }
  }

  String _formatPace(TrainingSession s) {
    final avgPaceMin = s.averagePaceMinutesPerKm;
    if (avgPaceMin != null && avgPaceMin > 0) {
      return RunCyraFormatters.formatPaceSeconds(avgPaceMin * 60.0);
    }
    if (s.distance > 0) {
      return RunCyraFormatters.formatPaceSeconds(
        s.duration.inSeconds / s.distance,
      );
    }
    return '--:--';
  }

  IconData _getActivityIcon(ActivityType type) {
    if (type.isCyclingLike) {
      return Icons.directions_bike_rounded;
    }
    if (type == ActivityType.swimming) {
      return Icons.pool_rounded;
    }
    if (type == ActivityType.strengthTraining || type == ActivityType.workout) {
      return Icons.fitness_center_rounded;
    }
    if (type == ActivityType.hiking) {
      return Icons.hiking_rounded;
    }
    if (type == ActivityType.walking) {
      return Icons.directions_walk_rounded;
    }
    return Icons.directions_run_rounded;
  }

  Widget _buildSessionCard(TrainingSession session) {
    final dur = session.duration;
    final durStr = _formatDuration(dur);
    final paceStr = _formatPace(session);
    final List<Challenge> streakChallenges = _getStreakChallenges();
    final hasStreak = streakChallenges.isNotEmpty;
    final zoneColor = _getZoneColor(session.heartRateZone);
    final hasHr =
        session.averageHeartRate != null && session.averageHeartRate! > 0;

    String? shoeName;
    if (session.equipmentId != null && _profile != null) {
      shoeName = _profile!.equipment
          .firstWhereOrNull((e) => e.id == session.equipmentId)
          ?.name;
    }

    final cardKey = GlobalKey();
    final menuActions = <CyraContextMenuAction>[
      CyraContextMenuAction(
        label: 'Workout Details'.tr(),
        icon: Icons.analytics_rounded,
        onTap: () => _openSessionDetail(session),
      ),
      CyraContextMenuAction(
        label: 'Edit Session'.tr(),
        icon: Icons.edit_rounded,
        onTap: () => _editSession(session),
      ),
      CyraContextMenuAction(
        label: 'Share Story'.tr(),
        icon: Icons.ios_share_rounded,
        onTap: () => _openPostSessionStoryFor(session),
      ),
      CyraContextMenuAction(
        label: 'Delete'.tr(),
        icon: Icons.delete_outline_rounded,
        isDestructive: true,
        onTap: () => _deleteSession(session),
      ),
    ];

    return Builder(
      builder: (cardContext) {
        final surface = TopLitSurface(
          key: cardKey,
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          onTap: () => _openSessionDetail(session),
          onLongPress: () => CyraContextMenu.show(
            cardContext,
            targetKey: cardKey,
            actions: menuActions,
            preview: TopLitSurface(
              borderRadius: 20,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        _getActivityIcon(session.activityType),
                        size: 19,
                        color: zoneColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          session.activityType.displayName.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                children: [
                  LightSurfaceTintedIconBox(
                    icon: _getActivityIcon(session.activityType),
                    accent: zoneColor,
                    surface: AppTheme.shellSurface,
                    tintAlpha: 0.15,
                    size: 38,
                    iconSize: 19,
                    borderRadius: 12,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.displayTitle,
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontWeight: FontWeight.w700,
                            fontSize: 15.5,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              _timeFormat.format(session.dateTime),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              '•',
                              style: TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 10,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _numericDateFormat.format(session.dateTime),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_pbSessionIds.contains(session.id)) ...[
                    const SizedBox(width: 6),
                    const LightSurfaceAccentPill(
                      label: 'PB',
                      accent: Color(0xFFFFD60A),
                      surface: AppTheme.shellSurface,
                      tintAlpha: 0.16,
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      borderRadius: 7,
                      showBorder: true,
                      textStyle: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  // Zone Badge Pill
                  LightSurfaceAccentPill(
                    label:
                        'Z${session.heartRateZone} ${_getZoneName(session.heartRateZone)}',
                    accent: zoneColor,
                    surface: AppTheme.shellSurface,
                    tintAlpha: 0.14,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    borderRadius: 8,
                    showBorder: true,
                    textStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF8E8E93),
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Sparkline Telemetry Strip + Mini Route Silhouette
              Row(
                children: [
                  Expanded(
                    child: _WorkoutSparkline(
                      session: session,
                      accentColor: zoneColor,
                    ),
                  ),
                  if (session.route != null && session.route!.length >= 2) ...[
                    const SizedBox(width: 10),
                    MiniRouteSilhouette(
                      route: session.route!,
                      accentColor: zoneColor,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),

              // High-density 2x2 Bento Sub-grid
              Row(
                children: [
                  Expanded(
                    child: _buildBentoCell(
                      label: 'DISTANCE & TIME'.tr(context),
                      mainValue: UnitPreferencesService.instance.formatDistance(
                        session.distance,
                        decimals:
                            UnitPreferencesService.instance
                                    .distanceInPreferredUnit(
                                      session.distance,
                                    ) >=
                                10
                            ? 1
                            : 2,
                      ),
                      subValue: durStr,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildBentoCell(
                      label:
                          (session.activityType.isCyclingLike
                                  ? 'SPEED'
                                  : 'PACE')
                              .tr(context),
                      mainValue: session.activityType.isCyclingLike
                          ? (session.avgSpeed != null && session.avgSpeed! > 0
                                ? '${UnitPreferencesService.instance.speedInPreferredUnit(session.avgSpeed!).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}'
                                : (session.distance > 0 &&
                                          session.duration.inSeconds > 0
                                      ? '${UnitPreferencesService.instance.speedInPreferredUnit(session.distance / (session.duration.inSeconds / 3600.0)).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}'
                                      : '—'))
                          : '$paceStr /${UnitPreferencesService.instance.isImperial ? 'mi' : 'km'}',
                      subValue:
                          session.elevationGain != null &&
                              session.elevationGain! > 0
                          ? '+{m} m elevation gain'.trWith({
                              'm': session.elevationGain!.round(),
                            }, context)
                          : 'Flat terrain'.tr(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildBentoCell(
                      label: (hasHr ? 'HEART RATE & LOAD' : 'PERCEIVED EFFORT')
                          .tr(context),
                      mainValue: hasHr
                          ? '${session.averageHeartRate!.round()} bpm'
                          : (session.perceivedExertion > 0
                                ? '${session.perceivedExertion}/10 RPE'
                                : '—'),
                      subValue:
                          session.maxHeartRate != null &&
                              session.maxHeartRate! > 0
                          ? 'Max ${session.maxHeartRate!.round()} bpm'
                          : (session.perceivedExertion > 0
                                ? 'Effort {rpe}/10'.trWith({
                                    'rpe': session.perceivedExertion,
                                  }, context)
                                : 'No HR sensor'.tr(context)),
                      mainColor: hasHr
                          ? null
                          : (session.perceivedExertion > 0
                                ? _getEffortColor(session.perceivedExertion)
                                : null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildBentoCell(
                      label: 'GEAR & TYPE'.tr(context),
                      mainValue:
                          shoeName ??
                          (session.isRace ? 'Race' : 'Workout').tr(context),
                      mainGlyph: shoeName != null
                          ? IconlyGlyph.shoe
                          : (session.isRace ? IconlyGlyph.trophy : null),
                      subValue: session.isRace
                          ? 'All-out race'.tr(context)
                          : (session.trainingTag != null
                                ? '#${session.trainingTag}'
                                : 'Regular workout'.tr(context)),
                    ),
                  ),
                ],
              ),

              if (session.resolvedTrainingTag != null ||
                  hasStreak ||
                  session.isRace) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (session.resolvedTrainingTag != null) ...[
                      _buildTrainingTagChip(session.resolvedTrainingTag!),
                      const SizedBox(width: 8),
                    ],
                    if (session.isRace) ...[
                      LightSurfaceAccentPill(
                        label: '🏁 {label}'.trWith({
                          'label': 'Race'.tr(context),
                        }, context),
                        accent: const Color(0xFFFFD60A),
                        surface: AppTheme.shellSurface,
                        tintAlpha: 0.15,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        borderRadius: 6,
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (hasStreak)
                      Wrap(
                        spacing: 2,
                        children: List.generate(
                          streakChallenges.length,
                          (i) => const Icon(
                            Icons.local_fire_department_rounded,
                            size: 14,
                            color: AppTheme.accessibleAmber,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: surface,
        );
      },
    );
  }

  Widget _buildBentoCell({
    required String label,
    required String mainValue,
    required String subValue,
    Color? mainColor,
    IconlyGlyph? mainGlyph,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(14),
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
              color: AppTheme.shellMuted,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mainGlyph != null) ...[
                IconlyIcon(
                  glyph: mainGlyph,
                  style: IconlyStyle.bulk,
                  size: 14,
                  color: mainColor ?? const Color(0xFFE86A42),
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  mainValue,
                  style: TextStyle(
                    color: mainColor ?? AppTheme.shellText,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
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

  String _getZoneName(int zone) {
    switch (zone) {
      case 1:
        return 'Recovery'.tr(context);
      case 2:
        return 'Aerobic'.tr(context);
      case 3:
        return 'Tempo'.tr(context);
      case 4:
        return 'Threshold'.tr(context);
      case 5:
        return 'VO2max';
      default:
        return 'Base'.tr(context);
    }
  }

  Widget _buildTrainingTagChip(String text) {
    return CyraBadge(
      label: text,
      icon: Icons.label_rounded,
      variant: CyraBadgeVariant.subtle,
      accent: AppTheme.cyanAccent,
    );
  }

  Color _getEffortColor(int effort) {
    if (effort <= 3) return const Color(0xFF30D158);
    if (effort <= 6) return const Color(0xFFFF9F0A);
    return const Color(0xFFFF453A);
  }

  Color _getZoneColor(int zone) {
    switch (zone) {
      case 1:
        return const Color(0xFF38BDF8);
      case 2:
        return const Color(0xFF30D158);
      case 3:
        return const Color(0xFFFFD60A);
      case 4:
        return const Color(0xFFFF9F0A);
      case 5:
        return const Color(0xFFFF453A);
      default:
        return const Color(0xFF8E8E93);
    }
  }
}

class _EditVolumeGoalSheet extends StatefulWidget {
  const _EditVolumeGoalSheet({
    required this.isMonthly,
    required this.initialGoalKm,
    required this.onSaved,
  });

  final bool isMonthly;
  final double? initialGoalKm;
  final Future<void> Function(double? km) onSaved;

  @override
  State<_EditVolumeGoalSheet> createState() => _EditVolumeGoalSheetState();
}

class _EditVolumeGoalSheetState extends State<_EditVolumeGoalSheet> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  String? _errorText;
  bool _saving = false;

  List<double> get _presets => widget.isMonthly
      ? const <double>[100, 150, 200, 250]
      : const <double>[25, 40, 60, 80];

  @override
  void initState() {
    super.initState();
    final units = UnitPreferencesService.instance;
    final initialKm = widget.initialGoalKm;
    final initialDisplay = initialKm == null
        ? null
        : units.distanceInPreferredUnit(initialKm);
    _controller = TextEditingController(
      text: initialDisplay == null
          ? ''
          : (initialDisplay == initialDisplay.roundToDouble()
                ? initialDisplay.toStringAsFixed(0)
                : initialDisplay.toStringAsFixed(1)),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit(double? value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSaved(value);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final primaryText = isDark ? Colors.white : const Color(0xFF111827);
    final secondaryText = isDark
        ? Colors.white.withValues(alpha: 0.65)
        : const Color(0xFF6B7280);
    final chipBg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFF3F4F6);

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom +
            20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: secondaryText.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                (widget.isMonthly
                        ? 'Monthly volume goal'
                        : 'Weekly volume goal')
                    .tr(context),
                style: TextStyle(
                  color: primaryText,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              (widget.isMonthly
                      ? 'Track ongoing mileage progress against the month pace.'
                      : 'Goal appears in the weekly overview and WidgetKit card.')
                  .tr(context),
              style: TextStyle(color: secondaryText, fontSize: 13.5),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _presets.map((km) {
                final label = RunCyraFormatters.formatDistanceKm(
                  km,
                  decimals: 0,
                );
                return ActionChip(
                  backgroundColor: chipBg,
                  side: BorderSide(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                  ),
                  label: Text(
                    label,
                    style: TextStyle(
                      color: primaryText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () {
                    final display = UnitPreferencesService.instance
                        .distanceInPreferredUnit(km);
                    _controller.text = display.toStringAsFixed(0);
                    setState(() => _errorText = null);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              focusNode: _focusNode,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              style: TextStyle(
                color: primaryText,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                labelText: 'Target distance ({unit})'.trWith({
                  'unit': UnitPreferencesService.instance.distanceUnit,
                }, context),
                errorText: _errorText,
                suffixText: UnitPreferencesService.instance.distanceUnit,
                filled: true,
                fillColor: chipBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFFB91C1C),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                if (widget.initialGoalKm != null) ...[
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (dlgCtx) => AlertDialog(
                                scrollable: true,
                                title: Text('Delete goal?'.tr(context)),
                                content: Text(
                                  'Are you sure you want to remove the saved volume goal?'
                                      .tr(context),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dlgCtx, false),
                                    child: Text('Cancel'.tr()),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dlgCtx, true),
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFFB91C1C),
                                    ),
                                    child: Text('Delete goal'.tr(context)),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true && mounted) {
                              _submit(null);
                            }
                          },
                    child: Text(
                      'Delete goal'.tr(context),
                      style: const TextStyle(color: Color(0xFFB91C1C)),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF38BDF8),
                      foregroundColor: const Color(0xFF0B1120),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withDualContrastFocus(),
                    onPressed: _saving
                        ? null
                        : () {
                            final unit =
                                UnitPreferencesService.instance.distanceUnit;
                            final fieldLabel = 'Target distance ({unit})'
                                .trWith({'unit': unit}, context);
                            final err = NumericFormValidators.positiveDecimal(
                              _controller.text,
                              fieldLabel: fieldLabel,
                              unit: unit,
                              context: context,
                            );
                            if (err != null) {
                              setState(() => _errorText = err);
                              NumericFormValidators.reportError(
                                context,
                                err,
                                focusNode: _focusNode,
                              );
                              return;
                            }
                            final parsed = NumericFormValidators.parseDecimal(
                              _controller.text,
                            )!;
                            _submit(
                              UnitPreferencesService.instance.distanceToKm(
                                parsed,
                              ),
                            );
                          },
                    child: Text(
                      (_saving ? 'Saving...' : 'Save goal').tr(context),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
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
}

/// Lightweight Sparkline Telemetry Painter for Workout Bento Cards
class _WorkoutSparkline extends StatelessWidget {
  final TrainingSession session;
  final Color accentColor;

  const _WorkoutSparkline({required this.session, required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      width: double.infinity,
      child: Semantics(
        image: true,
        label: 'Workout intensity sparkline',
        child: ExcludeSemantics(
          child: CustomPaint(
            painter: _WorkoutSparklinePainter(
              session: session,
              accentColor: accentColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkoutSparklinePainter extends CustomPainter {
  final TrainingSession session;
  final Color accentColor;

  _WorkoutSparklinePainter({required this.session, required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    List<double> points = [];
    if (session.heartRateBySecond != null &&
        session.heartRateBySecond!.isNotEmpty) {
      final hrs = session.heartRateBySecond!;
      final step = math.max(1, hrs.length ~/ 24);
      for (int i = 0; i < hrs.length; i += step) {
        points.add(hrs[i]);
      }
    } else if (session.elevationBySecond != null &&
        session.elevationBySecond!.isNotEmpty) {
      final elevs = session.elevationBySecond!;
      final step = math.max(1, elevs.length ~/ 24);
      for (int i = 0; i < elevs.length; i += step) {
        points.add(elevs[i]);
      }
    } else {
      final n = 16;
      final base = 130.0 + session.heartRateZone * 10.0;
      for (int i = 0; i < n; i++) {
        final fraction = i / (n - 1);
        final curve =
            math.sin(fraction * math.pi) * 12.0 +
            math.cos(fraction * math.pi * 3) * 4.0;
        points.add(base + curve);
      }
    }

    if (points.length < 2) return;

    final minVal = points.reduce(math.min);
    final maxVal = points.reduce(math.max);
    final range = (maxVal - minVal) <= 0.001 ? 1.0 : (maxVal - minVal);

    final path = Path();
    final fillPath = Path();

    for (int i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * size.width;
      final normalized = (points[i] - minVal) / range;
      final y = size.height - (normalized * (size.height - 4) + 2);

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
        accentColor.withValues(alpha: 0.18),
        accentColor.withValues(alpha: 0.0),
      ]);
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = accentColor.withValues(alpha: 0.75)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _WorkoutSparklinePainter oldDelegate) {
    return oldDelegate.session.id != session.id ||
        oldDelegate.accentColor != accentColor;
  }
}

bool _isDuplicateActivity(ParsedActivity activity, TrainingSession existing) {
  final timeDiff = existing.dateTime.difference(activity.date).inSeconds.abs();
  if (timeDiff > 60) return false;
  final maxDist = existing.distance > activity.distanceKm
      ? existing.distance
      : activity.distanceKm;
  if (maxDist <= 0) return true;
  return ((existing.distance - activity.distanceKm).abs() / maxDist) <= 0.02;
}

class _ImportPreviewSheet extends StatefulWidget {
  final List<ParsedActivity> activities;
  final List<TrainingSession> existingSessions;
  final Function(List<ParsedActivity>) onImport;

  const _ImportPreviewSheet({
    required this.activities,
    required this.existingSessions,
    required this.onImport,
  });

  @override
  State<_ImportPreviewSheet> createState() => _ImportPreviewSheetState();
}

class _ImportPreviewSheetState extends State<_ImportPreviewSheet> {
  late Set<int> _selectedIndices;
  late Set<int> _duplicateIndices;

  @override
  void initState() {
    super.initState();
    _duplicateIndices = {};
    // Select all by default except manual-entry and duplicate activities
    _selectedIndices = {};
    for (int i = 0; i < widget.activities.length; i++) {
      final activity = widget.activities[i];
      final isDuplicate = widget.existingSessions.any(
        (existing) => _isDuplicateActivity(activity, existing),
      );
      if (isDuplicate) {
        _duplicateIndices.add(i);
      }
      if (!activity.requiresManualEntry && !isDuplicate) {
        _selectedIndices.add(i);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 40),
      decoration: BoxDecoration(
        color: const Color(0xFF07111E),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 28,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.file_download, color: Color(0xFFF97316)),
                    const SizedBox(width: 12),
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Import Activities'.tr(),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const Spacer(),
                    CyraBadge(
                      label:
                          '${_selectedIndices.length}/${widget.activities.length}',
                      variant: CyraBadgeVariant.subtle,
                      accent: const Color(0xFFF97316),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Select activities to import'.tr(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: (widget.activities.length * 82.0).clamp(
                    0.0,
                    MediaQuery.sizeOf(context).height * 0.4,
                  ),
                  child: ListView.builder(
                    itemCount: widget.activities.length,
                    itemBuilder: (context, index) {
                      final activity = widget.activities[index];
                      final isSelected = _selectedIndices.contains(index);

                      return CyraFocusableTap(
                        selected: isSelected,
                        onTap: () {
                          HapticService.selection();
                          setState(() {
                            if (isSelected) {
                              _selectedIndices.remove(index);
                            } else {
                              _selectedIndices.add(index);
                            }
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(
                                    0xFFF97316,
                                  ).withValues(alpha: 0.12)
                                : const Color(0xFF09111D),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFFF97316)
                                  : Colors.white.withValues(alpha: 0.08),
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isSelected
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                color: isSelected
                                    ? const Color(0xFFF97316)
                                    : Colors.white.withValues(alpha: 0.3),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            activity.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                              fontSize: 14,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (_duplicateIndices.contains(
                                          index,
                                        )) ...[
                                          const SizedBox(width: 6),
                                          CyraBadge(
                                            label: 'Duplicate'.tr(),
                                            variant: CyraBadgeVariant.outline,
                                            accent: const Color(0xFF94A3B8),
                                          ),
                                        ],
                                        if (activity.requiresManualEntry) ...[
                                          const SizedBox(width: 6),
                                          CyraBadge(
                                            label: 'Manual'.tr(),
                                            variant: CyraBadgeVariant.outline,
                                            accent: const Color(0xFFF59E0B),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_TrainingLogScreenState._shortDateFormat.format(activity.date)} • ${UnitPreferencesService.instance.formatDistance(activity.distanceKm, decimals: 2)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.white.withValues(
                                          alpha: 0.55,
                                        ),
                                        fontFeatures: const [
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
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
                CyraButton(
                  label: _selectedIndices.isEmpty
                      ? 'Select activities'.tr()
                      : 'Import {n} activities'.trWith({
                          'n': _selectedIndices.length,
                        }),
                  accent: const Color(0xFFF97316),
                  expand: true,
                  onPressed: _selectedIndices.isEmpty
                      ? null
                      : () {
                          HapticService.success();
                          final selected = _selectedIndices
                              .map((i) => widget.activities[i])
                              .toList();
                          widget.onImport(selected);
                        },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
