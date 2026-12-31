import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../localization/app_strings.dart';
import '../../models/nutrition_models.dart';
import '../../services/haptic_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/nutrition/recommendation_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../widgets/cyra/cyra.dart';

class RecommendationScreen extends StatefulWidget {
  const RecommendationScreen({super.key});

  @override
  State<RecommendationScreen> createState() => _RecommendationScreenState();
}

class _RecommendationScreenState extends State<RecommendationScreen> {
  static const Color _accent = Color(0xFFEE6C4D);

  final RecommendationService _recomService = RecommendationService();
  late NutritionService _nutritionService;

  // Form State
  String _gender = 'male';
  double _weight = 75;
  double _height = 180;
  int _age = 25;
  String _activityLevel = 'moderate';
  String _goal = 'maintain';

  Map<MacroMetric, double>? _calculatedTargets;
  final ValueNotifier<int> _draftTick = ValueNotifier<int>(0);
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initService();
  }

  @override
  void dispose() {
    _draftTick.dispose();
    super.dispose();
  }

  Future<void> _initService() async {
    final prefs = await SharedPreferences.getInstance();
    _nutritionService = NutritionService(prefs);
    final profile = await _nutritionService.getProfile();
    if (profile != null) {
      setState(() {
        _gender = profile.gender;
        _weight = profile.weightKg;
        _height = profile.heightCm;
        _age = profile.age;
        _activityLevel = profile.activityLevel;
        _goal = profile.goal;
      });
    }
    _recalculate();
    setState(() => _isLoading = false);
  }

  void _computeTargets() {
    final profile = UserNutritionProfile(
      gender: _gender,
      age: _age,
      weightKg: _weight,
      heightCm: _height,
      activityLevel: _activityLevel,
      goal: _goal,
    );
    _calculatedTargets = _recomService.calculateTargets(profile);
  }

  void _recalculate() {
    setState(_computeTargets);
  }

  Future<void> _applyGoals() async {
    if (_calculatedTargets == null) return;
    HapticService.success();

    final profile = UserNutritionProfile(
      gender: _gender,
      age: _age,
      weightKg: _weight,
      heightCm: _height,
      activityLevel: _activityLevel,
      goal: _goal,
    );
    await _nutritionService.saveProfile(profile);

    final goalsBatch = _calculatedTargets!.entries
        .map(
          (entry) => NutritionGoal(metric: entry.key, targetValue: entry.value),
        )
        .toList(growable: false);
    await _nutritionService.saveGoalsBatch(goalsBatch);

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Target goals updated!'.tr())));
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const CyraScaffold(
        body: SafeArea(child: CyraSkeletonList(count: 5)),
      );
    }

    return CyraScaffold(
      routeTitle: 'Nutrition Recommendations',
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          12 + MediaQuery.paddingOf(context).bottom,
        ),
        decoration: BoxDecoration(
          color: AppTheme.shellSurface.withValues(alpha: 0.96),
          border: const Border(
            top: BorderSide(color: AppTheme.shellBorder, width: 1.0),
          ),
        ),
        child: CyraButton(
          label: 'Apply as Daily Goals'.tr(),
          icon: Icons.check_circle_rounded,
          accent: _accent,
          expand: true,
          onPressed: _applyGoals,
        ),
      ),
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Science Targets'.tr(),
            eyebrow: 'NUTRITION ALGORITHM'.tr(),
            accent: _accent,
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              100 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Text(
                  'Using Mifflin-St Jeor equation and athletic multipliers for precision intake planning.'
                      .tr(),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),

                // Biometrics Card
                CyraCard(
                  elevation: CyraElevation.e1,
                  radius: 22,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SemanticHeading(
                        level: 2,
                        child: Text(
                          'BIOMETRICS'.tr(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.shellMuted,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      CyraSegmentedControl<String>(
                        selectedValue: _gender,
                        accent: _accent,
                        height: 38,
                        onChanged: (v) {
                          _gender = v;
                          _recalculate();
                        },
                        items: [
                          CyraSegmentItem(
                            value: 'male',
                            label: 'Male'.tr(),
                            icon: Icons.male_rounded,
                          ),
                          CyraSegmentItem(
                            value: 'female',
                            label: 'Female'.tr(),
                            icon: Icons.female_rounded,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      ValueListenableBuilder<int>(
                        valueListenable: _draftTick,
                        builder: (context, _, _) => Column(
                          children: [
                            _buildSlider(
                              'Weight'.tr(),
                              UnitPreferencesService.instance
                                  .weightInPreferredUnit(_weight)
                                  .clamp(
                                    UnitPreferencesService.instance.isImperial
                                        ? 88.0
                                        : 40.0,
                                    UnitPreferencesService.instance.isImperial
                                        ? 330.0
                                        : 150.0,
                                  ),
                              UnitPreferencesService.instance.isImperial
                                  ? 88
                                  : 40,
                              UnitPreferencesService.instance.isImperial
                                  ? 330
                                  : 150,
                              UnitPreferencesService.instance.weightUnit,
                              divisions:
                                  UnitPreferencesService.instance.isImperial
                                  ? 242
                                  : 110,
                              onChanged: (v) {
                                _weight = UnitPreferencesService.instance
                                    .weightToKg(v);
                                _computeTargets();
                                _draftTick.value++;
                              },
                            ),
                            const SizedBox(height: 14),
                            _buildSlider(
                              'Height'.tr(),
                              _height,
                              140,
                              220,
                              'cm',
                              divisions: 80,
                              onChanged: (v) {
                                _height = v;
                                _computeTargets();
                                _draftTick.value++;
                              },
                            ),
                            const SizedBox(height: 14),
                            _buildSlider(
                              'Age'.tr(),
                              _age.toDouble(),
                              15,
                              80,
                              'years'.tr(),
                              divisions: 65,
                              onChanged: (v) {
                                _age = v.toInt();
                                _computeTargets();
                                _draftTick.value++;
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Training Lifestyle Card
                CyraCard(
                  elevation: CyraElevation.e1,
                  radius: 22,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TRAINING & GOAL'.tr(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.shellMuted,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildDropdown(
                        'Activity Level'.tr(),
                        _activityLevel,
                        {
                          'sedentary': 'Sedentary (Office)'.tr(),
                          'light': 'Lightly Active'.tr(),
                          'moderate': 'Moderate (Training 3-5d)'.tr(),
                          'active': 'Active (Daily Training)'.tr(),
                          'veryActive': 'Very Active (Professional)'.tr(),
                        },
                        (v) {
                          _activityLevel = v!;
                          _recalculate();
                        },
                      ),
                      const SizedBox(height: 16),
                      _buildDropdown(
                        'Athletic Goal'.tr(),
                        _goal,
                        {
                          'cut': 'Fat Loss (Cutting)'.tr(),
                          'maintain': 'Maintenance'.tr(),
                          'bulk': 'Muscle Gain (Bulking)'.tr(),
                        },
                        (v) {
                          _goal = v!;
                          _recalculate();
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                ValueListenableBuilder<int>(
                  valueListenable: _draftTick,
                  builder: (context, _, _) => _calculatedTargets != null
                      ? _buildResultCard()
                      : const SizedBox.shrink(),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlider(
    String label,
    double val,
    double min,
    double max,
    String unit, {
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppTheme.shellText,
                fontSize: 14,
              ),
            ),
            Text(
              '${val.toStringAsFixed(0)} $unit',
              style: TextStyle(
                color: AppTheme.resolveLightStatusTone(
                  _accent,
                  surface: AppTheme.shellSurface,
                ),
                fontWeight: FontWeight.w800,
                fontSize: 15,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: _accent,
            inactiveTrackColor: AppTheme.shellBorder,
            thumbColor: _accent,
            overlayColor: _accent.withValues(alpha: 0.16),
            trackHeight: 4,
          ),
          child: Semantics(
            label: 'Nutrition preference value',
            child: Slider(
              semanticFormatterCallback: (double v) => v == v.roundToDouble()
                  ? '${v.round()}'
                  : v.toStringAsFixed(1),
              value: val,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
              onChangeEnd: (_) => HapticService.selection(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown(
    String label,
    String value,
    Map<String, String> items,
    Function(String?) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.shellText,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.shellBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.shellBorder),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: DropdownButtonHideUnderline(
            child: Semantics(
              label: label,
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                dropdownColor: AppTheme.shellSurface,
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppTheme.shellMuted,
                ),
                items: items.entries
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
                onChanged: (val) {
                  HapticService.selection();
                  onChanged(val);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultCard() {
    final cals = _calculatedTargets![MacroMetric.calories] ?? 2000;
    final protein = _calculatedTargets![MacroMetric.protein] ?? 140;
    final carbs = _calculatedTargets![MacroMetric.carbs] ?? 220;
    final fat = _calculatedTargets![MacroMetric.fat] ?? 60;
    final water = _calculatedTargets![MacroMetric.water] ?? 2500;

    final pKcal = protein * 4.0;
    final cKcal = carbs * 4.0;
    final fKcal = fat * 9.0;
    final totalKcal = (pKcal + cKcal + fKcal).clamp(1.0, 10000.0);

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: _accent.withValues(alpha: 0.08),
            blurRadius: 20,
            spreadRadius: -2,
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'RECOMMENDED DAILY INTAKE'.tr(context),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: AppTheme.shellMuted,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _accent.withValues(alpha: 0.3),
                    width: 0.6,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${cals.toStringAsFixed(0)} kcal',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.resolveLightStatusTone(
                          _accent,
                          surface: AppTheme.shellSurface,
                          tintAlpha: 0.14,
                        ),
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 6,
              child: Row(
                children: [
                  Expanded(
                    flex: ((pKcal / totalKcal) * 100).toInt().clamp(1, 100),
                    child: Container(color: const Color(0xFFFF6B6B)),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: ((cKcal / totalKcal) * 100).toInt().clamp(1, 100),
                    child: Container(color: const Color(0xFF38BDF8)),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: ((fKcal / totalKcal) * 100).toInt().clamp(1, 100),
                    child: Container(color: const Color(0xFFFBBF24)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _resultItem(
                'Protein'.tr(context),
                protein,
                'g',
                const Color(0xFFFF6B6B),
              ),
              _resultItem(
                'Carbs'.tr(context),
                carbs,
                'g',
                const Color(0xFF38BDF8),
              ),
              _resultItem('Fat'.tr(context), fat, 'g', const Color(0xFFFBBF24)),
              _resultItem('Voda'.tr(), water, 'ml', const Color(0xFF34D399)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _resultItem(String label, double val, String unit, Color color) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: val),
              duration: AppMotion.adapt(context, AppMotion.count),
              curve: AppMotion.emphasized,
              builder: (context, v, _) => Text(
                v.toStringAsFixed(0),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.shellText,
                  letterSpacing: -0.3,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 2),
            Text(
              unit,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}
