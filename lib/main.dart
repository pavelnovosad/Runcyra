import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'localization/app_locale_controller.dart';
import 'localization/app_strings.dart';
import 'models/user_profile.dart';
import 'services/social/athlete_connection_service.dart';
import 'services/strava/strava_auth_service.dart';
import 'services/sync/activity_sync_service.dart';
import 'services/garmin/garmin_auth_service.dart';
import 'services/app_refresh_service.dart';
import 'services/aws/aws_auth_service.dart';
import 'services/aws/aws_backup_service.dart';
import 'services/sync/aws_sync_service.dart';
import 'screens/main_shell.dart';
import 'screens/training/activity_recording_screen.dart';
import 'theme/app_motion.dart';
import 'theme/app_theme.dart';
import 'app_routes.dart';
import 'services/game_mode/bridge_router.dart';
import 'services/monetization/monetization_service.dart';
import 'services/sync/health_sync_worker.dart';
import 'dart:io';
import 'services/security/secure_storage_service.dart';
import 'services/security/app_security_service.dart';
import 'services/security/guarded_oauth_link_bus.dart';
import 'services/security/runtime_anti_cheat_service.dart';
import 'services/security/spki_pinning_service.dart';
import 'services/aws/aws_config.dart';
import 'services/offline/offline_mode_service.dart';
import 'services/preferences/unit_preferences_service.dart';
import 'services/haptic_service.dart';
import 'services/performance/graphics_quality_service.dart';
import 'widgets/cyra/accessible_in_tree_overlay_scope.dart';
import 'services/crash_reporting_service.dart';
import 'services/feedback/feedback_history_service.dart';
import 'services/network/connectivity_service.dart';
import 'services/notifications/local_notification_service.dart';
import 'services/push_notification_handler.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show NotificationResponse;
import 'services/privacy/privacy_geofence_service.dart';
import 'services/privacy/privacy_consent_service.dart';
import 'services/training/training_service.dart';
import 'widgets/common/cyra_snack_bar.dart';
import 'widgets/common/error_boundary.dart';
import 'widgets/cyra/cyra_focusable_tap.dart';
import 'widgets/cyra/cyra_route_title.dart';
import 'services/native/metrickit_telemetry_service.dart';

/// Extracts the target athlete user ID from a `runcyra://athlete/{userId}`
/// deep link (or `athletics://athlete/{userId}` in debug builds).
/// Enforces single path segment, rejects fragments, and validates against
/// `^[A-Za-z0-9_-]{1,64}$`.
@visibleForTesting
String? parseAthleteDeepLinkUserId(Uri uri) =>
    AthleteConnectionService.parseValidAthleteId(
      uri.toString(),
      allowDebugScheme: kDebugMode,
    );

void main() {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();

      // Configure bounded image cache to maintain lean memory footprint and prevent GC jank
      PaintingBinding.instance.imageCache.maximumSizeBytes =
          80 * 1024 * 1024; // 80 MB
      PaintingBinding.instance.imageCache.maximumSize = 250;

      // Configure edge-to-edge window immersion for Android & iOS
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarBrightness: Brightness.light,
          statusBarIconBrightness: Brightness.dark,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarIconBrightness: Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        ),
      );

      // Catch all Flutter framework errors and send to centralized CrashReportingService
      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        CrashReportingService.instance.recordFlutterError(details);
      };

      // Catch unhandled platform dispatcher errors
      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        CrashReportingService.instance.recordError(
          error,
          stack,
          reason: 'PlatformDispatcher unhandled error',
          fatal: false,
        );
        return true;
      };

      // In production, replace the raw red error box with a calm branded fallback
      // scoped to the failing widget subtree (the rest of the UI keeps working).
      if (!kDebugMode) {
        ErrorWidget.builder = (FlutterErrorDetails details) {
          FlutterError.presentError(details);
          CrashReportingService.instance.recordFlutterError(details);
          return _CyraErrorFallback(
            errorCode: details.exception.runtimeType.toString(),
          );
        };
      }

      // Immediate synchronous runApp - zero blocking I/O before first frame
      runApp(const RuncyraApp());
    },
    (Object error, StackTrace stack) {
      // Top-level unhandled zone exceptions
      CrashReportingService.instance.recordError(
        error,
        stack,
        reason: 'runZonedGuarded unhandled zone error',
        fatal: true,
      );
    },
  );
}

Future<void> _launchSupportEmail(String subject) async {
  final uri = Uri(
    scheme: 'mailto',
    path: 'support@runcyra.com',
    queryParameters: <String, String>{'subject': subject},
  );
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e, st) {
    unawaited(
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'support_email_launch_failed',
      ),
    );
  }
}

/// Self-contained (no Material/Directionality ancestor assumed) fallback shown
/// in place of any widget that throws during build in production.
class _CyraErrorFallback extends StatelessWidget {
  const _CyraErrorFallback({this.errorCode = 'RENDER_ERR'});

  final String errorCode;

  @override
  Widget build(BuildContext context) {
    return Localizations(
      locale: AppLocaleController.instance.value,
      delegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Container(
          padding: const EdgeInsets.all(20),
          alignment: Alignment.center,
          color: AppTheme.shellBackground,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.shellBorder),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.cloud_off_rounded,
                  color: AppTheme.shellMuted,
                  size: 36,
                ),
                const SizedBox(height: 12),
                Text(
                  'This section hit a snag.\nTry again in a moment.'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${'Code'.tr()}: $errorCode',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    CyraFocusableTap(
                      semanticLabel: 'Retry'.tr(),
                      excludeSemantics: true,
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        AppRefreshService.instance.bump();
                        Navigator.maybeOf(context)?.maybePop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF005FC6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Retry'.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    CyraFocusableTap(
                      semanticLabel: 'Contact support'.tr(),
                      excludeSemantics: true,
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => unawaited(
                        _launchSupportEmail(
                          'RunCyra Error Report ($errorCode)',
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.shellBackground,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF7A7A80),
                            width: 1.0,
                          ),
                        ),
                        child: Text(
                          'Contact support'.tr(),
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontSize: 12,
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
        ),
      ),
    );
  }
}

/// Blocking screen rendered when device integrity verification fails (root, jailbreak, emulator, debugger).
class _DeviceCompromisedScreen extends StatelessWidget {
  const _DeviceCompromisedScreen({this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0C0C0E),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.red.withValues(alpha: 0.12),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.4),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.gpp_bad_rounded,
                    color: Colors.redAccent,
                    size: 48,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'SECURITY VIOLATION',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.5,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Environment Integrity Compromised',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'This device shows signs of being rooted, jailbroken, running an unauthorized emulator, or has an active debugger attached.\n\nTo safeguard athlete biometric records, personal data, and cryptographic keys, local cached sessions have been purged and access is locked.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: const Text(
                    'STATUS: SYSTEM LOCKED (SEC_INTEGRITY_01)',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    if (onRetry != null)
                      FilledButton.icon(
                        onPressed: onRetry,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF005FC6),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text('Verify device again'.tr()),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => unawaited(
                        _launchSupportEmail(
                          'RunCyra Security Lockout (SEC_INTEGRITY_01)',
                        ),
                      ),
                      style:
                          OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                          ).copyWith(
                            side: AppTheme.focusableBorderSide(
                              AppTheme.controlBorder,
                            ),
                          ),
                      icon: const Icon(Icons.support_agent_rounded, size: 18),
                      label: const Text('Kontaktovat podporu'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RuncyraApp extends StatefulWidget {
  const RuncyraApp({super.key, this.bootstrapApp = true});

  final bool bootstrapApp;

  @override
  State<RuncyraApp> createState() => _RuncyraAppState();
}

class _RuncyraAppState extends State<RuncyraApp> with WidgetsBindingObserver {
  final AppLinks _appLinks = AppLinks();
  bool _initialLinkHandled = false;
  bool _authReconcileInProgress = false;
  final bool _isBootstrapping = false;
  bool _authListenerAttached = false;
  bool _isPrivacyShieldActive = kReleaseMode;
  String? _privacyShieldError;
  bool _isDeviceCompromised = false;
  bool _isAthleteConnectDialogOpen = false;
  bool _isReauthenticating = false;
  bool _sessionWarningShown = false;
  Timer? _sessionTimeoutWarningTimer;
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<Uri>? _deepLinkSubscription;

  // Unity bridge
  static final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();
  late final BridgeRouter _bridgeRouter = BridgeRouter(
    navigatorKey: _navigatorKey,
  );

  void _onFocusActivity() {
    if (!_isPrivacyShieldActive) {
      AppSecurityService.instance.recordActivityThrottled();
    }
  }

  Future<void> _checkSessionTimeoutWarning() async {
    if (!mounted || _isPrivacyShieldActive || _isDeviceCompromised) return;
    final remaining = await AppSecurityService.instance
        .remainingBeforeTimeout();
    if (remaining == null || !mounted || _isPrivacyShieldActive) return;
    if (remaining == Duration.zero) {
      final enforceSecurity =
          kReleaseMode || !OfflineModeService.instance.isOfflineMode;
      if (enforceSecurity) {
        setState(() {
          _isPrivacyShieldActive = true;
          _sessionWarningShown = false;
        });
      }
      return;
    }
    if (remaining <= const Duration(seconds: 60) && !_sessionWarningShown) {
      final dialogContext = _navigatorKey.currentContext;
      if (dialogContext == null || !dialogContext.mounted) return;
      _sessionWarningShown = true;
      await showDialog<void>(
        context: dialogContext,
        barrierDismissible: true,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Semantics(
            header: true,
            headingLevel: 2,
            child: Text('Session expiring soon'.tr(ctx)),
          ),
          content: Text(
            'Your session will lock soon due to inactivity.'.tr(ctx),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final navigator = Navigator.of(ctx);
                final ok = await AppSecurityService.instance
                    .authenticateWithBiometrics(
                      reason: 'Disable timeout'.tr(ctx),
                    );
                if (!ok) return;
                final saved = await AppSecurityService.instance
                    .setSessionTimeoutMinutes(null);
                if (!saved) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Could not save session timeout.'.tr(ctx),
                        ),
                      ),
                    );
                  }
                  return;
                }
                if (navigator.mounted) navigator.pop();
              },
              child: Text('Disable timeout'.tr(ctx)),
            ),
            FilledButton(
              onPressed: () {
                unawaited(AppSecurityService.instance.extendSession());
                Navigator.of(ctx).pop();
              },
              child: Text('Extend session'.tr(ctx)),
            ),
          ],
        ),
      );
      _sessionWarningShown = false;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_onFocusActivity);
    _sessionTimeoutWarningTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(_checkSessionTimeoutWarning()),
    );
    _bridgeRouter.attach();
    LocalNotificationService.instance.setResponseHandler(
      _handleNotificationResponse,
    );
    _setupGlobalDeepLinks();
    if (widget.bootstrapApp) {
      _bootstrapApp();
    }
  }

  @override
  void dispose() {
    _sessionTimeoutWarningTimer?.cancel();
    FocusManager.instance.removeListener(_onFocusActivity);
    LocalNotificationService.instance.setResponseHandler(null);
    _bridgeRouter.detach();
    _deepLinkSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    super.dispose();
  }

  bool _handledInitialNotification = false;

  void _handleNotificationResponse(NotificationResponse response) {
    _dispatchNotificationPayload(response.payload);
  }

  void _dispatchNotificationPayload(String? payload) {
    final route = PushNotificationHandler.resolveRouteForPayload(payload);
    if (route == null) return;
    _navigatorKey.currentState?.pushNamed(route);
  }

  Future<void> _handleInitialNotificationLaunch() async {
    if (_handledInitialNotification) return;
    _handledInitialNotification = true;
    final payload = await LocalNotificationService.instance
        .getLaunchNotificationPayload();
    if (payload == null || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _dispatchNotificationPayload(payload);
    });
  }

  void _setupGlobalDeepLinks() {
    _deepLinkSubscription = _appLinks.uriLinkStream.listen((uri) async {
      await _handleIncomingAppUri(uri);
    });
  }

  Future<void> _handleIncomingAppUri(
    Uri uri, {
    bool isInitialLaunch = false,
  }) async {
    final isHttpsOAuthCallback =
        uri.scheme == 'https' &&
        uri.host == 'runcyra.com' &&
        uri.path.startsWith('/auth/');
    final isSupportedAppScheme =
        uri.scheme == 'runcyra' || (kDebugMode && uri.scheme == 'athletics');
    if (!isHttpsOAuthCallback && !isSupportedAppScheme) return;

    if (kDebugMode && uri.host == 'debug-nav') {
      final tab = int.tryParse(uri.queryParameters['tab'] ?? '') ?? 0;
      final sub = int.tryParse(uri.queryParameters['sub'] ?? '');
      debugPreviewNavNotifier.value = (
        tab: tab,
        sub: sub,
        seq: DateTime.now().microsecondsSinceEpoch,
      );
      return;
    }

    // Fail-closed: never process, queue, or replay external deep links while
    // the device is compromised or the privacy shield is active.
    if (_isDeviceCompromised || _isPrivacyShieldActive) {
      return;
    }

    if (isHttpsOAuthCallback) {
      if (OfflineModeService.instance.isOfflineMode) {
        return;
      }
      if (uri.path == '/auth/strava/callback') {
        GuardedOAuthLinkBus.instance.emit(uri);
        final success = await StravaAuthService.instance.handleDeepLink(uri);
        if (success && !OfflineModeService.instance.isOfflineMode) {
          unawaited(ActivitySyncService.instance.autoSyncSilently(force: true));
        }
      } else if (uri.path == '/auth/garmin/callback') {
        GuardedOAuthLinkBus.instance.emit(uri);
        await GarminAuthService.instance.handleDeepLink(uri);
      } else if (uri.path == '/auth/aws/callback') {
        GuardedOAuthLinkBus.instance.emit(uri);
        await AwsAuthService.instance.handleOAuthCallback(uri);
      }
      return;
    }

    if (uri.host == 'athlete') {
      void runConnect() {
        if (_isDeviceCompromised || _isPrivacyShieldActive) return;
        unawaited(_connectAthleteFromDeepLink(uri));
      }

      if (isInitialLaunch || _navigatorKey.currentContext == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => runConnect());
      } else {
        runConnect();
      }
      return;
    }

    if ((uri.host == 'run' &&
            (uri.path == '/quick_start' ||
                uri.path == '/quick-start' ||
                uri.path.isEmpty)) ||
        uri.host == 'quick_start' ||
        uri.host == 'quick-start') {
      void pushRecording() {
        if (_isDeviceCompromised || _isPrivacyShieldActive) return;
        _navigatorKey.currentState?.push(
          cyraPageRoute<void>(
            routeName: '/activity_recording_screen',
            title: 'Activity Recording',
            builder: (_) => const ActivityRecordingScreen(),
          ),
        );
      }

      if (isInitialLaunch || _navigatorKey.currentState == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => pushRecording());
      } else {
        pushRecording();
      }
      return;
    }

    if (kDebugMode &&
        (uri.host == 'strava-auth' ||
            uri.host == 'strava-callback' ||
            uri.host == 'oauth-callback')) {
      if (OfflineModeService.instance.isOfflineMode) return;
      GuardedOAuthLinkBus.instance.emit(uri);
      final success = await StravaAuthService.instance.handleDeepLink(uri);
      if (success && !OfflineModeService.instance.isOfflineMode) {
        unawaited(ActivitySyncService.instance.autoSyncSilently(force: true));
      }
      return;
    }
    if (kDebugMode && uri.host == 'garmin-auth') {
      if (OfflineModeService.instance.isOfflineMode) return;
      GuardedOAuthLinkBus.instance.emit(uri);
      await GarminAuthService.instance.handleDeepLink(uri);
      return;
    }
    if (kDebugMode && uri.host == 'aws-auth') {
      if (OfflineModeService.instance.isOfflineMode) return;
      GuardedOAuthLinkBus.instance.emit(uri);
      await AwsAuthService.instance.handleOAuthCallback(uri);
      return;
    }
  }

  Future<void> _connectAthleteFromDeepLink(Uri uri) async {
    if (_isDeviceCompromised ||
        _isPrivacyShieldActive ||
        _isAthleteConnectDialogOpen) {
      return;
    }
    final targetId = parseAthleteDeepLinkUserId(uri);
    final navContext = _navigatorKey.currentContext;
    if (targetId == null) {
      if (navContext != null && navContext.mounted) {
        CyraSnackBar.show(
          navContext,
          message: 'Invalid or custom athlete code.'.tr(navContext),
          backgroundColor: AppTheme.danger,
        );
      }
      return;
    }

    String myUserId = 'current_user';
    try {
      final profile = await UserProfileService().getProfile();
      final slug = profile.name.trim().toLowerCase().replaceAll(
        RegExp(r'\s+'),
        '_',
      );
      if (slug.isNotEmpty) {
        myUserId = 'usr_$slug';
      }
    } catch (_) {
      // Fallback to default local user ID when profile cannot be loaded yet.
    }

    if (targetId == myUserId) {
      final ctx = _navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        CyraSnackBar.show(
          ctx,
          message: 'Invalid or custom athlete code.'.tr(ctx),
          backgroundColor: AppTheme.danger,
        );
      }
      return;
    }

    if (_isDeviceCompromised ||
        _isPrivacyShieldActive ||
        _isAthleteConnectDialogOpen) {
      return;
    }
    final dialogCtx = _navigatorKey.currentContext;
    if (dialogCtx == null || !dialogCtx.mounted) return;

    bool allowLiveTraining = false;
    bool? confirmed;
    _isAthleteConnectDialogOpen = true;
    try {
      confirmed = await showDialog<bool>(
        context: dialogCtx,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            scrollable: true,
            title: Text('Connect with athlete'.tr(ctx)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mutual follow request for ID: {id}'.trWith({
                    'id': targetId,
                  }, ctx),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Allow live-training visibility'.tr(ctx)),
                  value: allowLiveTraining,
                  onChanged: (val) =>
                      setDialogState(() => allowLiveTraining = val),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('Cancel'.tr(ctx)),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text('Connect'.tr(ctx)),
              ),
            ],
          ),
        ),
      );
    } finally {
      _isAthleteConnectDialogOpen = false;
    }

    if (confirmed != true || _isDeviceCompromised || _isPrivacyShieldActive) {
      return;
    }

    final connected = await AthleteConnectionService.instance.connectViaQr(
      myUserId,
      targetId,
      canViewLiveTraining: allowLiveTraining,
    );
    final ctx = _navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    if (connected != null) {
      CyraSnackBar.show(
        ctx,
        message: '${'Athlete connected'.tr(ctx)}: ${connected.name}',
        icon: Icons.check_circle_rounded,
        backgroundColor: AppTheme.accessibleGreen,
      );
    } else {
      CyraSnackBar.show(
        ctx,
        message: 'Invalid or custom athlete code.'.tr(ctx),
        backgroundColor: AppTheme.danger,
      );
    }
  }

  void _bootstrapApp() {
    // Non-blocking locale & encrypted storage pre-warm so frame 1 mounts without racing Hive init
    unawaited(AppLocaleController.instance.load().catchError((_) {}));
    unawaited(UnitPreferencesService.instance.init().catchError((_) {}));
    unawaited(OfflineModeService.instance.init().catchError((_) {}));
    unawaited(SecureStorageService.instance.init().catchError((_) {}));

    // Fast-boot preloader optimization: defer heavy tasks until the first frame paints
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_finishDeferredBootstrap());
    });
  }

  Future<void> _finishDeferredBootstrap() async {
    // Defer hardware & secondary services until post-first-frame
    unawaited(ConnectivityService.instance.initialize());
    unawaited(LocalNotificationService.instance.initialize());
    unawaited(HapticService.init());
    unawaited(AppMotion.init());
    unawaited(GraphicsQualityService.instance.init());
    unawaited(MonetizationService.instance.initialize());
    RuntimeAntiCheatService.instance.initialize();
    try {
      // Initialize offline state and secure storage in parallel, then wire security pinning and cloud backends
      await Future.wait([
        OfflineModeService.instance.init(),
        SecureStorageService.instance.init(),
        AppSecurityService.instance.loadSessionTimeoutPreference(),
      ]);
      AwsSyncService.instance.attachOnlineDrainListener();
      unawaited(PrivacyGeofenceService.instance.init());
      if (!kIsWeb &&
          (kReleaseMode || !OfflineModeService.instance.isOfflineMode)) {
        HttpOverrides.global = SpkiPinningService.instance
            .createHttpOverrides();
      }
      CrashReportingService.instance.configureHttpTransport();
      if (!OfflineModeService.instance.isOfflineMode) {
        unawaited(
          MetricKitTelemetryService.instance
              .forwardDiagnosticsToCrashReporting(),
        );
      }
      // Validate HMAC key and run auth init, deep-link handling, and device integrity checks concurrently
      AppSecurityService.validateHmacKey(AwsConfig.hmacSecretKey);
      final bootstrapResults = await Future.wait([
        AppSecurityService.instance.isDeviceCompromised(
          allowOfflineTesting:
              !kReleaseMode && OfflineModeService.instance.isOfflineMode,
        ),
        if (!OfflineModeService.instance.isOfflineMode)
          _initializeAWSBackends().then((_) {
            _listenForAwsAuth();
            unawaited(AwsSyncService.instance.drainOfflineQueue());
            return false;
          }),
      ]);
      final isCompromised = bootstrapResults.first;
      if (isCompromised) {
        debugPrint(
          '🚨 [SECURITY COMPROMISED] Device integrity violation detected! Wiping sensitive tokens and locking app.',
        );
        // Fail-closed: wipe sensitive tokens and credentials
        try {
          await SecureStorageService.instance.clear();
          await AppSecurityService.instance.clearSession();
          await AwsAuthService.instance.signOut(forceWipeWithoutBackup: true);
          await StravaAuthService.instance.clearAll();
          await GarminAuthService.instance.clearAll();
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'main_compromised_wipe_failed',
            ),
          );
        }

        if (mounted) {
          setState(() {
            _isDeviceCompromised = true;
          });
        }
        return;
      }
      final enforceSecurity =
          kReleaseMode || !OfflineModeService.instance.isOfflineMode;
      if (enforceSecurity) {
        await _checkSessionExpirationAndUnlock();
      } else {
        unawaited(AppSecurityService.instance.recordActivity());
      }
      if (!_isDeviceCompromised && !_isPrivacyShieldActive) {
        await _handleInitialLink();
      }
      unawaited(_handleInitialNotificationLaunch());

      // Initialize background Health synchronization worker asynchronously
      unawaited(
        HealthSyncWorker.instance.initialize().then((_) {
          return HealthSyncWorker.instance.registerPeriodicSync();
        }),
      );

      // Auto-sync Strava activities on app startup if already connected
      unawaited(
        StravaAuthService.instance.init().then((_) {
          if (StravaAuthService.instance.isConnected) {
            ActivitySyncService.instance.autoSyncSilently();
          }
        }),
      );
    } catch (e, st) {
      // Cloud services should not take down the already-visible local app.
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'main_deferred_bootstrap_failed',
        ),
      );
    }
  }

  Future<void> _initializeAWSBackends() async {
    debugPrint(
      "Initializing natively with AWS Serverless Database, DynamoDB and Cognito.",
    );
    // Always initialize our AWS-native Auth and Backup engines!
    await AwsAuthService.instance.init();
    AwsBackupService.instance.init();
  }

  Future<void> _handleInitialLink() async {
    if (_initialLinkHandled) return;
    _initialLinkHandled = true;
    try {
      final uri = await _appLinks.getInitialLink();
      if (uri != null) {
        await _handleIncomingAppUri(uri, isInitialLaunch: true);
      }
    } catch (e, st) {
      // Ignore initial deep-link errors here; the settings screen shows feedback
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'main_initial_link_failed',
        ),
      );
    }
  }

  void _listenForAwsAuth() {
    if (_authListenerAttached) return;
    if (!AwsAuthService.instance.isReady) return;

    _authListenerAttached = true;
    _authSubscription = AwsAuthService.instance.onAuthStateChange.listen((
      data,
    ) async {
      if (data.event == AuthChangeEvent.initialSession ||
          data.event == AuthChangeEvent.signedIn) {
        if (_authReconcileInProgress) return;
        _authReconcileInProgress = true;
        try {
          final backupService = AwsBackupService.instance;
          final shouldPreferRestore = await backupService
              .hasPendingRestoreAfterSignOut();
          final result = await backupService.reconcileAfterSignIn(
            preferCloudRestore: shouldPreferRestore,
          );
          if (shouldPreferRestore &&
              result.action != 'restore_attempt_failed' &&
              result.action != 'newer_cloud_restore_failed') {
            await backupService.clearPendingRestoreAfterSignOut();
          }
          if (result.restored) {
            AppRefreshService.instance.bump();
          }
          unawaited(AwsSyncService.instance.drainOfflineQueue());
        } catch (e, st) {
          // Backup restore/sync should never block auth state propagation.
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'main_signin_backup_reconcile_failed',
            ),
          );
        } finally {
          _authReconcileInProgress = false;
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isBootstrapping) return;
    final enforceSecurity =
        kReleaseMode || !OfflineModeService.instance.isOfflineMode;
    if (state == AppLifecycleState.resumed) {
      if (enforceSecurity) {
        unawaited(_checkSessionExpirationAndUnlock());
      }
      if (AwsAuthService.instance.isReady &&
          !OfflineModeService.instance.isOfflineMode) {
        unawaited(
          AwsBackupService.instance.flushPendingSync(reason: 'app_resumed'),
        );
        unawaited(AwsSyncService.instance.drainOfflineQueue());
        if (StravaAuthService.instance.isConnected) {
          unawaited(ActivitySyncService.instance.autoSyncSilently());
        }
      }
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (enforceSecurity && mounted && !_isPrivacyShieldActive) {
        setState(() => _isPrivacyShieldActive = true);
      }
      if (AwsAuthService.instance.isReady &&
          !OfflineModeService.instance.isOfflineMode) {
        unawaited(
          AwsBackupService.instance.flushPendingSync(
            reason: 'app_backgrounded',
          ),
        );
      }
    }
  }

  Future<void> _checkSessionExpirationAndUnlock() async {
    if (_isReauthenticating) return;
    try {
      final lockoutLoaded = await AppSecurityService.instance
          .loadLockoutState();
      if (!lockoutLoaded && kReleaseMode) {
        if (mounted) {
          setState(() => _isPrivacyShieldActive = true);
        }
        return;
      }
      if (AppSecurityService.instance.isLockedOut) {
        final wait =
            AppSecurityService.instance.remainingLockoutDuration.inSeconds;
        debugPrint(
          '[Security] Biometric authentication is locked out ($wait s remaining)',
        );
        if (mounted) {
          setState(() => _isPrivacyShieldActive = true);
        }
        return;
      }
      final isExpired = await AppSecurityService.instance.isSessionExpired();
      if (isExpired) {
        if (mounted && !_isPrivacyShieldActive) {
          setState(() => _isPrivacyShieldActive = true);
        }
        _isReauthenticating = true;
        final unlocked = await AppSecurityService.instance
            .authenticateWithBiometrics(
              reason: 'Your session expired. Verify your identity to unlock.'
                  .tr(),
            );
        _isReauthenticating = false;
        if (!unlocked) {
          // Keep privacy shield active and refresh lockout UI if triggered
          if (mounted) {
            setState(() => _isPrivacyShieldActive = true);
          }
          return;
        }
      }
      await AppSecurityService.instance.recordActivity();
      if (mounted) {
        setState(() {
          _isPrivacyShieldActive = false;
          _privacyShieldError = null;
        });
      }
    } catch (e) {
      debugPrint('[Security] Session unlock exception: $e');
      _isReauthenticating = false;
      // FAIL CLOSED: Keep privacy shield active. Do NOT dismiss the shield.
      if (mounted) {
        setState(() => _isPrivacyShieldActive = true);
      }
    }
  }

  Future<void> _signOutFromPrivacyShield() async {
    if (mounted && _privacyShieldError != null) {
      setState(() => _privacyShieldError = null);
    }
    try {
      await AwsAuthService.instance.signOut(forceWipeWithoutBackup: true);
      if (AwsAuthService.instance.isSignedIn) {
        throw StateError('Sign-out did not complete cleanly.');
      }
      await SecureStorageService.instance.clear();
      await TrainingService().clearSessions();
      await PrivacyConsentService.instance.eraseAllLocalData();
      await AppSecurityService.instance.clearSession();
      if (mounted) {
        setState(() {
          _isPrivacyShieldActive = false;
          _privacyShieldError = null;
        });
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'privacy_shield_sign_out_failed',
        ),
      );
      // FAIL CLOSED: Never dismiss privacy shield when sign-out or purge fails.
      if (mounted) {
        setState(() {
          _isPrivacyShieldActive = true;
          _privacyShieldError =
              'Sign-out failed. Check your connection and try again.'.tr();
        });
      }
    }
  }

  Widget _wrapReduceMotionMediaQuery(BuildContext context, Widget? child) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppMotion.reduceMotionOverride,
      child: child,
      builder: (context, reduced, innerChild) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(disableAnimations: mq.disableAnimations || reduced),
          child: innerChild ?? const SizedBox.shrink(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isDeviceCompromised) {
      return ValueListenableBuilder<Locale>(
        valueListenable: AppLocaleController.instance,
        builder: (context, locale, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Runcyra — Security Alert',
          locale: locale,
          supportedLocales: AppLocaleController.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.getTheme(),
          builder: _wrapReduceMotionMediaQuery,
          home: _DeviceCompromisedScreen(
            onRetry: () async {
              final compromised = await AppSecurityService.instance
                  .isDeviceCompromised(
                    allowOfflineTesting:
                        !kReleaseMode &&
                        OfflineModeService.instance.isOfflineMode,
                  );
              if (!compromised && mounted) {
                setState(() => _isDeviceCompromised = false);
              }
            },
          ),
        ),
      );
    }

    if (_isBootstrapping) {
      return ValueListenableBuilder<Locale>(
        valueListenable: AppLocaleController.instance,
        builder: (context, locale, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Runcyra — Starting',
          locale: locale,
          supportedLocales: AppLocaleController.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: _wrapReduceMotionMediaQuery,
          home: const _RuncyraStartupScreen(),
        ),
      );
    }

    return ValueListenableBuilder<Locale>(
      valueListenable: AppLocaleController.instance,
      builder: (context, locale, _) => ValueListenableBuilder<String>(
        valueListenable: CyraRouteTitleObserver.instance.activeTitle,
        builder: (context, activeTitle, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: _navigatorKey,
          onGenerateTitle: (_) =>
              CyraRouteTitleObserver.formatBrandLabel(activeTitle),
          locale: locale,
          supportedLocales: AppLocaleController.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          localeResolutionCallback: (deviceLocale, _) {
            return locale;
          },
          theme: AppTheme.getTheme(),
          scrollBehavior: const CyraScrollBehavior(),
          onGenerateRoute: AppRoutes.generate,
          navigatorObservers: <NavigatorObserver>[
            CyraRouteTitleObserver.instance,
          ],
          home: ErrorBoundary(
            screenName: 'MainShell',
            child: const MainShell(),
          ),
          builder: (context, child) {
            return _wrapReduceMotionMediaQuery(
              context,
              Focus(
                canRequestFocus: false,
                onKeyEvent: (_, _) {
                  if (!_isPrivacyShieldActive) {
                    AppSecurityService.instance.recordActivityThrottled();
                  }
                  return KeyEventResult.ignored;
                },
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (event) {
                    if (AppSecurityService.instance.isTouchObscured(event)) {
                      debugPrint(
                        '🚨 [SECURITY] Obscured pointer event detected. Discarding potential tapjacking overlay.',
                      );
                      return;
                    }
                    if (!_isPrivacyShieldActive) {
                      AppSecurityService.instance.recordActivityThrottled();
                    }
                  },
                  child: CyraScaffoldMessenger(
                    child: Stack(
                      children: [
                        if (child != null)
                          InertBackgroundScope(
                            inert: _isPrivacyShieldActive,
                            child: child,
                          ),
                        _PrivacyShieldOverlay(
                          active: _isPrivacyShieldActive,
                          errorMessage: _privacyShieldError,
                          onUnlock: () =>
                              unawaited(_checkSessionExpirationAndUnlock()),
                          onSignOut: () =>
                              unawaited(_signOutFromPrivacyShield()),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RuncyraStartupScreen extends StatefulWidget {
  const _RuncyraStartupScreen();

  @override
  State<_RuncyraStartupScreen> createState() => _RuncyraStartupScreenState();
}

class _RuncyraStartupScreenState extends State<_RuncyraStartupScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  late final Animation<double> _breathAnimation = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutSine,
  );
  late final Animation<double> _breathScaleAnimation = Tween<double>(
    begin: 0.985,
    end: 1.005,
  ).animate(_breathAnimation);
  late final Animation<double> _breathOpacityAnimation = Tween<double>(
    begin: 0.92,
    end: 1.0,
  ).animate(_breathAnimation);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const Color obsidianBg = Color(0xFF000000);

    return Scaffold(
      backgroundColor: obsidianBg,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Understated top-center atmospheric sheen (no harsh neon blobs)
          Positioned(
            top: -140,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  width: 360,
                  height: 360,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: <Color>[
                        Colors.white.withValues(alpha: 0.035),
                        Colors.transparent,
                      ],
                      stops: const <double>[0.0, 1.0],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Central restrained top-lit obsidian monogram platter
          SafeArea(
            child: Center(
              child: ScaleTransition(
                scale: _breathScaleAnimation,
                child: FadeTransition(
                  opacity: _breathOpacityAnimation,
                  child: RepaintBoundary(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // Top-lit obsidian squircle platter (1px vertical hairline)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(30),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                Colors.white.withValues(alpha: 0.16),
                                Colors.white.withValues(alpha: 0.04),
                              ],
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.48),
                                blurRadius: 30,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(1.0),
                            child: Container(
                              width: 118,
                              height: 118,
                              decoration: BoxDecoration(
                                color: const Color(0xFF141416),
                                borderRadius: BorderRadius.circular(29),
                              ),
                              padding: const EdgeInsets.all(20),
                              child: Image.asset(
                                'assets/runcyra_monogram.png',
                                fit: BoxFit.contain,
                                cacheWidth: 256,
                                cacheHeight: 256,
                                semanticLabel: 'Runcyra logo',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),

                        // Typography: Clean Apple SF Pro Display Wordmark
                        const Text(
                          'RUNCYRA',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 4.8,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Subtitle: Understated Athletic Intelligence
                        Text(
                          'ATHLETIC INTELLIGENCE',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.textTertiary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 3.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Minimalist Apple Native Activity Indicator
          Positioned(
            left: 0,
            right: 0,
            bottom: 56,
            child: SafeArea(
              child: Center(
                child: CupertinoActivityIndicator(
                  radius: 9,
                  color: Colors.white.withValues(alpha: 0.50),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Privacy shield laid over the app while it is backgrounded or locked.
///
/// Asymmetric on purpose:
/// * **Appears instantly.** The OS captures the app-switcher snapshot right
///   after `inactive`/`paused`; a fade-in would leak biometric data into it.
/// * **Dissolves smoothly** on unlock — the shield softly scales away while the
///   content underneath fades back, so returning to the app feels calm.
/// Once fully hidden it leaves the tree entirely (no hit-testing, semantics or
/// painting cost).
class _PrivacyShieldOverlay extends StatefulWidget {
  const _PrivacyShieldOverlay({
    required this.active,
    this.errorMessage,
    this.onUnlock,
    this.onSignOut,
  });

  final bool active;
  final String? errorMessage;
  final VoidCallback? onUnlock;
  final VoidCallback? onSignOut;

  @override
  State<_PrivacyShieldOverlay> createState() => _PrivacyShieldOverlayState();
}

class _PrivacyShieldOverlayState extends State<_PrivacyShieldOverlay>
    with SingleTickerProviderStateMixin {
  Timer? _lockoutTimer;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.active ? 1.0 : 0.0,
  )..addStatusListener((_) => setState(() {}));

  late final Animation<double> fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );

  late final Animation<double> lift = Tween<double>(
    begin: 1.06,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: AppMotion.emphasized));

  @override
  void initState() {
    super.initState();
    _syncLockoutTimer();
  }

  @override
  void didUpdateWidget(covariant _PrivacyShieldOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      if (widget.active) {
        _controller.value = 1.0; // Never animate in — see class docs.
      } else if (AppMotion.reduced(context)) {
        _controller.value = 0.0;
      } else {
        _controller.reverse();
      }
    }
    _syncLockoutTimer();
  }

  void _syncLockoutTimer() {
    final shouldTick = widget.active && AppSecurityService.instance.isLockedOut;
    if (shouldTick && _lockoutTimer == null) {
      _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (!widget.active || !AppSecurityService.instance.isLockedOut) {
          _stopLockoutTimer();
        }
        setState(() {});
      });
    } else if (!shouldTick) {
      _stopLockoutTimer();
    }
  }

  void _stopLockoutTimer() {
    _lockoutTimer?.cancel();
    _lockoutTimer = null;
  }

  @override
  void dispose() {
    _stopLockoutTimer();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.isDismissed) return const SizedBox.shrink();

    final isLockedOut = AppSecurityService.instance.isLockedOut;
    if (widget.active && isLockedOut && _lockoutTimer == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncLockoutTimer();
      });
    }
    final remainingSeconds = isLockedOut
        ? AppSecurityService.instance.remainingLockoutDuration.inSeconds.clamp(
            1,
            3600,
          )
        : 0;

    return Positioned.fill(
      child: AccessibleInTreeOverlayScope(
        active: widget.active,
        semanticLabel: 'Privacy protection active'.tr(context),
        onDismiss: null,
        child: FadeTransition(
          opacity: fade,
          child: Material(
            color: const Color(0xFF0D1117),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.15),
                  radius: 0.9,
                  colors: <Color>[Color(0xFF0F2A1E), Color(0xFF0D1117)],
                ),
              ),
              child: Center(
                child: ScaleTransition(
                  scale: lift,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(
                              0xFF00FF66,
                            ).withValues(alpha: 0.06),
                            border: Border.all(
                              color: const Color(
                                0xFF00FF66,
                              ).withValues(alpha: 0.28),
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: const Color(
                                  0xFF00FF66,
                                ).withValues(alpha: 0.18),
                                blurRadius: 36,
                                spreadRadius: -6,
                              ),
                            ],
                          ),
                          child: Icon(
                            isLockedOut
                                ? Icons.timer_outlined
                                : Icons.shield_outlined,
                            color: isLockedOut
                                ? const Color(0xFFFF9F0A)
                                : const Color(0xFF00FF66),
                            size: 52,
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'RUNCYRA SECURE SHIELD',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                        ),
                        if (isLockedOut) ...<Widget>[
                          const SizedBox(height: 12),
                          Semantics(
                            liveRegion: true,
                            container: true,
                            label: 'Too many failed attempts. Try again later.',
                            child: const SizedBox.shrink(),
                          ),
                          Text(
                            'Too many failed attempts. Try again in {seconds} s.'
                                .tr()
                                .replaceAll('{seconds}', '$remainingSeconds'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        if (widget.errorMessage != null) ...<Widget>[
                          const SizedBox(height: 12),
                          Semantics(
                            liveRegion: true,
                            container: true,
                            child: Text(
                              widget.errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFFF453A),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                        if (widget.onUnlock != null) ...<Widget>[
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            onPressed: isLockedOut ? null : widget.onUnlock,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF00FF66),
                              disabledForegroundColor: Colors.white38,
                              side: BorderSide(
                                color: isLockedOut
                                    ? Colors.white24
                                    : const Color(
                                        0xFF00FF66,
                                      ).withValues(alpha: 0.45),
                              ),
                            ).withFocusRingSide(),
                            icon: const Icon(Icons.lock_open_rounded, size: 18),
                            label: Text(
                              isLockedOut
                                  ? 'Locked ({seconds} s)'.tr().replaceAll(
                                      '{seconds}',
                                      '$remainingSeconds',
                                    )
                                  : 'Unlock app'.tr(),
                            ),
                          ),
                        ],
                        if (widget.onSignOut != null) ...<Widget>[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: widget.onSignOut,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white70,
                            ),
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: Text('Sign out'.tr()),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
