import 'dart:async';
import '../../localization/app_strings.dart';
import '../../services/crash_reporting_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/quick_plan_generator_service.dart';
import '../../services/training/training_plan_service.dart';
import '../../services/training/volume_goal_service.dart';
import '../../services/wellness/wellness_service.dart';
import '../../services/monetization/monetization_service.dart';
import '../../widgets/cyra/cyra.dart';

/// Flagship Apple HIG / Figma UI3 First-Launch Onboarding Experience.
/// Guides new athletes through feature discovery, privacy promise,
/// Apple Health permission pairing, and initial aerobic calibration.
class AppleRunnerOnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;

  const AppleRunnerOnboardingScreen({super.key, required this.onFinish});

  static const String prefKey = 'has_completed_apple_onboarding';

  static Future<bool> shouldShow() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(prefKey) ?? false);
  }

  @override
  State<AppleRunnerOnboardingScreen> createState() =>
      _AppleRunnerOnboardingScreenState();
}

class _AppleRunnerOnboardingScreenState
    extends State<AppleRunnerOnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Calibration state
  int _runnerLevelIndex = 1; // 0 = Beginner, 1 = Regular, 2 = Competitive
  QuickPlanGoal _selectedGoal = QuickPlanGoal.tenK;
  final ValueNotifier<double> _weeklyKmTargetNotifier = ValueNotifier<double>(
    35.0,
  );
  double get _weeklyKmTarget => _weeklyKmTargetNotifier.value;
  final int _restingHeartRate = 54;
  bool _healthPaired = false;
  bool _isPairingHealth = false;
  bool _isFinishing = false;

  static const List<String> _runnerLevels = <String>[
    'Beginner (0–15 km/week)',
    'Regular runner (15–45 km/week)',
    'Competitive racer (45+ km/week)',
  ];

  static const List<String> _runnerLevelsImperial = <String>[
    'Beginner (0–9 mi/week)',
    'Regular runner (9–28 mi/week)',
    'Competitive racer (28+ mi/week)',
  ];

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
  }

  Future<void> _pairAppleHealth() async {
    setState(() => _isPairingHealth = true);
    HapticService.selection();

    try {
      final res = await WellnessService.instance.authorizePlatformSource();
      var gpsGranted = false;
      try {
        final perm = await Geolocator.requestPermission();
        gpsGranted =
            perm == LocationPermission.always ||
            perm == LocationPermission.whileInUse;
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'apple_runner_onboarding_screen_error',
          ),
        );
      }

      final paired = res.success || gpsGranted;
      if (mounted) {
        setState(() {
          _healthPaired = paired;
          _isPairingHealth = false;
        });
      }
      if (paired) {
        HapticService.success();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not connect to Apple Health or GPS. You can enable it anytime in Settings.'
                  .tr(context),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _healthPaired = false;
          _isPairingHealth = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not connect to Apple Health or GPS. You can enable it anytime in Settings.'
                  .tr(context),
            ),
          ),
        );
      }
    }
  }

  Future<void> _completeOnboarding({bool generateStarterPlan = true}) async {
    if (_isFinishing) return;
    setState(() => _isFinishing = true);
    HapticService.medium();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppleRunnerOnboardingScreen.prefKey, true);
      await prefs.setDouble('runner_weekly_target_km', _weeklyKmTarget);
      await prefs.setInt('runner_resting_hr', _restingHeartRate);
      await prefs.setString('runner_onboarding_goal', _selectedGoal.name);

      await const VolumeGoalService().saveWeeklyGoal(_weeklyKmTarget);

      if (generateStarterPlan) {
        try {
          final existingPlans = await TrainingPlanService().getAllWeeklyPlans();
          if (existingPlans.isEmpty) {
            final daysPerWeek = _runnerLevelIndex == 0
                ? 3
                : (_runnerLevelIndex == 1 ? 4 : 5);
            final estimated5kSeconds = _runnerLevelIndex == 0
                ? 1800.0
                : (_runnerLevelIndex == 1 ? 1500.0 : 1200.0);
            await QuickPlanGeneratorService.instance.generateAndSavePlan(
              goal: _selectedGoal,
              totalWeeks: 8,
              daysPerWeek: daysPerWeek,
              current5kTimeSeconds: estimated5kSeconds,
              startingWeeklyKm: _weeklyKmTarget,
              restingHr: _restingHeartRate.toDouble(),
            );
          }
        } catch (e) {
          debugPrint(
            '[AppleRunnerOnboarding] Starter plan generation skipped: $e',
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isFinishing = false);
      }
    }

    if (mounted) {
      widget.onFinish();
    }
  }

  void _openProTrialSheet() {
    HapticService.selection();
    unawaited(
      MonetizationService.instance.showPaywall(
        context,
        sourceFeature: 'onboarding_pro_trial',
        onPurchased: _completeOnboarding,
      ),
    );
  }

  void _nextPage() {
    HapticService.selection();
    if (_currentPage < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  static const Color _appleBlue = Color(0xFF007AFF);
  static const Color _trackOrange = Color(0xFFFF5E3A);
  static const Color _hairline = Color(0x1F3C3C43);

  void _prevPage() {
    if (_currentPage <= 0) return;
    HapticService.selection();
    _pageController.previousPage(
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _weeklyKmTargetNotifier.dispose();
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: SafeArea(
        child: Column(
          children: [
            // Top Navigation & Progress Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_currentPage > 0)
                            IconButton(
                              onPressed: _prevPage,
                              tooltip: 'Back'.tr(context),
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: AppTheme.shellText,
                                size: 16,
                              ),
                            ),
                          // Page Indicators
                          Row(
                            children: List.generate(4, (index) {
                              final isActive = index == _currentPage;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 240),
                                margin: const EdgeInsets.only(right: 6),
                                width: isActive ? 22 : 6,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? _appleBlue
                                      : Colors.black.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '0${_currentPage + 1} / 04',
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_currentPage < 3)
                    TextButton(
                      onPressed: _isFinishing
                          ? null
                          : () =>
                                _completeOnboarding(generateStarterPlan: false),
                      child: Text(
                        'Skip'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.accessibleBlue,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Main Pages
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const BouncingScrollPhysics(),
                onPageChanged: (idx) => setState(() => _currentPage = idx),
                children: [
                  _buildWelcomePage(),
                  _buildPrivacyPage(),
                  _buildCalibrationPage(),
                  _buildReadyPage(),
                ],
              ),
            ),

            // Bottom Sticky CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _appleBlue,
                    foregroundColor: AppTheme.onSurfaceForBackground(
                      _appleBlue,
                    ),
                    iconColor: AppTheme.onSurfaceForBackground(_appleBlue),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ).withDualContrastFocus(),
                  onPressed: _isFinishing ? null : _nextPage,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Row(
                      key: ValueKey<String>(
                        '${_currentPage == 3}_$_isFinishing',
                      ),
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _isFinishing
                              ? 'Preparing plan...'.tr(context)
                              : (_currentPage == 3
                                    ? 'Enter app'.tr(context)
                                    : 'Continue'.tr(context)),
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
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

  // Page 1: Welcome (Apple iOS Light)
  Widget _buildWelcomePage() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text(
            'RUNCYRA ATHLETICS',
            style: TextStyle(
              color: AppTheme.resolveLightStatusTone(
                _trackOrange,
                surface: AppTheme.shellBackground,
              ),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            headingLevel: 1,
            excludeSemantics: true,
            label:
                '${'Running telemetry'.tr(context)} ${'of the next generation'.tr(context)}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'Running telemetry'.tr(context),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.1,
                      height: 1.08,
                    ),
                  ),
                ),
                Text(
                  'of the next generation'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 32,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.9,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Combining Garmin predictions, Whoop biometrics, and calm precision on every kilometer.'
                .tr(context),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 14.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 28),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                _buildAppleFeatureRow(
                  icon: Icons.route_rounded,
                  iconBg: _appleBlue,
                  title: 'Grade Adjusted Pace (GAP)',
                  desc:
                      'Real-time physiologically adjusted pace based on the Minetti gradient model.'
                          .tr(context),
                ),
                const Divider(color: _hairline, height: 1, indent: 60),
                _buildAppleFeatureRow(
                  icon: Icons.bolt_rounded,
                  iconBg: const Color(0xFF34C759),
                  title: 'Whoop Day Strain & Recovery'.tr(context),
                  desc:
                      'Autonomous strain target (0–21) computed from heart rate variability (HRV).'
                          .tr(context),
                ),
                const Divider(color: _hairline, height: 1, indent: 60),
                _buildAppleFeatureRow(
                  icon: Icons.timer_rounded,
                  iconBg: _trackOrange,
                  title: 'Garmin Race Time Predictor',
                  desc:
                      '5K, 10K, half marathon, and marathon race time predictions calibrated to your training.'
                          .tr(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Page 2: Privacy & Apple Health
  Widget _buildPrivacyPage() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text(
            'PRIVACY & DATA'.tr(context),
            style: const TextStyle(
              color: AppTheme.accessibleBlue,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Your data belongs only to you'.tr(context),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.9,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'All routes, heart rate, and sleep telemetry stay exclusively in encrypted storage on your device.'
                .tr(context),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 14.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                _buildPrivacyCheckItem(
                  'Encrypted local AES-256 storage'.tr(context),
                  'Routes and data are never sent to ad brokers.'.tr(context),
                ),
                const Divider(color: _hairline, height: 24),
                _buildPrivacyCheckItem(
                  'Automatic Apple Health import'.tr(context),
                  'Resting heart rate, sleep debt, and morning HRV for recovery calculations.'
                      .tr(context),
                ),
                const Divider(color: _hairline, height: 24),
                _buildPrivacyCheckItem(
                  'Background GPS recording'.tr(context),
                  'Accurate pace and kilometer split tracking even while the screen is locked.'
                      .tr(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: AppTheme.shellSurface,
                foregroundColor: _healthPaired
                    ? AppTheme.accessibleGreen
                    : AppTheme.accessibleBlue,
                side: BorderSide(
                  color: _healthPaired
                      ? AppTheme.accentBorderColor(
                          const Color(0xFF34C759),
                          surface: AppTheme.shellSurface,
                        )
                      : AppTheme.accentBorderColor(
                          _appleBlue,
                          surface: AppTheme.shellSurface,
                        ),
                ),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ).withFocusRingSide(),
              onPressed: _isPairingHealth ? null : _pairAppleHealth,
              icon: Icon(
                _healthPaired
                    ? Icons.check_circle_rounded
                    : Icons.favorite_rounded,
                size: 18,
              ),
              label: Text(
                _healthPaired
                    ? 'Apple Health connected'.tr(context)
                    : (_isPairingHealth
                          ? 'Connecting...'.tr(context)
                          : 'Enable Apple Health & GPS'.tr(context)),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Page 3: Calibration
  Widget _buildCalibrationPage() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text(
            'PHYSIOLOGICAL CALIBRATION'.tr(context),
            style: const TextStyle(
              color: AppTheme.accessibleBlue,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Profile calibration'.tr(context),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.9,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Algorithms tailor race time estimates and strain zones to your current fitness.'
                .tr(context),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Units'.tr(context).toUpperCase(),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: [
                Expanded(
                  child: CyraFocusableTap(
                    selected: !UnitPreferencesService.instance.isImperial,
                    inMutuallyExclusiveGroup: true,
                    onTap: () {
                      HapticService.selection();
                      unawaited(
                        UnitPreferencesService.instance.setImperial(false),
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: !UnitPreferencesService.instance.isImperial
                            ? _appleBlue.withValues(alpha: 0.12)
                            : AppTheme.shellSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: !UnitPreferencesService.instance.isImperial
                              ? _appleBlue
                              : _hairline,
                          width: !UnitPreferencesService.instance.isImperial
                              ? 1.5
                              : 1.0,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'Metric (km)'.tr(context),
                          style: TextStyle(
                            color: !UnitPreferencesService.instance.isImperial
                                ? _appleBlue
                                : AppTheme.shellText,
                            fontSize: 13,
                            fontWeight:
                                !UnitPreferencesService.instance.isImperial
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CyraFocusableTap(
                    selected: UnitPreferencesService.instance.isImperial,
                    inMutuallyExclusiveGroup: true,
                    onTap: () {
                      HapticService.selection();
                      unawaited(
                        UnitPreferencesService.instance.setImperial(true),
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: UnitPreferencesService.instance.isImperial
                            ? _appleBlue.withValues(alpha: 0.12)
                            : AppTheme.shellSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: UnitPreferencesService.instance.isImperial
                              ? _appleBlue
                              : _hairline,
                          width: UnitPreferencesService.instance.isImperial
                              ? 1.5
                              : 1.0,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'Imperial (mi)'.tr(context),
                          style: TextStyle(
                            color: UnitPreferencesService.instance.isImperial
                                ? _appleBlue
                                : AppTheme.shellText,
                            fontSize: 13,
                            fontWeight:
                                UnitPreferencesService.instance.isImperial
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'RUNNING EXPERIENCE'.tr(context),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(_runnerLevels.length, (idx) {
                final isSelected = idx == _runnerLevelIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CyraFocusableTap(
                    selected: isSelected,
                    inMutuallyExclusiveGroup: true,
                    onTap: () {
                      HapticService.selection();
                      setState(() => _runnerLevelIndex = idx);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.shellSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? _appleBlue : Colors.transparent,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: isSelected
                                ? _appleBlue
                                : AppTheme.shellMuted,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              UnitPreferencesService.instance.isImperial
                                  ? _runnerLevelsImperial[idx]
                                  : _runnerLevels[idx].tr(context),
                              style: TextStyle(
                                color: AppTheme.shellText,
                                fontSize: 14,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'MAIN GOAL / RACE'.tr(context),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: QuickPlanGoal.values.map((goal) {
                final selected = goal == _selectedGoal;
                final label = goal == QuickPlanGoal.fitnessSpeed
                    ? 'Fitness & speed'.tr(context)
                    : goal.title.tr(context);
                return CyraFocusableTap(
                  selected: selected,
                  inMutuallyExclusiveGroup: true,
                  onTap: () {
                    HapticService.selection();
                    setState(() => _selectedGoal = goal);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? _appleBlue.withValues(alpha: 0.12)
                          : AppTheme.shellSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? _appleBlue : _hairline,
                        width: selected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: selected ? _appleBlue : AppTheme.shellText,
                        fontSize: 13,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 22),
          ValueListenableBuilder<double>(
            valueListenable: _weeklyKmTargetNotifier,
            builder: (context, weeklyKmTarget, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      'WEEKLY TARGET VOLUME'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    DimmedFractionMetric(
                      integerPart:
                          '${UnitPreferencesService.instance.distanceInPreferredUnit(weeklyKmTarget).round()}',
                      fractionOrUnitPart:
                          UnitPreferencesService.instance.isImperial
                          ? ' km / week'.tr(context).replaceAll('km', 'mi')
                          : ' km / week'.tr(context),
                      primaryColor: _appleBlue,
                      dimmedColor: AppTheme.shellMuted,
                      fontSize: 18,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: _appleBlue,
                    inactiveTrackColor: AppTheme.shellSurfaceAlt,
                    thumbColor: Colors.white,
                    overlayColor: _appleBlue.withValues(alpha: 0.14),
                  ),
                  child: Semantics(
                    label: 'Weekly distance target',
                    child: Slider(
                      semanticFormatterCallback: (double v) =>
                          UnitPreferencesService.instance.formatDistance(
                            v,
                            decimals: 1,
                          ),
                      value: weeklyKmTarget,
                      min: 10.0,
                      max: 100.0,
                      divisions: 18,
                      onChanged: (v) {
                        _weeklyKmTargetNotifier.value = v;
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Page 4: Ready
  Widget _buildReadyPage() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Text(
            'STATUS: READY'.tr(context),
            style: TextStyle(
              color: AppTheme.resolveLightStatusTone(
                const Color(0xFF34C759),
                surface: AppTheme.shellBackground,
              ),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Everything is ready'.tr(context),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.0,
              height: 1.08,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Lace up, grab your headphones, and run. Your 8-week starter plan, map, and predictions are ready for the first kilometer.'
                .tr(context),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 14.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WEEKLY GOAL'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        UnitPreferencesService.instance.isImperial
                            ? '{km} km / week'
                                  .trWith(<String, Object?>{
                                    'km': UnitPreferencesService.instance
                                        .distanceInPreferredUnit(
                                          _weeklyKmTarget,
                                        )
                                        .round(),
                                  }, context)
                                  .replaceAll('km', 'mi')
                            : '{km} km / week'.trWith(<String, Object?>{
                                'km': _weeklyKmTarget.round(),
                              }, context),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 38, color: _hairline),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STARTER PLAN'.tr(context),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '8 weeks • {goal}'.trWith(<String, Object?>{
                            'goal': _selectedGoal.title.tr(context),
                          }, context),
                          style: const TextStyle(
                            color: AppTheme.accessibleBlue,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  _healthPaired ? Icons.favorite_rounded : Icons.watch_outlined,
                  color: _healthPaired ? AppTheme.accessibleGreen : _appleBlue,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _healthPaired
                            ? 'Apple Health & WidgetKit active'.tr(context)
                            : 'WidgetKit & Live Activities active'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Add the RunCyra widget to your Lock Screen and Home Screen.'
                            .tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _trackOrange.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _trackOrange.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RUNCYRA PRO',
                  style: TextStyle(
                    color: AppTheme.resolveLightStatusTone(
                      _trackOrange,
                      surface: AppTheme.shellBackground,
                      tintAlpha: 0.08,
                    ),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Unlock full AI pace analysis, satellite maps, and ad-free 9:16 stickers.'
                      .tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _trackOrange,
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: AppTheme.accentBorderColor(
                          _trackOrange,
                          surface: Colors.white,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ).withFocusRingSide(),
                    onPressed: _openProTrialSheet,
                    icon: const Icon(Icons.workspace_premium_rounded, size: 18),
                    label: Text(
                      'View Runcyra Pro plans'.tr(context),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppleFeatureRow({
    required IconData icon,
    required Color iconBg,
    required String title,
    required String desc,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 12.5,
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyCheckItem(String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.check_circle_rounded,
            color: AppTheme.accessibleGreen,
            size: 19,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                  height: 1.38,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
