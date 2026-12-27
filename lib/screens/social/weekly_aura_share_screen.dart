import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../services/accessibility_announcer.dart';
import 'package:flutter/services.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../localization/app_strings.dart';
import '../../models/user_profile.dart';
import '../../models/xp_transaction.dart';
import '../../services/effects/celebration_service.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class WeeklyAuraShareScreen extends StatefulWidget {
  const WeeklyAuraShareScreen({super.key});

  @override
  State<WeeklyAuraShareScreen> createState() => _WeeklyAuraShareScreenState();
}

class _WeeklyAuraShareScreenState extends State<WeeklyAuraShareScreen>
    with TickerProviderStateMixin {
  late AnimationController _rotationController;
  late AnimationController _pulseController;

  // State inputs
  int _selectedAuraType =
      0; // 0 = Aerobic Beast, 1 = Anaerobic Storm, 2 = Mindful Flow, 3 = Territory Sovereign
  final ValueNotifier<double> _rotationSpeedNotifier = ValueNotifier<double>(
    1.0,
  ); // multiplier: 0.5x to 2.0x
  final ValueNotifier<double> _auraOpacityNotifier = ValueNotifier<double>(
    0.25,
  ); // 0.15 to 0.40
  late final Listenable _auraPaintAnimation;

  bool _isExporting = false;
  double _exportProgress = 0.0;
  final ValueNotifier<double> _exportProgressNotifier = ValueNotifier<double>(
    0.0,
  );
  Timer? _exportTimer;
  bool _exportCelebration = false;

  final ValueNotifier<Offset?> _touchPositionNotifier = ValueNotifier<Offset?>(
    null,
  );
  bool _showReferralWatermark = true;
  bool _showSuccessDialog = false;
  bool _auraFocused = false;

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _neonCyan = Color(0xFF0A84FF); // Aerobic
  static const Color _neonPink = Color(0xFFFF453A); // Anaerobic
  static const Color _neonGold = Color(0xFFFF9F0A); // Mindful
  static const Color _neonPurple = Color(0xFFBF5AF2); // Sovereign
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);

  final List<Map<String, dynamic>> _auraProfiles = [
    {
      'title': 'AEROBIC BEAST',
      'accent': _neonCyan,
      'weeklyDistanceKm': 52.4,
      'hrvRecovery': '84 ms (Excellent)',
      'cumulativeStrain': '6.4 / 10',
      'clanPoints': '+250 GET',
      'desc':
          'Your cells excelled this week! Mitochondrial respiration ran at full capacity and Zone 2 lipid oxidation dominated as your energy substrate, building a rock-solid endurance base.',
    },
    {
      'title': 'ANAEROBIC STORM',
      'accent': _neonPink,
      'weeklyDistanceKm': 38.2,
      'hrvRecovery': '62 ms (Stable)',
      'cumulativeStrain': '8.2 / 10',
      'clanPoints': '+380 GET',
      'desc':
          'A week of pure fire! Muscle oxygenation SmO2 dipped into anaerobic depletion during intervals, building raw muscular power and lactate tolerance.',
    },
    {
      'title': 'MINDFUL FLOW',
      'accent': _neonGold,
      'weeklyDistanceKm': 24.8,
      'hrvRecovery': '92 ms (Peak)',
      'cumulativeStrain': '4.1 / 10',
      'clanPoints': '+120 GET',
      'desc':
          'Masterful balance and deep recovery. Focused coherent HRV breathing and active recovery kept your HPA stress axis balanced and your nervous system calm.',
    },
    {
      'title': 'TERRITORY SOVEREIGN',
      'accent': _neonPurple,
      'weeklyDistanceKm': 45.1,
      'hrvRecovery': '71 ms (Good)',
      'cumulativeStrain': '7.1 / 10',
      'clanPoints': '+520 GET',
      'desc':
          'Total command over clan territories! You captured 14 new city districts, won AR geolocation battles, and scored record guild points.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    _auraPaintAnimation = Listenable.merge([
      _rotationController,
      _pulseController,
      _touchPositionNotifier,
      _rotationSpeedNotifier,
      _auraOpacityNotifier,
    ]);
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _rotationController.stop(canceled: false);
      _pulseController.stop(canceled: false);
    } else {
      if (!_rotationController.isAnimating) {
        _rotationController.repeat();
      }
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncContinuousMotion();
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_syncContinuousMotion);
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    _exportTimer?.cancel();
    _exportProgressNotifier.dispose();
    _touchPositionNotifier.dispose();
    _rotationSpeedNotifier.dispose();
    _auraOpacityNotifier.dispose();
    _rotationController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _triggerExport() {
    HapticService.selection();
    _exportTimer?.cancel();
    _exportProgress = 0.0;
    _exportProgressNotifier.value = 0.0;
    setState(() {
      _isExporting = true;
      _exportCelebration = false;
    });
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        'EXPORTING BIO-AURA: {percent}%'.trWith({'percent': '0'}),
      ),
    );

    _exportTimer = Timer.periodic(const Duration(milliseconds: 60), (
      timer,
    ) async {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_exportProgress < 1.0) {
        _exportProgress = (_exportProgress + 0.05).clamp(0.0, 1.0);
        _exportProgressNotifier.value = _exportProgress;
      } else {
        timer.cancel();

        // Award gamified rewards: +50 XP
        final profileService = UserProfileService();
        await profileService.addXpTransaction(
          XpTransaction(
            id: '${DateTime.now().millisecondsSinceEpoch}_social_share_weekly_aura',
            amount: 50,
            title: 'RunCyra Share: Weekly Aura',
            timestamp: DateTime.now(),
            type: XpTransactionType.other,
          ),
        );

        // Trigger cinematic global particle explosion (confetti)
        CelebrationService.instance.trigger(CelebrationType.challengeClaim);
        HapticService.success();

        if (!mounted) return;
        setState(() {
          _isExporting = false;
          _exportCelebration = true;
          _showSuccessDialog = true;
        });
        unawaited(
          AccessibilityAnnouncer.announce(
            context,
            'Aura saved for Instagram!'.tr(),
          ),
        );

        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() {
              _exportCelebration = false;
            });
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = _auraProfiles[_selectedAuraType];
    final Color activeColor = profile['accent'] as Color;

    return AppSectionScaffold(
      variant: AppBackgroundVariant.social,
      hueShift: 0.75,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'Weekly Bio-Aura'.tr(),
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            ExcludeFocus(
              excluding: _showSuccessDialog,
              child: ExcludeSemantics(
                excluding: _showSuccessDialog,
                child: IgnorePointer(
                  ignoring: _showSuccessDialog,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header
                        Text(
                          'WEEKLY BIOMETRICAL AURA CREATOR (WRAPPED)'.tr(),
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Generate a visual summary of your weekly physiological identity. Your glowing plasma bio-aura is built to stand out on social feeds.'
                              .tr(),
                          style: const TextStyle(
                            color: _textMuted,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 1. Live 9:16 wrapped view
                        Center(
                          child: CyraCard(
                            radius: 28,
                            padding: const EdgeInsets.all(10),
                            glow: activeColor.withValues(alpha: 0.15),
                            child: Column(
                              children: [
                                // Phone Container 9:16
                                Container(
                                  width: 250,
                                  height: 444,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.white10,
                                      width: 2.0,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: activeColor.withValues(
                                          alpha: 0.15,
                                        ),
                                        blurRadius: 20,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: Stack(
                                      children: [
                                        // Pure cyber dark background
                                        Positioned.fill(
                                          child: Container(
                                            color: const Color(0xFF03050C),
                                          ),
                                        ),

                                        // Interactive CustomPainter drawing fluid plasma sphere
                                        Positioned.fill(
                                          child: FocusableActionDetector(
                                            onShowFocusHighlight: (focused) {
                                              if (_auraFocused != focused &&
                                                  mounted) {
                                                setState(
                                                  () => _auraFocused = focused,
                                                );
                                              }
                                            },
                                            shortcuts:
                                                const <
                                                  ShortcutActivator,
                                                  Intent
                                                >{
                                                  SingleActivator(
                                                    LogicalKeyboardKey.enter,
                                                  ): ActivateIntent(),
                                                  SingleActivator(
                                                    LogicalKeyboardKey.space,
                                                  ): ActivateIntent(),
                                                  SingleActivator(
                                                    LogicalKeyboardKey
                                                        .arrowLeft,
                                                  ): DirectionalFocusIntent(
                                                    TraversalDirection.left,
                                                  ),
                                                  SingleActivator(
                                                    LogicalKeyboardKey
                                                        .arrowRight,
                                                  ): DirectionalFocusIntent(
                                                    TraversalDirection.right,
                                                  ),
                                                },
                                            actions: <Type, Action<Intent>>{
                                              ActivateIntent:
                                                  CallbackAction<
                                                    ActivateIntent
                                                  >(
                                                    onInvoke: (_) {
                                                      HapticService.light();
                                                      _touchPositionNotifier
                                                          .value = const Offset(
                                                        125,
                                                        222,
                                                      );
                                                      Future.delayed(
                                                        const Duration(
                                                          milliseconds: 800,
                                                        ),
                                                        () {
                                                          if (mounted) {
                                                            _touchPositionNotifier
                                                                    .value =
                                                                null;
                                                          }
                                                        },
                                                      );
                                                      return null;
                                                    },
                                                  ),
                                              DirectionalFocusIntent:
                                                  CallbackAction<
                                                    DirectionalFocusIntent
                                                  >(
                                                    onInvoke: (intent) {
                                                      final delta =
                                                          intent.direction ==
                                                              TraversalDirection
                                                                  .right
                                                          ? 1
                                                          : -1;
                                                      HapticService.selection();
                                                      setState(() {
                                                        _selectedAuraType =
                                                            (_selectedAuraType +
                                                                delta +
                                                                _auraProfiles
                                                                    .length) %
                                                            _auraProfiles
                                                                .length;
                                                      });
                                                      return null;
                                                    },
                                                  ),
                                            },
                                            child: Semantics(
                                              button: true,
                                              label:
                                                  'Weekly aura preview, ${profile['title']}. Press Enter to pulse, Left or Right arrows to change aura.',
                                              child: DecoratedBox(
                                                position: DecorationPosition
                                                    .foreground,
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                  border: _auraFocused
                                                      ? Border.all(
                                                          color: const Color(
                                                            0xFF4DA3FF,
                                                          ),
                                                          width: 2.5,
                                                        )
                                                      : null,
                                                ),
                                                child: GestureDetector(
                                                  onPanUpdate: (details) {
                                                    _touchPositionNotifier
                                                            .value =
                                                        details.localPosition;
                                                  },
                                                  onPanEnd: (_) {
                                                    Future.delayed(
                                                      const Duration(
                                                        milliseconds: 800,
                                                      ),
                                                      () {
                                                        if (mounted) {
                                                          _touchPositionNotifier
                                                                  .value =
                                                              null;
                                                        }
                                                      },
                                                    );
                                                  },
                                                  onTapDown: (details) {
                                                    _touchPositionNotifier
                                                            .value =
                                                        details.localPosition;
                                                    Future.delayed(
                                                      const Duration(
                                                        milliseconds: 800,
                                                      ),
                                                      () {
                                                        if (mounted) {
                                                          _touchPositionNotifier
                                                                  .value =
                                                              null;
                                                        }
                                                      },
                                                    );
                                                  },
                                                  child: RepaintBoundary(
                                                    child: AnimatedBuilder(
                                                      animation:
                                                          _auraPaintAnimation,
                                                      builder: (context, child) {
                                                        return CustomPaint(
                                                          painter: _WeeklyAuraPainter(
                                                            rotationValue:
                                                                _rotationController
                                                                    .value,
                                                            pulseValue:
                                                                _pulseController
                                                                    .value,
                                                            auraType:
                                                                _selectedAuraType,
                                                            rotationSpeed:
                                                                _rotationSpeedNotifier
                                                                    .value,
                                                            auraOpacity:
                                                                _auraOpacityNotifier
                                                                    .value,
                                                            activeColor:
                                                                activeColor,
                                                            weeklyDistance: UnitPreferencesService
                                                                .instance
                                                                .formatDistance(
                                                                  profile['weeklyDistanceKm']
                                                                      as double,
                                                                  decimals: 1,
                                                                ),
                                                            hrvRecovery:
                                                                profile['hrvRecovery']
                                                                    as String,
                                                            cumulativeStrain:
                                                                profile['cumulativeStrain']
                                                                    as String,
                                                            clanPoints:
                                                                profile['clanPoints']
                                                                    as String,
                                                            touchPosition:
                                                                _touchPositionNotifier
                                                                    .value,
                                                            showReferralWatermark:
                                                                _showReferralWatermark,
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Export Progress overlay
                                        if (_isExporting)
                                          Positioned.fill(
                                            child: Container(
                                              color: Colors.black.withValues(
                                                alpha: 0.8,
                                              ),
                                              child: Center(
                                                child: ValueListenableBuilder<double>(
                                                  valueListenable:
                                                      _exportProgressNotifier,
                                                  builder: (context, progress, _) => Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      SizedBox(
                                                        width: 48,
                                                        height: 48,
                                                        child:
                                                            CircularProgressIndicator(
                                                              value: progress,
                                                              semanticsLabel:
                                                                  'Progress'
                                                                      .tr(),
                                                              color:
                                                                  activeColor,
                                                              strokeWidth: 4.0,
                                                            ),
                                                      ),
                                                      const SizedBox(
                                                        height: 16,
                                                      ),
                                                      Text(
                                                        'EXPORTING BIO-AURA: {percent}%'
                                                            .trWith({
                                                              'percent':
                                                                  (progress *
                                                                          100)
                                                                      .toStringAsFixed(
                                                                        0,
                                                                      ),
                                                            }),
                                                        style: TextStyle(
                                                          color: activeColor,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          letterSpacing: 1.0,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),

                                        // Export Celebration
                                        if (_exportCelebration)
                                          Positioned(
                                            top: 50,
                                            left: 20,
                                            right: 20,
                                            child: Semantics(
                                              liveRegion: true,
                                              container: true,
                                              child: CyraCard(
                                                radius: 12,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 8,
                                                      horizontal: 12,
                                                    ),
                                                child: Row(
                                                  children: [
                                                    const Icon(
                                                      Icons.verified_rounded,
                                                      color: Colors.green,
                                                      size: 18,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        'Aura saved for Instagram!'
                                                            .tr(),
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'PULSING PLASMA AURA (WRAPPED STYLE)'.tr(),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 2. Select Aura Type Buttons
                        CyraCard(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'WEEKLY PHYSIOLOGICAL IDENTITY:'.tr(),
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildAuraButton(
                                      0,
                                      'BEAST',
                                      _neonCyan,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: _buildAuraButton(
                                      1,
                                      'STORM',
                                      _neonPink,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: _buildAuraButton(
                                      2,
                                      'FLOW',
                                      _neonGold,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: _buildAuraButton(
                                      3,
                                      'SOVEREIGN',
                                      _neonPurple,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3. AI Czech Biofeedback comment card
                        CyraCard(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          glow: activeColor.withValues(alpha: 0.12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    color: activeColor,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'WEEKLY AURA SUMMARY'.tr(),
                                    style: TextStyle(
                                      color: activeColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                (profile['desc'] as String).tr(),
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 4. Customization Sliders (Speed, Opacity)
                        CyraCard(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ValueListenableBuilder<double>(
                                valueListenable: _rotationSpeedNotifier,
                                builder: (context, rotationSpeed, _) => Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'PLASMA PULSE SPEED'.tr(),
                                          style: const TextStyle(
                                            color: _textWhite,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          '${rotationSpeed.toStringAsFixed(1)}x',
                                          style: TextStyle(
                                            color: activeColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            fontFeatures: const [
                                              ui.FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    Semantics(
                                      label: 'Plasma pulse speed',
                                      child: AccessibleAdaptiveSlider(
                                        label: 'Plasma pulse speed',
                                        semanticFormatterCallback: (double v) =>
                                            v == v.roundToDouble()
                                            ? '${v.round()}'
                                            : v.toStringAsFixed(1),
                                        activeColor: activeColor,
                                        inactiveColor: Colors.white.withValues(
                                          alpha: 0.05,
                                        ),
                                        min: 0.5,
                                        max: 2.0,
                                        divisions: 3,
                                        value: rotationSpeed,
                                        onChanged: (val) {
                                          _rotationSpeedNotifier.value = val;
                                          _rotationController
                                              .duration = Duration(
                                            milliseconds: (5000 / val).toInt(),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(color: Colors.white10),
                              ValueListenableBuilder<double>(
                                valueListenable: _auraOpacityNotifier,
                                builder: (context, auraOpacity, _) => Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'AURA GLOW INTENSITY'.tr(),
                                          style: const TextStyle(
                                            color: _textWhite,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          '${(auraOpacity * 100).toStringAsFixed(0)} %',
                                          style: TextStyle(
                                            color: activeColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            fontFeatures: const [
                                              ui.FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    Semantics(
                                      label: 'Aura glow intensity',
                                      child: AccessibleAdaptiveSlider(
                                        label: 'Aura glow intensity',
                                        semanticFormatterCallback: (double v) =>
                                            v <= 1.0
                                            ? '${(v * 100).round()}%'
                                            : '${v.round()}%',
                                        activeColor: activeColor,
                                        inactiveColor: Colors.white.withValues(
                                          alpha: 0.05,
                                        ),
                                        min: 0.15,
                                        max: 0.40,
                                        divisions: 5,
                                        value: auraOpacity,
                                        onChanged: (val) {
                                          _auraOpacityNotifier.value = val;
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(color: Colors.white10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'VIRAL WATERMARK & REFERRAL QR'.tr(),
                                    style: const TextStyle(
                                      color: _textWhite,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Semantics(
                                    label: 'VIRAL WATERMARK & REFERRAL QR'.tr(),
                                    child: Switch.adaptive(
                                      value: _showReferralWatermark,
                                      activeThumbColor: activeColor,
                                      activeTrackColor: activeColor.withValues(
                                        alpha: 0.5,
                                      ),
                                      inactiveThumbColor: _textMuted,
                                      inactiveTrackColor: Colors.white
                                          .withValues(alpha: 0.05),
                                      onChanged: (val) {
                                        setState(() {
                                          _showReferralWatermark = val;
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // 5. Shared Promo Button
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: activeColor,
                            foregroundColor: const Color(0xFF04060A),
                            minimumSize: const Size.fromHeight(56),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            elevation: 10,
                            shadowColor: activeColor.withValues(alpha: 0.4),
                          ),
                          onPressed: _isExporting ? null : _triggerExport,
                          icon: const Icon(Icons.star_rounded, size: 20),
                          label: Text(
                            'SHARE BIO-AURA TO INSTAGRAM STORIES'.tr(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 36),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Spectacular Glassmorphic Cyber-Neon Reward Success Modal Dialog
            if (_showSuccessDialog)
              Positioned.fill(
                child: BlockSemantics(
                  blocking: true,
                  child: FocusScope(
                    autofocus: true,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.85),
                      child: Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 24),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF070A13,
                            ).withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: activeColor.withValues(alpha: 0.4),
                              width: 2.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: activeColor.withValues(alpha: 0.25),
                                blurRadius: 30,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Neon Glowing Star/XP badge
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: activeColor.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: activeColor,
                                    width: 2.0,
                                  ),
                                ),
                                child: Icon(
                                  Icons.auto_awesome_rounded,
                                  color: activeColor,
                                  size: 36,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                'BIO-AURA EXPORTED TO MATRIX!'.tr(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Thanks for sharing on social feeds. Your cells received an energy boost!'
                                    .tr(),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 11,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 20),
                              // Rewards items
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.03),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.05),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.bolt_rounded,
                                          color: Color(0xFFFFD700),
                                          size: 20,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '+50 XP',
                                          style: TextStyle(
                                            color: activeColor,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Container(
                                      width: 1,
                                      height: 24,
                                      color: Colors.white10,
                                    ),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.military_tech_rounded,
                                          color: Color(0xFF5AC8FA),
                                          size: 20,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          '+100 GET'.tr(),
                                          style: TextStyle(
                                            color: Color(0xFF5AC8FA),
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              // Close button
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: activeColor,
                                  foregroundColor: const Color(0xFF04060A),
                                  minimumSize: const Size.fromHeight(50),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                onPressed: () {
                                  HapticService.selection();
                                  setState(() {
                                    _showSuccessDialog = false;
                                  });
                                },
                                child: Text(
                                  'CLOSE MATRIX'.tr(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuraButton(int index, String label, Color color) {
    final isSelected = _selectedAuraType == index;
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() {
          _selectedAuraType = index;
        });
      },
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? color.withValues(alpha: 0.4) : Colors.white10,
          ),
        ),
        child: Text(
          label.tr(),
          style: TextStyle(
            color: isSelected ? color : _textMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

// ── FLUID PLASMA BIO-AURA 9:16 PAINTER ──

class _WeeklyAuraPainter extends CustomPainter {
  final double rotationValue;
  final double pulseValue;
  final int auraType;
  final double rotationSpeed;
  final double auraOpacity;
  final Color activeColor;

  // Weekly Stats HUD
  final String weeklyDistance;
  final String hrvRecovery;
  final String cumulativeStrain;
  final String clanPoints;

  // Interactive additions
  final Offset? touchPosition;
  final bool showReferralWatermark;

  _WeeklyAuraPainter({
    required this.rotationValue,
    required this.pulseValue,
    required this.auraType,
    required this.rotationSpeed,
    required this.auraOpacity,
    required this.activeColor,
    required this.weeklyDistance,
    required this.hrvRecovery,
    required this.cumulativeStrain,
    required this.clanPoints,
    this.touchPosition,
    required this.showReferralWatermark,
  });

  static final Map<String, TextPainter> _textCache = <String, TextPainter>{};

  static TextPainter _cachedTextPainter({
    required String text,
    required TextStyle style,
    String keyExtra = '',
  }) {
    final key =
        '$text|${style.fontSize}|${style.color?.toARGB32()}|${style.letterSpacing}|${style.fontWeight?.value}|$keyExtra';
    final cached = _textCache[key];
    if (cached != null) return cached;
    if (_textCache.length >= 64) {
      _textCache.remove(_textCache.keys.first);
    }
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    _textCache[key] = tp;
    return tp;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width * 0.5, height * 0.44);

    // 0. Draw interactive touch ripples
    final touch = touchPosition;
    if (touch != null) {
      final Paint ripplePaint = Paint()
        ..color = activeColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(touch, 15.0 + pulseValue * 10.0, ripplePaint);

      ripplePaint.strokeWidth = 1.0;
      ripplePaint.color = Colors.white.withValues(alpha: 0.2);
      canvas.drawCircle(touch, 8.0 + pulseValue * 5.0, ripplePaint);

      // Paint glowing bio-dot at touch
      canvas.drawCircle(
        touch,
        3.0,
        Paint()
          ..color = activeColor
          ..style = PaintingStyle.fill,
      );
    }

    // 0.1 Draw elegant referral watermark at the top right if enabled
    if (showReferralWatermark) {
      final watermarkText = _cachedTextPainter(
        text: 'RUNCYRA CELLULAR OS v2.0',
        style: TextStyle(
          color: activeColor.withValues(alpha: 0.65),
          fontSize: 5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      );
      watermarkText.paint(canvas, Offset(width - watermarkText.width - 16, 24));

      // Small futuristic HUD indicator icons (tiny battery/signal bars)
      final paintIcon = Paint()
        ..color = activeColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.fill;
      canvas.drawRect(Rect.fromLTWH(width - 32, 33, 4, 2.5), paintIcon);
      canvas.drawRect(Rect.fromLTWH(width - 26, 33, 4, 2.5), paintIcon);
      canvas.drawRect(
        Rect.fromLTWH(width - 20, 31, 4, 4.5),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.6)
          ..style = PaintingStyle.fill,
      );
    }

    // 1. Draw Spotify-Wrapped HUD logo top
    final logoText = _cachedTextPainter(
      text: 'RUNCYRA WRAPPED',
      style: TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w900,
        letterSpacing: 2.0,
        shadows: [
          Shadow(color: activeColor.withValues(alpha: 0.5), blurRadius: 4.0),
        ],
      ),
      keyExtra: 'shadow_${activeColor.toARGB32()}_4',
    );
    logoText.paint(canvas, Offset((width - logoText.width) * 0.5, 24));

    final weekText = _cachedTextPainter(
      text: 'WEEKLY BIOMETRICAL PROFILE',
      style: const TextStyle(
        color: Colors.white54,
        fontSize: 5,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.5,
      ),
    );
    weekText.paint(canvas, Offset((width - weekText.width) * 0.5, 36));

    // 2. Vykreslení pulzující tekuté Bio-Aury (Fluid Plasma Sphere)
    final double baseRadius = 55.0 + pulseValue * 6.0;

    // Draw plasma noise waves using a multipoint trigonometric polygon
    final Path plasmaPath = Path();
    final int pointsCount = 60;
    final double angleStep = (math.pi * 2) / pointsCount;

    final double phaseRotation = rotationValue * math.pi * 2;

    for (int i = 0; i <= pointsCount; i++) {
      final double angle = i * angleStep;

      // Multi-frequency trigonometric noise for fluid waves
      final double wave1 = math.sin(angle * 3.0 + phaseRotation) * 6.0;
      final double wave2 = math.cos(angle * 5.0 - phaseRotation * 1.5) * 3.5;
      final double wave3 = math.sin(angle * 8.0 + phaseRotation * 2.0) * 1.5;

      final double radius = baseRadius + wave1 + wave2 + wave3;
      final double x = center.dx + math.cos(angle) * radius;
      final double y = center.dy + math.sin(angle) * radius;

      if (i == 0) {
        plasmaPath.moveTo(x, y);
      } else {
        plasmaPath.lineTo(x, y);
      }
    }
    plasmaPath.close();

    // Glow effects (soft layered fills, GPU-friendly)
    final Paint glowPaint = Paint()
      ..color = activeColor.withValues(alpha: auraOpacity * 0.55)
      ..style = PaintingStyle.fill;
    canvas.drawPath(plasmaPath, glowPaint);

    glowPaint.color = activeColor.withValues(alpha: auraOpacity * 0.85);
    canvas.drawPath(plasmaPath, glowPaint);

    // Sharp glowing foreground border
    final Paint borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(plasmaPath, borderPaint);

    // Rotating DNA strand inside plasma center
    final Paint dnaPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final Paint dotActivePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;
    final Paint dotWhitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final double dnaWidth = baseRadius * 0.7;
    for (double dx = -dnaWidth; dx <= dnaWidth; dx += 8.0) {
      final double phase = (dx / dnaWidth) * math.pi * 1.5 + phaseRotation;
      final double dy1 = centerYOffset(center.dy, phase, 12.0);
      final double dy2 = centerYOffset(center.dy, -phase, 12.0);

      canvas.drawLine(
        Offset(center.dx + dx, dy1),
        Offset(center.dx + dx, dy2),
        dnaPaint,
      );
      canvas.drawCircle(Offset(center.dx + dx, dy1), 2.0, dotActivePaint);
      canvas.drawCircle(Offset(center.dx + dx, dy2), 2.0, dotWhitePaint);
    }

    // 3. Spotify-Wrapped diagnostic cards underneath
    final cardRect = Rect.fromLTRB(
      width * 0.08,
      height * 0.64,
      width * 0.92,
      height * 0.88,
    );
    final cardRRect = RRect.fromRectAndRadius(
      cardRect,
      const Radius.circular(16),
    );

    final cardBg = Paint()
      ..color = Colors.black.withValues(alpha: 0.5)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(cardRRect, cardBg);

    final cardBorder = Paint()
      ..color = activeColor.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(cardRRect, cardBorder);

    // Overlay weekly metrics text
    _drawStatRow(
      canvas,
      'WEEKLY VOLUME',
      weeklyDistance,
      cardRect.top + 16,
      cardRect.left + 16,
      activeColor,
    );
    _drawStatRow(
      canvas,
      'CUMULATIVE STRAIN',
      cumulativeStrain,
      cardRect.top + 34,
      cardRect.left + 16,
      Colors.white,
    );
    _drawStatRow(
      canvas,
      'HRV BASELINE',
      hrvRecovery,
      cardRect.top + 52,
      cardRect.left + 16,
      Colors.white,
    );
    _drawStatRow(
      canvas,
      'GUILD CONTRIBUTION',
      clanPoints,
      cardRect.top + 70,
      cardRect.left + 16,
      activeColor,
    );

    // 3.1 Draw geolocational invite QR Stamp inside card if enabled
    if (showReferralWatermark) {
      final qrRect = Rect.fromLTWH(
        cardRect.right - 44,
        cardRect.bottom - 44,
        28,
        28,
      );
      final qrPaint = Paint()
        ..color = activeColor.withValues(alpha: 0.15)
        ..style = PaintingStyle.fill;
      canvas.drawRect(qrRect, qrPaint);

      final qrBorder = Paint()
        ..color = activeColor.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawRect(qrRect, qrBorder);

      // Draw standard cyber-neon QR anchor blocks in three corners
      final anchorPaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.fill;
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 2, qrRect.top + 2, 6, 6),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.right - 8, qrRect.top + 2, 6, 6),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 2, qrRect.bottom - 8, 6, 6),
        anchorPaint,
      );

      // Tiny cyber data dots representing referral link bytes
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 11, qrRect.top + 5, 2, 2),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 5, qrRect.top + 11, 2, 2),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 14, qrRect.top + 14, 4, 2),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 11, qrRect.top + 18, 2, 4),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 18, qrRect.top + 18, 4, 4),
        anchorPaint,
      );

      // Label under QR
      final qrLabel = _cachedTextPainter(
        text: 'SCAN TO JOIN',
        style: TextStyle(
          color: activeColor.withValues(alpha: 0.6),
          fontSize: 3.5,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.2,
        ),
      );
      qrLabel.paint(
        canvas,
        Offset(cardRect.right - qrLabel.width - 6, cardRect.bottom - 13),
      );
    }

    // 4. Personalized Title Overlay
    final profileName = _auraTitleText(auraType);
    final profilePainter = _cachedTextPainter(
      text: profileName,
      style: TextStyle(
        color: Colors.white,
        fontSize: 13,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
        shadows: [
          Shadow(color: activeColor.withValues(alpha: 0.6), blurRadius: 6.0),
        ],
      ),
      keyExtra: 'shadow_${activeColor.toARGB32()}_6',
    );
    profilePainter.paint(
      canvas,
      Offset((width - profilePainter.width) * 0.5, height * 0.16),
    );

    final bioText = _cachedTextPainter(
      text: _auraSubTitleText(auraType),
      style: const TextStyle(
        color: Colors.white70,
        fontSize: 6,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.8,
      ),
    );
    bioText.paint(canvas, Offset((width - bioText.width) * 0.5, height * 0.20));

    // 5. Swipe up instructions
    final swipeText = _cachedTextPainter(
      text: 'SWIPE UP TO DECODE CELLULAR ENERGY',
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.4),
        fontSize: 5,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.5,
      ),
    );
    swipeText.paint(
      canvas,
      Offset((width - swipeText.width) * 0.5, height - 24),
    );
  }

  double centerYOffset(double base, double phase, double amplitude) {
    return base + math.sin(phase) * amplitude;
  }

  void _drawStatRow(
    Canvas canvas,
    String label,
    String value,
    double y,
    double x,
    Color valColor,
  ) {
    final labelTp = _cachedTextPainter(
      text: label,
      style: const TextStyle(
        color: Color(0xFF94A3B8),
        fontSize: 6,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.5,
      ),
    );
    labelTp.paint(canvas, Offset(x, y));

    final valTp = _cachedTextPainter(
      text: value,
      style: TextStyle(
        color: valColor,
        fontSize: 7,
        fontWeight: FontWeight.w900,
      ),
    );
    valTp.paint(canvas, Offset(x + 120, y));
  }

  String _auraTitleText(int type) {
    switch (type) {
      case 0:
        return 'AEROBIC BEAST';
      case 1:
        return 'ANAEROBIC STORM';
      case 2:
        return 'MINDFUL FLOW';
      default:
        return 'TERRITORY SOVEREIGN';
    }
  }

  String _auraSubTitleText(int type) {
    switch (type) {
      case 0:
        return 'ZONE 2 MITOCHONDRIAL EFFICIENCY';
      case 1:
        return 'PEAK MUSCULAR LACTATE FIRE';
      case 2:
        return 'BALANCED SYMPATHETIC STRESS AXIS';
      default:
        return 'GUILD DOMINATION & CAPTURED DISTRICTS';
    }
  }

  @override
  bool shouldRepaint(covariant _WeeklyAuraPainter oldDelegate) =>
      oldDelegate.rotationValue != rotationValue ||
      oldDelegate.pulseValue != pulseValue ||
      oldDelegate.auraType != auraType ||
      oldDelegate.rotationSpeed != rotationSpeed ||
      oldDelegate.auraOpacity != auraOpacity ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.weeklyDistance != weeklyDistance ||
      oldDelegate.hrvRecovery != hrvRecovery ||
      oldDelegate.cumulativeStrain != cumulativeStrain ||
      oldDelegate.clanPoints != clanPoints ||
      oldDelegate.touchPosition != touchPosition ||
      oldDelegate.showReferralWatermark != showReferralWatermark;
}
