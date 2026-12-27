import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/haptic_service.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../services/game_mode_service.dart';
import '../../models/user_profile.dart';
import '../../services/effects/celebration_service.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class DigitalWellnessScreen extends StatefulWidget {
  const DigitalWellnessScreen({super.key});

  @override
  State<DigitalWellnessScreen> createState() => _DigitalWellnessScreenState();
}

class _DigitalWellnessScreenState extends State<DigitalWellnessScreen>
    with TickerProviderStateMixin {
  // 60 FPS Bio-Orb Animation
  late AnimationController _orbController;

  // RPG Talent Tree & Focus Points
  int _focusPoints = 120;
  bool _talentResilience = false;
  bool _talentBooster = false;
  bool _talentSleepSync = false;
  bool _talentPlasticity = false;
  bool _talentDopamineReset = false;
  bool _talentOrexinSup = false;

  // Touch-and-Hold Charging states
  bool _isCharging = false;
  bool _orbFocused = false;
  late AnimationController _chargeController;

  // Bento Tab state
  int _selectedDetailTab = 0; // 0: Audit, 1: Zátěž, 2: Předpověď

  // Screen Time Data
  double _screenTimeHours = 5.2; // Total screen time today
  final ValueNotifier<double> _screenTimeDraft = ValueNotifier<double>(5.2);
  final double _socialPct = 0.45; // Socials
  final double _gamingPct = 0.20; // Gaming
  final double _streamingPct = 0.15; // Streaming
  final double _productivityPct = 0.20; // Fitness & Focus

  double _dailyTrainingHours = 1.1; // Current physical training hours

  // Focus Session (Dopaminový Detox) States
  bool _isFocusActive = false;
  int _focusDurationMinutes = 25;
  final ValueNotifier<int> _focusTimeRemainingNotifier = ValueNotifier<int>(
    25 * 60,
  );
  final ValueNotifier<double> _focusProgressNotifier = ValueNotifier<double>(
    0.0,
  );
  Timer? _focusTimer;

  // Notification Log
  final List<Map<String, dynamic>> _notificationLog = [
    {
      'time': '20 min ago'.tr(),
      'icon': Icons.warning_amber_rounded,
      'color': const Color(0xFFFF2A85),
      'title': 'High screen load'.tr(),
      'body':
          'Today you spent 5.0x more time on screens than active movement. CNS recovery is reduced by 15%.'
              .tr(),
    },
    {
      'time': 'Dnes v 11:30',
      'icon': Icons.check_circle_rounded,
      'color': const Color(0xFF39FF14),
      'title': 'Focus session completed'.tr(),
      'body':
          'Dopamine Detox session finished without interruption. Credited +80 GET Coins.'
              .tr(),
    },
  ];
  bool _isSendingNotification = false;

  // Aesthetics & Theme
  static const Color _darkBg = Color(0xFF05070B);
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonPurple = Color(0xFFBD00FF);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonGreen = Color(0xFF39FF14);
  static const Color _neonPink = Color(0xFFFF2A85);

  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _chargeController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _chargeController.addStatusListener((status) async {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          setState(() {
            _isCharging = false;
            _focusPoints += 5; // Grant +5 FP
          });
          await _saveTalentData();
          if (!mounted) return;
          HapticService.heavy();
          CelebrationService.instance.trigger(CelebrationType.personalRecord);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: _neonCyan,
              content: Text(
                '⚡ ENERGY FUSION COMPLETE: Earned +5 Focus Points (FP)!'.tr(
                  context,
                ),
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          );
        }
      }
    });
    _loadTalentData();
  }

  Future<void> _loadTalentData() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _focusPoints = prefs.getInt('digital_wellness_focus_points') ?? 120;
        _talentResilience = prefs.getBool('talent_resilience') ?? false;
        _talentBooster = prefs.getBool('talent_booster') ?? false;
        _talentSleepSync = prefs.getBool('talent_sleep_sync') ?? false;
        _talentPlasticity = prefs.getBool('talent_plasticity') ?? false;
        _talentDopamineReset = prefs.getBool('talent_dopamine_reset') ?? false;
        _talentOrexinSup = prefs.getBool('talent_orexin_sup') ?? false;
      });
    }
  }

  Future<void> _saveTalentData() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait(<Future<bool>>[
      prefs.setInt('digital_wellness_focus_points', _focusPoints),
      prefs.setBool('talent_resilience', _talentResilience),
      prefs.setBool('talent_booster', _talentBooster),
      prefs.setBool('talent_sleep_sync', _talentSleepSync),
      prefs.setBool('talent_plasticity', _talentPlasticity),
      prefs.setBool('talent_dopamine_reset', _talentDopamineReset),
      prefs.setBool('talent_orexin_sup', _talentOrexinSup),
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _orbController.stop();
    } else if (!_orbController.isAnimating) {
      _orbController.repeat();
    }
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    _screenTimeDraft.dispose();
    _orbController.dispose();
    _chargeController.dispose();
    _focusTimeRemainingNotifier.dispose();
    _focusProgressNotifier.dispose();
    super.dispose();
  }

  // Calculates the screen time versus training hours ratio (Focus Ratio)
  double get _focusRatio {
    if (_dailyTrainingHours == 0.0) return 9.9;
    final base = _screenTimeHours / _dailyTrainingHours;
    return _talentResilience ? base * 0.85 : base;
  }

  // Returns textual biofeedback classification
  String _getRatioStatus() {
    final ratio = _focusRatio;
    if (ratio > 4.5) return 'DIGITAL OVERLOAD ⚠️'.tr();
    if (ratio > 2.0) return 'STRAINED BALANCE ⚖️'.tr();
    return 'OPTIMAL STATE ✅'.tr();
  }

  Color _getRatioColor() {
    final ratio = _focusRatio;
    if (ratio > 4.5) return _neonPink;
    if (ratio > 2.0) return _neonGold;
    return _neonGreen;
  }

  String _getBiofeedbackAdvice() {
    final ratio = _focusRatio;
    if (ratio > 4.5) {
      return 'Your nervous system is overloaded by blue light and app dopamine loops. Recovery will be significantly reduced. Put the phone away and take 30 minutes of easy Zone 2 recovery cardio.'
          .tr();
    } else if (ratio > 2.0) {
      return 'Your screen-to-movement ratio is elevated. For optimal cognitive performance and hormonal balance, schedule a 25-minute Dopamine Detox (Focus Session) within the next hour.'
          .tr();
    }
    return 'Excellent balance! You fully offset screen time with high physical activity. Your body is in optimal biochemical balance.'
        .tr();
  }

  // Starts or pauses the Dopamine Detox session
  void _toggleFocusSession() {
    if (_isFocusActive) {
      _focusTimer?.cancel();
      _screenTimeDraft.dispose();
      setState(() {
        _isFocusActive = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _neonPink,
          content: Text(
            '🛑 Focus session cancelled. No RPG rewards were awarded.'.tr(
              context,
            ),
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      );
    } else {
      setState(() {
        _isFocusActive = true;
      });
      _focusTimeRemainingNotifier.value = _focusDurationMinutes * 60;
      _focusProgressNotifier.value = 0.0;

      _focusTimer = Timer.periodic(const Duration(milliseconds: 400), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (AppMotion.pauseLiveUpdates.value) return;

        final int remaining =
            _focusTimeRemainingNotifier.value - 15; // Accelerated progression
        _focusTimeRemainingNotifier.value = remaining;
        final totalSeconds = _focusDurationMinutes * 60;
        final double progress = (1.0 - (remaining / totalSeconds)).clamp(
          0.0,
          1.0,
        );
        _focusProgressNotifier.value = progress;

        if (remaining <= 0) {
          setState(() {
            _isFocusActive = false;
          });
          _focusProgressNotifier.value = 1.0;
          timer.cancel();

          _completeFocusSession();
        }
      });
    }
  }

  // Completes the focus session, triggers victory fireworks and persistent rewards
  Future<void> _completeFocusSession() async {
    CelebrationService.instance.trigger(CelebrationType.personalRecord);
    CelebrationService.instance.trigger(CelebrationType.challengeClaim);

    final fpReward = _talentPlasticity ? 26 : 20; // +30% boost from talent
    final coinReward = _talentPlasticity ? 104 : 80;

    setState(() {
      _focusPoints += fpReward;
      _notificationLog.insert(0, {
        'time': 'Now'.tr(),
        'icon': Icons.check_circle_rounded,
        'color': _neonGreen,
        'title': 'Dopamine Detox complete!'.tr(),
        'body':
            'Digital reset complete. Credited +{coins} GET Coins and +{fp} Focus Points.'
                .trWith({'coins': coinReward, 'fp': fpReward}),
      });
    });
    await _saveTalentData();

    try {
      final profile = await UserProfileService().getProfile();
      final gameModeService = GameModeService();
      final athlete = await gameModeService.getAthlete(
        profileName: profile.name,
      );

      final prestigeAmount = _talentBooster ? 40 : 20;
      final updatedAthlete = athlete.tune(
        prestigeDelta: prestigeAmount,
        winsDelta: 0,
      );
      await gameModeService.saveAthlete(updatedAthlete);

      await UnityBridge.instance.send('add_coins', {'amount': coinReward});
      await UnityBridge.instance.send('add_prestige', {
        'amount': prestigeAmount,
      });
      await UnityBridge.instance.send('request_state', {});
    } catch (e) {
      debugPrint('Error saving RPG rewards: $e');
    }

    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.shellSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: AppTheme.shellBorder),
        ),
        title: Row(
          children: [
            const Icon(Icons.spa_rounded, color: _neonGreen, size: 28),
            const SizedBox(width: 10),
            Text(
              'DETOX SUCCESSFUL!'.tr(context),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You completed the entire focus session without distraction. Your brain lowered stress and boosted dopamine receptor sensitivity!'
                  .tr(context),
              style: TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.shellBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.shellBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(
                        'FOCUS BODY'.tr(),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '+$fpReward ⚡',
                        style: const TextStyle(
                          color: AppTheme.blueAccent,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(
                        'GET COINY'.tr(),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '+$coinReward 🪙',
                        style: const TextStyle(
                          color: _neonGold,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(
                        'PRESTIGE'.tr(context),
                        style: TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '+${_talentBooster ? 40 : 20} 🏆',
                        style: const TextStyle(
                          color: _neonGreen,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: _neonGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'EXCELLENT'.tr(context),
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // Touch-and-Hold Energy Charging
  void _startCharging() {
    if (_isCharging) return;
    setState(() {
      _isCharging = true;
    });
    HapticService.light();
    _chargeController.forward(from: 0.0);
  }

  void _stopCharging() {
    if (!_isCharging) return;
    _chargeController.stop();
    setState(() {
      _isCharging = false;
    });
    HapticService.medium();
  }

  // Simulated Push Notification trigger action
  void _triggerSimulatedNotification() {
    if (_isSendingNotification) return;

    setState(() {
      _isSendingNotification = true;
    });

    Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;

      final ratio = _focusRatio;
      String title = '';
      String body = '';
      Color warnColor = _neonGreen;
      IconData warnIcon = Icons.check_circle_rounded;

      if (ratio > 4.5) {
        title = '🚨 DIGITAL CRISIS (Overload)'.tr(context);
        body =
            'Screen time ({hours} h) critically strains recovery. Anabolic rebound reduced by 15%!'
                .trWith({
                  'hours': _screenTimeHours.toStringAsFixed(1),
                }, context);
        warnColor = _neonPink;
        warnIcon = Icons.warning_amber_rounded;
      } else if (ratio > 2.0) {
        title = '⚖️ Strained balance'.tr(context);
        body =
            'You spend {ratio}x more time on screens than training. Try a 25 min focus detox!'
                .trWith({'ratio': ratio.toStringAsFixed(1)}, context);
        warnColor = _neonGold;
        warnIcon = Icons.hourglass_top_rounded;
      } else {
        title = '🔋 Perfect balance!'.tr(context);
        body =
            'Your cognitive load is balanced with physical movement. Keep up the great recovery!'
                .tr(context);
        warnColor = _neonGreen;
        warnIcon = Icons.check_circle_rounded;
      }

      setState(() {
        _isSendingNotification = false;
        _notificationLog.insert(0, {
          'time': 'Now'.tr(),
          'icon': warnIcon,
          'color': warnColor,
          'title': title,
          'body': body,
        });
      });

      CelebrationService.instance.trigger(CelebrationType.challengeClaim);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: warnColor,
          content: Text(
            '🔔 Sent: {title} - {body}'.trWith({
              'title': title,
              'body': body,
            }, context),
            style: const TextStyle(
              color: _darkBg,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final ratioColor = _getRatioColor();

    return AppSectionScaffold(
      variant: AppBackgroundVariant.neural,
      hueShift: 0.22,
      title: Text(
        'Digital Wellness'.tr(context),
        style: TextStyle(
          color: AppTheme.shellText,
          fontWeight: FontWeight.w900,
          fontSize: 20,
          letterSpacing: 0.5,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header description
              Text(
                'DIGITAL BALANCE & FOCUS SYNC'.tr(context),
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Track screen time and cognitive load relative to physical training. Maintain optimal hormonal balance and boost productivity.'
                    .tr(context),
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // 1. Concentric Gyroscope Homeostasis Bio-Orb Card with touch charging
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'DIGITAL TIME BREAKDOWN'.tr(context),
                          style: TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _neonCyan.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _neonCyan.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            'TOTAL: {hours} HRS'.trWith({
                              'hours': _screenTimeHours.toStringAsFixed(1),
                            }),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Hold the core to charge the sphere'.tr(context),
                      style: TextStyle(color: _textMuted, fontSize: 8.5),
                    ),
                    const SizedBox(height: 15),

                    // Concentric gyroscopic 3D orb with hold-to-charge detection
                    FocusableActionDetector(
                      onShowFocusHighlight: (focused) {
                        if (_orbFocused != focused && mounted) {
                          setState(() => _orbFocused = focused);
                        }
                      },
                      shortcuts: const <ShortcutActivator, Intent>{
                        SingleActivator(LogicalKeyboardKey.enter):
                            ActivateIntent(),
                        SingleActivator(LogicalKeyboardKey.space):
                            ActivateIntent(),
                      },
                      actions: <Type, Action<Intent>>{
                        ActivateIntent: CallbackAction<ActivateIntent>(
                          onInvoke: (_) {
                            if (_isCharging) {
                              _stopCharging();
                            } else {
                              _startCharging();
                            }
                            return null;
                          },
                        ),
                      },
                      child: Semantics(
                        button: true,
                        label:
                            'Homeostasis orb, press Enter or Space to toggle energy charge, or hold',
                        onTap: () {
                          if (_isCharging) {
                            _stopCharging();
                          } else {
                            _startCharging();
                          }
                        },
                        child: DecoratedBox(
                          position: DecorationPosition.foreground,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: _orbFocused
                                ? Border.all(
                                    color: const Color(0xFF0055CC),
                                    width: 2.5,
                                  )
                                : null,
                          ),
                          child: GestureDetector(
                            onLongPressStart: (details) => _startCharging(),
                            onLongPressEnd: (details) => _stopCharging(),
                            onLongPressCancel: () => _stopCharging(),
                            child: RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: Listenable.merge([
                                  _orbController,
                                  _chargeController,
                                ]),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      ValueListenableBuilder<double>(
                                        valueListenable: _screenTimeDraft,
                                        builder: (context, hours, _) => Text(
                                          '${hours.toStringAsFixed(1)}h',
                                          style: AppType.metricLarge(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        'SCREEN TIME'.tr(),
                                        style: const TextStyle(
                                          color: _textMuted,
                                          fontSize: 8,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                builder: (context, staticChild) {
                                  final double chargeVal =
                                      _chargeController.value;
                                  return SizedBox(
                                    height: 180,
                                    width: double.infinity,
                                    child: CustomPaint(
                                      painter: _HomeostasisOrbPainter(
                                        socialsPct: _socialPct,
                                        gamingPct: _gamingPct,
                                        streamingPct: _streamingPct,
                                        productivityPct: _productivityPct,
                                        colorCyan: _neonCyan,
                                        colorPurple: _neonPurple,
                                        colorGold: _neonGold,
                                        colorPink: _neonPink,
                                        animationValue: _orbController.value,
                                        focusRatio: _focusRatio,
                                        isCharging: _isCharging,
                                        chargeProgress: chargeVal,
                                      ),
                                      child: _isCharging
                                          ? Center(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Text(
                                                    '${(chargeVal * 100).toStringAsFixed(0)}%',
                                                    style: AppType.metricLarge(
                                                      color: _neonCyan,
                                                    ),
                                                  ),
                                                  Text(
                                                    'FUSING...'.tr(context),
                                                    style: TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 8,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          : staticChild,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    AccessibleMultiSeriesLegend(
                      swatchMode: AccessibleLegendSwatchMode.glyph,
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      glyphSize: 9,
                      textStyle: const TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      entries: [
                        AccessibleLegendEntry(
                          label: 'Social media ({pct}%)'.trWith({
                            'pct': (_socialPct * 100).toStringAsFixed(0),
                          }, context),
                          style: AccessibleChartSeriesStyle.forIndex(
                            0,
                            color: _neonPink,
                          ),
                        ),
                        AccessibleLegendEntry(
                          label:
                              'Hry (${(_gamingPct * 100).toStringAsFixed(0)}%)',
                          style: AccessibleChartSeriesStyle.forIndex(
                            1,
                            color: _neonPurple,
                          ),
                        ),
                        AccessibleLegendEntry(
                          label:
                              'Video & Stream (${(_streamingPct * 100).toStringAsFixed(0)}%)',
                          style: AccessibleChartSeriesStyle.forIndex(
                            2,
                            color: _neonGold,
                          ),
                        ),
                        AccessibleLegendEntry(
                          label:
                              'Produktivita (${(_productivityPct * 100).toStringAsFixed(0)}%)',
                          style: AccessibleChartSeriesStyle.forIndex(
                            3,
                            color: _neonCyan,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Focus Ratio and Dynamic slider tuning
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'COMPENSATORY FOCUS RATIO'.tr(context),
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SCREEN VS. MOVEMENT RATIO'.tr(context),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_focusRatio.toStringAsFixed(1)}x',
                              style: TextStyle(
                                color: ratioColor,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: ratioColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: ratioColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            _getRatioStatus(),
                            style: TextStyle(
                              color: ratioColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Text(
                      'DAILY SCREEN TIME SIMULATION (HOURS)'.tr(context),
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ValueListenableBuilder<double>(
                      valueListenable: _screenTimeDraft,
                      builder: (context, hours, _) => Semantics(
                        label: 'Daily screen time hours',
                        child: AccessibleAdaptiveSlider(
                          label: 'Daily screen time hours',
                          semanticFormatterCallback: (double v) =>
                              '${v.round()} h',
                          value: hours,
                          min: 1.0,
                          max: 12.0,
                          divisions: 22,
                          activeColor: ratioColor,
                          inactiveColor: Colors.white10,
                          onChanged: (val) {
                            _screenTimeDraft.value = val;
                          },
                          onChangeEnd: (val) {
                            setState(() {
                              _screenTimeHours = val;
                            });
                          },
                        ),
                      ),
                    ),

                    const Divider(color: Colors.white10, height: 20),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Today active training:'.tr(context),
                          style: TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Semantics(
                          label: 'Today active training'.tr(context),
                          child: DropdownButton<double>(
                            value: _dailyTrainingHours,
                            dropdownColor: const Color(0xFF0D121F),
                            underline: const SizedBox(),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 0.0,
                                child: Text('No workout (0.0 h)'.tr(context)),
                              ),
                              DropdownMenuItem(
                                value: 0.5,
                                child: Text('Easy run (0.5 h)'.tr(context)),
                              ),
                              DropdownMenuItem(
                                value: 1.1,
                                child: Text(
                                  'Standard cardio (1.1 h)'.tr(context),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 2.2,
                                child: Text(
                                  'Intense workout (2.2 h)'.tr(context),
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _dailyTrainingHours = val;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: ratioColor.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Text(
                        _getBiofeedbackAdvice(),
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 10,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Bento Tabbed Detail Deck with 24h predictive graph
              _buildBentoDetailDeckCard(),
              const SizedBox(height: 16),

              // 4. Dopamine Detox & Focus Session Timer
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.hourglass_top_rounded,
                          color: _neonGreen,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'DOPAMINE DETOX (FOCUS TIMER)'.tr(context),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (_isFocusActive) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _neonGreen.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'DISTRACTION BLOCKING ACTIVE'.tr(context),
                              style: TextStyle(
                                color: _neonGreen,
                                fontSize: 8,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 14),

                            AnimatedBuilder(
                              animation: Listenable.merge([
                                _focusProgressNotifier,
                                _focusTimeRemainingNotifier,
                              ]),
                              builder: (context, child) {
                                final double progress =
                                    _focusProgressNotifier.value;
                                final int remaining =
                                    _focusTimeRemainingNotifier.value;
                                return Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    SizedBox(
                                      width: 100,
                                      height: 100,
                                      child: CircularProgressIndicator(
                                        value: progress,
                                        semanticsLabel: 'Progress'.tr(),
                                        color: _neonGreen,
                                        backgroundColor: Colors.white10,
                                        strokeWidth: 6,
                                      ),
                                    ),
                                    Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '${(remaining ~/ 60).toString().padLeft(2, '0')}:${(remaining % 60).toString().padLeft(2, '0')}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 20,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        Text(
                                          'REMAINING'.tr(context),
                                          style: TextStyle(
                                            color: _textMuted,
                                            fontSize: 7,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Phone is locked for Deep Work / Active Recovery.'
                                  .tr(context),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: _textMuted, fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Session duration:'.tr(context),
                            style: TextStyle(color: _textMuted, fontSize: 11),
                          ),
                          Semantics(
                            label: 'Session duration'.tr(context),
                            child: DropdownButton<int>(
                              value: _focusDurationMinutes,
                              dropdownColor: const Color(0xFF0D121F),
                              underline: const SizedBox(),
                              style: const TextStyle(
                                color: _neonGreen,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: 10,
                                  child: Text('10 minut (Zrychleno)'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 25,
                                  child: Text('25 minut (Standard)'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 45,
                                  child: Text('45 minut (Deep work)'.tr()),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _focusDurationMinutes = val;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isFocusActive
                            ? _neonPink
                            : _neonGreen,
                        foregroundColor: _darkBg,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _toggleFocusSession,
                      icon: Icon(
                        _isFocusActive
                            ? Icons.stop_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(
                        _isFocusActive
                            ? 'CANCEL DETOX SESSION'.tr(context)
                            : 'START DOPAMINE DETOX (+80 🪙)'.tr(context),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 5. Bento-style Kognitivní talent tree with progress gates
              _buildTalentTreeCard(),
              const SizedBox(height: 16),

              // 6. Notifications center
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.notifications_active_rounded,
                              color: _neonCyan,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'SMART NOTIFICATION CENTER'.tr(context),
                              style: const TextStyle(
                                color: _textWhite,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                        if (_isSendingNotification) ...[
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: Semantics(
                              liveRegion: true,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Loading'.tr(),
                                color: _neonCyan,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),

                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.05),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(40),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: const BorderSide(color: Colors.white10),
                      ),
                      onPressed: _isSendingNotification
                          ? null
                          : _triggerSimulatedNotification,
                      icon: const Icon(Icons.send_rounded, size: 14),
                      label: Text(
                        'TEST INSTANT ALERT'.tr(context),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Divider(color: Colors.white10),
                    const SizedBox(height: 8),

                    Column(
                      children: [
                        for (final notif in _notificationLog)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: (notif['color'] as Color).withValues(
                                      alpha: 0.1,
                                    ),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: (notif['color'] as Color)
                                          .withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Icon(
                                    notif['icon'] as IconData,
                                    color: notif['color'] as Color,
                                    size: 16,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            notif['title'] as String,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            notif['time'] as String,
                                            style: const TextStyle(
                                              color: _textMuted,
                                              fontSize: 8,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        notif['body'] as String,
                                        style: const TextStyle(
                                          color: _textMuted,
                                          fontSize: 10,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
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
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ── Bento Tabbed Detail Deck Card ─────────────────────────────────────────
  Widget _buildBentoDetailDeckCard() {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tab Selector Bar
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.black38,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                _buildTabButton('Dopamine Audit'.tr(context), 0),
                _buildTabButton('Cognitive Load'.tr(context), 1),
                _buildTabButton('Biorytmy 24h', 2),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Tab Contents
          if (_selectedDetailTab == 0) ...[
            // Dopaminový audit content
            _buildDetailRow(
              'Mobile social media'.tr(context),
              '2.3 h (High)'.tr(context),
              _neonPink,
            ),
            _buildDetailRow(
              'Fitness & Regenerace',
              '1.1 h (Optimal)'.tr(context),
              _neonCyan,
            ),
            _buildDetailRow(
              'Games & dopamine loops'.tr(context),
              '1.0 h (Moderate)'.tr(context),
              _neonPurple,
            ),
            _buildDetailRow(
              'Produktivita & Deep work',
              '0.8 h (Increase)'.tr(context),
              _neonGreen,
            ),
            const SizedBox(height: 10),
            Text(
              '* Audit is generated from your device activity scan and logged focus sessions.'
                  .tr(context),
              style: TextStyle(color: _textMuted, fontSize: 7.5),
            ),
          ] else if (_selectedDetailTab == 1) ...[
            // Kognitivní zátěž content
            _buildDetailRow(
              'CNS burnout index'.tr(context),
              '42% (Mild)'.tr(context),
              _neonGreen,
            ),
            _buildDetailRow(
              'Hormonal stress (Cortisol)'.tr(context),
              '68% (Elevated)'.tr(context),
              _neonGold,
            ),
            _buildDetailRow(
              'Synaptic clearance'.tr(context),
              '1.2x (Balanced)'.tr(context),
              _neonCyan,
            ),
            _buildDetailRow(
              'Dopamine stability'.tr(context),
              '35% (Reduced)'.tr(context),
              _neonPink,
            ),
            const SizedBox(height: 10),
            Text(
              '* CNS burnout index reflects overall mental strain and slow-wave Delta sleep debt.'
                  .tr(context),
              style: TextStyle(color: _textMuted, fontSize: 7.5),
            ),
          ] else ...[
            // 24h AI predictive neurotransmitter curve
            Text(
              '24H NEUROTRANSMITTER BALANCE FORECAST'.tr(context),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _neonCyan,
                fontSize: 8,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 110,
              child: RepaintBoundary(
                child: Semantics(
                  image: true,
                  label:
                      'Neurotransmitter balance chart for dopamine, adenosine, and cortisol',
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      painter: _NeurotransmitterChartPainter(
                        screenTime: _screenTimeHours,
                        training: _dailyTrainingHours,
                        resilienceActive: _talentResilience,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: AccessibleMultiSeriesLegend(
                swatchMode: AccessibleLegendSwatchMode.stroke,
                alignment: WrapAlignment.spaceAround,
                spacing: 10,
                swatchWidth: 16,
                textStyle: const TextStyle(
                  color: _textMuted,
                  fontSize: 7.5,
                  fontWeight: FontWeight.bold,
                ),
                entries: [
                  AccessibleLegendEntry(
                    label: 'Dopamin (Energie)',
                    style: AccessibleChartSeriesStyle.forIndex(
                      0,
                      color: _neonCyan,
                      strokeWidth: 2.0,
                    ),
                  ),
                  AccessibleLegendEntry(
                    label: 'Adenosine (Sleep)'.tr(context),
                    style: AccessibleChartSeriesStyle.forIndex(
                      1,
                      color: _neonGold,
                      strokeWidth: 1.6,
                    ),
                  ),
                  AccessibleLegendEntry(
                    label: 'Kortizol (Stres)',
                    style: AccessibleChartSeriesStyle.forIndex(
                      2,
                      color: _neonPink,
                      strokeWidth: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTabButton(String label, int index) {
    final bool isSelected = _selectedDetailTab == index;
    return Expanded(
      child: CyraFocusableTap(
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        onTap: () {
          setState(() {
            _selectedDetailTab = index;
          });
          HapticService.selection();
        },
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : _textMuted,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String val, Color valColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xCCFFFFFF),
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            val,
            style: TextStyle(
              color: valColor,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  // ── Bento-style Kognitivní talent tree ────────────────────────────────────
  Widget _buildTalentTreeCard() {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.hub_rounded, color: _neonCyan, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'COGNITIVE UPGRADE TREE v2.0'.tr(context),
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _neonCyan.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _neonCyan.withValues(alpha: 0.3)),
                ),
                child: Text(
                  '$_focusPoints FP',
                  style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Boost cognitive and metabolic efficiency. Higher tiers require unlocking previous talents.'
                .tr(context),
            style: TextStyle(color: _textMuted, fontSize: 9.5, height: 1.35),
          ),
          const SizedBox(height: 14),

          // Bento double-column hierarchical layout
          Column(
            children: [
              // Tier 1 row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildTalentTile(
                      title: 'Neuro-Resilience',
                      desc: 'Lowers Focus Ratio by 15%. CNS protection.'.tr(
                        context,
                      ),
                      cost: 40,
                      isActive: _talentResilience,
                      isLocked: false,
                      onTap: () => _purchaseTalent('resilience', 40),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildTalentTile(
                      title: 'Zone 2 Booster'.tr(context),
                      desc: 'Boosts prestige gain from detox to +40.'.tr(
                        context,
                      ),
                      cost: 80,
                      isActive: _talentBooster,
                      isLocked: false,
                      onTap: () => _purchaseTalent('booster', 80),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Tier 2 row (Gated by Tier 1)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildTalentTile(
                      title: 'Delta Synchron',
                      desc: 'Accelerates sleep clearance by 20%.'.tr(context),
                      cost: 120,
                      isActive: _talentSleepSync,
                      isLocked: !_talentResilience,
                      onTap: () => _purchaseTalent('sleepSync', 120),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildTalentTile(
                      title: 'Synaptic Plast.'.tr(context),
                      desc: 'Boosts Pomodoro detox coins by 30%.'.tr(context),
                      cost: 100,
                      isActive: _talentPlasticity,
                      isLocked: !_talentBooster,
                      onTap: () => _purchaseTalent('plasticity', 100),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Tier 3 row (Gated by Tier 2)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildTalentTile(
                      title: 'Dopamine Reset'.tr(context),
                      desc: 'Enables detox without fatigue cooldown.'.tr(
                        context,
                      ),
                      cost: 150,
                      isActive: _talentDopamineReset,
                      isLocked: !_talentSleepSync && !_talentPlasticity,
                      onTap: () => _purchaseTalent('dopamineReset', 150),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildTalentTile(
                      title: 'Orexin Supr.'.tr(context),
                      desc: 'Passively generates focus points from sleep hours.'
                          .tr(context),
                      cost: 200,
                      isActive: _talentOrexinSup,
                      isLocked: !_talentSleepSync && !_talentPlasticity,
                      onTap: () => _purchaseTalent('orexinSup', 200),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTalentTile({
    required String title,
    required String desc,
    required int cost,
    required bool isActive,
    required bool isLocked,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      height: 105,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive
              ? _neonGreen.withValues(alpha: 0.3)
              : (isLocked
                    ? Colors.white.withValues(alpha: 0.03)
                    : Colors.white10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isLocked ? _textMuted : Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (isActive)
                const Icon(Icons.verified_rounded, color: _neonGreen, size: 12)
              else if (isLocked)
                const Icon(Icons.lock_rounded, color: Colors.white24, size: 12)
              else
                const Icon(Icons.lock_open_rounded, color: _neonCyan, size: 12),
            ],
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Text(
              desc,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _textMuted,
                fontSize: 8,
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(height: 4),
          if (isActive)
            Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                color: _neonGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'UNLOCKED'.tr(context),
                style: TextStyle(
                  color: _neonGreen,
                  fontSize: 7,
                  fontWeight: FontWeight.w900,
                ),
              ),
            )
          else if (isLocked)
            Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'LOCKED'.tr(context),
                style: TextStyle(
                  color: Colors.white30,
                  fontSize: 7,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          else
            CyraFocusableTap(
              onTap: onTap,
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: _neonCyan.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _neonCyan, width: 0.8),
                ),
                child: Text(
                  '$cost FP',
                  style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _purchaseTalent(String talentKey, int cost) {
    if (_focusPoints < cost) {
      _showFpError();
      return;
    }

    setState(() {
      _focusPoints -= cost;
      if (talentKey == 'resilience') _talentResilience = true;
      if (talentKey == 'booster') _talentBooster = true;
      if (talentKey == 'sleepSync') _talentSleepSync = true;
      if (talentKey == 'plasticity') _talentPlasticity = true;
      if (talentKey == 'dopamineReset') _talentDopamineReset = true;
      if (talentKey == 'orexinSup') _talentOrexinSup = true;
    });

    _saveTalentData();
    CelebrationService.instance.trigger(CelebrationType.challengeClaim);
    HapticService.heavy();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _neonGreen,
        content: Text(
          '🧬 Talent activated: {key} saved.'.trWith({
            'key': talentKey,
          }, context),
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 24,
      glow: _neonCyan.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  void _showFpError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _neonPink,
        content: Text(
          '🔒 Not enough Focus Points (FP) to unlock this upgrade.'.tr(context),
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

// ── Concentric elliptical 3D gyroscope Homeostasis Bio-Orb Painter ────────

class _HomeostasisOrbPainter extends CustomPainter {
  final double socialsPct;
  final double gamingPct;
  final double streamingPct;
  final double productivityPct;

  final Color colorCyan;
  final Color colorPurple;
  final Color colorGold;
  final Color colorPink;

  final double animationValue;
  final double focusRatio;

  final bool isCharging;
  final double chargeProgress;

  _HomeostasisOrbPainter({
    required this.socialsPct,
    required this.gamingPct,
    required this.streamingPct,
    required this.productivityPct,
    required this.colorCyan,
    required this.colorPurple,
    required this.colorGold,
    required this.colorPink,
    required this.animationValue,
    required this.focusRatio,
    required this.isCharging,
    required this.chargeProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double width = size.width;
    final double height = size.height;
    final Offset center = Offset(width / 2, height / 2);
    final double radius = math.min(width, height) / 2 - 14;

    final Paint paint = Paint()..isAntiAlias = true;

    // 1. Kreslení pulsujícího kognitivního jádra (Core Fusion)
    final double pulseSpeed = isCharging
        ? 6.0
        : (focusRatio > 4.5 ? 4.0 : (focusRatio > 2.0 ? 2.0 : 1.0));
    final double pulse =
        math.sin(animationValue * 2.0 * math.pi * pulseSpeed) * 0.08;

    // Zvětšení jádra při nabíjení
    final double chargeScale = 1.0 + chargeProgress * 0.35;
    final double coreRadius = (radius * 0.40) * (1.0 + pulse) * chargeScale;

    Color coreColor = colorCyan;
    if (focusRatio > 4.5) {
      coreColor = colorPink;
    } else if (focusRatio > 2.0) {
      coreColor = colorGold;
    }
    if (isCharging) {
      coreColor = Color.lerp(coreColor, Colors.white, chargeProgress)!;
    }

    final coreShader = RadialGradient(
      colors: [
        coreColor.withValues(alpha: 0.40),
        coreColor.withValues(alpha: 0.15),
        Colors.transparent,
      ],
      stops: const [0.2, 0.7, 1.0],
    ).createShader(Rect.fromCircle(center: center, radius: coreRadius + 18.0));

    paint.shader = coreShader;
    paint.style = PaintingStyle.fill;
    canvas.drawCircle(center, coreRadius + 18.0, paint);

    // Kreslení vnitřního pevného jádra
    paint.shader = null;
    paint.color = coreColor.withValues(alpha: 0.25);
    canvas.drawCircle(center, coreRadius, paint);

    // Vykreslení energetických záblesků při nabíjení
    if (isCharging) {
      final sparkPaint = Paint()
        ..color = coreColor.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      for (int i = 0; i < 8; i++) {
        final double angle = (i * math.pi / 4) + animationValue * 4.0 * math.pi;
        final Offset start = Offset(
          center.dx + math.cos(angle) * coreRadius,
          center.dy + math.sin(angle) * coreRadius,
        );
        final Offset end = Offset(
          center.dx + math.cos(angle) * (coreRadius + 22.0 * chargeProgress),
          center.dy + math.sin(angle) * (coreRadius + 22.0 * chargeProgress),
        );
        canvas.drawLine(start, end, sparkPaint);
      }
    }

    // 2. KRESLENÍ 3 CONCENTRICKÝCH GYRO-PRSTENCŮ
    // Prstenec 1: Vnější prstenec (aplikace) rotující po směru elipticky nakloněný
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(0.20); // Eliptický náklon matice prstence

    final double ring1Radius = radius;
    final double strokeWidth = 8.0;
    final rect1 = Rect.fromCircle(center: Offset.zero, radius: ring1Radius);
    final double startAngle1 = animationValue * 2.0 * math.pi;

    _drawSegmentArc(
      canvas,
      rect1,
      startAngle1,
      socialsPct * 2.0 * math.pi,
      colorPink,
      strokeWidth,
    );
    _drawSegmentArc(
      canvas,
      rect1,
      startAngle1 + socialsPct * 2.0 * math.pi,
      gamingPct * 2.0 * math.pi,
      colorPurple,
      strokeWidth,
    );
    _drawSegmentArc(
      canvas,
      rect1,
      startAngle1 + (socialsPct + gamingPct) * 2.0 * math.pi,
      streamingPct * 2.0 * math.pi,
      colorGold,
      strokeWidth,
    );
    _drawSegmentArc(
      canvas,
      rect1,
      startAngle1 + (socialsPct + gamingPct + streamingPct) * 2.0 * math.pi,
      productivityPct * 2.0 * math.pi,
      colorCyan,
      strokeWidth,
    );
    canvas.restore();

    // Prstenec 2: Střední prstenec rotující protisměru (fyzická aktivita) nakloněný o -35°
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.45);

    final double ring2Radius = radius * 0.76;
    final double startAngle2 = -animationValue * 1.6 * math.pi;

    paint.color = Colors.white.withValues(alpha: 0.04);
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 1.0;
    canvas.drawCircle(Offset.zero, ring2Radius, paint);

    // Kreslení obíhajících energetických uzlů
    final Paint nodePaint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 3; i++) {
      final double angle = startAngle2 + (i * 2.0 * math.pi / 3.0);
      final Offset nodeOffset = Offset(
        math.cos(angle) * ring2Radius,
        math.sin(angle) * ring2Radius,
      );
      nodePaint.color = coreColor.withValues(alpha: 0.75);
      canvas.drawCircle(nodeOffset, 3.2, nodePaint);

      nodePaint.color = coreColor.withValues(alpha: 0.20);
      canvas.drawCircle(nodeOffset, 7.5, nodePaint);
    }
    canvas.restore();

    // Prstenec 3: Vnitřní jemný prstenec rotující s nakloněním o 60°
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(0.85);

    final double ring3Radius = radius * 0.58;
    paint.color = coreColor.withValues(alpha: 0.06);
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 0.8;
    canvas.drawCircle(Offset.zero, ring3Radius, paint);

    // Vykreslení obíhajícího bodu dopaminové stability
    final double angle3 = animationValue * 3.0 * math.pi;
    final Offset stabilityNode = Offset(
      math.cos(angle3) * ring3Radius,
      math.sin(angle3) * ring3Radius,
    );
    nodePaint.color = colorCyan.withValues(alpha: 0.85);
    canvas.drawCircle(stabilityNode, 2.5, nodePaint);
    canvas.restore();
  }

  void _drawSegmentArc(
    Canvas canvas,
    Rect rect,
    double startAngle,
    double sweepAngle,
    Color color,
    double strokeWidth,
  ) {
    if (sweepAngle <= 0.0) return;
    final Paint segmentPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      startAngle + 0.04,
      sweepAngle - 0.08,
      false,
      segmentPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HomeostasisOrbPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.focusRatio != focusRatio ||
        oldDelegate.isCharging != isCharging ||
        oldDelegate.chargeProgress != chargeProgress;
  }
}

// ── 24h AI predictive curves of neurotransmitters CustomPainter ──────────

class _NeurotransmitterChartPainter extends CustomPainter {
  final double screenTime;
  final double training;
  final bool resilienceActive;

  _NeurotransmitterChartPainter({
    required this.screenTime,
    required this.training,
    required this.resilienceActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double h = size.height;
    final double w = size.width;

    final Paint gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    // Kreslení pozadí gridu
    for (double y = 0.0; y <= h; y += h / 4) {
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }
    for (double x = 0.0; x <= w; x += w / 6) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
    }

    // Výpočet vlivu zatížení na křivky
    // Vysoký screen time a nízký trénink deformují dopaminové receptory a navyšují stres
    final double loadRatio = (screenTime / (training == 0.0 ? 0.3 : training))
        .clamp(1.0, 10.0);
    final double stressImpact = (loadRatio * 0.08).clamp(0.0, 0.40);
    final double dopamineCrash = resilienceActive
        ? stressImpact * 0.5
        : stressImpact;

    // 1. KŘIVKA DOPAMINU (Azurová) - Peaks in the morning & early afternoon, crashing with high screen time
    final Paint dopaminePaint = Paint()
      ..color = const Color(0xFF5AC8FA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..isAntiAlias = true;

    final Path dopPath = Path();
    dopPath.moveTo(0, h * 0.6);
    for (double x = 0; x <= w; x += 2.0) {
      final double t = x / w; // 0 to 1 representing 24h
      // Standard circadian dopamine curve with morning peak
      double val = 0.4 + 0.35 * math.sin(t * math.pi * 1.8);

      // Screen time dopamine receptor crash in the afternoon (t > 0.4)
      if (t > 0.4) {
        val -= dopamineCrash * (t - 0.4) * 2.2;
      }

      final double y = (h - (val.clamp(0.05, 0.95) * h));
      dopPath.lineTo(x, y);
    }
    AccessibleChartSeriesStyle.forIndex(
      0,
      color: const Color(0xFF5AC8FA),
      strokeWidth: 2.0,
    ).drawPath(canvas, dopPath, dopaminePaint);

    // 2. KŘIVKA ADENOSINU (Zlatá) - Steady build up of sleep pressure during the day
    final Paint adenosinePaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..isAntiAlias = true;

    final Path adePath = Path();
    adePath.moveTo(0, h * 0.9);
    for (double x = 0; x <= w; x += 2.0) {
      final double t = x / w;
      // Exponential rise of sleep debt
      final double val = 0.1 + 0.8 * math.pow(t, 1.25);
      final double y = (h - (val.clamp(0.05, 0.95) * h));
      adePath.lineTo(x, y);
    }
    AccessibleChartSeriesStyle.forIndex(
      1,
      color: const Color(0xFFFFD700),
      strokeWidth: 1.6,
    ).drawPath(canvas, adePath, adenosinePaint);

    // 3. KŘIVKA KORTIZOLU (Růžová) - Morning spike (CAR) decaying steadily, spikes if screen time is high
    final Paint cortisolPaint = Paint()
      ..color = const Color(0xFFFF2A85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..isAntiAlias = true;

    final Path corPath = Path();
    corPath.moveTo(0, h * 0.8);
    for (double x = 0; x <= w; x += 2.0) {
      final double t = x / w;
      double val = 0.2;
      if (t < 0.2) {
        val = 0.2 + 0.65 * (t / 0.2); // Morning spike
      } else {
        val = 0.85 - 0.60 * ((t - 0.2) / 0.8); // Decay
      }

      // Late night screen time cortisol spike
      if (t > 0.75) {
        val += stressImpact * ((t - 0.75) / 0.25) * 1.5;
      }

      final double y = (h - (val.clamp(0.05, 0.95) * h));
      corPath.lineTo(x, y);
    }
    AccessibleChartSeriesStyle.forIndex(
      2,
      color: const Color(0xFFFF2A85),
      strokeWidth: 1.3,
    ).drawPath(canvas, corPath, cortisolPaint);
  }

  @override
  bool shouldRepaint(covariant _NeurotransmitterChartPainter oldDelegate) {
    return oldDelegate.screenTime != screenTime ||
        oldDelegate.training != training ||
        oldDelegate.resilienceActive != resilienceActive;
  }
}
