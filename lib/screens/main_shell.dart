import 'package:flutter/foundation.dart';
import '../widgets/cyra/accessible_in_tree_overlay_scope.dart';
import '../widgets/cyra/cyra_landmark_scope.dart';
import '../widgets/cyra/cyra_route_title.dart';
import '../widgets/common/feedback_history_sheet.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../localization/app_strings.dart';
import '../services/crash_reporting_service.dart';
import '../services/haptic_service.dart';
import 'command_deck_screen.dart';
import 'onboarding/apple_runner_onboarding_screen.dart';
import 'today/apple_today_screen.dart';
import '../models/training_session.dart';
import '../services/app_refresh_service.dart';
import '../services/aws/aws_auth_service.dart';
import '../services/aws/aws_backup_service.dart';
import '../services/sync/aws_sync_service.dart';
import '../models/user_profile.dart';
import '../models/athlete_identity_profile.dart';
import '../models/shell_experience_models.dart';
import '../services/setup/athlete_identity_service.dart';
import '../services/setup/shell_experience_service.dart';
import '../services/training/quick_plan_generator_service.dart';
import '../services/training/training_plan_service.dart';
import '../services/training/training_service.dart';
import '../services/training/volume_goal_service.dart';
import 'training/training_shell.dart';
import 'training/activity_recording_screen.dart';
import 'nutrition/nutrition_screen.dart';
import 'profile_screen.dart';
import 'profile/settings_screen.dart';
import 'profile/data_privacy_screen.dart';
import '../services/monetization/monetization_service.dart';
import 'setup/welcome_onboarding_screen.dart';
import '../services/screen_registry.dart';
import '../widgets/spotlight_command_bar.dart';
import '../widgets/app_shell_navigation.dart';
import '../widgets/cyra/iconly_icons.dart';
import '../widgets/cyra/cyra_focus_visibility_scope.dart';
import '../widgets/cyra/juice_metrics.dart';
import '../services/effects/celebration_service.dart';
import '../services/native/app_intent_bridge_service.dart';
import '../services/native/watch_connectivity_service.dart';
import '../widgets/effects/particle_explosion_painter.dart';
import '../widgets/common/error_boundary.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import '../widgets/shell_tab_transition.dart';
import '../widgets/cyra/cyra_focusable_tap.dart';

/// Debug-only notifier used for live visual inspection of any shell tab /
/// sub-tab via `runcyra://debug-nav?tab=N&sub=M`.
final ValueNotifier<({int tab, int? sub, int seq})?> debugPreviewNavNotifier =
    ValueNotifier<({int tab, int? sub, int seq})?>(null);

class MainShell extends StatefulWidget {
  final int initialIndex;

  const MainShell({super.key, this.initialIndex = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex;
  bool _showSpotlight = false;
  final FocusNode _shellFocusNode = FocusNode();
  final FocusNode _mainContentFocusNode = FocusNode(debugLabel: 'MainContent');
  final ScrollController _todayScrollController = ScrollController();
  late final List<bool> _loadedScreens;
  late final List<int> _screenRevisions;
  late final List<Widget?> _screenCache;
  int _revision = AppRefreshService.instance.revision.value;
  int _accountEpoch = AppRefreshService.instance.accountEpoch.value;
  bool? _isOnboardingComplete;
  StreamSubscription<CelebrationType>? _celebrationSubscription;
  CelebrationType? _activeCelebration;
  ShellExperienceSnapshot _shellExperience = const ShellExperienceSnapshot(
    mode: ShellExperienceMode.full,
    primaryLabel: 'Today-first performance mode',
    workspaceTitle: 'Performance workspace',
    workspaceSummary:
        'Today, training, and one calmer workspace entry stay primary while nutrition, game, athletics, profile, and command systems stay grouped behind a single intentional layer.',
    commandDeckLabel: 'Command Deck',
    commandDeckSummary:
        'Open the full command stack from the workspace when you want the deeper operating system, not as a co-equal home tab.',
  );
  final AthleteIdentityService _identityService = AthleteIdentityService();
  final ShellExperienceService _shellExperienceService =
      const ShellExperienceService();
  final UserProfileService _profileService = UserProfileService();
  UserProfile? _profile;
  final TrainingService _trainingService = TrainingService();
  bool _refreshInFlight = false;
  int? _pendingRefreshRevision;
  String? _lastReportedTabTitle;

  static const int _screenCount = 5;
  List<AppShellDestination> _getNavDestinations(AthleteAppMode mode) {
    return <AppShellDestination>[
      const AppShellDestination(
        label: 'Today',
        icon: Icons.bolt_outlined,
        activeIcon: Icons.bolt_rounded,
        iconlyGlyph: IconlyGlyph.home,
        accent: Color(0xFFFF5E3A),
        background: AppTheme.shellBackground,
      ),
      const AppShellDestination(
        label: 'Training',
        icon: Icons.directions_run_outlined,
        activeIcon: Icons.directions_run_rounded,
        iconlyGlyph: IconlyGlyph.activity,
        accent: Color(0xFF0A84FF),
        background: AppTheme.shellBackground,
      ),
      const AppShellDestination(
        label: 'Nutrition',
        icon: Icons.local_fire_department_outlined,
        activeIcon: Icons.local_fire_department_rounded,
        iconlyGlyph: IconlyGlyph.flame,
        accent: Color(0xFF30D158),
        background: AppTheme.shellBackground,
      ),
      if (mode == AthleteAppMode.experimental)
        const AppShellDestination(
          label: 'Game',
          icon: Icons.sports_esports_outlined,
          activeIcon: Icons.sports_esports_rounded,
          iconlyGlyph: IconlyGlyph.trophy,
          accent: Color(0xFFFF9F0A),
          background: AppTheme.shellBackground,
        ),
      const AppShellDestination(
        label: 'Profile',
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        iconlyGlyph: IconlyGlyph.user,
        accent: Color(0xFFBF5AF2),
        background: AppTheme.shellBackground,
      ),
    ];
  }

  String _resolveShellTabLabel(BuildContext context, String key) {
    return key.tr(context);
  }

  Future<void> _setGameOrientationForIndex(int index) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _loadedScreens = List<bool>.filled(_screenCount, false);
    _screenRevisions = List<int>.filled(_screenCount, -1);
    _screenCache = List<Widget?>.filled(_screenCount, null);
    _loadedScreens[_currentIndex] = true;
    // Note: Defer _buildScreen(_currentIndex, _revision) to _resolveScreen() when _buildShell actually renders.
    // This avoids eagerly constructing the primary screen and its dozens of services during cold boot while
    // onboarding and shell state are still being determined.
    _shellFocusNode.requestFocus();
    AppRefreshService.instance.revision.addListener(_handleAppRefresh);
    AppRefreshService.instance.accountEpoch.addListener(_handleAccountReset);
    _celebrationSubscription = CelebrationService.instance.celebrationStream
        .listen((type) {
          if (mounted) {
            setState(() {
              _activeCelebration = type;
            });
          }
        });
    _intentSubscription = AppIntentBridgeService.instance.actions.listen(
      _handleAppIntentAction,
    );
    _watchCommandSubscription = WatchConnectivityService.instance.commands
        .listen(_handleWatchCommand);
    if (kDebugMode) {
      debugPreviewNavNotifier.addListener(_handleDebugPreviewNav);
      if (!kIsWeb) {
        _debugNavTimer = Timer.periodic(
          const Duration(milliseconds: 300),
          (_) => _pollDebugNavFile(),
        );
      }
    }
    AwsSyncService.instance.attachOnlineDrainListener();
    unawaited(_loadShellState());
  }

  Timer? _debugNavTimer;
  String _lastDebugNavCmd = '';
  Directory? _debugDocsDir;

  Future<void> _pollDebugNavFile() async {
    if (!kDebugMode || kIsWeb || !mounted) return;
    try {
      _debugDocsDir ??= await getApplicationDocumentsDirectory();
      final file = File('${_debugDocsDir!.path}/debug_nav.txt');
      if (!await file.exists()) return;
      final raw = (await file.readAsString()).trim();
      if (raw.isEmpty || raw == _lastDebugNavCmd) return;
      _lastDebugNavCmd = raw;
      final params = Uri(query: raw).queryParameters;
      final tab = int.tryParse(params['tab'] ?? '') ?? 0;
      final sub = int.tryParse(params['sub'] ?? '');
      debugPreviewNavNotifier.value = (
        tab: tab,
        sub: sub,
        seq: DateTime.now().microsecondsSinceEpoch,
      );
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'main_shell_debug_nav_poll_failed',
        ),
      );
    }
  }

  void _handleDebugPreviewNav() {
    if (!kDebugMode || !mounted) return;
    final req = debugPreviewNavNotifier.value;
    if (req == null) return;
    final tab = req.tab.clamp(0, _screenCount - 1);
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _loadedScreens[tab] = true;
      _currentIndex = tab;
    });
  }

  StreamSubscription<AppIntentAction>? _intentSubscription;
  StreamSubscription<WatchIncomingCommand>? _watchCommandSubscription;

  Future<void> _consumePendingAppIntent() async {
    final pending = await AppIntentBridgeService.instance
        .consumePendingAction();
    if (pending != null && mounted) {
      _handleAppIntentAction(pending);
    }
  }

  void _handleAppIntentAction(AppIntentAction action) {
    if (!mounted) return;
    switch (action.type) {
      case AppIntentActionType.startRecording:
        Navigator.of(context).push(
          cyraPageRoute<void>(
            routeName: '/activity_recording_screen',
            title: 'Activity Recording',
            builder: (_) =>
                ActivityRecordingScreen(initialActivityType: action.sport),
          ),
        );
        break;
      case AppIntentActionType.openToday:
        setState(() {
          _currentIndex = 0;
          _loadedScreens[0] = true;
        });
        break;
    }
  }

  Future<void> _handleWatchCommand(WatchIncomingCommand command) async {
    if (!mounted) return;
    switch (command.type) {
      case WatchCommandType.startRun:
        if (!ActivityRecordingScreen.isScreenOpen) {
          await Navigator.of(context).push(
            cyraPageRoute<void>(
              routeName: '/activity_recording_screen',
              title: 'Activity Recording',
              builder: (_) => const ActivityRecordingScreen(
                initialActivityType: ActivityType.running,
              ),
            ),
          );
        }
        break;
      case WatchCommandType.completedWorkout:
        final authUser = AwsAuthService.instance.currentUser;
        if (!AwsAuthService.instance.isSignedIn || authUser == null) {
          return;
        }
        final userId = authUser.id;
        final wipeEpoch = AwsBackupService.instance.wipeEpoch;
        // Fail closed: reject watch workouts missing or mismatching owner/epoch.
        if (command.userId == null || command.userId != userId) {
          return;
        }
        if (command.sessionEpoch == null || command.sessionEpoch != wipeEpoch) {
          return;
        }
        final session = WatchConnectivityService.buildStandaloneSession(
          command,
        );
        if (session == null) return;
        final existing = await _trainingService.getAllTrainingSessions();
        if (wipeEpoch != AwsBackupService.instance.wipeEpoch ||
            !AwsAuthService.instance.isSignedIn ||
            AwsAuthService.instance.currentUser?.id != userId) {
          return;
        }
        if (existing.any((s) => s.id == session.id)) return;
        await _trainingService.saveTrainingSessionWithCoachSync(session);
        if (wipeEpoch != AwsBackupService.instance.wipeEpoch ||
            !AwsAuthService.instance.isSignedIn ||
            AwsAuthService.instance.currentUser?.id != userId) {
          return;
        }
        AppRefreshService.instance.bump();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Watch workout saved'.tr(context))),
        );
        break;
      case WatchCommandType.pause:
      case WatchCommandType.resume:
      case WatchCommandType.lap:
      case WatchCommandType.stopRun:
        break;
    }
  }

  @override
  void reassemble() {
    super.reassemble();
    setState(() {
      _screenCache[_currentIndex] = null;
    });
  }

  Future<void> _loadShellState() async {
    if (!mounted) {
      return;
    }
    try {
      final results = await Future.wait([
        _identityService.isOnboardingComplete(),
        _identityService.load(fallbackName: 'Athlete'),
        _profileService.getProfile(),
      ]);
      if (!mounted) {
        return;
      }
      final isComplete = results[0] as bool;
      final identity = results[1] as AthleteIdentityProfile;
      final profile = results[2] as UserProfile;

      final shellExperience = _shellExperienceService.build(identity: identity);
      const maxIndex = 4;
      int? debugTab;
      String? debugModal;
      if (kDebugMode) {
        final prefs = await SharedPreferences.getInstance();
        if (!mounted) {
          return;
        }
        debugTab = prefs.getInt('debug_initial_tab');
        debugModal = prefs.getString('debug_initial_modal');
      }
      final nextIndex =
          (kDebugMode &&
              debugTab != null &&
              debugTab >= 0 &&
              debugTab <= maxIndex)
          ? debugTab
          : (_currentIndex > maxIndex ? 0 : _currentIndex);
      setState(() {
        _isOnboardingComplete = isComplete;
        _profile = profile;
        _shellExperience = shellExperience;
        _currentIndex = nextIndex;
        _loadedScreens[nextIndex] = true;
      });
      if (kDebugMode && debugModal != null && debugModal.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _openDebugInitialModal(debugModal!);
        });
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(_consumePendingAppIntent());
        });
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'main_shell_load_state_failed',
        ),
      );
      if (mounted) {
        ErrorBoundary.of(context)?.catchError(e, st);
      }
    }
  }

  void _openDebugInitialModal(String modalKey) {
    if (!kDebugMode || !mounted) return;
    switch (modalKey) {
      case 'settings':
        Navigator.of(context).push(
          cyraPageRoute<void>(
            routeName: '/settings_screen',
            title: 'Settings',
            builder: (_) => const SettingsScreen(),
          ),
        );
        break;
      case 'privacy':
        Navigator.of(context).push(
          cyraPageRoute<void>(
            routeName: '/data_privacy_screen',
            title: 'Data Privacy',
            builder: (_) => const DataPrivacyScreen(),
          ),
        );
        break;
      case 'paywall':
        unawaited(
          MonetizationService.instance.showPaywall(
            context,
            sourceFeature: 'deep_link_paywall',
          ),
        );
        break;
      case 'recording':
        Navigator.of(context).push(
          cyraPageRoute<void>(
            routeName: '/activity_recording_screen',
            title: 'Activity Recording',
            builder: (_) => const ActivityRecordingScreen(),
          ),
        );
        break;
    }
  }

  void _handleAccountReset() {
    final nextEpoch = AppRefreshService.instance.accountEpoch.value;
    if (!mounted || _accountEpoch == nextEpoch) {
      return;
    }
    setState(() {
      _accountEpoch = nextEpoch;
      _profile = null;
      _loadedScreens.fillRange(0, _screenCount, false);
      _screenCache.fillRange(0, _screenCount, null);
      _screenRevisions.fillRange(0, _screenCount, -1);
      _loadedScreens[_currentIndex] = true;
    });
  }

  void _handleAppRefresh() {
    final nextRevision = AppRefreshService.instance.revision.value;
    if (!mounted ||
        (_revision == nextRevision &&
            _pendingRefreshRevision == null &&
            !_refreshInFlight)) {
      return;
    }
    _pendingRefreshRevision = nextRevision;
    if (_refreshInFlight) {
      return;
    }
    unawaited(_drainPendingShellRefreshes());
  }

  Future<void> _drainPendingShellRefreshes() async {
    _refreshInFlight = true;
    try {
      while (mounted) {
        final targetRevision = _pendingRefreshRevision;
        if (targetRevision == null || targetRevision == _revision) {
          _pendingRefreshRevision = null;
          break;
        }
        _pendingRefreshRevision = null;
        await _refreshShellRevision(targetRevision);
      }
    } finally {
      _refreshInFlight = false;
    }
  }

  Future<void> _refreshShellRevision(int nextRevision) async {
    final results = await Future.wait([
      _identityService.load(fallbackName: 'Athlete'),
      _profileService.getProfile(),
    ]);
    if (!mounted) {
      return;
    }
    final identity = results[0] as AthleteIdentityProfile;
    final profile = results[1] as UserProfile;

    final shellExperience = _shellExperienceService.build(identity: identity);
    const maxIndex = 4;
    final nextIndex = _currentIndex > maxIndex ? 0 : _currentIndex;
    setState(() {
      _revision = nextRevision;
      _profile = profile;
      _shellExperience = shellExperience;
      _currentIndex = nextIndex;
      _loadedScreens[_currentIndex] = true;
      _screenCache[_currentIndex] = _buildScreen(_currentIndex, _revision);
      _screenRevisions[_currentIndex] = _revision;
    });
  }

  Widget _buildScreen(int index, int revision) {
    final Widget screen;
    final String screenName;
    switch (index) {
      case 0:
        screenName = 'Today';
        screen = AppleTodayScreen(
          refreshRevision: revision,
          scrollController: _todayScrollController,
          onOpenProfile: _openProfileScreen,
          onStartWorkout: () {
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/activity_recording_screen',
                title: 'Activity Recording',
                builder: (_) => const ActivityRecordingScreen(),
              ),
            );
          },
          onOpenCommandDeck: () {
            Navigator.push(
              context,
              cyraPageRoute(
                routeName: '/command_deck_screen',
                title: 'Command Deck',
                builder: (_) => const CommandDeckScreen(),
              ),
            );
          },
          onOpenTraining: () {
            HapticFeedback.selectionClick();
            setState(() {
              _loadedScreens[1] = true;
              _currentIndex = 1;
            });
          },
        );
        break;
      case 1:
        screenName = 'Training';
        screen = TrainingShell(refreshRevision: revision);
        break;
      case 2:
        screenName = 'Nutrition';
        screen = NutritionScreen(refreshRevision: revision);
        break;
      case 3:
        screenName = 'Game';
        screen = UnityWorldLoader(
          refreshRevision: revision,
          profile: _profile,
          isTab: true,
        );
        break;
      case 4:
        screenName = 'Profile';
        screen = ProfileScreen(refreshRevision: revision);
        break;
      default:
        return const SizedBox.shrink();
    }
    return ErrorBoundary(
      screenName: screenName,
      onRetry: () {
        setState(() {
          _screenCache[index] = _buildScreen(index, _revision + 1);
        });
      },
      child: screen,
    );
  }

  @override
  void dispose() {
    if (kDebugMode) {
      debugPreviewNavNotifier.removeListener(_handleDebugPreviewNav);
      _debugNavTimer?.cancel();
    }
    _shellFocusNode.dispose();
    _mainContentFocusNode.dispose();
    _todayScrollController.dispose();
    AppRefreshService.instance.revision.removeListener(_handleAppRefresh);
    AppRefreshService.instance.accountEpoch.removeListener(_handleAccountReset);
    _celebrationSubscription?.cancel();
    _intentSubscription?.cancel();
    _watchCommandSubscription?.cancel();
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    super.dispose();
  }

  Widget _resolveScreen(int index) {
    if (!_loadedScreens[index]) {
      return const SizedBox.shrink();
    }

    if (_screenCache[index] == null ||
        (index == _currentIndex && _screenRevisions[index] != _revision)) {
      _screenCache[index] = _buildScreen(index, _revision);
      _screenRevisions[index] = _revision;
    }

    return TickerMode(
      enabled: index == _currentIndex,
      child: _screenCache[index]!,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Cross-fade between loading → onboarding → shell rather than hard-cutting
    // (the old loading state was a black screen that flashed before the
    // dark-blue shell appeared).
    final Widget stage;
    if (_isOnboardingComplete == null) {
      stage = const _ShellLoadingStage(key: ValueKey('shell_loading'));
    } else if (_isOnboardingComplete == false) {
      stage = WelcomeOnboardingScreen(
        key: const ValueKey('shell_onboarding'),
        initialName: 'Athlete',
        onComplete: _completeOnboarding,
        onRestoreComplete: _loadShellState,
      );
    } else {
      stage = KeyedSubtree(
        key: const ValueKey('shell_ready'),
        child: _buildShell(context),
      );
    }

    return AnimatedSwitcher(
      duration: AppMotion.adapt(context, AppMotion.medium),
      switchInCurve: AppMotion.emphasizedDecelerate,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: stage,
    );
  }

  Widget _buildShell(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth > 768;
    final isDesktop = screenWidth >= 1280;
    final destinations = _getNavDestinations(
      _profile?.appMode ?? AthleteAppMode.athlete,
    );
    final currentBarIndex = _mapScreenIndexToBarIndex(
      _currentIndex,
      _profile?.appMode ?? AthleteAppMode.athlete,
    );

    final activeTabLabel =
        (currentBarIndex >= 0 && currentBarIndex < destinations.length)
        ? destinations[currentBarIndex].label
        : 'RunCyra';
    if (_lastReportedTabTitle != activeTabLabel) {
      _lastReportedTabTitle = activeTabLabel;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _lastReportedTabTitle == activeTabLabel) {
          CyraRouteTitleObserver.instance.setActiveTabTitle(activeTabLabel);
        }
      });
    }

    Widget bodyContent = Stack(
      children: [
        Title(
          title: CyraRouteTitleObserver.formatBrandLabel(activeTabLabel),
          color: const Color(0xFF0A0A0C),
          child: Semantics(
            namesRoute: true,
            label: activeTabLabel,
            child: ShellTabTransition(
              index: _currentIndex,
              child: IndexedStack(
                key: ValueKey<String>('shell_account_$_accountEpoch'),
                index: _currentIndex,
                children: List<Widget>.generate(
                  _screenCount,
                  (index) => _resolveScreen(index),
                ),
              ),
            ),
          ),
        ),
        if (_activeCelebration != null)
          ParticleExplosionOverlay(
            type: _activeCelebration!,
            onFinished: () {
              if (mounted) {
                setState(() {
                  _activeCelebration = null;
                });
              }
            },
          ),
      ],
    );

    final focusedBody = CyraMainLandmark(
      label: 'Main content',
      child: Focus(
        focusNode: _mainContentFocusNode,
        canRequestFocus: true,
        skipTraversal: true,
        child: ListenableBuilder(
          listenable: _mainContentFocusNode,
          builder: (context, child) {
            return DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: _mainContentFocusNode.hasPrimaryFocus
                  ? BoxDecoration(
                      border: Border.all(
                        color: const Color(0xFF0055CC),
                        width: 2.5,
                      ),
                    )
                  : const BoxDecoration(),
              child: child,
            );
          },
          child: bodyContent,
        ),
      ),
    );

    if (isWide) {
      bodyContent = ColoredBox(
        color: const Color(0xFFF2F2F7),
        child: Row(
          children: [
            _buildResponsiveSidebar(destinations, currentBarIndex),
            Expanded(
              child: isDesktop
                  ? Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: focusedBody,
                      ),
                    )
                  : focusedBody,
            ),
          ],
        ),
      );
    } else {
      bodyContent = focusedBody;
    }

    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () {
            setState(() {
              _showSpotlight = !_showSpotlight;
            });
          },
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
            setState(() {
              _showSpotlight = !_showSpotlight;
            });
          },
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (_showSpotlight) {
              setState(() {
                _showSpotlight = false;
              });
            }
          },
          const SingleActivator(LogicalKeyboardKey.keyM, alt: true): () {
            _mainContentFocusNode.requestFocus();
          },
          const SingleActivator(LogicalKeyboardKey.keyR, meta: true): () {
            AppRefreshService.instance.bump();
          },
          const SingleActivator(LogicalKeyboardKey.keyR, control: true): () {
            AppRefreshService.instance.bump();
          },
          const SingleActivator(LogicalKeyboardKey.f5): () {
            AppRefreshService.instance.bump();
          },
        },
        child: Focus(
          focusNode: _shellFocusNode,
          autofocus: false,
          child: Stack(
            children: [
              ExcludeFocus(
                excluding: _showSpotlight,
                child: Scaffold(
                  extendBody: true,
                  body: CyraFocusVisibilityScope(
                    bottomObscuredHeight: isWide
                        ? 0.0
                        : 88.0 +
                              MediaQuery.paddingOf(context).bottom +
                              (_currentIndex == 0 &&
                                      _profile?.appMode != AthleteAppMode.simple
                                  ? 56.0
                                  : 0.0),
                    child: bodyContent,
                  ),
                  floatingActionButton: !isWide
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FeedbackHistoryButton(
                              backgroundColor: Colors.white,
                              iconColor: const Color(0xFF1C1C1E),
                              compact: true,
                            ),
                            if (_currentIndex == 0 &&
                                _profile?.appMode != AthleteAppMode.simple) ...[
                              const SizedBox(width: 8),
                              _FocusableShellAction(
                                label: _shellExperience.commandDeckLabel,
                                borderRadius: 999,
                                onTap: () {
                                  HapticService.selection();
                                  _openCommandDeck();
                                },
                                child: TopLitSurface(
                                  borderRadius: 999,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  backgroundColor: Colors.white,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const IconlyIcon(
                                        glyph: IconlyGlyph.layers,
                                        style: IconlyStyle.bulk,
                                        size: 17,
                                        color: Color(0xFF1C1C1E),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _shellExperience.commandDeckLabel,
                                        style: const TextStyle(
                                          color: Color(0xFF1C1C1E),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        )
                      : null,
                  bottomNavigationBar: isWide
                      ? null
                      : AppShellNavigationBar(
                          currentIndex: currentBarIndex,
                          onTap: _onWorkspaceNavTap,
                          destinations: destinations
                              .map(
                                (destination) => AppShellDestination(
                                  label: _resolveShellTabLabel(
                                    context,
                                    destination.label,
                                  ),
                                  icon: destination.icon,
                                  activeIcon: destination.activeIcon,
                                  iconlyGlyph: destination.iconlyGlyph,
                                  accent: destination.accent,
                                  background: destination.background,
                                ),
                              )
                              .toList(growable: false),
                          compact: true,
                        ),
                ),
              ),
              Positioned(
                top: 8,
                left: 8,
                child: ExcludeFocus(
                  excluding: _showSpotlight,
                  child: Semantics(
                    sortKey: const OrdinalSortKey(-1.0),
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(-1.0),
                      child: _SkipToMainContentButton(
                        onActivate: () => _mainContentFocusNode.requestFocus(),
                      ),
                    ),
                  ),
                ),
              ),
              if (_showSpotlight)
                Positioned.fill(
                  child: AccessibleInTreeOverlayScope(
                    semanticLabel: 'Search'.tr(context),
                    onDismiss: () {
                      setState(() {
                        _showSpotlight = false;
                      });
                    },
                    child: SpotlightCommandBar(
                      profile: _profile,
                      onClose: () {
                        setState(() {
                          _showSpotlight = false;
                        });
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResponsiveSidebar(
    List<AppShellDestination> destinations,
    int currentBarIndex,
  ) {
    return Semantics(
      role: SemanticsRole.navigation,
      container: true,
      label: 'Primary navigation',
      child: Container(
        width: 240,
        decoration: const BoxDecoration(
          color: Color(0xFFFFFFFF),
          border: Border(right: BorderSide(color: Color(0x14000000))),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5E3A).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.flash_on_rounded,
                        color: Color(0xFFFF5E3A),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'RUNCYRA'.tr(),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const Spacer(),
                    const FeedbackHistoryButton(
                      iconColor: Color(0xFF1C1C1E),
                      compact: true,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: CyraFocusableTap(
                  semanticLabel: 'Search...'.tr(context),
                  excludeSemantics: true,
                  useMaterialInk: true,
                  expand: true,
                  onTap: () {
                    setState(() {
                      _showSpotlight = true;
                    });
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0x14000000)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          color: Color(0xFF3A3A3C),
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Search...'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF3A3A3C),
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE5E5EA),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            '⌘K',
                            style: TextStyle(
                              color: Color(0xFF3A3A3C),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: destinations.length,
                  itemBuilder: (context, index) {
                    final dest = destinations[index];
                    final active = index == currentBarIndex;
                    final resolvedLabel = _resolveShellTabLabel(
                      context,
                      dest.label,
                    );
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Semantics(
                        container: true,
                        button: true,
                        selected: active,
                        child: InkWell(
                          onTap: () => _onWorkspaceNavTap(index),
                          borderRadius: BorderRadius.circular(12),
                          child: AnimatedContainer(
                            duration: AppMotion.adapt(context, AppMotion.fast),
                            curve: AppMotion.standard,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? dest.accent.withValues(alpha: 0.12)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: active
                                    ? dest.accent.withValues(alpha: 0.25)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Row(
                              children: [
                                AnimatedSwitcher(
                                  duration: AppMotion.adapt(
                                    context,
                                    AppMotion.fast,
                                  ),
                                  transitionBuilder: (child, animation) =>
                                      ScaleTransition(
                                        scale: animation,
                                        child: FadeTransition(
                                          opacity: animation,
                                          child: child,
                                        ),
                                      ),
                                  child: Icon(
                                    active ? dest.activeIcon : dest.icon,
                                    key: ValueKey<bool>(active),
                                    color: active
                                        ? dest.accent
                                        : const Color(0xFF6C6C70),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                AnimatedDefaultTextStyle(
                                  duration: AppMotion.adapt(
                                    context,
                                    AppMotion.fast,
                                  ),
                                  curve: AppMotion.standard,
                                  style: TextStyle(
                                    color: active
                                        ? const Color(0xFF1C1C1E)
                                        : const Color(0xFF6C6C70),
                                    fontSize: 14,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                  child: Text(resolvedLabel),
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
              if (_profile?.appMode != AthleteAppMode.simple)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: _FocusableShellAction(
                    label: _shellExperience.commandDeckLabel,
                    borderRadius: 12,
                    onTap: () {
                      HapticService.selection();
                      _openCommandDeck();
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const IconlyIcon(
                            glyph: IconlyGlyph.layers,
                            style: IconlyStyle.bulk,
                            size: 18,
                            color: Color(0xFF1C1C1E),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _shellExperience.commandDeckLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (_profile != null) ...[
                const Divider(height: 1, color: Color(0xFFE5E5EA)),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: const Color(0xFFF2F2F7),
                        child: Text(
                          _profile!.name.trim().isNotEmpty
                              ? _profile!.name
                                    .trim()
                                    .substring(0, 1)
                                    .toUpperCase()
                              : 'R',
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _profile!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _profile!.appMode.displayName.tr(context),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF6E6E73),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  int _mapScreenIndexToBarIndex(int screenIndex, AthleteAppMode mode) {
    if (mode == AthleteAppMode.experimental) {
      return screenIndex.clamp(0, _screenCount - 1);
    }
    if (screenIndex == 4) return 3; // Profile
    if (screenIndex == 3) return 0; // Hidden Game tab safely maps to Today
    return screenIndex.clamp(0, 2);
  }

  int _mapBarIndexToScreenIndex(int barIndex, AthleteAppMode mode) {
    if (mode == AthleteAppMode.experimental) {
      return barIndex.clamp(0, _screenCount - 1);
    }
    if (barIndex == 3) return 4; // Profile
    return barIndex.clamp(0, 2);
  }

  void _onWorkspaceNavTap(int index) {
    final mode = _profile?.appMode ?? AthleteAppMode.athlete;
    final targetScreenIndex = _mapBarIndexToScreenIndex(index, mode);
    if (targetScreenIndex == _currentIndex) {
      return;
    }
    setState(() {
      _currentIndex = targetScreenIndex;
      _loadedScreens[targetScreenIndex] = true;
    });
    unawaited(_setGameOrientationForIndex(targetScreenIndex));
  }

  void _openCommandDeck() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/command_deck_screen',
        title: 'Command Deck',
        builder: (context) => const CommandDeckScreen(),
      ),
    );
  }

  void _openProfileScreen() {
    _switchToSection(4);
  }

  void _switchToSection(int index) {
    if (index < 0 || index >= _screenCount) {
      return;
    }
    if (index == _currentIndex) {
      return;
    }
    HapticService.selection();
    setState(() {
      _currentIndex = index;
      _loadedScreens[index] = true;
    });
    unawaited(_setGameOrientationForIndex(index));
  }

  Future<void> _completeOnboarding({
    required String name,
    required String goal,
    required String focus,
    required String experienceLevel,
    required String athleteType,
    required String seasonTarget,
    required String cadence,
    required String socialMode,
  }) async {
    final identity = AthleteIdentityProfile(
      athleteName: name,
      primaryGoal: goal,
      primaryFocus: focus,
      experienceLevel: experienceLevel,
      athleteType: athleteType,
      seasonTarget: seasonTarget,
      weeklyCadence: cadence,
      socialMode: socialMode,
      createdAt: DateTime.now(),
    );
    await _identityService.save(identity);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppleRunnerOnboardingScreen.prefKey, true);

    final isBeginner = experienceLevel == 'New starter';
    final isAdvanced =
        experienceLevel.toLowerCase().contains('compet') ||
        experienceLevel.toLowerCase().contains('advanced') ||
        experienceLevel.toLowerCase().contains('racer');
    final startingWeeklyKm = isBeginner ? 18.0 : (isAdvanced ? 48.0 : 32.0);
    final estimated5kSeconds = isBeginner
        ? 1800.0
        : (isAdvanced ? 1200.0 : 1500.0);
    final cadenceMatch = RegExp(r'[3-6]').firstMatch(cadence);
    final daysPerWeek = cadenceMatch != null
        ? int.parse(cadenceMatch.group(0)!)
        : (isBeginner ? 3 : (isAdvanced ? 5 : 4));
    final goalLower = goal.toLowerCase();
    final QuickPlanGoal mappedGoal;
    if (goalLower.contains('marathon') && goalLower.contains('half')) {
      mappedGoal = QuickPlanGoal.halfMarathon;
    } else if (goalLower.contains('marathon') || goalLower.contains('42')) {
      mappedGoal = QuickPlanGoal.marathon;
    } else if (goalLower.contains('10k') || goalLower.contains('10 km')) {
      mappedGoal = QuickPlanGoal.tenK;
    } else if (goalLower.contains('5k') || goalLower.contains('5 km')) {
      mappedGoal = QuickPlanGoal.fiveK;
    } else {
      mappedGoal = QuickPlanGoal.fitnessSpeed;
    }

    await prefs.setDouble('runner_weekly_target_km', startingWeeklyKm);
    await prefs.setString('runner_onboarding_goal', mappedGoal.name);
    await const VolumeGoalService().saveWeeklyGoal(startingWeeklyKm);

    try {
      final existingPlans = await TrainingPlanService().getAllWeeklyPlans();
      if (existingPlans.isEmpty) {
        await QuickPlanGeneratorService.instance.generateAndSavePlan(
          goal: mappedGoal,
          totalWeeks: 8,
          daysPerWeek: daysPerWeek,
          current5kTimeSeconds: estimated5kSeconds,
          startingWeeklyKm: startingWeeklyKm,
          restingHr: 54.0,
        );
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'main_shell_onboarding_starter_plan',
        ),
      );
    }

    final service = UserProfileService();
    final profile = await service.getProfile();
    final appMode = experienceLevel == 'New starter'
        ? AthleteAppMode.simple
        : AthleteAppMode.athlete;
    await service.saveProfile(profile.copyWith(name: name, appMode: appMode));

    if (!mounted) {
      return;
    }
    AppRefreshService.instance.bump();
    setState(() {
      _isOnboardingComplete = true;
      _shellExperience = _shellExperienceService.build(identity: identity);
      _currentIndex = 0;
      _loadedScreens[0] = true;
    });
  }
}

/// Shown while the shell restores onboarding/profile state (usually a few
/// frames). Painted in the shell background colour so there is no black flash,
/// and the spinner only fades in if loading actually takes noticeable time —
/// a spinner that blinks for 80 ms reads as a glitch, not as progress.
class _ShellLoadingStage extends StatefulWidget {
  const _ShellLoadingStage({super.key});

  @override
  State<_ShellLoadingStage> createState() => _ShellLoadingStageState();
}

class _ShellLoadingStageState extends State<_ShellLoadingStage> {
  Timer? _revealTimer;
  bool _showSpinner = false;

  @override
  void initState() {
    super.initState();
    _revealTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _showSpinner = true);
    });
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: Center(
        child: AnimatedOpacity(
          opacity: _showSpinner ? 1.0 : 0.0,
          duration: AppMotion.adapt(context, AppMotion.medium),
          curve: AppMotion.standard,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Semantics(
              liveRegion: true,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                strokeCap: StrokeCap.round,
                semanticsLabel: 'Loading'.tr(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusableShellAction extends StatelessWidget {
  const _FocusableShellAction({
    required this.label,
    required this.borderRadius,
    required this.onTap,
    required this.child,
  });

  final String label;
  final double borderRadius;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      semanticLabel: label,
      excludeSemantics: true,
      borderRadius: BorderRadius.circular(borderRadius),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    );
  }
}

class _SkipToMainContentButton extends StatefulWidget {
  const _SkipToMainContentButton({required this.onActivate});

  final VoidCallback onActivate;

  @override
  State<_SkipToMainContentButton> createState() =>
      _SkipToMainContentButtonState();
}

class _SkipToMainContentButtonState extends State<_SkipToMainContentButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final showButton = _focused || MediaQuery.accessibleNavigationOf(context);
    return SafeArea(
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) {
          if (_focused != focused && mounted) {
            setState(() => _focused = focused);
          }
        },
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onActivate();
              return null;
            },
          ),
        },
        child: Semantics(
          button: true,
          label: 'Skip to main content',
          onTap: widget.onActivate,
          child: ExcludeSemantics(
            child: Opacity(
              opacity: showButton ? 1.0 : 0.0,
              child: IgnorePointer(
                ignoring: !showButton,
                child: GestureDetector(
                  onTap: widget.onActivate,
                  child: Container(
                    constraints: showButton
                        ? const BoxConstraints(minHeight: 44, minWidth: 44)
                        : const BoxConstraints.tightFor(width: 1, height: 1),
                    padding: showButton
                        ? const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          )
                        : EdgeInsets.zero,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0055CC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: showButton
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.28),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: showButton
                        ? const Text(
                            'Skip to main content',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : const SizedBox.shrink(),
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
