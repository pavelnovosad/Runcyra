import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class AiAutopilotScreen extends StatefulWidget {
  const AiAutopilotScreen({super.key});

  @override
  State<AiAutopilotScreen> createState() => _AiAutopilotScreenState();
}

class _AiAutopilotScreenState extends State<AiAutopilotScreen>
    with TickerProviderStateMixin {
  // Autopilot variables
  bool _isAutopilotEnabled = true;
  double _strainBudget = 12.8; // Max 21.0

  // Inputs
  double _physicalStrain = 6.8; // 0.0 - 10.0
  double _mentalStrain = 4.2; // 0.0 - 10.0
  double _cnsFatigue = 3.5; // 0.0 - 10.0
  final ValueNotifier<int> _budgetTick = ValueNotifier<int>(0);

  late AnimationController _pulseController;

  // Aesthetics
  static const Color _darkBg = Color(0xFF05070B);
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonPurple = Color(0xFFBD00FF);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    _recalculateStrainBudget();
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _pulseController.stop(canceled: false);
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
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
    _pulseController.dispose();
    _budgetTick.dispose();
    super.dispose();
  }

  void _computeStrainBudget() {
    if (!_isAutopilotEnabled) return;
    // Sophisticated formula mapping physical, mental and CNS fatigue to 21-point Borg-like Strain scale
    final double rawBudget =
        19.5 -
        (0.8 * _physicalStrain) -
        (0.4 * _mentalStrain) -
        (1.1 * _cnsFatigue);
    _strainBudget = rawBudget.clamp(4.0, 21.0);
  }

  void _recalculateStrainBudget() {
    if (!_isAutopilotEnabled) return;
    setState(_computeStrainBudget);
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.training,
      hueShift: 0.12,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'AI Autopilot Plan'.tr(),
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      extendBodyBehindAppBar: false,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: ValueListenableBuilder<int>(
            valueListenable: _budgetTick,
            builder: (context, _, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header description
                Text(
                  'AUTONOMOUS AI TRAINING ASSISTANT'.tr(),
                  style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'AI Autopilot každé ráno vyhodnocuje biometrickou, kognitivní (CNS) a svalovou únavu a adaptivně přepočítává tvůj Strain Budget (rozpočet zátěže) k zabránění přetrénování.',
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),

                // 1. Interactive Autopilot Toggle Dial card
                CyraCard(
                  elevation: CyraElevation.e2,
                  glow: _isAutopilotEnabled
                      ? _neonCyan.withValues(alpha: 0.15)
                      : null,
                  radius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'STATUS AI AUTOPILOTA'.tr(),
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Semantics(
                            label: 'STATUS AI AUTOPILOTA'.tr(),
                            child: Switch.adaptive(
                              activeThumbColor: _neonCyan,
                              value: _isAutopilotEnabled,
                              onChanged: (val) {
                                HapticService.light();
                                setState(() {
                                  _isAutopilotEnabled = val;
                                  if (!_isAutopilotEnabled) {
                                    _strainBudget = 16.0; // Manual baseline
                                  } else {
                                    _recalculateStrainBudget();
                                  }
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Circular Strain budget dial representation
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          // Pulsing outer shadow representation
                          AnimatedBuilder(
                            animation: _pulseController,
                            builder: (context, child) {
                              final double scale =
                                  1.0 + (_pulseController.value * 0.04);
                              return Transform.scale(
                                scale: scale,
                                child: Container(
                                  width: 150,
                                  height: 150,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: _neonCyan.withValues(
                                          alpha: _isAutopilotEnabled
                                              ? 0.06
                                              : 0.0,
                                        ),
                                        blurRadius: 20,
                                        spreadRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          SizedBox(
                            width: 140,
                            height: 140,
                            child: CircularProgressIndicator(
                              value: _strainBudget / 21.0,
                              semanticsLabel: 'Progress'.tr(),
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.04,
                              ),
                              color: _isAutopilotEnabled
                                  ? _neonCyan
                                  : _textMuted,
                              strokeWidth: 12,
                            ),
                          ),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _strainBudget.toStringAsFixed(1),
                                style: AppType.metricLarge(color: Colors.white)
                                    .copyWith(
                                      fontFeatures: const [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                      shadows: [
                                        Shadow(
                                          color: _isAutopilotEnabled
                                              ? _neonCyan
                                              : Colors.transparent,
                                          blurRadius: 10,
                                        ),
                                      ],
                                    ),
                              ),
                              Text(
                                'STRAIN BUDGET'.tr(),
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 4),
                              CyraBadge(
                                label: _strainBudget > 14.0
                                    ? 'OPTIMAL STRAIN'.tr()
                                    : (_strainBudget > 9.0
                                          ? 'ACTIVE RECOVERY'.tr()
                                          : 'REDUCED STRAIN'.tr()),
                                variant: CyraBadgeVariant.subtle,
                                compact: true,
                                accent: _strainBudget > 14.0
                                    ? _neonCyan
                                    : (_strainBudget > 9.0
                                          ? _neonGold
                                          : _neonPink),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Glowing sliders for physical, mental and CNS fatigue inputs
                CyraCard(
                  elevation: CyraElevation.e2,
                  radius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'INPUT METABOLIC SIGNALS'.tr(),
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Sledujte nebo simulujte vliv různých druhů únavy na váš celkový denní rozpočet zátěže (Strain Budget).',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Physical strain slider
                      _buildSliderItem(
                        title: 'Muscle / Physical Strain (Garmin HRV)'.tr(),
                        value: _physicalStrain,
                        color: _neonCyan,
                        onChanged: (val) {
                          _physicalStrain = val;
                          _computeStrainBudget();
                          _budgetTick.value++;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Mental strain slider
                      _buildSliderItem(
                        title: 'Subjective Mental Strain (Stress)'.tr(),
                        value: _mentalStrain,
                        color: _neonGold,
                        onChanged: (val) {
                          _mentalStrain = val;
                          _computeStrainBudget();
                          _budgetTick.value++;
                        },
                      ),
                      const SizedBox(height: 14),

                      // CNS fatigue slider
                      _buildSliderItem(
                        title: 'CNS Cognitive Fatigue (Stroop Test)'.tr(),
                        value: _cnsFatigue,
                        color: _neonPurple,
                        onChanged: (val) {
                          _cnsFatigue = val;
                          _computeStrainBudget();
                          _budgetTick.value++;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 3. Czech Localized AI Strategy Coach Advice Card
                CyraCard(
                  elevation: CyraElevation.e2,
                  glow: _neonCyan.withValues(alpha: 0.12),
                  radius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.psychology_rounded,
                            color: _neonCyan,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'GEMINI COACH DIAGNOSTIKA (CZ)'.tr(),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Doporučení pro dnešní den:',
                        style: TextStyle(
                          color: _textWhite,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _strainBudget < 10.0
                            ? 'Pozor! Detekovali jsme kritické CNS přetížení a akumulaci svalového napětí. AI Autopilot dnes přenastavil plán: Vynechej plánovaný tempový trénink a zařaď 40 minut lehkého regeneračního klusu výhradně v zóně 1-2 k urychlení homeostázy a snížení zánětlivosti.'
                            : (_strainBudget < 15.0
                                  ? 'Tělo vykazuje známky mírného kognitivního vypětí. Doporučujeme trénink střední intenzity (zóna 3) se zkrácením plánovaných intervalových úseků o 10 %. Dopřejte si dostatek spánku a doplňte aminokyseliny BCAA před zátěží.'
                                  : 'Vynikající biometrická připravenost! CNS reaktivita a svalové HRV jsou na absolutním maximu. Dnes je ideální den pro vysoce intenzivní intervalový trénink (HIIT) nebo otestování osobního rekordu na 5 km.'),
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Action button
                CyraButton(
                  label: 'APPROVE & ADAPT PLAN'.tr(),
                  accent: _neonCyan,
                  variant: CyraButtonVariant.primary,
                  expand: true,
                  onPressed: () {
                    HapticService.success();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: _neonCyan,
                        content: Text(
                          'AI Autopilot successfully adapted the weekly plan. Strain Budget set to {budget}.'
                              .trWith({
                                'budget': _strainBudget.toStringAsFixed(1),
                              }),
                          style: const TextStyle(
                            color: _darkBg,
                            fontWeight: FontWeight.bold,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    );
                    Navigator.of(context).pop();
                  },
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSliderItem({
    required String title,
    required double value,
    required Color color,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: _textWhite,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              value.toStringAsFixed(1),
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Semantics(
          label: 'Autopilot parameter',
          child: AccessibleAdaptiveSlider(
            label: 'Autopilot parameter',
            semanticFormatterCallback: (double v) =>
                v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1),
            activeColor: color,
            inactiveColor: Colors.white.withValues(alpha: 0.08),
            min: 0.0,
            max: 10.0,
            divisions: 100,
            value: value,
            onChanged: _isAutopilotEnabled ? onChanged : null,
          ),
        ),
      ],
    );
  }
}
