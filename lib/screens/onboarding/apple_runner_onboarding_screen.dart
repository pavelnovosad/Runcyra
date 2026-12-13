import 'dart:async';
import '../../services/crash_reporting_service.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/haptic_service.dart';
import '../../services/training/quick_plan_generator_service.dart';
import '../../services/training/training_plan_service.dart';
import '../../services/training/volume_goal_service.dart';
import '../../services/wellness/wellness_service.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/premium/pro_paywall_sheet.dart';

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
  int _runnerLevelIndex = 1; // 0 = Začátečník, 1 = Amatér, 2 = Výkonnostní
  QuickPlanGoal _selectedGoal = QuickPlanGoal.tenK;
  double _weeklyKmTarget = 35.0;
  final int _restingHeartRate = 54;
  bool _healthPaired = false;
  bool _isPairingHealth = false;
  bool _isFinishing = false;

  final List<String> _runnerLevels = [
    'Začátečník (0–15 km/týden)',
    'Pravidelný běžec (15–45 km/týden)',
    'Výkonnostní závodník (45+ km/týden)',
  ];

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
          const SnackBar(
            content: Text(
              'Připojení k Apple Health nebo GPS se nezdařilo. Můžeš ho povolit kdykoli v Nastavení.',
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
          const SnackBar(
            content: Text(
              'Připojení k Apple Health nebo GPS se nezdařilo. Můžeš ho povolit kdykoli v Nastavení.',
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
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProPaywallSheet(
        onPurchaseCompleted: () {
          _completeOnboarding();
        },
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
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_currentPage > 0)
                            IconButton(
                              onPressed: _prevPage,
                              tooltip: 'Zpět',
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
                      child: const Text(
                        'Přeskočit',
                        style: TextStyle(
                          color: _appleBlue,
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
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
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
                              ? 'Připravuji plán...'
                              : (_currentPage == 3
                                    ? 'Vstoupit do aplikace'
                                    : 'Pokračovat'),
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
          const Text(
            'RUNCYRA ATHLETICS',
            style: TextStyle(
              color: _trackOrange,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Běžecká telemetrie',
            style: TextStyle(
              color: AppTheme.shellText,
              fontSize: 34,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.1,
              height: 1.08,
            ),
          ),
          const Text(
            'nové generace',
            style: TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 32,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.9,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Spojení predikcí Garminu, biometrie Whoop a klidné přesnosti na každém kilometru.',
            style: TextStyle(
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
                      'Fyziologický přepočet tempa v reálném čase podle Minettiho modelu stoupání.',
                ),
                const Divider(color: _hairline, height: 1, indent: 60),
                _buildAppleFeatureRow(
                  icon: Icons.bolt_rounded,
                  iconBg: const Color(0xFF34C759),
                  title: 'Whoop Day Strain & Regenerace',
                  desc:
                      'Autonomní zátěžový terč (0–21) počítaný z variability srdeční frekvence (HRV).',
                ),
                const Divider(color: _hairline, height: 1, indent: 60),
                _buildAppleFeatureRow(
                  icon: Icons.timer_rounded,
                  iconBg: _trackOrange,
                  title: 'Garmin Race Time Predictor',
                  desc:
                      'Predikce časů na 5K, 10K, půlmaraton a maraton kalibrované tvým tréninkem.',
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
          const Text(
            'SOUKROMÍ & DATA',
            style: TextStyle(
              color: _appleBlue,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Tvoje data patří jen tobě',
            style: TextStyle(
              color: AppTheme.shellText,
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.9,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Všechny trasy, srdeční tep i spánková telemetrie zůstávají výhradně v šifrovaném úložišti na tvém zařízení.',
            style: TextStyle(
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
                  'Šifrované lokální úložiště AES-256',
                  'Trasy a data nejsou odesílána reklamním zprostředkovatelům.',
                ),
                const Divider(color: _hairline, height: 24),
                _buildPrivacyCheckItem(
                  'Automatický import z Apple Health',
                  'Klidový tep, spánkový dluh a ranní HRV pro výpočet regenerace.',
                ),
                const Divider(color: _hairline, height: 24),
                _buildPrivacyCheckItem(
                  'GPS záznam na pozadí',
                  'Přesné sledování tempa a kilometrových splitů i při zamčené obrazovce.',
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
                    ? const Color(0xFF34C759)
                    : _appleBlue,
                side: BorderSide(
                  color: _healthPaired
                      ? const Color(0xFF34C759)
                      : _appleBlue.withValues(alpha: 0.35),
                ),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _isPairingHealth ? null : _pairAppleHealth,
              icon: Icon(
                _healthPaired
                    ? Icons.check_circle_rounded
                    : Icons.favorite_rounded,
                size: 18,
              ),
              label: Text(
                _healthPaired
                    ? 'Apple Health propojeno'
                    : (_isPairingHealth
                          ? 'Propojuji...'
                          : 'Povolit Apple Health & GPS'),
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
          const Text(
            'FYZIOLOGICKÁ KALIBRACE',
            style: TextStyle(
              color: _appleBlue,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Přizpůsobení profilu',
            style: TextStyle(
              color: AppTheme.shellText,
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.9,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Algoritmy přizpůsobí odhad závodních časů a zóny zátěže tvým možnostem.',
            style: TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'BĚŽECKÁ ZKUŠENOST',
            style: TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(_runnerLevels.length, (idx) {
            final isSelected = idx == _runnerLevelIndex;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CyraFocusableTap(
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
                        color: isSelected ? _appleBlue : AppTheme.shellMuted,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _runnerLevels[idx],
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
          const SizedBox(height: 20),
          const Text(
            'HLAVNÍ CÍL / ZÁVOD',
            style: TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: QuickPlanGoal.values.map((goal) {
              final selected = goal == _selectedGoal;
              final label = goal == QuickPlanGoal.fitnessSpeed
                  ? 'Kondice & rychlost'
                  : goal.title;
              return CyraFocusableTap(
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
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text(
                'TÝDENNÍ CÍLOVÝ OBJEM',
                style: TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              DimmedFractionMetric(
                integerPart: '${_weeklyKmTarget.round()}',
                fractionOrUnitPart: ' km / týden',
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
            child: Slider(
              value: _weeklyKmTarget,
              min: 10.0,
              max: 100.0,
              divisions: 18,
              onChanged: (v) {
                setState(() => _weeklyKmTarget = v);
              },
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
          const Text(
            'STATUS: PŘIPRAVENO',
            style: TextStyle(
              color: Color(0xFF34C759),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Vše je připraveno',
            style: TextStyle(
              color: AppTheme.shellText,
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.0,
              height: 1.08,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Obuj boty, připrav sluchátka a vyběhni. Tvůj 8týdenní startovní plán, mapa a predikce jsou nachystané na první kilometr.',
            style: TextStyle(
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
                      const Text(
                        'TÝDENNÍ CÍL',
                        style: TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_weeklyKmTarget.round()} km / týden',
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
                        const Text(
                          'STARTOVNÍ PLÁN',
                          style: TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '8 týdnů • ${_selectedGoal.title}',
                          style: const TextStyle(
                            color: _appleBlue,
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
                  color: _healthPaired ? const Color(0xFF34C759) : _appleBlue,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _healthPaired
                            ? 'Apple Health & WidgetKit aktivní'
                            : 'WidgetKit & Live Activities aktivní',
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Přidej si widget RunCyra na zamčenou i domovskou obrazovku.',
                        style: TextStyle(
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
                const Text(
                  'RUNCYRA PRO',
                  style: TextStyle(
                    color: _trackOrange,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Odemkni plnou AI analýzu tempa, satelitní mapy a 9:16 samolepky bez reklam.',
                  style: TextStyle(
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
                        color: _trackOrange.withValues(alpha: 0.45),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _openProTrialSheet,
                    icon: const Icon(Icons.workspace_premium_rounded, size: 18),
                    label: const Text(
                      'Zobrazit plány Runcyra Pro',
                      style: TextStyle(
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
            color: Color(0xFF34C759),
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
