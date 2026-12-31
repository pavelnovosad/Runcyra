import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../localization/app_strings.dart';
import '../../models/game_mode_athlete.dart';
import '../../models/user_profile.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/game_mode_service.dart';
import '../../services/haptic_service.dart';
import '../../widgets/common/accessible_timing_gauge.dart';
import '../../widgets/common/minigame_timing_controller.dart';
import '../../widgets/cyra/cyra.dart';

class CombinedEventsScreen extends StatefulWidget {
  final GameModeAthlete athlete;

  const CombinedEventsScreen({super.key, required this.athlete});

  @override
  State<CombinedEventsScreen> createState() => _CombinedEventsScreenState();
}

class _CombinedEventsScreenState extends State<CombinedEventsScreen>
    with SingleTickerProviderStateMixin {
  // Unity Bridge state
  StreamSubscription<Map<String, dynamic>>? _bridgeSubscription;

  bool _active = false;
  bool _complete = false;
  String _eventLabel = '';
  String _measure =
      'TrackSeconds'; // TrackSeconds | JumpCentimetres | ThrowMetres
  int _eventIndex = 0;
  int _eventCount = 10;
  int _totalScore = 0;
  int _projectedScore = 0;
  int _rank = 1;

  List<Map<String, dynamic>> _standings = [];

  bool _waitingForBridgeResponse = false;
  Timer? _bridgeResponseTimeoutTimer;
  String? _bridgeError;
  VoidCallback? _lastBridgeRetry;

  // Lobby Config state
  final ValueNotifier<int> _rivalCountNotifier = ValueNotifier<int>(7);
  bool _configHeptathlon = false;

  // Minigame UI & Animation State
  late final MinigameTimingController _timingController;
  Timer? _submitTimer;
  bool _isMinigameInteractive = true;
  String _timingFeedback = '';
  Color _feedbackColor = Colors.white;

  static const AccessibleTimingGaugeStyle _gaugeStyle =
      AccessibleTimingGaugeStyle(
        activeColor: Color(0xFFFF9E00),
        activeForegroundColor: Colors.black,
        surfaceColor: AppTheme.shellSurfaceAlt,
        borderColor: AppTheme.shellBorder,
        textColor: AppTheme.shellText,
        mutedTextColor: AppTheme.shellMuted,
        disabledColor: Color(0xFF9CA3AF),
        sliderInactiveColor: AppTheme.shellSurfaceAlt,
        feedbackShadow: true,
      );

  // Wind / Altitude indicators for aerodynamic feel
  double _currentWind = 0.0;
  final double _currentAltitude = 380.0; // static track altitude

  @override
  void initState() {
    super.initState();

    _timingController = MinigameTimingController(
      vsync: this,
      baseDuration: const Duration(milliseconds: 900),
    );

    // Subscribe to incoming Unity messages
    _bridgeSubscription = UnityBridge.instance.stream.listen((msg) {
      final type = msg['type'] as String? ?? '';
      if (type == 'combined_event_update') {
        if (!mounted) return;
        final wasComplete = _complete;
        setState(() {
          _active = msg['active'] as bool? ?? false;
          _complete = msg['complete'] as bool? ?? false;
          _eventLabel = msg['eventLabel'] as String? ?? '';
          _measure = msg['measure'] as String? ?? 'TrackSeconds';
          _eventIndex = (msg['eventIndex'] as num?)?.toInt() ?? 0;
          _eventCount = (msg['eventCount'] as num?)?.toInt() ?? 10;
          _totalScore = (msg['total'] as num?)?.toInt() ?? 0;
          _projectedScore = (msg['projected'] as num?)?.toInt() ?? 0;
          _rank = (msg['rank'] as num?)?.toInt() ?? 1;

          final rawStandings = msg['standings'];
          if (rawStandings is List) {
            _standings = rawStandings.map((e) {
              if (e is Map<String, dynamic>) {
                return e;
              }
              return <String, dynamic>{};
            }).toList();
          }

          _bridgeResponseTimeoutTimer?.cancel();
          _bridgeError = null;
          _waitingForBridgeResponse = false;
        });

        // Reset wind values and minigame interactive flag
        if (_active && !_complete) {
          setState(() {
            _isMinigameInteractive = true;
            _timingFeedback = '';
            // Generate randomized wind condition for the next event: -2.0m/s to +2.0m/s
            _currentWind = (math.Random().nextDouble() - 0.5) * 4.0;
          });
          _timingController.resetForNextRound(
            shouldAnimate: true,
            context: context,
          );
          _timingController.announceStatus(
            context,
            '${_eventLabel.tr(context)} — ${'Current Event'.tr(context)} ${_eventIndex + 1} / $_eventCount',
          );
        } else if (_complete && !wasComplete) {
          _timingController.stopAndCaptureValue();
          _timingController.announceStatus(
            context,
            '${'FINISHED'.tr(context)}: ${'Place'.tr(context)} #$_rank, ${'Total Score'.tr(context)} $_totalScore',
            assertive: true,
          );
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timingController.syncWithContext(
      context,
      shouldAnimate: _active && !_complete && _isMinigameInteractive,
    );
  }

  @override
  void dispose() {
    _submitTimer?.cancel();
    _bridgeResponseTimeoutTimer?.cancel();
    _rivalCountNotifier.dispose();
    _bridgeSubscription?.cancel();
    _timingController.dispose();
    super.dispose();
  }

  bool _beginBridgeWait({required VoidCallback retry}) {
    _bridgeResponseTimeoutTimer?.cancel();
    if (!UnityBridge.instance.hasController) {
      setState(() {
        _waitingForBridgeResponse = false;
        _bridgeError =
            '3D Arena connection unavailable. Please retry or go back.'.tr(
              context,
            );
        _lastBridgeRetry = retry;
      });
      return false;
    }

    setState(() {
      _waitingForBridgeResponse = true;
      _bridgeError = null;
      _lastBridgeRetry = retry;
    });
    _bridgeResponseTimeoutTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted || !_waitingForBridgeResponse) return;
      setState(() {
        _waitingForBridgeResponse = false;
        _bridgeError =
            '3D Arena did not respond in time. Please retry or go back.'.tr(
              context,
            );
      });
    });
    return true;
  }

  // ── Actions ────────────────────────────────────────────────────────────────
  void _startEvent() async {
    if (!_beginBridgeWait(retry: _startEvent)) return;
    setState(() {
      _timingFeedback = '';
    });
    HapticService.heavy();

    final payload = {
      'seed': math.Random().nextInt(10000),
      'heptathlon': _configHeptathlon,
      'rivalCount': _rivalCountNotifier.value,
      'targetScore': _configHeptathlon ? 6000 : 7500,
    };

    await UnityBridge.instance.postToGameObject(
      'WorldBridge',
      'StartCombinedEvent',
      jsonEncode(payload),
    );
  }

  void _submitAttempt() async {
    if (!_isMinigameInteractive || _waitingForBridgeResponse) return;

    // Stop pointer animation
    final stopValue = _timingController.stopAndCaptureValue();

    // Proximity to target center (0.5)
    final distance = (stopValue - 0.5).abs();
    double quality = 0.0;
    String feedbackText = '';
    Color feedbackColor = Colors.white;

    if (distance <= 0.05) {
      quality = 1.0;
      feedbackText = 'Perfect Attempt!'.tr(context);
      feedbackColor = const Color(0xFF10B981); // Emerald Green
      HapticService.success();
      unawaited(SystemSound.play(SystemSoundType.click));
    } else if (distance <= 0.20) {
      quality = 1.0 - ((distance - 0.05) / 0.15) * 0.35;
      feedbackText = 'Good Attempt'.tr(context);
      feedbackColor = const Color(0xFF38BDF8); // Sky Blue
      HapticService.light();
    } else if (distance <= 0.40) {
      quality = 0.65 - ((distance - 0.20) / 0.20) * 0.50;
      feedbackText = 'Poor Attempt'.tr(context);
      feedbackColor = const Color(0xFFF59E0B); // Amber Yellow
      HapticService.medium();
    } else {
      quality = 0.05; // Foul / no points
      feedbackText = 'Foul!'.tr(context);
      feedbackColor = const Color(0xFFEF4444); // Crimson Red
      HapticService.heavy();
    }

    setState(() {
      _isMinigameInteractive = false;
      _timingFeedback = feedbackText;
      _feedbackColor = feedbackColor;
    });
    _timingController.announceStatus(
      context,
      feedbackText,
      assertive: quality <= 0.08,
      force: true,
    );

    // Send the attempt to Unity after showing feedback
    _submitTimer?.cancel();
    _submitTimer = Timer(const Duration(milliseconds: 1000), () async {
      if (!mounted) return;
      if (!_beginBridgeWait(retry: _startEvent)) return;

      // Check if it's Long Jump or a Track Event vs a standard Field Event
      final isLongJump = _eventLabel.toLowerCase() == 'long jump';
      final isTrack = _measure == 'TrackSeconds';

      if (isLongJump) {
        // Compute Long Jump centimeters performance on Flutter side
        double resultMetres = 0.0;
        if (quality > 0.08) {
          final double statFactor =
              (widget.athlete.speed * 0.5 +
                  widget.athlete.technique * 0.35 +
                  widget.athlete.power * 0.15) /
              100.0;
          final double perfFactor = (statFactor * 0.6 + quality * 0.4).clamp(
            0.0,
            1.0,
          );
          resultMetres = 4.0 + (8.95 - 4.0) * perfFactor;
          // Round to cm precision
          resultMetres = (resultMetres * 100).roundToDouble() / 100;
        }

        final double resultCentimetres = resultMetres * 100;
        final payload = {'seconds': resultCentimetres};

        await UnityBridge.instance.postToGameObject(
          'WorldBridge',
          'SubmitCombinedTrackResult',
          jsonEncode(payload),
        );
      } else if (isTrack) {
        // Track Event: compute performance seconds
        double seconds = 0.0;
        double baselineB = 18.0;
        double bestTime = 9.5;

        switch (_eventLabel) {
          case '100 m':
            baselineB = 18.0;
            bestTime = 9.5;
            break;
          case '400 m':
            baselineB = 82.0;
            bestTime = 43.0;
            break;
          case '110 m Hurdles':
            baselineB = 28.5;
            bestTime = 12.5;
            break;
          case '1500 m':
            baselineB = 480.0;
            bestTime = 200.0;
            break;
          case '100 m Hurdles':
            baselineB = 26.7;
            bestTime = 12.0;
            break;
          case '200 m':
            baselineB = 42.5;
            bestTime = 20.0;
            break;
          case '800 m':
            baselineB = 254.0;
            bestTime = 110.0;
            break;
        }

        if (quality <= 0.08) {
          seconds =
              baselineB + 1.0; // slower than baseline, results in 0 points
        } else {
          final double statFactor =
              (widget.athlete.speed * 0.4 +
                  widget.athlete.endurance * 0.4 +
                  widget.athlete.reaction * 0.2) /
              100.0;
          final double perfFactor = (statFactor * 0.6 + quality * 0.4).clamp(
            0.0,
            1.0,
          );
          seconds = baselineB - (baselineB - bestTime) * perfFactor;
          seconds = (seconds * 100).roundToDouble() / 100;
        }

        final payload = {'seconds': seconds};

        await UnityBridge.instance.postToGameObject(
          'WorldBridge',
          'SubmitCombinedTrackResult',
          jsonEncode(payload),
        );
      } else {
        // Field Event (Shot Put, Discus, Javelin, High Jump, Pole Vault)
        String cSharpEventKey = 'ShotPut';
        switch (_eventLabel) {
          case 'Shot Put':
            cSharpEventKey = 'ShotPut';
            break;
          case 'Discus':
            cSharpEventKey = 'Discus';
            break;
          case 'Javelin':
            cSharpEventKey = 'Javelin';
            break;
          case 'High Jump':
            cSharpEventKey = 'HighJump';
            break;
          case 'Pole Vault':
            cSharpEventKey = 'PoleVault';
            break;
        }

        final payload = {
          'fieldEvent': cSharpEventKey,
          'inputQuality': quality,
          'wind': _currentWind,
          'altitude': _currentAltitude,
        };

        await UnityBridge.instance.postToGameObject(
          'WorldBridge',
          'SubmitCombinedFieldResult',
          jsonEncode(payload),
        );
      }
    });
  }

  void _finishCombinedEvent() async {
    setState(() {
      _waitingForBridgeResponse = true;
    });
    HapticService.medium();

    await UnityBridge.instance.postToGameObject(
      'WorldBridge',
      'FinishCombinedEvent', // Clears the save session in Unity C# bridge
      '{}',
    );
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  // ── Render Views ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    Widget content;

    if (_bridgeError != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.shellBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  size: 40,
                  color: AppTheme.shellMuted,
                ),
                const SizedBox(height: 12),
                Text(
                  '3D Arena unavailable'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _bridgeError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text('Back'.tr(context)),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: () => _lastBridgeRetry?.call(),
                      child: Text('Retry'.tr(context)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    } else if (_waitingForBridgeResponse) {
      content = Center(
        child: Semantics(
          liveRegion: true,
          child: CircularProgressIndicator(
            semanticsLabel: 'Loading'.tr(),
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF9E00)),
          ),
        ),
      );
    } else if (!_active) {
      content = _buildLobbyView();
    } else if (!_complete) {
      content = _buildMinigameView();
    } else {
      content = _buildLeaderboardView();
    }

    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(child: content),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Back'.tr(),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppTheme.shellText,
              ),
              onPressed: () {
                HapticService.selection();
                if (_active && !_complete) {
                  _finishCombinedEvent();
                } else {
                  Navigator.of(context).pop();
                }
              },
            ),
            const SizedBox(width: 8),
            Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                'Combined Events'.tr(context).toUpperCase(),
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLobbyView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CyraCard(
            radius: 24,
            padding: const EdgeInsets.all(24),
            glow: const Color(0xFFB45309).withValues(alpha: 0.14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.emoji_events_rounded,
                      color: Color(0xFFB45309),
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Combined Events'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Test your versatility in the ultimate track & field multi-event competition.'
                      .tr(),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'COMPETITION TYPE'.tr(),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 8),
                CyraSelectorGroup.radio(
                  child: Row(
                    children: [
                      Expanded(
                        child: CyraFocusableTap(
                          semanticLabel: 'Decathlon'.tr(context),
                          excludeSemantics: true,
                          selected: !_configHeptathlon,
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            if (_configHeptathlon) {
                              HapticService.selection();
                              setState(() => _configHeptathlon = false);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: !_configHeptathlon
                                  ? const Color(
                                      0xFFC2410C,
                                    ).withValues(alpha: 0.12)
                                  : AppTheme.shellSurfaceAlt,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: !_configHeptathlon
                                    ? const Color(0xFFC2410C)
                                    : AppTheme.shellBorder,
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'Decathlon'.tr(context),
                                style: TextStyle(
                                  color: !_configHeptathlon
                                      ? const Color(0xFFC2410C)
                                      : AppTheme.shellText,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CyraFocusableTap(
                          semanticLabel: 'Heptathlon'.tr(context),
                          excludeSemantics: true,
                          selected: _configHeptathlon,
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            if (!_configHeptathlon) {
                              HapticService.selection();
                              setState(() => _configHeptathlon = true);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: _configHeptathlon
                                  ? const Color(
                                      0xFFC2410C,
                                    ).withValues(alpha: 0.12)
                                  : AppTheme.shellSurfaceAlt,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _configHeptathlon
                                    ? const Color(0xFFC2410C)
                                    : AppTheme.shellBorder,
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'Heptathlon'.tr(context),
                                style: TextStyle(
                                  color: _configHeptathlon
                                      ? const Color(0xFFC2410C)
                                      : AppTheme.shellText,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Rivals'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<int>(
                  valueListenable: _rivalCountNotifier,
                  builder: (context, rivalCount, _) => Row(
                    children: [
                      IconButton(
                        tooltip: 'Decrease'.tr(context),
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.remove_circle_outline_rounded,
                          color: AppTheme.shellText,
                          size: 22,
                        ),
                        onPressed: rivalCount <= 1
                            ? null
                            : () {
                                HapticService.selection();
                                _rivalCountNotifier.value = rivalCount - 1;
                              },
                      ),
                      Expanded(
                        child: Semantics(
                          label: 'Rivals'.tr(context),
                          value: '$rivalCount',
                          child: Slider(
                            semanticFormatterCallback: (double v) =>
                                v == v.roundToDouble()
                                ? '${v.round()}'
                                : v.toStringAsFixed(1),
                            value: rivalCount.toDouble(),
                            min: 1,
                            max: 12,
                            divisions: 11,
                            activeColor: const Color(0xFFC2410C),
                            inactiveColor: AppTheme.shellSurfaceAlt,
                            label: '$rivalCount',
                            onChanged: (val) {
                              final newCount = val.round();
                              if (newCount != rivalCount) {
                                HapticService.selection();
                                _rivalCountNotifier.value = newCount;
                              }
                            },
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Increase'.tr(context),
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.add_circle_outline_rounded,
                          color: AppTheme.shellText,
                          size: 22,
                        ),
                        onPressed: rivalCount >= 12
                            ? null
                            : () {
                                HapticService.selection();
                                _rivalCountNotifier.value = rivalCount + 1;
                              },
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$rivalCount',
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                AccessibleTimingModeSelector(
                  controller: _timingController,
                  shouldAnimate: false,
                  style: _gaugeStyle,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: _startEvent,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('Start Combined Event'.tr(context)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9E00),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMinigameView() {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(24.0),
          sliver: SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${'Current Event'.tr(context)} ${_eventIndex + 1} / $_eventCount'
                          .toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFFFF9E00),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      'RANK: #{rank}'.trWith({'rank': _rank}).toUpperCase(),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _eventLabel.tr(context).toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 16),
                CyraCard(
                  radius: 20,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildMetricCol(
                        'Total Score'.tr(context),
                        '$_totalScore',
                      ),
                      _buildMetricCol(
                        'Projected Score'.tr(context),
                        '$_projectedScore',
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                const SizedBox(height: 12),
                // Wind & aerodynamic visual indicators
                if (_measure == 'ThrowMetres') ...[
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.air_rounded,
                            color: Color(0xFF38BDF8),
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Wind: {value} m/s'.trWith({
                              'value': _currentWind.toStringAsFixed(1),
                            }, context),
                            style: const TextStyle(
                              color: Color(0xFF38BDF8),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                AccessibleTimingGauge(
                  controller: _timingController,
                  painterBuilder: (pointerValue) =>
                      _CombinedGaugePainter(pointerValue: pointerValue),
                  semanticLabel: 'Combined events timing gauge',
                  feedbackText: _timingFeedback,
                  feedbackColor: _feedbackColor,
                  isInteractive:
                      _isMinigameInteractive && !_waitingForBridgeResponse,
                  style: _gaugeStyle,
                ),
                const SizedBox(height: 12),
                const Spacer(),
                ElevatedButton(
                  onPressed:
                      _isMinigameInteractive && !_waitingForBridgeResponse
                      ? _submitAttempt
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF9E00),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    disabledBackgroundColor: Colors.white12,
                  ),
                  child: Text(
                    _measure == 'TrackSeconds'
                        ? 'Submit Performance'.tr(context).toUpperCase()
                        : 'Submit Attempt'.tr(context).toUpperCase(),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLeaderboardView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: CyraCard(
              radius: 24,
              padding: const EdgeInsets.all(22),
              glow: const Color(0xFFFFD122).withValues(alpha: 0.2),
              child: Column(
                children: [
                  const Icon(
                    Icons.emoji_events_rounded,
                    color: Color(0xFFFFD122),
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'FINISHED'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFFFF9E00),
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Column(
                        children: [
                          Text(
                            'Place'.tr(context).toUpperCase(),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '#$_rank',
                            style:
                                AppType.metricLarge(
                                  color: AppTheme.shellText,
                                ).copyWith(
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 60),
                      Column(
                        children: [
                          Text(
                            'Total Score'.tr(context).toUpperCase(),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$_totalScore',
                            style:
                                AppType.metricLarge(
                                  color: const Color(0xFFFF9E00),
                                ).copyWith(
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          SemanticHeading(
            level: 2,
            child: Text(
              'Standings'.tr(context).toUpperCase(),
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ),
          const SizedBox(height: 8),
          CyraCard(
            radius: 20,
            padding: const EdgeInsets.all(12),
            child: Column(
              children: _standings.map((e) {
                final isPlayer = e['isPlayer'] as bool? ?? false;
                final competitorName = e['name'] as String? ?? 'Athlete';
                final points = (e['points'] as num?)?.toInt() ?? 0;
                final rank = (e['rank'] as num?)?.toInt() ?? 1;

                return Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isPlayer
                        ? AppTheme.shellSurfaceAlt
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 32,
                        child: Text(
                          '$rank',
                          style: TextStyle(
                            color: isPlayer
                                ? const Color(0xFFC2410C)
                                : AppTheme.shellMuted,
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          competitorName,
                          style: TextStyle(
                            color: isPlayer
                                ? AppTheme.shellText
                                : AppTheme.shellMuted,
                            fontWeight: isPlayer
                                ? FontWeight.w900
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      Text(
                        '{n} pt|{n} pts|{n} pts'.trPlural(points),
                        style: TextStyle(
                          color: isPlayer
                              ? const Color(0xFFC2410C)
                              : AppTheme.shellMuted,
                          fontWeight: FontWeight.bold,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: _finishCombinedEvent,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9E00),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              'Dismiss'.tr(context).toUpperCase(),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCol(String label, String value) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.shellText,
            fontSize: 20,
            fontWeight: FontWeight.w900,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _CombinedGaugePainter extends CustomPainter {
  final double pointerValue;

  _CombinedGaugePainter({required this.pointerValue});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final width = size.width;
    const trackHeight = 12.0;

    // 1. Draw gauge background track
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, center.dy - trackHeight / 2, width, trackHeight),
      const Radius.circular(6),
    );
    final trackPaint = Paint()..color = AppTheme.shellSurfaceAlt;
    canvas.drawRRect(trackRect, trackPaint);

    // 2. Draw warning yellow zone (0.3 to 0.7)
    final yellowRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        width * 0.3,
        center.dy - trackHeight / 2,
        width * 0.4,
        trackHeight,
      ),
      const Radius.circular(6),
    );
    final yellowPaint = Paint()
      ..color = const Color(0xFFFFB300).withValues(alpha: 0.24);
    canvas.drawRRect(yellowRect, yellowPaint);

    // 3. Draw perfect green zone (0.45 to 0.55)
    final greenRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        width * 0.45,
        center.dy - trackHeight / 2,
        width * 0.1,
        trackHeight,
      ),
      const Radius.circular(6),
    );
    final greenPaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.48);
    canvas.drawRRect(greenRect, greenPaint);

    // 4. Draw center line target
    final centerLinePaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2.0;
    canvas.drawLine(
      Offset(width * 0.5, center.dy - 12),
      Offset(width * 0.5, center.dy + 12),
      centerLinePaint,
    );

    // 5. Draw animated pointer indicator (layered halo avoids MaskFilter.blur)
    final pointerX = width * pointerValue;
    canvas.drawLine(
      Offset(pointerX, center.dy - 20),
      Offset(pointerX, center.dy + 20),
      _glowOuterPaint,
    );
    canvas.drawLine(
      Offset(pointerX, center.dy - 20),
      Offset(pointerX, center.dy + 20),
      _glowPaint,
    );
    canvas.drawLine(
      Offset(pointerX, center.dy - 20),
      Offset(pointerX, center.dy + 20),
      _pointerPaint,
    );
  }

  static final Paint _pointerPaint = Paint()
    ..color = Colors.white
    ..strokeWidth = 3.5;
  static final Paint _glowOuterPaint = Paint()
    ..color = const Color(0xFFFF9E00).withValues(alpha: 0.14)
    ..strokeWidth = 15.0
    ..strokeCap = StrokeCap.round;
  static final Paint _glowPaint = Paint()
    ..color = const Color(0xFFFF9E00).withValues(alpha: 0.30)
    ..strokeWidth = 9.0
    ..strokeCap = StrokeCap.round;

  @override
  bool shouldRepaint(covariant _CombinedGaugePainter oldDelegate) {
    return oldDelegate.pointerValue != pointerValue;
  }
}

class CombinedEventsScreenLoader extends StatefulWidget {
  const CombinedEventsScreenLoader({super.key});

  @override
  State<CombinedEventsScreenLoader> createState() =>
      _CombinedEventsScreenLoaderState();
}

class _CombinedEventsScreenLoaderState
    extends State<CombinedEventsScreenLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(
              semanticsLabel: 'Loading'.tr(),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFFFF9E00),
              ),
            ),
          ),
        ),
      );
    }
    return CombinedEventsScreen(athlete: _athlete);
  }
}
