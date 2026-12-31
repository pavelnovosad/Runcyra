import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import 'package:flutter/services.dart';
import '../../localization/app_strings.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../widgets/common/accessible_timing_gauge.dart';
import '../../widgets/common/minigame_timing_controller.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class RelayRaceScreen extends StatefulWidget {
  const RelayRaceScreen({super.key});

  @override
  State<RelayRaceScreen> createState() => _RelayRaceScreenState();
}

class _RelayRaceScreenState extends State<RelayRaceScreen>
    with SingleTickerProviderStateMixin {
  static const Color _bg = Color(0xFFF2F2F7);
  static const Color _ink = Color(0xFF1C1C1E);
  static const Color _muted = Color(0xFF6C6C70);
  static const Color _subtle = Color(0xFF8E8E93);
  static const Color _accent = Color(0xFFFF5E3A);
  static const Color _blue = Color(0xFF007AFF);
  static const Color _green = Color(0xFF248A3D);
  static const Color _amber = Color(0xFFD97706);
  static const Color _red = Color(0xFFFF3B30);

  // Unity Bridge state
  StreamSubscription<Map<String, dynamic>>? _bridgeSubscription;
  bool _relayActive = false;
  int _exchangesSubmitted = 0;
  int _exchangeCount = 3;
  int _playerLeg = 0;
  List<String> _legRunnerNames = [];
  bool _resolved = false;
  bool _disqualified = false;
  String _dqReason = '';
  double _totalTime = 0.0;
  int _place = 0;
  int _teamCount = 0;
  double _timeSaved = 0.0;
  List<double> _exchangeDeltas = [];

  int _rewardCoins = 0;
  int _rewardFans = 0;
  int _rewardXp = 0;
  bool _teamRecord = false;
  bool _worldRecord = false;

  bool _waitingForBridgeResponse = false;
  Timer? _bridgeResponseTimeoutTimer;
  String? _bridgeError;
  VoidCallback? _lastBridgeRetry;

  // Lobby Config state
  final ValueNotifier<int> _rivalTeamsNotifier = ValueNotifier<int>(3);

  // Minigame UI & Animation State
  late final MinigameTimingController _timingController;
  Timer? _submitTimer;
  bool _isMinigameInteractive = true;
  String _timingFeedback = '';
  Color _feedbackColor = _ink;

  static final AccessibleTimingGaugeStyle _gaugeStyle =
      AccessibleTimingGaugeStyle(
        activeColor: AppTheme.accessibleBlue,
        activeForegroundColor: Colors.white,
        surfaceColor: Colors.white,
        borderColor: Colors.black.withValues(alpha: 0.14),
        textColor: _ink,
        mutedTextColor: _muted,
        disabledColor: _muted.withValues(alpha: 0.45),
        sliderInactiveColor: Colors.black.withValues(alpha: 0.12),
      );

  Widget _appleCard({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(20),
    double radius = 20,
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  @override
  void initState() {
    super.initState();

    _timingController = MinigameTimingController(
      vsync: this,
      baseDuration: const Duration(milliseconds: 1000),
    );

    // Subscribe to incoming Unity messages
    _bridgeSubscription = UnityBridge.instance.stream.listen((msg) {
      final type = msg['type'] as String? ?? '';
      if (type == 'relay_race_update') {
        if (!mounted) return;
        final wasActive = _relayActive;
        final wasResolved = _resolved;
        setState(() {
          _relayActive = msg['active'] as bool? ?? false;
          _exchangesSubmitted = msg['exchangesSubmitted'] as int? ?? 0;
          _exchangeCount = msg['exchangeCount'] as int? ?? 3;
          _playerLeg = msg['playerLeg'] as int? ?? 0;

          final names = msg['legRunnerNames'];
          if (names is List) {
            _legRunnerNames = names.map((e) => e.toString()).toList();
          }

          _resolved = msg['resolved'] as bool? ?? false;
          _disqualified = msg['disqualified'] as bool? ?? false;
          _dqReason = msg['dqReason'] as String? ?? '';
          _totalTime = (msg['totalTime'] as num?)?.toDouble() ?? 0.0;
          _place = (msg['place'] as num?)?.toInt() ?? 0;
          _teamCount = (msg['teamCount'] as num?)?.toInt() ?? 0;
          _timeSaved = (msg['timeSaved'] as num?)?.toDouble() ?? 0.0;

          final deltas = msg['exchangeDeltas'];
          if (deltas is List) {
            _exchangeDeltas = deltas.map((e) => (e as num).toDouble()).toList();
          }

          _rewardCoins = (msg['rewardCoins'] as num?)?.toInt() ?? 0;
          _rewardFans = (msg['rewardFans'] as num?)?.toInt() ?? 0;
          _rewardXp = (msg['rewardXp'] as num?)?.toInt() ?? 0;
          _teamRecord = msg['teamRecord'] as bool? ?? false;
          _worldRecord = msg['worldRecord'] as bool? ?? false;

          _bridgeResponseTimeoutTimer?.cancel();
          _bridgeError = null;
          _waitingForBridgeResponse = false;
        });

        // Reset timing minigame loop for next exchange if the race is still active
        if (_relayActive &&
            !_resolved &&
            (!wasActive || _isMinigameInteractive == false)) {
          setState(() {
            _isMinigameInteractive = true;
            _timingFeedback = '';
          });
          _timingController.resetForNextRound(
            shouldAnimate: true,
            context: context,
          );
          _timingController.announceStatus(
            context,
            'Exchange {leg} / {total}'.trWith({
              'leg': _exchangesSubmitted + 1,
              'total': _exchangeCount,
            }, context),
          );
        } else if (_resolved && !wasResolved) {
          _timingController.stopAndCaptureValue();
          final announcement = _disqualified
              ? '${'Disqualified!'.tr(context)} $_dqReason'
              : '${'FINISHED'.tr(context)}: ${'PLACE'.tr()} $_place / $_teamCount, ${_totalTime.toStringAsFixed(2)}s';
          _timingController.announceStatus(
            context,
            announcement,
            assertive: true,
          );
        }
      }
    });

    // Synchronize Reduce Motion state on first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _timingController.syncWithContext(
        context,
        shouldAnimate: _relayActive && !_resolved && _isMinigameInteractive,
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timingController.syncWithContext(
      context,
      shouldAnimate: _relayActive && !_resolved && _isMinigameInteractive,
    );
  }

  @override
  void dispose() {
    _submitTimer?.cancel();
    _bridgeResponseTimeoutTimer?.cancel();
    _rivalTeamsNotifier.dispose();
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
  void _startRelay() async {
    if (!_beginBridgeWait(retry: _startRelay)) return;
    setState(() {
      _timingFeedback = '';
    });
    HapticService.heavy();

    final payload = {
      'seed': math.Random().nextInt(10000),
      'rivalTeams': _rivalTeamsNotifier.value,
    };

    await UnityBridge.instance.postToGameObject(
      'WorldBridge',
      'StartRelayRace',
      jsonEncode(payload),
    );
  }

  void _submitExchange() async {
    if (!_isMinigameInteractive || _waitingForBridgeResponse) return;

    // Stop cursor animation
    final stopValue = _timingController.stopAndCaptureValue();

    // Target is exactly 0.5 (center of the gauge)
    final distance = (stopValue - 0.5).abs();
    double quality = 0.0;
    String feedbackText = '';
    Color feedbackColor = _ink;

    // Map distance to 0..1 quality and text feedback
    if (distance <= 0.05) {
      quality = 1.0;
      feedbackText = 'Perfect Exchange!'.tr(context);
      feedbackColor = _green;
      HapticService.success();
      unawaited(SystemSound.play(SystemSoundType.click));
    } else if (distance <= 0.20) {
      // Linear mapping from 0.05 -> 1.0 down to 0.20 -> 0.65
      quality = 1.0 - ((distance - 0.05) / 0.15) * 0.35;
      feedbackText = 'Good Exchange'.tr(context);
      feedbackColor = _blue;
      HapticService.light();
    } else if (distance <= 0.40) {
      // Linear mapping from 0.20 -> 0.65 down to 0.40 -> 0.15
      quality = 0.65 - ((distance - 0.20) / 0.20) * 0.50;
      feedbackText = 'Poor Exchange'.tr(context);
      feedbackColor = _amber;
      HapticService.medium();
    } else {
      // Below 0.12 quality triggers DQ in Unity simulation
      quality = 0.05;
      feedbackText = 'Baton Dropped!'.tr(context);
      feedbackColor = _red;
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
      assertive: quality <= 0.12,
      force: true,
    );

    // Send exchange quality to Unity after a brief delay so user can see feedback
    _submitTimer?.cancel();
    _submitTimer = Timer(const Duration(milliseconds: 1200), () async {
      if (!mounted) return;
      final payload = {'quality': quality};
      if (!_beginBridgeWait(
        retry: () {
          if (!_beginBridgeWait(retry: _startRelay)) return;
          UnityBridge.instance.postToGameObject(
            'WorldBridge',
            'SubmitRelayExchange',
            jsonEncode(payload),
          );
        },
      )) {
        return;
      }
      await UnityBridge.instance.postToGameObject(
        'WorldBridge',
        'SubmitRelayExchange',
        jsonEncode(payload),
      );
    });
  }

  void _finishRelay() async {
    setState(() {
      _waitingForBridgeResponse = true;
    });
    HapticService.medium();

    await UnityBridge.instance.postToGameObject(
      'WorldBridge',
      'FinishRelayRace',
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
          child: _appleCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded, size: 40, color: _muted),
                const SizedBox(height: 12),
                Text(
                  '3D Arena unavailable'.tr(context),
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _bridgeError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _muted, fontSize: 14),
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
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFBD00FF)),
          ),
        ),
      );
    } else if (!_relayActive) {
      content = _buildLobbyView();
    } else if (!_resolved) {
      content = _buildMinigameView();
    } else {
      content = _buildOutcomeView();
    }

    final showFeedbackGlow = _timingFeedback.isNotEmpty;

    return Scaffold(
      backgroundColor: _bg,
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
          if (showFeedbackGlow)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.center,
                      radius: 1.4,
                      colors: [
                        Colors.transparent,
                        _feedbackColor.withValues(alpha: 0.05),
                        _feedbackColor.withValues(alpha: 0.14),
                      ],
                      stops: const [0.4, 0.75, 1.0],
                    ),
                  ),
                ),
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
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _ink),
              onPressed: () {
                HapticService.selection();
                if (_relayActive && !_resolved) {
                  // Prompt check or clean up active sessions
                  _finishRelay();
                } else {
                  Navigator.of(context).pop();
                }
              },
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                header: true,
                headingLevel: 1,
                child: Text(
                  '4x100m Relay Race'.tr(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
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
      padding: const EdgeInsets.all(20.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _appleCard(
            radius: 22,
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.groups_rounded,
                        color: _accent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '4x100m Relay Race'.tr(context),
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Baton pass minigame'.tr(context),
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Rival Teams'.tr(context),
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<int>(
                  valueListenable: _rivalTeamsNotifier,
                  builder: (context, rivalTeams, _) => Row(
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
                          color: _ink,
                          size: 22,
                        ),
                        onPressed: rivalTeams <= 1
                            ? null
                            : () {
                                HapticService.selection();
                                _rivalTeamsNotifier.value = rivalTeams - 1;
                              },
                      ),
                      Expanded(
                        child: Semantics(
                          label: 'Rival Teams'.tr(context),
                          value: '$rivalTeams',
                          child: AccessibleAdaptiveSlider(
                            semanticFormatterCallback: (double v) =>
                                v == v.roundToDouble()
                                ? '${v.round()}'
                                : v.toStringAsFixed(1),
                            value: rivalTeams.toDouble(),
                            min: 1,
                            max: 4,
                            divisions: 3,
                            activeColor: _accent,
                            inactiveColor: Colors.black.withValues(alpha: 0.10),
                            label: '$rivalTeams',
                            onChanged: (val) {
                              final newRivals = val.round();
                              if (newRivals != rivalTeams) {
                                HapticService.selection();
                                _rivalTeamsNotifier.value = newRivals;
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
                          color: _ink,
                          size: 22,
                        ),
                        onPressed: rivalTeams >= 4
                            ? null
                            : () {
                                HapticService.selection();
                                _rivalTeamsNotifier.value = rivalTeams + 1;
                              },
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$rivalTeams',
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                AccessibleTimingModeSelector(
                  controller: _timingController,
                  shouldAnimate: false,
                  style: _gaugeStyle,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _startRelay,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              'Start Relay Race'.tr(context),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: AppTheme.onSurfaceForBackground(_accent),
              iconColor: AppTheme.onSurfaceForBackground(_accent),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMinigameView() {
    // Determine the exchange stage details
    final currentLeg = _exchangesSubmitted + 1;
    final incomingRunner =
        _legRunnerNames.isNotEmpty &&
            _exchangesSubmitted < _legRunnerNames.length
        ? _legRunnerNames[_exchangesSubmitted]
        : 'Runner A';
    final outgoingRunner =
        _legRunnerNames.isNotEmpty &&
            (_exchangesSubmitted + 1) < _legRunnerNames.length
        ? _legRunnerNames[_exchangesSubmitted + 1]
        : 'Runner B';

    final isPlayerOutgoing = _exchangesSubmitted + 1 == _playerLeg;
    final isPlayerIncoming = _exchangesSubmitted == _playerLeg;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(20.0),
          sliver: SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Exchanges submitted counter indicator
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Exchange {leg} / {total}'.trWith({
                        'leg': currentLeg,
                        'total': _exchangeCount,
                      }).toUpperCase(),
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    Row(
                      children: List.generate(_exchangeCount, (index) {
                        final active = index < _exchangesSubmitted;
                        final current = index == _exchangesSubmitted;
                        return Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Semantics(
                            label: active
                                ? 'Exchange ${index + 1}: completed'
                                : current
                                ? 'Exchange ${index + 1}: current'
                                : 'Exchange ${index + 1}: upcoming',
                            child: ExcludeSemantics(
                              child: VisualGlyphBadge(
                                shape: active
                                    ? VisualGlyphShape.checkCircle
                                    : current
                                    ? VisualGlyphShape.ring
                                    : VisualGlyphShape.dashedRing,
                                color: active
                                    ? _green
                                    : current
                                    ? _blue
                                    : Colors.black.withValues(alpha: 0.35),
                                size: 14,
                                strokeWidth: 1.5,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Baton handover info panel
                _appleCard(
                  radius: 22,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'INCOMING'.tr(),
                                  style: const TextStyle(
                                    color: _subtle,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  incomingRunner,
                                  style: TextStyle(
                                    color: isPlayerIncoming ? _blue : _ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (isPlayerIncoming)
                                  Text(
                                    '(YOU)'.tr(),
                                    style: const TextStyle(
                                      color: _blue,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: _muted,
                            size: 24,
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'OUTGOING'.tr(),
                                  style: const TextStyle(
                                    color: _subtle,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  outgoingRunner,
                                  style: TextStyle(
                                    color: isPlayerOutgoing ? _blue : _ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (isPlayerOutgoing)
                                  Text(
                                    '(YOU)'.tr(),
                                    style: const TextStyle(
                                      color: _blue,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                const SizedBox(height: 12),
                // Custom timing minigame canvas
                AccessibleTimingGauge(
                  controller: _timingController,
                  painterBuilder: (pointerValue) =>
                      _TimingGaugePainter(pointerValue: pointerValue),
                  semanticLabel: 'Relay exchange timing gauge',
                  feedbackText: _timingFeedback,
                  feedbackColor: _feedbackColor,
                  isInteractive:
                      _isMinigameInteractive && !_waitingForBridgeResponse,
                  style: _gaugeStyle,
                ),
                const SizedBox(height: 12),
                const Spacer(),
                // Action button
                FilledButton(
                  onPressed:
                      _isMinigameInteractive && !_waitingForBridgeResponse
                      ? _submitExchange
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: _blue,
                    foregroundColor: AppTheme.onSurfaceForBackground(_blue),
                    iconColor: AppTheme.onSurfaceForBackground(_blue),
                    disabledBackgroundColor: const Color(0xFFE5E5EA),
                    disabledForegroundColor: _subtle,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Submit Baton Pass'.tr(context).toUpperCase(),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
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

  Widget _buildOutcomeView() {
    final title = _disqualified
        ? 'Disqualified!'.tr(context)
        : 'FINISHED'.tr(context);
    final accentColor = _disqualified ? _red : _green;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Placing & Result Banner
          Semantics(
            liveRegion: true,
            child: _appleCard(
              radius: 22,
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_disqualified)
                    Text(
                      _dqReason,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    )
                  else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Column(
                          children: [
                            Text(
                              'PLACE'.tr(),
                              style: const TextStyle(
                                color: _subtle,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$_place / $_teamCount',
                              style: AppType.metricLarge(color: _ink).copyWith(
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 48),
                        Column(
                          children: [
                            Text(
                              'TOTAL TIME'.tr(),
                              style: const TextStyle(
                                color: _subtle,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_totalTime.toStringAsFixed(2)}s',
                              style: AppType.metricLarge(color: _blue).copyWith(
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (_timeSaved > 0) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Time Saved: -{seconds}s'.trWith({
                          'seconds': _timeSaved.toStringAsFixed(2),
                        }, context),
                        style: const TextStyle(
                          color: _green,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Rewards Panel
          if (!_disqualified) ...[
            SemanticHeading(
              level: 2,
              child: Text(
                'REWARDS'.tr(),
                style: const TextStyle(
                  color: _muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 8),
            _appleCard(
              radius: 20,
              padding: const EdgeInsets.all(18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildRewardItem(
                    Icons.monetization_on_rounded,
                    '$_rewardCoins',
                    _amber,
                  ),
                  _buildRewardItem(
                    Icons.emoji_events_rounded,
                    '$_rewardXp XP',
                    _blue,
                  ),
                  _buildRewardItem(
                    Icons.favorite_rounded,
                    '$_rewardFans',
                    _red,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],

          // Record Badges
          if (_teamRecord || _worldRecord) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_teamRecord)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _amber, width: 1.2),
                    ),
                    child: Text(
                      'TEAM RECORD'.tr(),
                      style: const TextStyle(
                        color: _amber,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(width: 12),
                if (_worldRecord)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _accent, width: 1.2),
                    ),
                    child: Text(
                      'WORLD RECORD'.tr(),
                      style: const TextStyle(
                        color: _accent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
          ],

          // Leg times and exchange deltas
          SemanticHeading(
            level: 2,
            child: Text(
              'EXCHANGES TIMING'.tr(),
              style: const TextStyle(
                color: _muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _appleCard(
            radius: 20,
            padding: const EdgeInsets.all(18),
            child: Column(
              children: List.generate(_exchangeCount, (index) {
                final delta =
                    _exchangeDeltas.isNotEmpty && index < _exchangeDeltas.length
                    ? _exchangeDeltas[index]
                    : 0.0;
                final isNegative = delta < 0;
                final labelText = isNegative
                    ? '${delta.toStringAsFixed(2)}s'
                    : '+${delta.toStringAsFixed(2)}s';
                final labelColor = delta == 0
                    ? _muted
                    : isNegative
                    ? _green
                    : _amber;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Exchange {number}'.trWith({
                          'number': index + 1,
                        }, context),
                        style: const TextStyle(color: _muted, fontSize: 13.5),
                      ),
                      Text(
                        labelText,
                        style: TextStyle(
                          color: labelColor,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 24),

          // Dismiss action
          FilledButton(
            onPressed: _finishRelay,
            style: AppTheme.filledButtonStyleFor(
              accentColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              'Dismiss'.tr(context),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRewardItem(IconData icon, String value, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            color: _ink,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _TimingGaugePainter extends CustomPainter {
  final double pointerValue;

  _TimingGaugePainter({required this.pointerValue});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final width = size.width;
    final trackHeight = 16.0;

    // 1. Draw gauge background track
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, center.dy - trackHeight / 2, width, trackHeight),
      const Radius.circular(8),
    );
    final trackPaint = Paint()..color = Colors.black.withValues(alpha: 0.08);
    canvas.drawRRect(trackRect, trackPaint);

    // 2. Draw warning yellow/orange zone (0.3 to 0.7) with gradient
    final yellowRect = Rect.fromLTWH(
      width * 0.3,
      center.dy - trackHeight / 2,
      width * 0.4,
      trackHeight,
    );
    final yellowPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFFFFD122).withValues(alpha: 0.12),
          const Color(0xFFFF9E00).withValues(alpha: 0.38),
          const Color(0xFFFF9E00).withValues(alpha: 0.38),
          const Color(0xFFFFD122).withValues(alpha: 0.12),
        ],
        stops: const [0.0, 0.4, 0.6, 1.0],
      ).createShader(yellowRect);
    final yellowRRect = RRect.fromRectAndRadius(
      yellowRect,
      const Radius.circular(8),
    );
    canvas.drawRRect(yellowRRect, yellowPaint);
    // Non-color warning zone cues: diagonal hatching, vertical ticks at 0.3/0.7, and WARN tag
    drawHatchPattern(
      canvas,
      yellowRect,
      const Color(0xFFB45309).withValues(alpha: 0.32),
      VisualHatchStyle.diagonal,
      spacing: 7.0,
      strokeWidth: 1.1,
      clipPath: Path()..addRRect(yellowRRect),
    );
    final boundaryPaint = Paint()
      ..color = const Color(0xFF92400E)
      ..strokeWidth = 1.6;
    canvas.drawLine(
      Offset(width * 0.3, center.dy - trackHeight / 2 - 4),
      Offset(width * 0.3, center.dy + trackHeight / 2 + 4),
      boundaryPaint,
    );
    canvas.drawLine(
      Offset(width * 0.7, center.dy - trackHeight / 2 - 4),
      Offset(width * 0.7, center.dy + trackHeight / 2 + 4),
      boundaryPaint,
    );
    drawLabelPill(
      canvas,
      Offset(width * 0.375, center.dy - trackHeight / 2 - 12),
      'WARN',
      backgroundColor: const Color(0xFFD97706),
      textColor: Colors.white,
      fontSize: 7.5,
    );

    // 3. Draw perfect green zone (0.45 to 0.55) with neon gradient and borders
    final greenRect = Rect.fromLTWH(
      width * 0.45,
      center.dy - trackHeight / 2 - 2,
      width * 0.1,
      trackHeight + 4,
    );
    final greenPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF10B981).withValues(alpha: 0.3),
          const Color(0xFF5AC8FA).withValues(alpha: 0.8),
          const Color(0xFF10B981).withValues(alpha: 0.3),
        ],
      ).createShader(greenRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(greenRect, const Radius.circular(8)),
      greenPaint,
    );

    final greenBorderPaint = Paint()
      ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(greenRect, const Radius.circular(8)),
      greenBorderPaint,
    );

    // 4. Draw tick marks above track
    final tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (int i = 0; i <= 20; i++) {
      final x = (width / 20) * i;
      final isCenter = i == 10;
      final isMajor = i % 5 == 0;
      final tickLen = isCenter
          ? 14.0
          : isMajor
          ? 8.0
          : 4.0;
      tickPaint.color = isCenter
          ? const Color(0xFF007AFF).withValues(alpha: 0.75)
          : isMajor
          ? Colors.black.withValues(alpha: 0.25)
          : Colors.black.withValues(alpha: 0.10);

      canvas.drawLine(
        Offset(x, center.dy - trackHeight / 2 - 6 - tickLen),
        Offset(x, center.dy - trackHeight / 2 - 6),
        tickPaint,
      );
    }

    // 5. Draw text labels under track
    _drawLabel(
      canvas,
      'EARLY',
      Offset(width * 0.15, center.dy + trackHeight / 2 + 10),
      const Color(0xFF6C6C70),
    );
    _drawLabel(
      canvas,
      'PERFECT ZONE',
      Offset(width * 0.5, center.dy + trackHeight / 2 + 10),
      const Color(0xFF248A3D),
    );
    _drawLabel(
      canvas,
      'LATE',
      Offset(width * 0.85, center.dy + trackHeight / 2 + 10),
      const Color(0xFF6C6C70),
    );

    // 6. Draw center target guide line
    canvas.drawLine(
      Offset(width * 0.5, center.dy - 12),
      Offset(width * 0.5, center.dy + 12),
      _centerLinePaint,
    );

    // 7. Draw animated pointer indicator with glow and diamond heads
    final pointerX = width * pointerValue;

    // Pointer glow shadow
    canvas.drawLine(
      Offset(pointerX, center.dy - trackHeight / 2 - 16),
      Offset(pointerX, center.dy + trackHeight / 2 + 8),
      _glowPaint,
    );

    // Pointer core line
    canvas.drawLine(
      Offset(pointerX, center.dy - trackHeight / 2 - 14),
      Offset(pointerX, center.dy + trackHeight / 2 + 6),
      _pointerPaint,
    );

    // Diamond heads
    // Top Diamond
    final topPath = Path()
      ..moveTo(pointerX, center.dy - trackHeight / 2 - 14)
      ..lineTo(pointerX + 4, center.dy - trackHeight / 2 - 18)
      ..lineTo(pointerX, center.dy - trackHeight / 2 - 22)
      ..lineTo(pointerX - 4, center.dy - trackHeight / 2 - 18)
      ..close();
    canvas.drawPath(topPath, _diamondPaint);

    // Bottom Diamond
    final bottomPath = Path()
      ..moveTo(pointerX, center.dy + trackHeight / 2 + 6)
      ..lineTo(pointerX + 4, center.dy + trackHeight / 2 + 10)
      ..lineTo(pointerX, center.dy + trackHeight / 2 + 14)
      ..lineTo(pointerX - 4, center.dy + trackHeight / 2 + 10)
      ..close();
    canvas.drawPath(bottomPath, _diamondPaint);
  }

  static final Paint _centerLinePaint = Paint()
    ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.45)
    ..strokeWidth = 1.5;
  static final Paint _glowPaint = Paint()
    ..color = const Color(0xFF39E9FF).withValues(alpha: 0.22)
    ..strokeWidth = 9.0
    ..strokeCap = StrokeCap.round;
  static final Paint _pointerPaint = Paint()
    ..color = const Color(0xFF1C1C1E)
    ..strokeWidth = 2.0;
  static final Paint _diamondPaint = Paint()
    ..color = const Color(0xFF39E9FF)
    ..style = PaintingStyle.fill;
  static final Map<String, TextPainter> _labelCache = <String, TextPainter>{};

  void _drawLabel(Canvas canvas, String text, Offset position, Color color) {
    final cacheKey = '$text#${color.toARGB32()}';
    final textPainter = _labelCache.putIfAbsent(
      cacheKey,
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: 8,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    textPainter.paint(
      canvas,
      Offset(position.dx - textPainter.width / 2, position.dy),
    );
  }

  @override
  bool shouldRepaint(covariant _TimingGaugePainter oldDelegate) {
    return oldDelegate.pointerValue != pointerValue;
  }
}
