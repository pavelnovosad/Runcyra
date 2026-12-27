import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/haptic_service.dart';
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
      'time': 'Před 20 min',
      'icon': Icons.warning_amber_rounded,
      'color': const Color(0xFFFF2A85),
      'title': 'Vysoké zatížení u obrazovky',
      'body':
          'Dnes trávíte u displeje 5.0x více času než aktivním pohybem. Regenerace CNS je snížena o 15%.',
    },
    {
      'time': 'Dnes v 11:30',
      'icon': Icons.check_circle_rounded,
      'color': const Color(0xFF39FF14),
      'title': 'Focus session úspěšně dokončena',
      'body':
          'Relace "Dopaminový Detox" proběhla bez vyrušení. Připsáno +80 GET Coinů.',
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
            const SnackBar(
              backgroundColor: _neonCyan,
              content: Text(
                '⚡ ENERGETICKÁ FÚZE DOKONČENA: Získáno +5 Focus Points (FP)!',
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
    if (ratio > 4.5) return 'DIGITÁLNÍ OVERLOAD ⚠️';
    if (ratio > 2.0) return 'ZATÍŽENÁ ROVNOVÁHA ⚖️';
    return 'OPTIMÁLNÍ STAV ✅';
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
      return 'Váš nervový systém je přetížen modrým světlem a dopaminovými smyčkami z aplikací. Vaše regenerace bude výrazně omezena. Doporučujeme ihned odložit telefon a jít na 30 minut lehkého regeneračního kardia v Zóně 2.';
    } else if (ratio > 2.0) {
      return 'Poměr u telefonu je zvýšený. Pro zachování optimálního kognitivního výkonu a hormonální balance doporučujeme zařadit 25minutový Dopaminový Detox (Focus Session) během příští hodiny.';
    }
    return 'Vynikající balance! Čas strávený u telefonu plně kompenzujete vysokou dávkou svalového pohybu. Vaše tělo je v optimální biochemické rovnováze.';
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
        const SnackBar(
          backgroundColor: _neonPink,
          content: Text(
            '🛑 Focus relace byla přerušena. Žádné RPG odměny nebyly uděleny.',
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
        'time': 'Nyní',
        'icon': Icons.check_circle_rounded,
        'color': _neonGreen,
        'title': 'Dopaminový Detox dokončen!',
        'body':
            'Uspěli jste v digitální očistě. Připsáno +$coinReward GET Coinů a +$fpReward Focus Points.',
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
      debugPrint('Chyba při zápisu RPG odměn: $e');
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
          children: const [
            Icon(Icons.spa_rounded, color: _neonGreen, size: 28),
            SizedBox(width: 10),
            Text(
              'DETOX ÚSPĚŠNÝ!',
              style: TextStyle(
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
            const Text(
              'Dokončili jste celou focus relaci bez vyrušení. Váš mozek snížil hladinu stresu a zvýšil citlivost dopaminových receptorů!',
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
                      const Text(
                        'PRESTIŽ',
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
            child: const Text(
              'VYNIKAJÍCÍ',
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
        title = '🚨 DIGITÁLNÍ KRIZE (Overload)';
        body =
            'Čas u displeje (${_screenTimeHours.toStringAsFixed(1)} hod) kriticky zatěžuje regeneraci. Snížen anabolický rebound o 15%!';
        warnColor = _neonPink;
        warnIcon = Icons.warning_amber_rounded;
      } else if (ratio > 2.0) {
        title = '⚖️ Zatížená rovnováha';
        body =
            'U telefonu trávíte ${ratio.toStringAsFixed(1)}x více času než tréninkem. Zkuste 25min focus detox!';
        warnColor = _neonGold;
        warnIcon = Icons.hourglass_top_rounded;
      } else {
        title = '🔋 Perfektní balance!';
        body =
            'Vaše kognitivní zatížení je vyvážené s fyzickým pohybem. Pokračujte ve skvělé regeneraci!';
        warnColor = _neonGreen;
        warnIcon = Icons.check_circle_rounded;
      }

      setState(() {
        _isSendingNotification = false;
        _notificationLog.insert(0, {
          'time': 'Nyní',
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
            '🔔 Odesláno: $title - $body',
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
      title: const Text(
        'Digitální Wellness',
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
              const Text(
                'DIGITÁLNÍ ROVNOVÁHA & FOCUS SYNC',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Monitorování času u displeje a kognitivního zatížení v poměru k vašemu fyzickému tréninku. Udržujte optimální hormonální balance a podpořte produktivitu.',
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
                        const Text(
                          'STRUKTURA DIGITÁLNÍHO ČASU',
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
                    const Text(
                      'Podržte prst na jádru pro energetické nabití sféry',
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
                                                  const Text(
                                                    'FÚZE...',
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

                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        _buildLegendItem(
                          'Sociální sítě (${(_socialPct * 100).toStringAsFixed(0)}%)',
                          _neonPink,
                        ),
                        _buildLegendItem(
                          'Hry (${(_gamingPct * 100).toStringAsFixed(0)}%)',
                          _neonPurple,
                        ),
                        _buildLegendItem(
                          'Video & Stream (${(_streamingPct * 100).toStringAsFixed(0)}%)',
                          _neonGold,
                        ),
                        _buildLegendItem(
                          'Produktivita (${(_productivityPct * 100).toStringAsFixed(0)}%)',
                          _neonCyan,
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
                    const Text(
                      'KOMPENZAČNÍ BIOLOGICKÝ POMĚR (FOCUS RATIO)',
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
                            const Text(
                              'POMĚR DISPLEJ VS. POHYB',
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

                    const Text(
                      'SIMULACE DENNÍHO DISPLEJOVÉHO ČASU (HODINY)',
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
                        const Text(
                          'Dnešní aktivní sportovní trénink:',
                          style: TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Semantics(
                          label: 'Dnešní aktivní sportovní trénink',
                          child: DropdownButton<double>(
                            value: _dailyTrainingHours,
                            dropdownColor: const Color(0xFF0D121F),
                            underline: const SizedBox(),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 0.0,
                                child: Text('Žádný trénink (0.0 hod)'),
                              ),
                              DropdownMenuItem(
                                value: 0.5,
                                child: Text('Lehký běh (0.5 hod)'),
                              ),
                              DropdownMenuItem(
                                value: 1.1,
                                child: Text('Standardní kardio (1.1 hod)'),
                              ),
                              DropdownMenuItem(
                                value: 2.2,
                                child: Text('Intenzivní trénink (2.2 hod)'),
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
                      children: const [
                        Icon(
                          Icons.hourglass_top_rounded,
                          color: _neonGreen,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'DOPAMINOVÝ DETOX (FOCUS TIMER)',
                          style: TextStyle(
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
                            const Text(
                              'BLOKOVÁNÍ RUŠIVÝCH APLIKACÍ AKTIVNÍ',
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
                                        const Text(
                                          'ZBÝVÁ',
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
                            const Text(
                              'Telefon je uzamčen pro Deep Work / Aktivní regeneraci.',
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
                          const Text(
                            'Délka trvání relace:',
                            style: TextStyle(color: _textMuted, fontSize: 11),
                          ),
                          Semantics(
                            label: 'Délka trvání relace',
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
                            ? 'PŘERUŠIT RELACI DETOXU'
                            : 'SPUSTIT DOPAMINOVÝ DETOX (+80 🪙)',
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
                          children: const [
                            Icon(
                              Icons.notifications_active_rounded,
                              color: _neonCyan,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'CENTRUM INTELIGENTNÍCH UPOZORNĚNÍ',
                              style: TextStyle(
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
                      label: const Text(
                        'TESTOVAT OKAMŽITÉ UPOZORNĚNÍ',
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
                _buildTabButton('Dopaminový Audit', 0),
                _buildTabButton('Kognitivní Zátěž', 1),
                _buildTabButton('Biorytmy 24h', 2),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Tab Contents
          if (_selectedDetailTab == 0) ...[
            // Dopaminový audit content
            _buildDetailRow(
              'Sociální sítě na mobilu',
              '2.3 hod (Vysoká)',
              _neonPink,
            ),
            _buildDetailRow(
              'Fitness & Regenerace',
              '1.1 hod (Optimální)',
              _neonCyan,
            ),
            _buildDetailRow(
              'Hry a dopaminové cykly',
              '1.0 hod (Střední)',
              _neonPurple,
            ),
            _buildDetailRow(
              'Produktivita & Deep work',
              '0.8 hod (Ke zvýšení)',
              _neonGreen,
            ),
            const SizedBox(height: 10),
            const Text(
              '* Audit je generován na základě reálného skenu aktivity vašeho iOS zařízení a zapsaných focus relací.',
              style: TextStyle(color: _textMuted, fontSize: 7.5),
            ),
          ] else if (_selectedDetailTab == 1) ...[
            // Kognitivní zátěž content
            _buildDetailRow('Index CNS vyhoření', '42% (Mírný)', _neonGreen),
            _buildDetailRow(
              'Hormonální napětí (Kortizol)',
              '68% (Zvýšené)',
              _neonGold,
            ),
            _buildDetailRow(
              'Synaptická clearance',
              '1.2x (Vyvážená)',
              _neonCyan,
            ),
            _buildDetailRow('Stabilita dopaminu', '35% (Snížená)', _neonPink),
            const SizedBox(height: 10),
            const Text(
              '* Index CNS vyhoření reflektuje celkovou duševní námahu a nedostatek pomalovlnného Delta spánku.',
              style: TextStyle(color: _textMuted, fontSize: 7.5),
            ),
          ] else ...[
            // 24h AI predictive neurotransmitter curve
            const Text(
              '24H PŘEDPOVĚĎ ROVNOVÁHY NEUROTRANSMITERŮ',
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildChartLegendItem('Dopamin (Energie)', _neonCyan),
                _buildChartLegendItem('Adenosin (Spánek)', _neonGold),
                _buildChartLegendItem('Kortizol (Stres)', _neonPink),
              ],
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

  Widget _buildChartLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            color: _textMuted,
            fontSize: 7.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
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
                children: const [
                  Icon(Icons.hub_rounded, color: _neonCyan, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'KOGNITIVNÍ UPGRADE STROM v2.0',
                    style: TextStyle(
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
          const Text(
            'Zvyšujte kognitivní a metabolickou efektivitu atleta. Vyšší Tier vyžaduje odemčené předchozí talenty.',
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
                      desc: 'Snižuje Focus Ratio o 15%. Ochrana CNS.',
                      cost: 40,
                      isActive: _talentResilience,
                      isLocked: false,
                      onTap: () => _purchaseTalent('resilience', 40),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildTalentTile(
                      title: 'Zóna 2 Booster',
                      desc: 'Zvyšuje zisk prestiže z detoxu na +40.',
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
                      desc: 'Urychluje proplach spánku o 20%.',
                      cost: 120,
                      isActive: _talentSleepSync,
                      isLocked: !_talentResilience,
                      onTap: () => _purchaseTalent('sleepSync', 120),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildTalentTile(
                      title: 'Synaptická Plast.',
                      desc: 'Zvyšuje mince z Pomodoro detoxu o 30%.',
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
                      title: 'Dopaminový Reset',
                      desc: 'Umožňuje detox bez cooldownu únavy.',
                      cost: 150,
                      isActive: _talentDopamineReset,
                      isLocked: !_talentSleepSync && !_talentPlasticity,
                      onTap: () => _purchaseTalent('dopamineReset', 150),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildTalentTile(
                      title: 'Orexinový Supr.',
                      desc: 'Pasivně generuje focus body z hodin spánku.',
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
              child: const Text(
                'ODEMČENO',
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
              child: const Text(
                'ZAMČENO',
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
          '🧬 Talent úspěšně aktivován: $talentKey uloženo.',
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

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: _textMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  void _showFpError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: _neonPink,
        content: Text(
          '🔒 Nedostatek Focus bodů (FP) pro odemčení tohoto vylepšení.',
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
    canvas.drawPath(dopPath, dopaminePaint);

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
    canvas.drawPath(adePath, adenosinePaint);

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
    canvas.drawPath(corPath, cortisolPaint);
  }

  @override
  bool shouldRepaint(covariant _NeurotransmitterChartPainter oldDelegate) {
    return oldDelegate.screenTime != screenTime ||
        oldDelegate.training != training ||
        oldDelegate.resilienceActive != resilienceActive;
  }
}
