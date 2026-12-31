import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_unity_widget_2/flutter_unity_widget_2.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../localization/app_strings.dart';
import '../models/equipment_catalog.dart';
import '../models/game_mode_athlete.dart';
import '../services/unity_world_message.dart';
import '../services/game_mode/unity_bridge.dart';
import '../services/game_mode/unity_runtime_availability_service.dart';
import '../services/game_mode/unity_sync_manager.dart';
import '../services/weather/weather_service.dart';
import '../services/game_mode_service.dart';
import 'game_mode/talent_tree_screen.dart';
import 'game_world_safe_screen.dart';
import 'social/combined_events_screen.dart';
import 'social/relay_race_screen.dart';
import '../services/game_mode/shop_preferences.dart';
import '../services/haptic_service.dart';
import '../services/performance/graphics_quality_service.dart';
import '../widgets/cyra/cyra_focusable_tap.dart';
import '../widgets/game/stadium_guide_dialog.dart';
import '../theme/app_motion.dart';
import '../widgets/cyra/cyra_route_title.dart';

enum UnityHostedMinigame { relayRace, combinedEvents }

class UnityWorldScreen extends StatefulWidget {
  const UnityWorldScreen({
    super.key,
    required this.athlete,
    required this.initialAtmosphereKey,
    this.isTab = false,
    this.initialZone = 'campus',
    this.initialMinigame,
  });

  final GameModeAthlete athlete;
  final String initialAtmosphereKey;
  final bool isTab;
  final String initialZone;
  final UnityHostedMinigame? initialMinigame;

  @override
  State<UnityWorldScreen> createState() => _UnityWorldScreenState();
}

class _UnityWorldScreenState extends State<UnityWorldScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late GameModeAthlete _currentAthlete;
  UnityWidgetController? _unityController;
  late bool _showFallback =
      !UnityRuntimeAvailabilityService.instance.isPlatformSupported;
  late bool _checkingRuntime =
      UnityRuntimeAvailabilityService.instance.isPlatformSupported;
  bool _unityReady = false;
  UnityHostedMinigame? _activeMinigame;
  Timer? _bootstrapRetryTimer;
  Timer? _unityStartTimer;
  Timer? _unityLoadTimeoutTimer;
  Timer? _unityVisibleFallbackTimer;

  late final AnimationController _revealController;
  late final Animation<double> _portalRevealAnimation;
  late final Animation<double> _portalOpacityAnimation;
  bool _portalTransitionCompleted = false;
  late final AnimationController _hudController;

  StreamSubscription<Map<String, dynamic>>? _bridgeSubscription;
  List<String> _unlockedActiveSkills = [];
  bool _isRacing = false;
  final Set<String> _usedSkillsThisRace = {};
  bool _isRouteActive = true;
  bool _global3DEnabled = true;

  @override
  void initState() {
    super.initState();
    _currentAthlete = widget.athlete;
    _activeMinigame = widget.initialMinigame;
    WidgetsBinding.instance.addObserver(this);
    _checkUnityRuntime();
    _loadActiveSkills();

    _bridgeSubscription = UnityBridge.instance.stream.listen((msg) {
      final type = msg['type'] as String? ?? '';
      if (type == 'race.start') {
        HapticService.heavy();
        setState(() {
          _isRacing = true;
          _usedSkillsThisRace.clear();
        });
      } else if (type == 'race_finish' ||
          type == 'race_finished' ||
          type == 'race.finish') {
        HapticService.success();
        setState(() {
          _isRacing = false;
        });
      } else if (type == 'race.falseStart') {
        HapticService.error();
        setState(() {
          _isRacing = false;
        });
      } else if (type == 'haptic.trigger') {
        final data = msg['data'];
        final style =
            (data is Map ? data['value'] : msg['style']) as String? ?? 'medium';
        HapticService.trigger(style);
      }
    });

    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _portalRevealAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeInQuint),
      ),
    );

    _portalOpacityAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: const Interval(0.60, 1.0, curve: Curves.easeOut),
      ),
    );

    _revealController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() {
          _portalTransitionCompleted = true;
        });
      }
    });

    _hudController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
  }

  Future<void> _loadActiveSkills() async {
    final prefs = await SharedPreferences.getInstance();
    final skills = prefs.getStringList('unlocked_active_skills') ?? [];
    final global3D = prefs.getBool('enable_3d_background') ?? true;
    if (mounted) {
      setState(() {
        _unlockedActiveSkills = skills;
        _global3DEnabled = global3D;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bridgeSubscription?.cancel();
    _bootstrapRetryTimer?.cancel();
    _unityStartTimer?.cancel();
    _unityLoadTimeoutTimer?.cancel();
    _unityVisibleFallbackTimer?.cancel();
    _revealController.dispose();
    AppMotion.pauseLiveUpdates.removeListener(_syncContinuousMotion);
    _hudController.dispose();
    final controller = _unityController;
    if (controller != null) {
      unawaited(controller.pause());
    }
    _unityController = null;
    UnityBridge.instance.setController(null);
    super.dispose();
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _hudController.stop(canceled: false);
    } else if (!_hudController.isAnimating) {
      _hudController.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncContinuousMotion();
    final modalRoute = ModalRoute.of(context);
    if (modalRoute != null) {
      final isCurrent = modalRoute.isCurrent;
      if (isCurrent != _isRouteActive && _activeMinigame == null) {
        _isRouteActive = isCurrent;
        _updateUnityPauseState();
      }
    }
  }

  void _updateUnityPauseState() {
    final controller = _unityController;
    if (controller == null) return;

    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final isAppResumed =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;

    if ((_isRouteActive || _activeMinigame != null) && isAppResumed) {
      controller.resume();
      _sendBootstrap();
    } else {
      controller.pause();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _updateUnityPauseState();
  }

  @override
  Widget build(BuildContext context) {
    final isHostedMinigame = _activeMinigame != null;
    if (!_global3DEnabled) {
      return isHostedMinigame
          ? _buildMinigameUnavailableFallback()
          : GameWorldSafeScreen(
              athlete: _currentAthlete,
              initialAtmosphereKey: widget.initialAtmosphereKey,
              isTab: widget.isTab,
            );
    }

    if (!UnityRuntimeAvailabilityService.instance.isPlatformSupported) {
      return isHostedMinigame
          ? _buildMinigameUnavailableFallback()
          : GameWorldSafeScreen(
              athlete: _currentAthlete,
              initialAtmosphereKey: widget.initialAtmosphereKey,
              isTab: widget.isTab,
            );
    }

    if (_checkingRuntime) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: UnityPortalLoadingView(
          accent: Color(_currentAthlete.runnerKitColorValue),
          revealValue: 0.0,
        ),
      );
    }

    if (_showFallback) {
      return isHostedMinigame
          ? _buildMinigameUnavailableFallback()
          : GameWorldSafeScreen(
              athlete: _currentAthlete,
              initialAtmosphereKey: widget.initialAtmosphereKey,
              isTab: widget.isTab,
            );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: <Widget>[
          Positioned(
            top: 0,
            left: 0,
            child: IgnorePointer(
              child: Semantics(
                header: true,
                headingLevel: 1,
                label: 'Runcyra 3D Stadium',
                child: const SizedBox(width: 1, height: 1),
              ),
            ),
          ),
          Positioned.fill(
            child: UnityWidget(
              fullscreen: true,
              runImmediately: true,
              unloadOnDispose: false,
              printSetupLog: kDebugMode,
              onUnityCreated: _onUnityCreated,
              onUnityMessage: _onUnityMessage,
              onUnitySceneLoaded: (_) {
                _sendBootstrap();
                _markUnityReady();
              },
              placeholder: UnityPortalLoadingView(
                accent: Color(_currentAthlete.runnerKitColorValue),
                revealValue: 0.0,
              ),
            ),
          ),
          if (_isRacing && _unlockedActiveSkills.isNotEmpty)
            Positioned(
              bottom: 40,
              left: 20,
              right: 20,
              child: _buildActiveSkillsHud(),
            ),
          if (!_portalTransitionCompleted)
            Positioned.fill(
              child: IgnorePointer(
                child: FadeTransition(
                  opacity: _portalOpacityAnimation,
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _portalRevealAnimation,
                      builder: (context, _) {
                        return UnityPortalLoadingView(
                          accent: Color(_currentAthlete.runnerKitColorValue),
                          revealValue: _portalRevealAnimation.value,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          if (!_isRacing && !(_activeMinigame != null && _unityReady))
            Positioned(
              top: MediaQuery.of(context).padding.top + 10,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (!widget.isTab || Navigator.of(context).canPop())
                    _buildHudButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      tooltip: 'Exit Stadium',
                      onTap: () {
                        HapticService.light();
                        Navigator.of(context).maybePop();
                      },
                    )
                  else
                    const SizedBox(width: 42),
                  Row(
                    children: [
                      ValueListenableBuilder<GraphicsQualityPreset>(
                        valueListenable:
                            GraphicsQualityService.instance.presetNotifier,
                        builder: (context, preset, _) {
                          return _buildPresetBadge(preset);
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildHudButton(
                        icon: Icons.help_outline_rounded,
                        tooltip: 'Stadium Guide & Rules',
                        onTap: () => StadiumGuideDialog.show(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (_activeMinigame != null && _unityReady)
            Positioned.fill(
              child: _activeMinigame == UnityHostedMinigame.relayRace
                  ? const RelayRaceScreen()
                  : CombinedEventsScreen(athlete: _currentAthlete),
            ),
        ],
      ),
    );
  }

  Widget _buildMinigameUnavailableFallback() {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF2F2F7),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF1C1C1E),
          ),
          tooltip: 'Back'.tr(context),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.sports_esports_outlined,
                size: 48,
                color: Color(0xFF6C6C70),
              ),
              const SizedBox(height: 16),
              Text(
                '3D Arena unavailable'.tr(context),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '3D Arena connection unavailable. Please retry or go back.'.tr(
                  context,
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text('Back'.tr(context)),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        _checkingRuntime = true;
                        _showFallback = false;
                      });
                      _checkUnityRuntime();
                    },
                    child: Text('Retry'.tr(context)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHudButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Material(
            color: Colors.black.withValues(alpha: 0.72),
            child: InkWell(
              onTap: onTap,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPresetBadge(GraphicsQualityPreset preset) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: CyraFocusableTap(
        useMaterialInk: true,
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticService.selection();
          final next = GraphicsQualityPreset
              .values[(preset.index + 1) % GraphicsQualityPreset.values.length];
          GraphicsQualityService.instance.setPreset(next);
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: switch (preset) {
                GraphicsQualityPreset.batterySaver => const Color(0xFF00FF66),
                GraphicsQualityPreset.balanced => const Color(0xFF38BDF8),
                GraphicsQualityPreset.ultra => const Color(0xFFA855F7),
              }.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                switch (preset) {
                  GraphicsQualityPreset.batterySaver =>
                    Icons.battery_saver_rounded,
                  GraphicsQualityPreset.balanced => Icons.speed_rounded,
                  GraphicsQualityPreset.ultra => Icons.bolt_rounded,
                },
                size: 16,
                color: switch (preset) {
                  GraphicsQualityPreset.batterySaver => const Color(0xFF00FF66),
                  GraphicsQualityPreset.balanced => const Color(0xFF38BDF8),
                  GraphicsQualityPreset.ultra => const Color(0xFFA855F7),
                },
              ),
              const SizedBox(width: 6),
              Text(
                '${preset.targetFps} FPS',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveSkillsHud() {
    return Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 16,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Sci-fi corner brackets
              Positioned(
                top: -2,
                left: -2,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                      left: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                      right: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -2,
                left: -2,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                      left: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -2,
                right: -2,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                      right: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                    ),
                  ),
                ),
              ),

              // Content
              Row(
                mainAxisSize: MainAxisSize.min,
                children: _unlockedActiveSkills.map((skillId) {
                  final used = _usedSkillsThisRace.contains(skillId);
                  IconData icon;
                  Color color;
                  String name;

                  switch (skillId) {
                    case 'adrenaline_overdrive':
                      icon = Icons.bolt_rounded;
                      color = const Color(0xFFFF3B30); // Vibrant Red
                      name = 'Adrenaline';
                      break;
                    case 'aerobic_lung_matrix':
                      icon = Icons.air_rounded;
                      color = const Color(0xFF34C759); // Vibrant Green
                      name = 'Lung Matrix';
                      break;
                    case 'zone_focus':
                      icon = Icons.remove_red_eye_rounded;
                      color = const Color(0xFF00D1FA); // Vibrant Cyan
                      name = 'Zone Focus';
                      break;
                    case 'kinetic_surge':
                      icon = Icons.flash_on_rounded;
                      color = const Color(0xFFFFD700); // Gold
                      name = 'Kinetic Surge';
                      break;
                    case 'wind_rider':
                      icon = Icons.cyclone_rounded;
                      color = const Color(0xFFBD00FF); // Purple
                      name = 'Wind Rider';
                      break;
                    case 'iron_will':
                      icon = Icons.shield_rounded;
                      color = Colors.white;
                      name = 'Iron Will';
                      break;
                    case 'hyperdrive':
                      icon = Icons.speed_rounded;
                      color = const Color(0xFF38BDF8); // Electric Blue
                      name = 'Hyperdrive';
                      break;
                    case 'oxygenation_surge':
                      icon = Icons.bubble_chart_rounded;
                      color = const Color(0xFF00FFCC); // Teal
                      name = 'Oxygenation';
                      break;
                    case 'zen_transcendence':
                      icon = Icons.spa_rounded;
                      color = const Color(0xFFF472B6); // Pink
                      name = 'Transcendence';
                      break;
                    default:
                      icon = Icons.star_rounded;
                      color = Colors.amber;
                      name = 'Skill';
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: CyraFocusableTap(
                      onTap: used ? null : () => _triggerSkill(skillId),
                      semanticLabel: name,
                      excludeSemantics: true,
                      exposeDisabledSemantics: true,
                      borderRadius: BorderRadius.circular(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _hudController,
                            builder: (context, child) {
                              final pulse =
                                  (math.sin(
                                        _hudController.value * 2 * math.pi,
                                      ) +
                                      1) /
                                  2;

                              return Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: used
                                      ? Colors.black.withValues(alpha: 0.4)
                                      : color.withValues(
                                          alpha: 0.15 + 0.1 * pulse,
                                        ),
                                  border: Border.all(
                                    color: used
                                        ? Colors.white24
                                        : color.withValues(
                                            alpha: 0.5 + 0.5 * pulse,
                                          ),
                                    width: used ? 1 : 2.5,
                                  ),
                                  boxShadow: used
                                      ? []
                                      : [
                                          BoxShadow(
                                            color: color.withValues(
                                              alpha: 0.25 + 0.25 * pulse,
                                            ),
                                            blurRadius: 10 + 6 * pulse,
                                            spreadRadius: 1 + 1.5 * pulse,
                                          ),
                                        ],
                                ),
                                child: Center(
                                  child: used
                                      ? const Icon(
                                          Icons.lock_outline_rounded,
                                          color: Colors.white24,
                                          size: 24,
                                        )
                                      : Icon(icon, color: color, size: 30),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name.toUpperCase(),
                            style: TextStyle(
                              color: used
                                  ? Colors.white24
                                  : Colors
                                        .white70, // wcag-inactive: disabled control
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _triggerSkill(String skillId) {
    if (_usedSkillsThisRace.contains(skillId)) return;

    setState(() {
      _usedSkillsThisRace.add(skillId);
    });

    HapticService.heavy();
    UnityBridge.instance.send('race.skill', {'payload': skillId});
  }

  Future<void> _checkUnityRuntime() async {
    if (!_checkingRuntime) {
      return;
    }

    final isAvailable = await UnityRuntimeAvailabilityService.instance
        .isAvailable(forceRefresh: true);
    if (!isAvailable) {
      debugPrint(
        '[UnityWorldScreen] Unity runtime unavailable — falling back.',
      );
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _showFallback = !isAvailable;
      _checkingRuntime = false;
    });
  }

  void _onUnityCreated(UnityWidgetController controller) {
    _unityController = controller;
    UnityBridge.instance.setController(controller);
    if (mounted) {
      setState(() => _unityReady = false);
    }
    _startUnityLoadTimeout();
    _startUnityVisibleFallback();
    _unityStartTimer?.cancel();
    _unityStartTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted || _unityController != controller) {
        return;
      }

      final createFuture = controller.create();
      if (createFuture == null) {
        _sendBootstrap();
        return;
      }

      unawaited(
        createFuture
            .then((_) {
              _sendBootstrap();
              _startUnityVisibleFallback(
                delay: const Duration(milliseconds: 700),
              );
            })
            .catchError((Object error, StackTrace stackTrace) {
              debugPrint('Unity start failed: $error');
            }),
      );
    });
    _bootstrapRetryTimer?.cancel();
    _bootstrapRetryTimer = Timer.periodic(const Duration(milliseconds: 700), (
      timer,
    ) {
      if (timer.tick > 4) {
        timer.cancel();
        return;
      }
      _sendBootstrap();
    });
  }

  void _onUnityMessage(dynamic rawMessage) {
    // Broadcast to global bus first (career screens, BridgeRouter)
    UnityBridge.instance.receive(rawMessage);

    final command = parseUnityWorldCommand(rawMessage);
    if (command.type == 'close_world') {
      Navigator.of(context).maybePop();
      return;
    }

    if (command.type == 'open_talent_tree') {
      _openTalentTree();
      return;
    }

    if ((command.type == 'world_ready' || command.type == 'stadium_ready') &&
        mounted) {
      final verified = command.payload['verified'];
      final safeMode = command.payload['safeMode'];
      if (verified == false || safeMode == true) {
        _unityLoadTimeoutTimer?.cancel();
        _unityVisibleFallbackTimer?.cancel();
        _bootstrapRetryTimer?.cancel();
        setState(() {
          _unityReady = false;
          _showFallback = true;
        });
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text(
              'Ověření 3D světa selhalo — přepnuto do bezpečného režimu.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      _markUnityReady();
    }
  }

  Future<void> _openTalentTree() async {
    await Navigator.of(context).push(
      cyraPageRoute(
        routeName: '/talent_tree_screen',
        title: 'Talent Tree',
        builder: (context) => TalentTreeScreen(athlete: _currentAthlete),
      ),
    );
    final updatedAthlete = await GameModeService().getAthlete(
      profileName: widget.athlete.name,
    );
    if (mounted) {
      setState(() {
        _currentAthlete = updatedAthlete;
      });
      _sendBootstrap();
    }
  }

  void _startUnityLoadTimeout() {
    _unityLoadTimeoutTimer?.cancel();
    _unityLoadTimeoutTimer = Timer(const Duration(seconds: 12), () {
      if (!mounted || _unityReady) {
        return;
      }

      final controller = _unityController;
      if (controller != null) {
        unawaited(controller.resume());
      }

      _sendBootstrap();
      _markUnityReady();
    });
  }

  void _startUnityVisibleFallback({
    Duration delay = const Duration(milliseconds: 1800),
  }) {
    _unityVisibleFallbackTimer?.cancel();
    _unityVisibleFallbackTimer = Timer(delay, () {
      if (!mounted || _unityReady || _unityController == null) {
        return;
      }

      _sendBootstrap();
      _markUnityReady();
    });
  }

  void _markUnityReady() async {
    if (!mounted || _unityReady) {
      return;
    }

    _unityLoadTimeoutTimer?.cancel();
    _unityVisibleFallbackTimer?.cancel();
    setState(() => _unityReady = true);

    _revealController.forward();
    GraphicsQualityService.instance.syncToUnity();

    // Check first-run stadium guide
    final prefs = await SharedPreferences.getInstance();
    final guideShown = prefs.getBool('stadium_guide_auto_shown') ?? false;
    if (!guideShown && mounted) {
      await prefs.setBool('stadium_guide_auto_shown', true);
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) {
          StadiumGuideDialog.show(context);
        }
      });
    }
  }

  bool _bootstrapInFlight = false;

  void _sendBootstrap() async {
    final controller = _unityController;
    if (controller == null || _bootstrapInFlight) {
      return;
    }
    _bootstrapInFlight = true;

    try {
      final payload = await UnitySyncManager.instance.buildSyncPayload(
        _currentAthlete,
      );
      controller.postMessage(
        'WorldBridge',
        'InitializeWorld',
        jsonEncode(payload),
      );

      final equippedIds = await ShopPreferences.loadEquippedIds();
      if (equippedIds.isNotEmpty) {
        final equippedBySlot = <String, String>{};
        for (final id in equippedIds) {
          final item = kEquipmentById[id];
          if (item != null && kWardrobeSlots.contains(item.category)) {
            equippedBySlot[item.category] = id;
          }
        }
        if (equippedBySlot.isNotEmpty) {
          await UnityBridge.instance.syncWardrobeLoadout(
            equippedBySlot: equippedBySlot,
          );
        }
      }

      if (widget.initialZone != 'campus') {
        await UnityBridge.instance.send('open_zone', {
          'zoneId': widget.initialZone,
        });
      }

      // Dynamically synchronize live geolocated weather conditions and wind speed
      try {
        final weather = await WeatherService.instance.getCurrentWeather();
        final weatherPayload = {
          "condition": weather.condition,
          "temperature": weather.temperature,
          "windSpeed": weather.windSpeed,
          "humidity": weather.humidity,
        };
        await UnityBridge.instance.send('system.weather', {
          'payload': jsonEncode(weatherPayload),
        });
        debugPrint(
          '[UnityWorldScreen] Dynamically pushed live weather: ${weather.condition}',
        );
      } catch (we) {
        debugPrint(
          '[UnityWorldScreen] Failed to send live weather signal: $we',
        );
      }
    } catch (e) {
      debugPrint(
        '[UnityWorldScreen] Failed to build and send secure bootstrap: $e',
      );
    } finally {
      _bootstrapInFlight = false;
    }
  }
}

class UnityPortalLoadingView extends StatefulWidget {
  const UnityPortalLoadingView({
    super.key,
    required this.accent,
    required this.revealValue,
  });

  final Color accent;
  final double revealValue;

  @override
  State<UnityPortalLoadingView> createState() => _UnityPortalLoadingViewState();
}

class _UnityPortalLoadingViewState extends State<UnityPortalLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotationController;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _rotationController.stop();
    } else if (!_rotationController.isAnimating) {
      _rotationController.repeat();
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _rotationController,
          builder: (context, child) {
            return CustomPaint(
              size: Size.infinite,
              painter: _VortexPortalPainter(
                accent: widget.accent,
                rotation: _rotationController.value,
                revealValue: widget.revealValue,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VortexPortalPainter extends CustomPainter {
  _VortexPortalPainter({
    required this.accent,
    required this.rotation,
    required this.revealValue,
  });

  final Color accent;
  final double rotation;
  final double revealValue;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxDimension = math.max(size.width, size.height);

    final Paint bgPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 1.2,
        colors: const [Color(0xFF040815), Color(0xFF02040A)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    final double baseGateRadius = 46.0;
    final double revealFactor = math.pow(revealValue, 3.5).toDouble();
    final double gateRadius =
        baseGateRadius + (maxDimension * 1.5 - baseGateRadius) * revealFactor;

    final double baseAngle = rotation * 2 * math.pi;

    final int ringCount = 3;
    for (int i = 0; i < ringCount; i++) {
      final double ringIndex = i.toDouble();
      final double scale = 1.0 + ringIndex * 0.45;
      final double currentRadius = gateRadius * scale;
      final double rotationDirection = (i % 2 == 0) ? 1.0 : -1.0;
      final double angle = baseAngle * rotationDirection * (0.8 + i * 0.3);

      final Paint ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0 + (ringCount - i) * 1.5
        ..shader = SweepGradient(
          center: Alignment.center,
          transform: GradientRotation(angle),
          colors: [
            accent.withValues(alpha: 0.0),
            accent.withValues(alpha: 0.38 - i * 0.1),
            const Color(0xFFFF31E3).withValues(alpha: 0.48 - i * 0.1),
            const Color(0xFF39E9FF).withValues(alpha: 0.38 - i * 0.1),
            accent.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: currentRadius));

      canvas.drawCircle(center, currentRadius, ringPaint);
    }

    final int streamCount = 48;
    final Paint particlePaint = Paint()..style = PaintingStyle.fill;

    if (revealValue < 0.95) {
      for (int i = 0; i < streamCount; i++) {
        final double t = ((i * 13.7 + rotation * 60) % 100) / 100.0;
        final double angle =
            (i * (360.0 / streamCount) * math.pi / 180.0) +
            (t * 3.5 * math.pi) -
            (rotation * 2 * math.pi);

        final double radius =
            gateRadius + (maxDimension * 0.65 - gateRadius) * math.pow(t, 2.0);
        final Offset particlePos =
            center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);

        final double particleSize =
            (1.5 + (1.0 - t) * 4.5) * (1.0 - revealValue);
        final double particleOpacity =
            (0.15 + (1.0 - t) * 0.70) * (1.0 - revealValue);

        final Color pColor = (i % 3 == 0)
            ? const Color(0xFF39E9FF)
            : (i % 3 == 1)
            ? const Color(0xFFFF31E3)
            : accent;

        particlePaint.color = pColor.withValues(alpha: particleOpacity);
        canvas.drawCircle(particlePos, particleSize, particlePaint);
      }
    }

    final Paint gateBorderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0 + (10.0 * (1.0 - revealValue))
      ..shader = SweepGradient(
        center: Alignment.center,
        colors: [
          const Color(0xFF39E9FF),
          const Color(0xFFFF31E3),
          accent,
          const Color(0xFF39E9FF),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: gateRadius));

    final Paint gateGlowPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader =
          RadialGradient(
            colors: [
              const Color(
                0xFFFFFFFF,
              ).withValues(alpha: 0.92 * (1.0 - revealValue)),
              accent.withValues(alpha: 0.48 * (1.0 - revealValue)),
              const Color(
                0xFFFF31E3,
              ).withValues(alpha: 0.18 * (1.0 - revealValue)),
              Colors.transparent,
            ],
            stops: const [0.0, 0.15, 0.45, 1.0],
          ).createShader(
            Rect.fromCircle(center: center, radius: gateRadius * 1.45),
          );
    canvas.drawCircle(center, gateRadius * 1.45, gateGlowPaint);

    final Paint gateVoidPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.black;
    canvas.drawCircle(center, gateRadius, gateVoidPaint);

    canvas.drawCircle(center, gateRadius, gateBorderPaint);

    if (revealValue > 0.05) {
      final Paint flashPaint = Paint()
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(
              alpha: math.min(1.0, (1.0 - revealValue) * 2.0),
            ),
            accent.withValues(alpha: math.min(1.0, (1.0 - revealValue) * 1.5)),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: gateRadius));
      canvas.drawCircle(center, gateRadius, flashPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VortexPortalPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.rotation != rotation ||
        oldDelegate.revealValue != revealValue;
  }
}
