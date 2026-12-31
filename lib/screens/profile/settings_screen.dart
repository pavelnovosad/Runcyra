import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../utils/safe_url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../services/audio/ai_pace_audio_coach_service.dart';
import '../../services/notifications/local_notification_service.dart';
import '../../services/notifications/notification_preferences_service.dart';
import '../../services/push_notification_handler.dart';
import '../../services/strava/strava_auth_service.dart';
import '../../services/garmin/garmin_auth_service.dart';
import '../../services/app_refresh_service.dart';
import '../../services/strava/strava_service.dart';
import '../../services/garmin/garmin_service.dart';
import '../../services/aws/aws_auth_service.dart';
import '../../services/aws/aws_backup_service.dart';
import '../../services/aws/aws_config.dart';
import '../../services/sync/activity_sync_service.dart';
import '../../services/wellness/platform_health_reader.dart';
import '../../services/wellness/wellness_service.dart';
import '../../services/training/training_service.dart';
import '../../services/offline/offline_mode_service.dart';
import '../../services/security/guarded_oauth_link_bus.dart';
import '../../services/security/app_security_service.dart';
import '../../services/offline/offline_mutation_queue.dart';
import '../../services/payment/payment_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/haptic_service.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/performance/graphics_quality_service.dart';
import '../../widgets/game/stadium_guide_dialog.dart';
import 'privacy_policy_screen.dart';
import 'terms_of_service_screen.dart';
import 'data_privacy_screen.dart';
import 'help_center_screen.dart';
import 'user_context_screen.dart';
import 'system_health_screen.dart';
import '../../models/user_profile.dart';
import '../../services/monetization/monetization_service.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/auth/apple_google_sign_in_card.dart';
import '../../widgets/privacy/privacy_zone_config_tile.dart';
import '../../services/native/watch_connectivity_service.dart';
import '../../services/native/widgetkit_sync_service.dart';
import '../../services/api/api_config.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final StravaAuthService _stravaAuthService = StravaAuthService.instance;
  late final StravaService _stravaService;
  final GarminAuthService _garminAuthService = GarminAuthService.instance;
  late final GarminService _garminService;
  late final ActivitySyncService _activitySyncService;
  final AwsAuthService _authService = AwsAuthService.instance;
  final AwsBackupService _backupService = AwsBackupService.instance;
  StreamSubscription<Uri>? _deepLinkSubscription;
  bool _isLoading = true;
  bool _isConnecting = false;
  bool _isDisconnecting = false;
  bool _isGarminConnecting = false;
  bool _isGarminDisconnecting = false;
  bool _isGarminDialogOpen = false;
  bool _isAppleHealthConnected = false;
  bool _isHealthConnecting = false;
  bool _isHealthDisconnecting = false;
  bool _isSyncingHealth = false;
  bool _isSyncingStrava = false;
  bool _isSyncingGarmin = false;
  DateTime? _appleHealthLastSyncedAt;
  DateTime? _stravaLastSyncedAt;
  DateTime? _garminLastSyncedAt;
  String? _stravaLastSyncError;
  bool _autoWriteWorkoutsToHealth = true;
  bool _enable3DBackground = true;
  WatchConnectionStatus _watchStatus =
      const WatchConnectionStatus.unavailable();
  bool _isSyncingWatch = false;
  bool _voiceCoachEnabled = AiPaceAudioCoachService.instance.isEnabled;
  String? _voiceCoachLanguageOverride =
      AiPaceAudioCoachService.instance.languageOverrideCode;
  bool _voiceCoachSplitsEnabled =
      AiPaceAudioCoachService.instance.splitAnnouncementsEnabled;
  bool _voiceCoachPaceCorrectionsEnabled =
      AiPaceAudioCoachService.instance.paceCorrectionsEnabled;
  double _voiceCoachVolume = AiPaceAudioCoachService.instance.volume;
  bool _notifPermissionGranted = false;
  bool _notifTrainingEnabled =
      NotificationPreferencesService.instance.trainingRemindersEnabled;
  bool _notifPlanAdaptEnabled =
      NotificationPreferencesService.instance.planAdaptationsEnabled;
  bool _notifWeeklySummaryEnabled =
      NotificationPreferencesService.instance.weeklySummaryEnabled;
  int _notifReminderHour = NotificationPreferencesService.instance.reminderHour;
  int _notifReminderMinute =
      NotificationPreferencesService.instance.reminderMinute;
  bool _notifQuietHoursEnabled =
      NotificationPreferencesService.instance.quietHoursEnabled;
  int _notifQuietStartHour =
      NotificationPreferencesService.instance.quietStartHour;
  int _notifQuietEndHour = NotificationPreferencesService.instance.quietEndHour;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _searchQuery = '';
  String _normalizedQuery = '';
  static const Map<int, String> _diacriticFold = <int, String>{
    0x00E1: 'a',
    0x00C1: 'a',
    0x00E9: 'e',
    0x00C9: 'e',
    0x011B: 'e',
    0x011A: 'e',
    0x00ED: 'i',
    0x00CD: 'i',
    0x00F3: 'o',
    0x00D3: 'o',
    0x00FA: 'u',
    0x00DA: 'u',
    0x016F: 'u',
    0x016E: 'u',
    0x00FD: 'y',
    0x00DD: 'y',
    0x017E: 'z',
    0x017D: 'z',
    0x0161: 's',
    0x0160: 's',
    0x010D: 'c',
    0x010C: 'c',
    0x0159: 'r',
    0x0158: 'r',
    0x010F: 'd',
    0x010E: 'd',
    0x0165: 't',
    0x0164: 't',
    0x0148: 'n',
    0x0147: 'n',
  };
  static final Map<String, String> _normalizedKeywordCache = <String, String>{};

  @override
  void initState() {
    super.initState();
    _stravaService = StravaService(_stravaAuthService);
    _garminService = GarminService.instance;
    _activitySyncService = ActivitySyncService(
      authService: _stravaAuthService,
      stravaService: _stravaService,
      trainingService: TrainingService(),
    );
    _initAuth();
    _setupDeepLinkListener();
  }

  Future<void> _initAuth() async {
    try {
      final watchStatusFuture = defaultTargetPlatform == TargetPlatform.iOS
          ? WatchConnectivityService.instance.getStatus()
          : Future<WatchConnectionStatus>.value(
              const WatchConnectionStatus.unavailable(),
            );
      final results = await Future.wait([
        _stravaAuthService.init(),
        _garminAuthService.init(),
        _authService.init(),
        PlatformHealthReader.instance.hasPlatformAccess(),
        PlatformHealthReader.instance.isAutoWriteWorkoutsEnabled(),
        watchStatusFuture,
        SharedPreferences.getInstance(),
        AiPaceAudioCoachService.instance.loadPreferences(
          appLocaleCode: AppLocaleController.instance.currentCode,
        ),
        _activitySyncService.loadLastSyncedAt(),
        NotificationPreferencesService.instance.ensureLoaded(),
        LocalNotificationService.instance.checkPermissions(),
      ]);
      final healthConnected = results[3] as bool;
      final autoWriteWorkouts = results[4] as bool;
      final watchStatus = results[5] as WatchConnectionStatus;
      final prefs = results[6] as SharedPreferences;
      final stravaLastSynced = results[8] as DateTime?;
      final notifPermissionGranted = results[10] as bool;
      final notifPrefs = NotificationPreferencesService.instance;
      final appleHealthLastRaw = prefs.getString('apple_health_last_synced_at');
      final garminLastRaw = prefs.getString('garmin_last_synced_at');
      if (mounted) {
        setState(() {
          _isAppleHealthConnected = healthConnected;
          _autoWriteWorkoutsToHealth = autoWriteWorkouts;
          _watchStatus = watchStatus;
          _voiceCoachEnabled = AiPaceAudioCoachService.instance.isEnabled;
          _voiceCoachLanguageOverride =
              AiPaceAudioCoachService.instance.languageOverrideCode;
          _voiceCoachSplitsEnabled =
              AiPaceAudioCoachService.instance.splitAnnouncementsEnabled;
          _voiceCoachPaceCorrectionsEnabled =
              AiPaceAudioCoachService.instance.paceCorrectionsEnabled;
          _voiceCoachVolume = AiPaceAudioCoachService.instance.volume;
          _notifPermissionGranted = notifPermissionGranted;
          _notifTrainingEnabled = notifPrefs.trainingRemindersEnabled;
          _notifPlanAdaptEnabled = notifPrefs.planAdaptationsEnabled;
          _notifWeeklySummaryEnabled = notifPrefs.weeklySummaryEnabled;
          _notifReminderHour = notifPrefs.reminderHour;
          _notifReminderMinute = notifPrefs.reminderMinute;
          _notifQuietHoursEnabled = notifPrefs.quietHoursEnabled;
          _notifQuietStartHour = notifPrefs.quietStartHour;
          _notifQuietEndHour = notifPrefs.quietEndHour;
          _enable3DBackground = prefs.getBool('enable_3d_background') ?? true;
          _appleHealthLastSyncedAt = appleHealthLastRaw == null
              ? null
              : DateTime.tryParse(appleHealthLastRaw);
          _stravaLastSyncedAt = stravaLastSynced;
          _garminLastSyncedAt = garminLastRaw == null
              ? null
              : DateTime.tryParse(garminLastRaw);
          _stravaLastSyncError = _activitySyncService.lastSyncError.value;
        });
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Settings initialization failed: $error');
      }
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _syncAppleWatch() async {
    if (_isSyncingWatch) return;
    setState(() => _isSyncingWatch = true);
    try {
      await HapticService.selection();
      await WidgetKitSyncService.instance.syncFromLiveData();
      final status = await WatchConnectivityService.instance.getStatus();
      if (!mounted) return;
      setState(() => _watchStatus = status);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Apple Watch synced'.tr(context))));
    } finally {
      if (mounted) {
        setState(() => _isSyncingWatch = false);
      }
    }
  }

  static const String _appleHealthLastSyncedKey = 'apple_health_last_synced_at';
  static const String _garminLastSyncedKey = 'garmin_last_synced_at';

  String _formatLastSynced(DateTime? dt, BuildContext context) {
    if (dt == null) return 'Not synced yet'.tr(context);
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return 'Last synced {time}'.trWith({'time': '$hh:$mm'}, context);
  }

  Future<void> _syncAppleHealthManually() async {
    if (_isSyncingHealth) return;
    setState(() => _isSyncingHealth = true);
    final messenger = ScaffoldMessenger.of(context);
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final serviceName = isIos ? 'Apple Health' : 'Health Connect';
    final successMsg = '{service} synced'.trWith({
      'service': serviceName,
    }, context);
    try {
      await HapticService.selection();
      await WellnessService.instance.getSnapshot(forceRefresh: true);
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_appleHealthLastSyncedKey, now.toIso8601String());
      AppRefreshService.instance.bump(
        domains: const {RefreshDomain.wellness, RefreshDomain.sleep},
      );
      if (!mounted) return;
      setState(() => _appleHealthLastSyncedAt = now);
      messenger.showSnackBar(
        SnackBar(
          content: Text(successMsg),
          backgroundColor: AppTheme.accessibleGreen,
        ),
      );
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '{service} sync failed: {error}'.trWith({
                'service': serviceName,
                'error': e.toString(),
              }, context),
            ),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncingHealth = false);
      }
    }
  }

  Future<void> _syncStravaManually() async {
    if (_isSyncingStrava) return;
    setState(() => _isSyncingStrava = true);
    final messenger = ScaffoldMessenger.of(context);
    final syncedLabel = 'Strava synced: {count} new activities';
    try {
      await HapticService.selection();
      try {
        await _stravaService.triggerSync();
      } catch (_) {
        // Proceed with local incremental fetch if triggerSync is throttled.
      }
      final result = await _activitySyncService.syncActivitiesToLocal(
        rethrowOnError: true,
      );
      AppRefreshService.instance.bump(domains: const {RefreshDomain.training});
      if (!mounted) return;
      setState(() {
        _stravaLastSyncedAt =
            _activitySyncService.lastSyncedAt.value ?? DateTime.now();
        _stravaLastSyncError = null;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            syncedLabel.trWith({'count': '${result.importedCount}'}, context),
          ),
          backgroundColor: AppTheme.accessibleGreen,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _stravaLastSyncError =
              _activitySyncService.lastSyncError.value ?? e.toString();
        });
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Strava sync failed: {error}'.trWith({
                'error': _stravaLastSyncError ?? e.toString(),
              }, context),
            ),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncingStrava = false);
      }
    }
  }

  Future<void> _syncGarminManually() async {
    if (_isSyncingGarmin) return;
    setState(() => _isSyncingGarmin = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await HapticService.selection();
      final importedCount = await _garminService.triggerSync();
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_garminLastSyncedKey, now.toIso8601String());
      AppRefreshService.instance.bump(
        domains: const {RefreshDomain.training, RefreshDomain.wellness},
      );
      if (!mounted) return;
      setState(() => _garminLastSyncedAt = now);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Garmin synced: {count} activities'.trWith({
              'count': '$importedCount',
            }, context),
          ),
          backgroundColor: AppTheme.accessibleGreen,
        ),
      );
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Garmin sync failed: {error}'.trWith({
                'error': e.toString(),
              }, context),
            ),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncingGarmin = false);
      }
    }
  }

  Widget _buildConnectedWearableTrailing({
    required BuildContext context,
    required bool isSyncing,
    required VoidCallback onSync,
    required VoidCallback onDisconnect,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isSyncing)
          Semantics(
            liveRegion: true,
            label: 'Syncing'.tr(context),
            child: const SizedBox(
              width: 32,
              height: 32,
              child: Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Syncing profile',
                  ),
                ),
              ),
            ),
          )
        else
          IconButton(
            icon: const Icon(
              Icons.sync_rounded,
              color: AppTheme.accessibleBlue,
              size: 20,
            ),
            onPressed: onSync,
            tooltip: 'Sync now'.tr(context),
          ),
        CyraBadge(
          label: 'Active'.tr(context),
          accent: AppTheme.accessibleGreen,
          variant: CyraBadgeVariant.subtle,
        ),
        const SizedBox(width: 4),
        IconButton(
          icon: const Icon(
            Icons.link_off_rounded,
            color: Colors.redAccent,
            size: 20,
          ),
          onPressed: onDisconnect,
          tooltip: 'Disconnect'.tr(context),
        ),
      ],
    );
  }

  // Allowlist mirrors the one in main.dart — must stay in sync.
  static const _validDeepLinkHosts = {
    'aws-auth',
    'garmin-auth',
    'strava-auth',
    'strava-callback',
    'oauth-callback',
  };

  void _setupDeepLinkListener() {
    _deepLinkSubscription = GuardedOAuthLinkBus.instance.stream.listen((uri) {
      if (OfflineModeService.instance.isOfflineMode) return;
      if (uri.scheme == 'https' &&
          uri.host == 'runcyra.com' &&
          uri.path.startsWith('/auth/')) {
        if (uri.path == '/auth/aws/callback') {
          _handleAwsOAuthCallback(uri);
        } else if (uri.path == '/auth/garmin/callback') {
          _handleGarminCallback(uri);
        } else if (uri.path == '/auth/strava/callback') {
          _handleStravaCallback(uri);
        }
        return;
      }

      if (!kDebugMode) return;
      final validScheme = uri.scheme == 'runcyra' || uri.scheme == 'athletics';
      if (!validScheme || !_validDeepLinkHosts.contains(uri.host)) return;

      if (uri.host == 'aws-auth') {
        _handleAwsOAuthCallback(uri);
        return;
      }
      if (uri.host == 'garmin-auth') {
        _handleGarminCallback(uri);
        return;
      }
      // strava-auth, strava-callback, or oauth-callback → Strava flow
      _handleStravaCallback(uri);
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _deepLinkSubscription?.cancel();
    super.dispose();
  }

  String _normalizeSearch(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    final buffer = StringBuffer();
    for (var i = 0; i < trimmed.length; i++) {
      final code = trimmed.codeUnitAt(i);
      final mapped = _diacriticFold[code];
      buffer.write(mapped ?? trimmed[i].toLowerCase());
    }
    return buffer.toString();
  }

  bool _matchesQuery(List<String> keywords) {
    final q = _normalizedQuery;
    if (q.isEmpty) return true;
    return keywords.any((k) {
      final normalized = _normalizedKeywordCache.putIfAbsent(
        k,
        () => _normalizeSearch(k),
      );
      return normalized.contains(q);
    });
  }

  void _onSettingsSearchChanged(String val) {
    _searchDebounce?.cancel();
    if (val.isEmpty) {
      setState(() {
        _searchQuery = '';
        _normalizedQuery = '';
      });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = val;
        _normalizedQuery = _normalizeSearch(val);
      });
    });
  }

  Widget _buildSettingsSearchBar() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            color: AppTheme.shellMuted,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: _onSettingsSearchChanged,
              style: const TextStyle(color: AppTheme.shellText, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Search settings...'.tr(context),
                hintText: 'Search settings...'.tr(context),
                hintStyle: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 14,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchController,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Clear filter'.tr(context),
                onPressed: () {
                  _searchDebounce?.cancel();
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _normalizedQuery = '';
                  });
                  unawaited(
                    AccessibilityAnnouncer.announce(
                      context,
                      'Selection cleared'.tr(context),
                    ),
                  );
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppTheme.shellMuted,
                  size: 18,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEcosystemStatusStrip() {
    final items = [
      (label: 'Strava', connected: _stravaAuthService.isConnected),
      (label: 'Garmin', connected: _garminAuthService.isConnected),
      (label: 'Health', connected: _isAppleHealthConnected),
      (
        label: 'Watch',
        connected: _watchStatus.isReachable || _watchStatus.isPaired,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                container: true,
                excludeSemantics: true,
                label:
                    '${items[i].label}: ${items[i].connected ? 'Connected'.tr(context) : 'Disconnected'.tr(context)}',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.shellSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: items[i].connected
                          ? AppTheme.success.withValues(alpha: 0.28)
                          : AppTheme.shellBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        items[i].connected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 13,
                        color: items[i].connected
                            ? AppTheme.success
                            : AppTheme.shellMuted,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          items[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: items[i].connected
                                ? AppTheme.shellText
                                : AppTheme.shellMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleStravaCallback(Uri uri) async {
    if (OfflineModeService.instance.isOfflineMode) return;
    setState(() => _isLoading = true);

    try {
      final success = await _stravaAuthService.handleDeepLink(uri);
      if (success) {
        final importedCount = await _runInitialStravaImport();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.strings.stravaConnectedImported(importedCount),
            ),
            backgroundColor: AppTheme.accessibleGreen,
          ),
        );
        setState(() {
          _stravaLastSyncedAt =
              _activitySyncService.lastSyncedAt.value ?? DateTime.now();
          _stravaLastSyncError = _activitySyncService.lastSyncError.value;
        });
      } else if (mounted) {
        final errorMsg =
            _stravaAuthService.lastError ??
            'Failed to connect to Strava'.tr(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: const Color(0xFFB91C1C),
            duration: const Duration(seconds: 4),
          ),
        );
        _showStravaConnectionErrorDialog(errorMsg);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<int> _runInitialStravaImport() async {
    try {
      await _stravaService.triggerSync();
    } catch (_) {
      // The backend may already be syncing after OAuth callback.
    }

    if (_stravaAuthService.usesDirectStravaToken) {
      final result = await _activitySyncService.syncActivitiesToLocal();
      return result.importedCount + result.replacedCount + result.upgradedCount;
    }

    var importedCount = 0;
    for (var attempt = 0; attempt < 8; attempt++) {
      final result = await _activitySyncService.syncActivitiesToLocal();
      importedCount =
          result.importedCount + result.replacedCount + result.upgradedCount;
      if (importedCount > 0) {
        break;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }

    return importedCount;
  }

  Future<void> _handleAwsOAuthCallback(Uri uri) async {
    if (OfflineModeService.instance.isOfflineMode) return;
    setState(() => _isLoading = true);

    try {
      final success = await _authService.handleOAuthCallback(uri);
      if (success) {
        BackupReconcileResult? reconcileResult;
        try {
          final shouldPreferRestore = await _backupService
              .hasPendingRestoreAfterSignOut();
          reconcileResult = await _backupService.reconcileAfterSignIn(
            preferCloudRestore: shouldPreferRestore,
          );
          if (shouldPreferRestore &&
              reconcileResult.action != 'restore_attempt_failed' &&
              reconcileResult.action != 'newer_cloud_restore_failed') {
            await _backupService.clearPendingRestoreAfterSignOut();
          }
        } catch (backupError) {
          if (kDebugMode) {
            debugPrint('AWS Cloud backup after login failed: $backupError');
          }
        }
        if (reconcileResult?.restored == true) {
          AppRefreshService.instance.bump();
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                reconcileResult?.restored == true
                    ? 'Google connected. Data were restored from AWS Cloud.'
                    : 'Google account is connected to AWS Cloud.',
              ),
              backgroundColor: AppTheme.accessibleGreen,
            ),
          );
          setState(() {});
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Google sign-in could not be completed.'.tr()),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Google sign-in failed: {error}'.trWith({'error': e}),
            ),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _connectStrava() async {
    await _proceedWithRealStravaConnect();
  }

  Future<void> _proceedWithRealStravaConnect() async {
    setState(() => _isConnecting = true);
    final messenger = ScaffoldMessenger.of(context);
    final strings = context.strings;
    final couldNotLaunchUrl = 'Could not launch URL'.tr(context);

    try {
      // Get the OAuth URL with Vercel redirect
      final authUrl = await _stravaAuthService.getConnectUrl();

      final launched = await SafeUrlLauncher.launch(authUrl);
      if (!launched) throw Exception(couldNotLaunchUrl);
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(strings.failedToConnect(e)),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isConnecting = false);
      }
    }
  }

  void _showStravaConnectionErrorDialog(String errorMessage) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309)),
            const SizedBox(width: 8),
            Expanded(child: Text('Strava authorization'.tr(context))),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Could not complete Strava connection. Please check your internet connection and try authorizing again.'
                  .tr(context),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFB91C1C).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFFB91C1C).withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                errorMessage,
                style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.push(
                context,
                cyraPageRoute<void>(
                  routeName: '/help_center_screen',
                  title: 'Help Center',
                  builder: (_) => const HelpCenterScreen(),
                ),
              );
            },
            child: Text('Help Center'.tr(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('OK'.tr(context)),
          ),
        ],
      ),
    );
  }

  Future<void> _disconnectStrava() async {
    final confirmed = await CyraModal.showActionSheet<bool>(
      context: context,
      title: 'Disconnect Strava?'.tr(context),
      message:
          'This will stop syncing activities from Strava. Your existing synced activities will remain in the app.'
              .tr(),
      actions: [
        CyraActionSheetItem<bool>(
          label: 'Disconnect'.tr(context),
          icon: Icons.link_off_rounded,
          isDestructive: true,
          value: true,
        ),
      ],
    );

    if (confirmed != true) return;

    await HapticService.medium();
    setState(() => _isDisconnecting = true);

    try {
      final success = await _stravaAuthService.disconnect();
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Disconnected from Strava'.tr(context)),
            backgroundColor: AppTheme.accessibleGreen,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDisconnecting = false);
      }
    }
  }

  Future<void> _handleGarminCallback(Uri uri) async {
    if (OfflineModeService.instance.isOfflineMode) return;
    setState(() => _isLoading = true);

    try {
      _dismissGarminDialogIfOpen();
      final success = await _garminAuthService.handleDeepLink(uri);
      if (success) {
        final importedCount = await _runInitialGarminImport();
        final now = DateTime.now();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_garminLastSyncedKey, now.toIso8601String());
        if (mounted) {
          setState(() => _garminLastSyncedAt = now);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Garmin Connect connected! Synced: {count} activities.'.trWith({
                  'count': '$importedCount',
                }),
              ),
              backgroundColor: AppTheme.accessibleGreen,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to connect to Garmin Connect.'.tr(context)),
              backgroundColor: const Color(0xFFB91C1C),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to connect to Garmin Connect.'.tr(context)),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<int> _runInitialGarminImport() async {
    try {
      return await _garminService.triggerSync();
    } catch (_) {
      return 0;
    }
  }

  Future<void> _connectGarmin() async {
    setState(() => _isGarminConnecting = true);
    final messenger = ScaffoldMessenger.of(context);
    final couldNotLaunchUrl = 'Could not launch URL'.tr(context);

    try {
      final authUrl = await _garminAuthService.getConnectUrl();
      final launched = await SafeUrlLauncher.launch(authUrl);
      if (!launched) throw Exception(couldNotLaunchUrl);
      if (mounted) _showGarminInstructionsDialog();
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Failed to connect to Garmin Connect.'.tr(context)),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGarminConnecting = false);
      }
    }
  }

  void _showGarminInstructionsDialog() {
    _isGarminDialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('Garmin Connect Authorization'.tr(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '1. Click "Authorize" in the opened Garmin window.'.tr(context),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 8),
            Text(
              '2. Wait for redirect back to the app.'.tr(context),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 8),
            Text(
              '3. Connection will complete automatically.'.tr(context),
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.accessibleGreen,
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF111111),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context),
            child: Text('OK'.tr(context)),
          ),
        ],
      ),
    ).whenComplete(() {
      _isGarminDialogOpen = false;
    });
  }

  void _dismissGarminDialogIfOpen() {
    if (!_isGarminDialogOpen || !mounted) return;
    _isGarminDialogOpen = false;
    final navigator = Navigator.of(context, rootNavigator: true);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  Future<void> _disconnectGarmin() async {
    final confirmed = await CyraModal.showActionSheet<bool>(
      context: context,
      title: 'Disconnect Garmin Connect?'.tr(context),
      message:
          'This will stop automatic activity and wellness data sync from Garmin. Your existing data will remain.'
              .tr(context),
      actions: [
        CyraActionSheetItem<bool>(
          label: 'Disconnect Garmin'.tr(context),
          icon: Icons.link_off_rounded,
          isDestructive: true,
          value: true,
        ),
      ],
    );

    if (confirmed != true) return;

    await HapticService.medium();
    setState(() => _isGarminDisconnecting = true);

    try {
      final success = await _garminAuthService.disconnect();
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Garmin Connect byl odpojen.'),
            backgroundColor: AppTheme.accessibleGreen,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGarminDisconnecting = false);
      }
    }
  }

  Future<void> _connectAppleHealth() async {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final serviceName = isIos ? 'Apple Health' : 'Health Connect';

    final choice = await CyraModal.showActionSheet<String>(
      context: context,
      title: 'Connect {service}'.trWith({'service': serviceName}, context),
      message:
          'Choose a pairing method to sync steps, sleep, HRV, and workouts.'.tr(
            context,
          ),
      actions: [
        CyraActionSheetItem<String>(
          value: 'system',
          label: 'Allow access to {service}'.trWith({
            'service': serviceName,
          }, context),
          icon: Icons.favorite_rounded,
        ),
        CyraActionSheetItem<String>(
          value: 'sandbox',
          label: 'Sandbox test mode'.tr(context),
          icon: Icons.science_rounded,
        ),
      ],
    );

    if (choice == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final sandboxMsg = '{service} connected successfully (Sandbox mode).'
        .trWith({'service': serviceName}, context);
    await HapticService.medium();
    if (!mounted) return;
    setState(() => _isHealthConnecting = true);

    try {
      if (choice == 'sandbox') {
        await PlatformHealthReader.instance.setAuthorized(true);
        if (!mounted) return;
        setState(() => _isAppleHealthConnected = true);
        messenger.showSnackBar(
          SnackBar(
            content: Text(sandboxMsg),
            backgroundColor: AppTheme.accessibleGreen,
          ),
        );
      } else {
        final result = await WellnessService.instance.authorizePlatformSource();
        final hasAccess = await PlatformHealthReader.instance
            .hasPlatformAccess();
        if (!mounted) return;
        setState(() => _isAppleHealthConnected = hasAccess || result.success);
        messenger.showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: (hasAccess || result.success)
                ? AppTheme.accessibleGreen
                : const Color(0xFFB45309),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Error connecting {service}: {error}'.trWith({
                'service': serviceName,
                'error': '$e',
              }, context),
            ),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isHealthConnecting = false);
      }
    }
  }

  Future<void> _disconnectAppleHealth() async {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final serviceName = isIos ? 'Apple Health' : 'Health Connect';

    final confirmed = await CyraModal.showActionSheet<bool>(
      context: context,
      title: 'Disconnect {service}?'.trWith({'service': serviceName}, context),
      message:
          'Stops syncing biometric data and workouts from {service}. Previously stored data in the app will be preserved.'
              .trWith({'service': serviceName}, context),
      actions: [
        CyraActionSheetItem<bool>(
          label: 'Disconnect {service}'.trWith({
            'service': serviceName,
          }, context),
          icon: Icons.link_off_rounded,
          isDestructive: true,
          value: true,
        ),
      ],
    );

    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    await HapticService.medium();
    if (!mounted) return;
    setState(() => _isHealthDisconnecting = true);

    try {
      await PlatformHealthReader.instance.revokeAuthorization();
      if (mounted) {
        setState(() => _isAppleHealthConnected = false);
        messenger.showSnackBar(
          SnackBar(
            content: Text('$serviceName bylo odpojeno.'),
            backgroundColor: AppTheme.accessibleGreen,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isHealthDisconnecting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Settings',
      body: _isLoading
          ? Center(
              child: Semantics(
                liveRegion: true,
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading settings',
                ),
              ),
            )
          : CustomScrollView(
              physics: AppMotion.bouncingScroll,
              slivers: [
                CyraSliverNavigationBar(largeTitle: 'Settings'.tr(context)),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate(
                      _buildFilteredSettingsChildren(context),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  List<Widget> _buildFilteredSettingsChildren(BuildContext context) {
    final showAccount = _matchesQuery([
      'account',
      'ucet',
      'apple',
      'google',
      'sign in',
      'prihlaseni',
      'zaloha',
      'backup',
    ]);
    final showSubscription = _matchesQuery([
      'subscription',
      'predplatne',
      'vip',
      'pro',
      'plus',
      'elite',
      'restore',
      'obnovit',
      'billing',
    ]);
    final showConnected = _matchesQuery([
      'strava',
      'garmin',
      'apple health',
      'watch',
      'hodinky',
      'sync',
      'synchronizace',
      'connected',
      'propojeni',
    ]);
    final showCoaching = _matchesQuery([
      'coach',
      'kouc',
      'ai',
      'profile',
      'profil',
      'context',
      'kontext',
    ]);
    final showTutorial = _matchesQuery([
      'tutorial',
      'guide',
      'pruvodce',
      'olympic',
      'onboarding',
      'napoveda',
    ]);
    final showLanguage = _matchesQuery([
      'language',
      'jazyk',
      'cestina',
      'english',
      'locale',
    ]);
    final showAudioCoach = _matchesQuery([
      'audio',
      'voice',
      'coach',
      'hlas',
      'tts',
      'split',
      'pace',
      'mute',
      'language',
    ]);
    final showNotifications = _matchesQuery([
      'notification',
      'notifikace',
      'reminder',
      'pripominka',
      'quiet',
      'tichy',
      'alert',
      'upozorneni',
    ]);
    final showGraphics = _matchesQuery([
      'graphics',
      'grafika',
      '3d',
      'haptics',
      'haptika',
      'stadium',
      'vykon',
      'performance',
    ]);
    final showOffline = _matchesQuery([
      'offline',
      'network',
      'sit',
      'system',
      'health',
      'diagnostika',
    ]);
    final showPrivacyZone = _matchesQuery([
      'privacy',
      'soukromi',
      'geofencing',
      'safe zone',
      '100m',
      'gps',
      'zona',
    ]);
    final showAbout = _matchesQuery([
      'about',
      'o aplikaci',
      'privacy',
      'soukromi',
      'terms',
      'podminky',
      'data',
      'security',
      'bezpecnost',
    ]);

    final sectionWidgets = <Widget>[
      if (showAccount)
        AppleGoogleSignInCard(
          onSignedIn: () {
            if (mounted) setState(() {});
          },
          onSignedOut: () {
            if (mounted) setState(() {});
          },
        ),
      if (showSubscription) _buildSubscriptionAndVipSection(),
      if (showConnected) _buildConnectedAppsSection(),
      if (showCoaching) _buildCoachingProfileSection(),
      if (showTutorial) _buildTutorialAndComplianceSection(),
      if (showLanguage) _buildLanguageSection(),
      if (showAudioCoach) _buildAudioCoachSection(),
      if (showNotifications) _buildNotificationsSection(),
      if (showGraphics) _buildGraphicsAndHapticsSection(),
      if (showOffline) _buildOfflineModeSection(),
      if (showPrivacyZone)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: PrivacyZoneConfigTile(),
        ),
      if (showAbout) _buildAboutSection(),
    ];

    return <Widget>[
      _buildSettingsSearchBar(),
      Semantics(
        liveRegion: true,
        container: true,
        label: 'Showing all {count}'.trWith({
          'count': '{n} section|{n} sections|{n} sections'.trPlural(
            sectionWidgets.length,
            context,
          ),
        }, context),
        child: const SizedBox(width: double.infinity, height: 0),
      ),
      if (_searchQuery.trim().isEmpty) _buildEcosystemStatusStrip(),
      if (sectionWidgets.isEmpty)
        Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          decoration: BoxDecoration(
            color: AppTheme.shellSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.shellBorder),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.search_off_rounded,
                color: AppTheme.shellMuted,
                size: 28,
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  'No section matches "{query}"'.trWith({
                    'query': _searchQuery,
                  }, context),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () {
                  _searchDebounce?.cancel();
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _normalizedQuery = '';
                  });
                  unawaited(
                    AccessibilityAnnouncer.announce(
                      context,
                      'Selection cleared'.tr(context),
                    ),
                  );
                },
                child: Text(
                  'Clear filter'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.accessibleBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        )
      else
        ...sectionWidgets,
    ];
  }

  Widget _buildSubscriptionAndVipSection() {
    return ValueListenableBuilder<SubscriptionTier>(
      valueListenable: MonetizationService.instance.subscriptionTierNotifier,
      builder: (context, tier, _) {
        final isElite = tier.isElite;
        final isPro = tier.isProOrHigher;
        final isPlus = tier == SubscriptionTier.plus;

        const goldAccent = Color(0xFFA16207);
        const cyanAccent = Color(0xFF0E7490);
        const pinkAccent = Color(0xFFBE185D);

        final tierColor = isElite
            ? cyanAccent
            : (isPro
                  ? goldAccent
                  : (isPlus ? pinkAccent : AppTheme.shellMuted));
        final tierTextColor = AppTheme.ensureContrastOnTint(
          tierColor,
          tierColor,
          AppTheme.shellBackground,
          alpha: 0.15,
          minRatio: 4.5,
        );
        final tierBorderColor = AppTheme.ensureContrast(
          tierColor,
          AppTheme.shellBackground,
          minRatio: 3.0,
        );
        final tierLabel = isElite
            ? 'RUNCYRA ELITE VIP'
            : (isPro
                  ? 'RUNCYRA PRO'
                  : (isPlus ? 'RUNCYRA PLUS' : 'FREE TIER'.tr(context)));

        return CyraGroupedSection(
          header: 'SUBSCRIPTION & VIP MEMBERSHIP'.tr(context),
          headerTrailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: tierColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: tierBorderColor),
            ),
            child: Text(
              tierLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: tierTextColor,
              ),
            ),
          ),
          footer: tier.isPaid
              ? (defaultTargetPlatform == TargetPlatform.iOS
                        ? 'You can change or cancel your subscription anytime in your Apple ID settings.'
                        : 'You can change or cancel your subscription anytime in your Google Play account settings.')
                    .tr(context)
              : 'Subscription unlocks full biomechanics, 3D stadium, and unlimited AI coach.'
                    .tr(context),
          children: [
            CyraGroupedTile(
              leading: CyraGroupedIcon(
                icon: isElite
                    ? Icons.workspace_premium_rounded
                    : (isPro
                          ? Icons.diamond_rounded
                          : (isPlus
                                ? Icons.stars_rounded
                                : Icons.lock_open_rounded)),
                backgroundColor: tierColor,
                iconColor: Colors.white,
              ),
              title: isElite
                  ? 'RUNCYRA ELITE VIP'
                  : (isPro
                        ? 'RUNCYRA PRO'
                        : (isPlus ? 'RUNCYRA PLUS' : 'Free Tier'.tr(context))),
              subtitle: isElite
                  ? 'Bioenergetics, lactate curves, and 100% ad-free'.tr(
                      context,
                    )
                  : (isPro
                        ? 'Advanced metrics, satellite maps, and 100% ad-free'
                              .tr(context)
                        : (isPlus
                              ? 'No ads and double XP boost'.tr(context)
                              : 'Unlock full potential with premium membership'
                                    .tr(context))),
              valueText: tier.isPaid
                  ? 'Manage'.tr(context)
                  : 'Activate'.tr(context),
              onTap: () {
                if (tier.isPaid) {
                  unawaited(
                    MonetizationService.instance.openSubscriptionManagement(),
                  );
                  return;
                }
                MonetizationService.instance.showPaywall(
                  context,
                  sourceFeature: 'settings_subscription_card',
                );
              },
            ),
            if (isPlus || tier == SubscriptionTier.pro)
              CyraGroupedTile(
                leading: const CyraGroupedIcon(
                  icon: Icons.rocket_launch_rounded,
                  backgroundColor: Color(0xFFFF5E3A),
                ),
                title: 'Upgrade plan'.tr(context),
                subtitle: tier == SubscriptionTier.pro
                    ? 'RUNCYRA ELITE'.tr(context)
                    : 'RUNCYRA PRO'.tr(context),
                valueText: 'Upgrade'.tr(context),
                onTap: () {
                  MonetizationService.instance.showPaywall(
                    context,
                    sourceFeature: 'settings_upgrade_tier',
                    initialTier: tier == SubscriptionTier.pro
                        ? SubscriptionTier.elite
                        : SubscriptionTier.pro,
                  );
                },
              ),
            CyraGroupedTile(
              leading: const CyraGroupedIcon(
                icon: Icons.restore_rounded,
                backgroundColor: Color(0xFF64748B),
              ),
              title: 'Restore previous purchases'.tr(context),
              valueText: 'Restore'.tr(context),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                await HapticService.selection();
                final restored = await MonetizationService.instance
                    .restorePurchases();
                if (!mounted) return;
                final reason = MonetizationService.instance.lastFailureReason;
                final String message;
                if (restored) {
                  message = 'Purchases restored successfully!'.tr();
                } else if (reason == PaymentFailureReason.storeUnavailable ||
                    reason == PaymentFailureReason.unknown) {
                  message = 'Store unavailable. Please try again later.'.tr();
                } else if (reason == PaymentFailureReason.offlineMode) {
                  message =
                      'Disable Offline Mode to verify your account before restoring purchases.'
                          .tr();
                } else if (reason == PaymentFailureReason.accountSyncRequired) {
                  message =
                      'Account verification expired. Re-verify your sign-in to restore purchases.'
                          .tr();
                } else {
                  message = 'No previous purchases found.'.tr();
                }
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(message),
                    backgroundColor: restored
                        ? AppTheme.accessibleGreen
                        : (reason == PaymentFailureReason.storeUnavailable ||
                                  reason == PaymentFailureReason.unknown
                              ? const Color(0xFFB91C1C)
                              : const Color(0xFF475569)),
                  ),
                );
              },
            ),
            if (tier.isPaid)
              CyraGroupedTile(
                leading: const CyraGroupedIcon(
                  icon: Icons.open_in_new_rounded,
                  backgroundColor: Color(0xFF8E8E93),
                ),
                title: 'Manage subscription in store'.tr(context),
                onTap: () =>
                    MonetizationService.instance.openSubscriptionManagement(),
              ),
          ],
        );
      },
    );
  }

  Widget _buildOfflineModeSection() {
    final offlineService = OfflineModeService.instance;
    final isOffline = offlineService.isOfflineMode;

    return CyraGroupedSection(
      header: 'APPLICATION & NETWORK MODE'.tr(context),
      footer: isOffline
          ? 'Everything runs 100% locally on device. 26 disciplines, biometrics, AI coach, and 3D stadium work without internet.'
                .tr(context)
          : (kDebugMode
                    ? 'App connects to local development server on PC.'
                    : 'Syncs account settings and allowlisted cloud backups. Workouts, GPS routes, and health logs stay encrypted on-device.')
                .tr(context),
      children: [
        CyraGroupedTile(
          leading: CyraGroupedIcon(
            icon: isOffline
                ? Icons.signal_cellular_connected_no_internet_4_bar_rounded
                : Icons.cloud_done_rounded,
            backgroundColor: isOffline
                ? AppTheme.accessibleGreen
                : AppTheme.accessibleBlue,
          ),
          title: isOffline
              ? 'Full Offline Mode'.tr(context)
              : (kDebugMode ? 'Development Online Mode' : 'Cloud & Online Mode')
                    .tr(context),
          subtitle: isOffline
              ? 'Stand-alone mobile operation without cloud'.tr(context)
              : (kDebugMode
                        ? 'Local development backend active'
                        : (ApiConfig.isBackendConfigured ||
                                  AwsConfig.isConfigured
                              ? 'Online cloud sync enabled'
                              : 'Cloud endpoint not configured'))
                    .tr(context),
          trailing: CyraSwitch(
            value: isOffline,
            semanticLabel:
                (isOffline
                        ? 'Full Offline Mode'
                        : (kDebugMode
                              ? 'Development Online Mode'
                              : 'Cloud & Online Mode'))
                    .tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (val) async {
              await offlineService.setOfflineMode(val);
              if (mounted) setState(() {});
            },
          ),
        ),
        ValueListenableBuilder<QueueStatusSnapshot>(
          valueListenable: OfflineMutationQueue.instance.statusNotifier,
          builder: (context, status, _) {
            final hasIssue = status.hasEscalated;
            final hasPending = status.pendingCount > 0;
            final subtitle =
                status.statusBarMessage ?? 'All changes synced'.tr(context);
            return Semantics(
              liveRegion: true,
              child: CyraGroupedTile(
                leading: CyraGroupedIcon(
                  icon: hasIssue
                      ? Icons.error_outline_rounded
                      : (hasPending
                            ? Icons.sync_rounded
                            : Icons.check_circle_outline_rounded),
                  backgroundColor: hasIssue
                      ? const Color(0xFFB91C1C)
                      : (hasPending
                            ? const Color(0xFFB45309)
                            : AppTheme.accessibleGreen),
                ),
                title: 'Sync queue'.tr(context),
                subtitle: subtitle,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildGraphicsAndHapticsSection() {
    final qualityService = GraphicsQualityService.instance;

    return CyraGroupedSection(
      header: 'GRAPHICS & HAPTICS (PERFORMANCE)'.tr(context),
      footer:
          'Graphics profile and haptics adapt to battery state and CPU temperature.'
              .tr(context),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CyraGroupedIcon(
                    icon: Icons.speed_rounded,
                    backgroundColor: Color(0xFFAF52DE),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '3D Stadium graphics profile'.tr(context),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.shellText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        ValueListenableBuilder<GraphicsQualityPreset>(
                          valueListenable: qualityService.presetNotifier,
                          builder: (context, preset, _) {
                            return Text(
                              preset.description.tr(context),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.shellMuted,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ValueListenableBuilder<GraphicsQualityPreset>(
                valueListenable: qualityService.presetNotifier,
                builder: (context, currentPreset, _) {
                  return CyraSegmentedControl<GraphicsQualityPreset>(
                    selectedValue: currentPreset,
                    items: GraphicsQualityPreset.values.map((preset) {
                      return CyraSegmentItem<GraphicsQualityPreset>(
                        value: preset,
                        label: '${preset.targetFps} FPS',
                      );
                    }).toList(),
                    onChanged: (newPreset) {
                      qualityService.setPreset(newPreset);
                    },
                  );
                },
              ),
            ],
          ),
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.vibration_rounded,
            backgroundColor: AppTheme.accessibleGreen,
          ),
          title: 'Phone haptic feedback'.tr(context),
          subtitle:
              'Tactile feedback on start, foot strike, and breaking records'.tr(
                context,
              ),
          trailing: CyraSwitch(
            value: HapticService.isEnabled,
            semanticLabel: 'Phone haptic feedback'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (val) {
              HapticService.setEnabled(val);
              if (val) HapticService.success();
              setState(() {});
            },
          ),
        ),
        if (HapticService.isEnabled)
          CyraGroupedTile(
            leading: const CyraGroupedIcon(
              icon: Icons.touch_app_rounded,
              backgroundColor: Color(0xFF8E8E93),
            ),
            title: 'Test haptics'.tr(context),
            valueText: 'Test'.tr(context),
            onTap: () async {
              await HapticService.heavy();
              await Future.delayed(const Duration(milliseconds: 100));
              await HapticService.success();
            },
          ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.threed_rotation_rounded,
            backgroundColor: Color(0xFF5856D6),
          ),
          title: '3D spatial background effects'.tr(context),
          subtitle: 'Enable stadium spatial mesh and particle effects'.tr(
            context,
          ),
          trailing: CyraSwitch(
            value: _enable3DBackground,
            semanticLabel: '3D spatial background effects'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (bool value) async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('enable_3d_background', value);
              setState(() {
                _enable3DBackground = value;
              });
              AppRefreshService.instance.bump(
                domains: const {RefreshDomain.settings},
              );
            },
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: AppMotion.reduceMotionOverride,
          builder: (context, reduced, _) => CyraGroupedTile(
            leading: const CyraGroupedIcon(
              icon: Icons.motion_photos_off_rounded,
              backgroundColor: Color(0xFF007AFF),
            ),
            title: 'Reduce motion'.tr(context),
            subtitle:
                'Minimize animations and blinking indicators across the app'.tr(
                  context,
                ),
            trailing: CyraSwitch(
              value: reduced,
              semanticLabel: 'Reduce motion'.tr(context),
              activeColor: AppTheme.accessibleGreen,
              onChanged: (bool value) async {
                await AppMotion.setReduceMotion(value);
                AppRefreshService.instance.bump(
                  domains: const {RefreshDomain.settings},
                );
                if (context.mounted) {
                  unawaited(
                    AccessibilityAnnouncer.announce(
                      context,
                      '${'Reduce motion'.tr(context)}: ${value ? 'On' : 'Off'}',
                    ),
                  );
                }
              },
            ),
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: AppMotion.pauseLiveUpdates,
          builder: (context, paused, _) => CyraGroupedTile(
            leading: const CyraGroupedIcon(
              icon: Icons.pause_circle_rounded,
              backgroundColor: Color(0xFFB45309),
            ),
            title: 'Pause live updates'.tr(context),
            subtitle: 'Pause auto-refreshing feeds and live telemetry timers'
                .tr(context),
            trailing: CyraSwitch(
              value: paused,
              semanticLabel: 'Pause live updates'.tr(context),
              activeColor: AppTheme.accessibleGreen,
              onChanged: (bool value) async {
                await AppMotion.setPauseLiveUpdates(value);
                if (context.mounted) {
                  unawaited(
                    AccessibilityAnnouncer.announce(
                      context,
                      '${'Pause live updates'.tr(context)}: ${value ? 'On' : 'Off'}',
                    ),
                  );
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTutorialAndComplianceSection() {
    return CyraGroupedSection(
      header: 'GUIDE & COMPLIANCE'.tr(context),
      children: [
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.school_rounded,
            backgroundColor: Color(0xFF111111),
          ),
          title: 'Olympic Stadium Guide'.tr(context),
          subtitle: 'World Athletics rules, running cadence, and technique'.tr(
            context,
          ),
          onTap: () {
            HapticService.selection();
            StadiumGuideDialog.show(context);
          },
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.verified_user_rounded,
            backgroundColor: AppTheme.accessibleGreen,
          ),
          title: 'Health protection policy & WADA ISPP compliance'.tr(context),
          subtitle:
              '100% local storage, zero tracking, and biometric protection'.tr(
                context,
              ),
          onTap: () {
            HapticService.selection();
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/privacy_policy_screen',
                title: 'Privacy Policy',
                builder: (context) => const PrivacyPolicyScreen(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildCoachingProfileSection() {
    return CyraGroupedSection(
      header: 'AI COACH (COACH ENGINE)'.tr(context),
      footer:
          '100 lifestyle, biomechanics, and terrain variables power AI recommendations.'
              .tr(context),
      children: [
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.psychology_rounded,
            backgroundColor: Color(0xFFB45309),
          ),
          title: 'Coaching Profile & Context'.tr(context),
          subtitle: 'Lifestyle, recovery, and terrain configuration'.tr(
            context,
          ),
          valueText: 'Configure'.tr(context),
          onTap: () {
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/user_context_screen',
                title: 'User Context',
                builder: (context) => const UserContextScreen(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildLanguageSection() {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppLocaleController.instance,
      builder: (context, locale, _) {
        final currentLang = AppLocaleController.supportedLanguages.firstWhere(
          (item) => item.code == locale.languageCode,
          orElse: () => AppLocaleController.supportedLanguages.first,
        );

        return CyraGroupedSection(
          header: 'LANGUAGE & REGION'.tr(context),
          footer:
              'Language change applies immediately across the app and training plan.'
                  .tr(context),
          children: [
            CyraGroupedTile(
              leading: const CyraGroupedIcon(
                icon: Icons.language_rounded,
                backgroundColor: Color(0xFF111111),
              ),
              title: 'Language'.tr(context),
              subtitle: 'Choose the app language'.tr(context),
              valueText: currentLang.nativeName,
              onTap: () async {
                final selectedCode = await CyraModal.showActionSheet<String>(
                  context: context,
                  title: 'Language'.tr(context),
                  message: 'Choose your preferred language'.tr(context),
                  actions: AppLocaleController.supportedLanguages.map((
                    language,
                  ) {
                    return CyraActionSheetItem<String>(
                      label: language.nativeName,
                      value: language.code,
                    );
                  }).toList(),
                );
                if (selectedCode != null &&
                    selectedCode != locale.languageCode &&
                    context.mounted) {
                  final messenger = ScaffoldMessenger.of(context);
                  final strings = context.strings;
                  await AppLocaleController.instance.setLocaleCode(
                    selectedCode,
                  );
                  if (!context.mounted) return;
                  final lang = AppLocaleController.supportedLanguages
                      .firstWhere((item) => item.code == selectedCode);
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        strings.settingsLanguageChanged(lang.nativeName),
                      ),
                    ),
                  );
                }
              },
            ),
            ValueListenableBuilder<bool>(
              valueListenable:
                  UnitPreferencesService.instance.isImperialNotifier,
              builder: (context, isImperial, _) => CyraGroupedTile(
                leading: const CyraGroupedIcon(
                  icon: Icons.straighten_rounded,
                  backgroundColor: Color(0xFF007AFF),
                ),
                title: 'Units'.tr(context),
                subtitle:
                    'Choose metric (km, min/km) or imperial (mi, min/mi) units.'
                        .tr(context),
                valueText: isImperial
                    ? 'Imperial (mi)'.tr(context)
                    : 'Metric (km)'.tr(context),
                onTap: () async {
                  final selected = await CyraModal.showActionSheet<bool>(
                    context: context,
                    title: 'Units'.tr(context),
                    message:
                        'Choose metric (km, min/km) or imperial (mi, min/mi) units.'
                            .tr(context),
                    actions: [
                      CyraActionSheetItem<bool>(
                        label: 'Metric (km)'.tr(context),
                        value: false,
                      ),
                      CyraActionSheetItem<bool>(
                        label: 'Imperial (mi)'.tr(context),
                        value: true,
                      ),
                    ],
                  );
                  if (selected != null && selected != isImperial) {
                    await UnitPreferencesService.instance.setImperial(selected);
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAudioCoachSection() {
    final overrideCode = _voiceCoachLanguageOverride;
    final String selectedLanguageLabel;
    if (overrideCode == null) {
      selectedLanguageLabel = 'Follow App Language'.tr(context);
    } else {
      selectedLanguageLabel = AppLocaleController.supportedLanguages
          .firstWhere(
            (lang) => lang.code == overrideCode,
            orElse: () => AppLocaleController.supportedLanguages.first,
          )
          .nativeName;
    }

    return CyraGroupedSection(
      header: 'LIVE VOICE COACH'.tr(context),
      footer:
          'Configure voice coaching language, mute state, and automatic split or pace alerts.'
              .tr(context),
      children: [
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.record_voice_over_rounded,
            backgroundColor: Color(0xFF0A84FF),
          ),
          title: 'Voice Coach'.tr(context),
          subtitle: 'Speak pacing and interval cues during workouts'.tr(
            context,
          ),
          trailing: CyraSwitch(
            value: _voiceCoachEnabled,
            semanticLabel: 'Voice Coach'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (bool value) async {
              await AiPaceAudioCoachService.instance.setEnabled(value);
              if (!mounted) return;
              setState(() => _voiceCoachEnabled = value);
            },
          ),
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.translate_rounded,
            backgroundColor: Color(0xFF5856D6),
          ),
          title: 'Voice Coach Language'.tr(context),
          subtitle: 'TTS voice and spoken coaching cues'.tr(context),
          valueText: selectedLanguageLabel,
          onTap: () async {
            final selected = await CyraModal.showActionSheet<String>(
              context: context,
              title: 'Voice Coach Language'.tr(context),
              message: 'Select a voice language or follow app language'.tr(
                context,
              ),
              actions: <CyraActionSheetItem<String>>[
                CyraActionSheetItem<String>(
                  label: 'Follow App Language'.tr(context),
                  value: 'auto',
                ),
                ...AppLocaleController.supportedLanguages.map(
                  (language) => CyraActionSheetItem<String>(
                    label: language.nativeName,
                    value: language.code,
                  ),
                ),
              ],
            );
            if (selected == null) return;
            await AiPaceAudioCoachService.instance.setLanguageOverride(
              selected == 'auto' ? null : selected,
              appLocaleCode: AppLocaleController.instance.currentCode,
            );
            if (!mounted) return;
            setState(() {
              _voiceCoachLanguageOverride =
                  AiPaceAudioCoachService.instance.languageOverrideCode;
            });
          },
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.timer_rounded,
            backgroundColor: Color(0xFF0E7490),
          ),
          title: UnitPreferencesService.instance.isImperial
              ? 'Mile Split Cues'.tr(context)
              : 'Kilometer Split Cues'.tr(context),
          subtitle: UnitPreferencesService.instance.isImperial
              ? 'Announce split time and pace delta each mile'.tr(context)
              : 'Announce split time and pace delta each km'.tr(context),
          trailing: CyraSwitch(
            value: _voiceCoachSplitsEnabled,
            semanticLabel: UnitPreferencesService.instance.isImperial
                ? 'Mile Split Cues'.tr(context)
                : 'Kilometer Split Cues'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (bool value) async {
              await AiPaceAudioCoachService.instance
                  .setSplitAnnouncementsEnabled(value);
              if (!mounted) return;
              setState(() => _voiceCoachSplitsEnabled = value);
            },
          ),
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.speed_rounded,
            backgroundColor: Color(0xFFB45309),
          ),
          title: 'Pace Correction Cues'.tr(context),
          subtitle: 'Alert when running ahead or behind target pace'.tr(
            context,
          ),
          trailing: CyraSwitch(
            value: _voiceCoachPaceCorrectionsEnabled,
            semanticLabel: 'Pace Correction Cues'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (bool value) async {
              await AiPaceAudioCoachService.instance.setPaceCorrectionsEnabled(
                value,
              );
              if (!mounted) return;
              setState(() => _voiceCoachPaceCorrectionsEnabled = value);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CyraGroupedIcon(
                    icon: Icons.volume_up_rounded,
                    backgroundColor: Color(0xFF007AFF),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Voice Coach Volume'.tr(context),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    '${(_voiceCoachVolume * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6C6C70),
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Semantics(
                label: 'Voice Coach Volume'.tr(context),
                value: '${(_voiceCoachVolume * 100).round()}%',
                child: Slider(
                  semanticFormatterCallback: (double v) =>
                      v == v.roundToDouble()
                      ? '${v.round()}'
                      : v.toStringAsFixed(1),
                  value: _voiceCoachVolume,
                  min: 0.0,
                  max: 1.0,
                  divisions: 20,
                  onChanged: (double value) {
                    setState(() => _voiceCoachVolume = value);
                  },
                  onChangeEnd: (double value) async {
                    await AiPaceAudioCoachService.instance.setVolume(value);
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationsSection() {
    final reminderTimeLabel =
        '${_notifReminderHour.toString().padLeft(2, '0')}:${_notifReminderMinute.toString().padLeft(2, '0')}';
    final quietWindowLabel =
        '${_notifQuietStartHour.toString().padLeft(2, '0')}:00–${_notifQuietEndHour.toString().padLeft(2, '0')}:00';

    return CyraGroupedSection(
      header: 'NOTIFICATIONS & REMINDERS'.tr(context),
      footer:
          'Manage permission status, reminder categories, daily training time, and quiet hours.'
              .tr(context),
      children: [
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.notifications_active_rounded,
            backgroundColor: Color(0xFFFF3B30),
          ),
          title: 'System Permissions'.tr(context),
          subtitle: _notifPermissionGranted
              ? 'Allowed by the OS for alerts and reminders'.tr(context)
              : 'Tap to enable notifications in system settings'.tr(context),
          valueText: _notifPermissionGranted
              ? 'Allowed'.tr(context)
              : 'Not allowed'.tr(context),
          onTap: () async {
            final messenger = ScaffoldMessenger.of(context);
            final enabledMsg = 'Notifications enabled'.tr(context);
            final disabledMsg =
                'Notifications remain disabled in system settings.'.tr(context);
            final granted = await LocalNotificationService.instance
                .requestPermissions();
            if (!mounted) return;
            setState(() => _notifPermissionGranted = granted);
            messenger.showSnackBar(
              SnackBar(content: Text(granted ? enabledMsg : disabledMsg)),
            );
          },
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.directions_run_rounded,
            backgroundColor: Color(0xFF0A84FF),
          ),
          title: 'Training Reminders'.tr(context),
          subtitle: 'Daily prompt for your planned workout'.tr(context),
          trailing: CyraSwitch(
            value: _notifTrainingEnabled,
            semanticLabel: 'Training Reminders'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (bool value) async {
              final workoutLabel = 'Planned Workout'.tr(context);
              await NotificationPreferencesService.instance
                  .setTrainingRemindersEnabled(value);
              if (!value) {
                await PushNotificationHandler.instance.cancelTrainingReminder();
              } else {
                await PushNotificationHandler.instance.scheduleTrainingReminder(
                  workoutLabel,
                  _notifReminderHour,
                  _notifReminderMinute,
                );
              }
              if (!mounted) return;
              setState(() => _notifTrainingEnabled = value);
            },
          ),
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.schedule_rounded,
            backgroundColor: Color(0xFF5856D6),
          ),
          title: 'Reminder Time'.tr(context),
          subtitle: 'Default time for daily workout reminders'.tr(context),
          valueText: reminderTimeLabel,
          onTap: () async {
            final workoutLabel = 'Planned Workout'.tr(context);
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(
                hour: _notifReminderHour,
                minute: _notifReminderMinute,
              ),
            );
            if (picked == null) return;
            await NotificationPreferencesService.instance.setReminderTime(
              picked.hour,
              picked.minute,
            );
            if (_notifTrainingEnabled) {
              await PushNotificationHandler.instance.scheduleTrainingReminder(
                workoutLabel,
                picked.hour,
                picked.minute,
              );
            }
            if (!mounted) return;
            setState(() {
              _notifReminderHour = picked.hour;
              _notifReminderMinute = picked.minute;
            });
          },
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.auto_awesome_rounded,
            backgroundColor: Color(0xFF0E7490),
          ),
          title: 'AI Plan Adaptations'.tr(context),
          subtitle: 'Alerts when your coach adjusts the schedule'.tr(context),
          trailing: CyraSwitch(
            value: _notifPlanAdaptEnabled,
            semanticLabel: 'AI Plan Adaptations'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (bool value) async {
              await NotificationPreferencesService.instance
                  .setPlanAdaptationsEnabled(value);
              if (!value) {
                await PushNotificationHandler.instance.cancelPlanAdapted();
              }
              if (!mounted) return;
              setState(() => _notifPlanAdaptEnabled = value);
            },
          ),
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.bar_chart_rounded,
            backgroundColor: Color(0xFFB45309),
          ),
          title: 'Weekly Summary'.tr(context),
          subtitle: 'Sunday evening performance recap'.tr(context),
          trailing: CyraSwitch(
            value: _notifWeeklySummaryEnabled,
            semanticLabel: 'Weekly Summary'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (bool value) async {
              await NotificationPreferencesService.instance
                  .setWeeklySummaryEnabled(value);
              if (!value) {
                await PushNotificationHandler.instance.cancelWeeklySummary();
              } else {
                await PushNotificationHandler.instance.scheduleWeeklySummary();
              }
              if (!mounted) return;
              setState(() => _notifWeeklySummaryEnabled = value);
            },
          ),
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.bedtime_rounded,
            backgroundColor: Color(0xFF5E5CE6),
          ),
          title: 'Quiet Hours'.tr(context),
          subtitle: 'Defer reminders scheduled during rest hours'.tr(context),
          trailing: CyraSwitch(
            value: _notifQuietHoursEnabled,
            semanticLabel: 'Quiet Hours'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (bool value) async {
              final workoutLabel = 'Planned Workout'.tr(context);
              await NotificationPreferencesService.instance.setQuietHours(
                enabled: value,
              );
              if (_notifTrainingEnabled) {
                await PushNotificationHandler.instance.scheduleTrainingReminder(
                  workoutLabel,
                  _notifReminderHour,
                  _notifReminderMinute,
                );
              }
              if (_notifWeeklySummaryEnabled) {
                await PushNotificationHandler.instance.scheduleWeeklySummary();
              }
              if (!mounted) return;
              setState(() => _notifQuietHoursEnabled = value);
            },
          ),
        ),
        if (_notifQuietHoursEnabled)
          CyraGroupedTile(
            leading: const CyraGroupedIcon(
              icon: Icons.nightlight_round,
              backgroundColor: Color(0xFF636366),
            ),
            title: 'Quiet Hours Window'.tr(context),
            subtitle: 'Tap to change start and end hours'.tr(context),
            valueText: quietWindowLabel,
            onTap: () async {
              final workoutLabel = 'Planned Workout'.tr(context);
              final startHelp = 'Quiet Hours Start'.tr(context);
              final endHelp = 'Quiet Hours End'.tr(context);
              final start = await showTimePicker(
                context: context,
                helpText: startHelp,
                initialTime: TimeOfDay(hour: _notifQuietStartHour, minute: 0),
              );
              if (start == null || !mounted) return;
              final end = await showTimePicker(
                context: context,
                helpText: endHelp,
                initialTime: TimeOfDay(hour: _notifQuietEndHour, minute: 0),
              );
              if (end == null) return;
              await NotificationPreferencesService.instance.setQuietHours(
                startHour: start.hour,
                endHour: end.hour,
              );
              if (_notifTrainingEnabled) {
                await PushNotificationHandler.instance.scheduleTrainingReminder(
                  workoutLabel,
                  _notifReminderHour,
                  _notifReminderMinute,
                );
              }
              if (_notifWeeklySummaryEnabled) {
                await PushNotificationHandler.instance.scheduleWeeklySummary();
              }
              if (!mounted) return;
              setState(() {
                _notifQuietStartHour = start.hour;
                _notifQuietEndHour = end.hour;
              });
            },
          ),
      ],
    );
  }

  Widget _buildConnectedAppsSection() {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final healthTitle = isIos ? 'Apple Health' : 'Health Connect';

    return CyraGroupedSection(
      header: 'CONNECTED FITNESS SERVICES'.tr(context),
      footer:
          'Workouts from Apple Health, Garmin, and Strava automatically sync to your athletic profile.'
              .tr(context),
      children: [
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.favorite_rounded,
            backgroundColor: Color(0xFFFF2D55), // Apple Health pink/red
          ),
          title: healthTitle,
          subtitle: _isAppleHealthConnected
              ? '${'Steps, Sleep, HRV & Workouts'.tr(context)} • ${_formatLastSynced(_appleHealthLastSyncedAt, context)}'
              : 'Biometrics & workout sync'.tr(context),
          trailing: (_isHealthConnecting || _isHealthDisconnecting)
              ? Semantics(
                  liveRegion: true,
                  label: 'Updating Health connection'.tr(context),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: Semantics(
                      liveRegion: true,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Syncing Apple Health',
                      ),
                    ),
                  ),
                )
              : _isAppleHealthConnected
              ? _buildConnectedWearableTrailing(
                  context: context,
                  isSyncing: _isSyncingHealth,
                  onSync: _syncAppleHealthManually,
                  onDisconnect: _disconnectAppleHealth,
                )
              : CyraButton(
                  label: 'Connect'.tr(context),
                  variant: CyraButtonVariant.secondary,
                  onPressed: _connectAppleHealth,
                ),
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.upload_rounded,
            backgroundColor: Color(0xFFE86A42),
          ),
          title: isIos
              ? 'Write workouts to Apple Health'.tr(context)
              : 'Write workouts to Health Connect'.tr(context),
          subtitle: 'Automatically save finished GPS runs to Health'.tr(
            context,
          ),
          trailing: CyraSwitch(
            value: _autoWriteWorkoutsToHealth,
            semanticLabel: isIos
                ? 'Write workouts to Apple Health'.tr(context)
                : 'Write workouts to Health Connect'.tr(context),
            activeColor: AppTheme.accessibleGreen,
            onChanged: (bool value) async {
              await HapticService.selection();
              await PlatformHealthReader.instance.setAutoWriteWorkoutsEnabled(
                value,
              );
              if (mounted) {
                setState(() => _autoWriteWorkoutsToHealth = value);
              }
            },
          ),
        ),
        if (isIos)
          CyraGroupedTile(
            leading: const CyraGroupedIcon(
              icon: Icons.watch_rounded,
              backgroundColor: Color(0xFF1C1C1E),
            ),
            title: 'Apple Watch',
            subtitle: _watchStatus.isReachable
                ? 'Reachable & synced'.tr(context)
                : (_watchStatus.isPaired && _watchStatus.isWatchAppInstalled
                      ? 'Paired, app installed'.tr(context)
                      : (_watchStatus.isPaired
                            ? 'Paired, install Watch app'.tr(context)
                            : 'Not paired'.tr(context))),
            trailing: _isSyncingWatch
                ? Semantics(
                    liveRegion: true,
                    label: 'Syncing Apple Watch'.tr(context),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: Semantics(
                        liveRegion: true,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Syncing Apple Health',
                        ),
                      ),
                    ),
                  )
                : CyraButton(
                    label: 'Sync'.tr(context),
                    variant: CyraButtonVariant.secondary,
                    onPressed: _syncAppleWatch,
                  ),
          ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.directions_run_rounded,
            backgroundColor: Color(0xFFFC4C02), // Strava orange
          ),
          title: 'Strava',
          subtitle: _stravaAuthService.isConnected
              ? '${_stravaAuthService.athleteInfo?['name'] ?? 'Connected'.tr(context)} • ${_stravaLastSyncError != null ? 'Sync error — tap sync to retry'.tr(context) : _formatLastSynced(_stravaLastSyncedAt, context)}'
              : 'Automatic run sync'.tr(context),
          trailing: (_isConnecting || _isDisconnecting)
              ? Semantics(
                  liveRegion: true,
                  label: 'Updating Strava connection'.tr(context),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: Semantics(
                      liveRegion: true,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Syncing Strava',
                      ),
                    ),
                  ),
                )
              : _stravaAuthService.isConnected
              ? _buildConnectedWearableTrailing(
                  context: context,
                  isSyncing: _isSyncingStrava,
                  onSync: _syncStravaManually,
                  onDisconnect: _disconnectStrava,
                )
              : CyraButton(
                  label: 'Connect'.tr(context),
                  variant: CyraButtonVariant.secondary,
                  onPressed: _connectStrava,
                ),
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.watch_rounded,
            backgroundColor: Color(0xFF007CC3), // Garmin blue
          ),
          title: 'Garmin Connect',
          subtitle: _garminAuthService.isConnected
              ? '${_garminAuthService.userInfo?['name'] ?? 'Connected'.tr(context)} • ${_formatLastSynced(_garminLastSyncedAt, context)}'
              : 'Activities, heart rate, and sleep'.tr(context),
          trailing: (_isGarminConnecting || _isGarminDisconnecting)
              ? Semantics(
                  liveRegion: true,
                  label: 'Updating Garmin connection'.tr(context),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: Semantics(
                      liveRegion: true,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Syncing Garmin',
                      ),
                    ),
                  ),
                )
              : _garminAuthService.isConnected
              ? _buildConnectedWearableTrailing(
                  context: context,
                  isSyncing: _isSyncingGarmin,
                  onSync: _syncGarminManually,
                  onDisconnect: _disconnectGarmin,
                )
              : CyraButton(
                  label: 'Connect'.tr(context),
                  variant: CyraButtonVariant.secondary,
                  onPressed: _connectGarmin,
                ),
        ),
      ],
    );
  }

  Widget _buildAboutSection() {
    return CyraGroupedSection(
      header: 'ABOUT'.tr(context),
      footer:
          'RunCyra Athletic Intelligence v2.0 • Hybrid Flutter & Unity Simulation',
      children: [
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.info_outline_rounded,
            backgroundColor: Color(0xFF8E8E93),
          ),
          title: 'App version'.tr(context),
          valueText: '2.0.0 (Build 2026.1)',
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.support_agent_rounded,
            backgroundColor: Color(0xFF007AFF),
          ),
          title: 'Help & Support'.tr(context),
          onTap: () async {
            final messenger = ScaffoldMessenger.of(context);
            final supportFallback = 'Support: {email}'.trWith({
              'email': 'support@runcyra.com',
            }, context);
            final copyLabel = 'Copy'.tr(context);
            final copiedEmailMsg = 'Support email copied to clipboard'.tr(
              context,
            );
            final launched = await SafeUrlLauncher.launch(
              'mailto:support@runcyra.com?subject=RunCyra%20Podpora',
            );
            if (!launched && mounted) {
              messenger.showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  content: Text(supportFallback),
                  duration: const Duration(days: 1),
                  showCloseIcon: true,
                  action: SnackBarAction(
                    label: copyLabel,
                    onPressed: () async {
                      await Clipboard.setData(
                        const ClipboardData(text: 'support@runcyra.com'),
                      );
                      if (!mounted) return;
                      messenger.hideCurrentSnackBar();
                      messenger.showSnackBar(
                        SnackBar(
                          behavior: SnackBarBehavior.floating,
                          content: Text(copiedEmailMsg),
                          duration: const Duration(seconds: 5),
                          showCloseIcon: true,
                        ),
                      );
                    },
                  ),
                ),
              );
            }
          },
        ),
        if (kDebugMode)
          CyraGroupedTile(
            leading: const CyraGroupedIcon(
              icon: Icons.monitor_heart_rounded,
              backgroundColor: AppTheme.accessibleGreen,
            ),
            title: 'System Health & Diagnostics'.tr(context),
            onTap: () {
              Navigator.push(
                context,
                cyraPageRoute(
                  routeName: '/system_health_screen',
                  title: 'System Health',
                  builder: (context) => const SystemHealthScreen(),
                ),
              );
            },
          ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.help_outline_rounded,
            backgroundColor: Color(0xFF007AFF),
          ),
          title: 'Help Center & Support'.tr(context),
          onTap: () {
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/help_center_screen',
                title: 'Help Center',
                builder: (context) => const HelpCenterScreen(),
              ),
            );
          },
        ),
        ValueListenableBuilder<int?>(
          valueListenable:
              AppSecurityService.instance.sessionTimeoutMinutesNotifier,
          builder: (context, timeoutMinutes, _) {
            final label = timeoutMinutes == null
                ? 'Off'.tr(context)
                : '$timeoutMinutes min';
            return CyraGroupedTile(
              leading: const CyraGroupedIcon(
                icon: Icons.timer_outlined,
                backgroundColor: Color(0xFF0F766E),
              ),
              title: 'Session timeout'.tr(context),
              subtitle: 'Auto-lock timeout after inactivity'.tr(context),
              trailing: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () async {
                final timeoutReason = 'Session timeout'.tr(context);
                final selected = await showCyraModalBottomSheet<int>(
                  context: context,
                  semanticLabel: 'Session timeout'.tr(context),
                  isScrollControlled: true,
                  builder: (sheetCtx) => SafeArea(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Semantics(
                              header: true,
                              headingLevel: 2,
                              child: Text(
                                'Session timeout'.tr(sheetCtx),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          for (final option in const <int>[0, 30, 60, 120])
                            ListTile(
                              title: Text(
                                option == 0
                                    ? 'Off'.tr(sheetCtx)
                                    : '$option min',
                              ),
                              trailing:
                                  (option == 0 && timeoutMinutes == null) ||
                                      timeoutMinutes == option
                                  ? const Icon(Icons.check_rounded)
                                  : null,
                              onTap: () => Navigator.of(sheetCtx).pop(option),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
                if (selected != null) {
                  final relaxingTimeout =
                      selected == 0 ||
                      selected >
                          AppSecurityService.defaultSessionTimeoutMinutes;
                  if (relaxingTimeout) {
                    final ok = await AppSecurityService.instance
                        .authenticateWithBiometrics(reason: timeoutReason);
                    if (!ok || !mounted) return;
                  }
                  if (!mounted) return;
                  final messenger = ScaffoldMessenger.of(this.context);
                  final errMsg = 'Could not save session timeout.'.tr(
                    this.context,
                  );
                  final saved = await AppSecurityService.instance
                      .setSessionTimeoutMinutes(
                        selected == 0 ? null : selected,
                      );
                  if (!saved && mounted) {
                    messenger.showSnackBar(SnackBar(content: Text(errMsg)));
                  }
                }
              },
            );
          },
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.shield_rounded,
            backgroundColor: Color(0xFF111111),
          ),
          title: 'Privacy & Data (GDPR)'.tr(context),
          onTap: () {
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/data_privacy_screen',
                title: 'Data Privacy',
                builder: (context) => const DataPrivacyScreen(),
              ),
            );
          },
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.description_rounded,
            backgroundColor: Color(0xFF64748B),
          ),
          title: 'Privacy Policy'.tr(context),
          onTap: () {
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/privacy_policy_screen',
                title: 'Privacy Policy',
                builder: (context) => const PrivacyPolicyScreen(),
              ),
            );
          },
        ),
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.article_rounded,
            backgroundColor: Color(0xFF64748B),
          ),
          title: 'Terms of Service'.tr(context),
          onTap: () {
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/terms_of_service_screen',
                title: 'Terms Of Service',
                builder: (context) => const TermsOfServiceScreen(),
              ),
            );
          },
        ),
      ],
    );
  }
}
