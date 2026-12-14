import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/nutrition_models.dart';
import '../../services/haptic_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';

class CustomFoodScreen extends StatefulWidget {
  final NutritionCategory category;

  const CustomFoodScreen({super.key, required this.category});

  @override
  State<CustomFoodScreen> createState() => _CustomFoodScreenState();
}

class _CustomFoodScreenState extends State<CustomFoodScreen> {
  final _formKey = GlobalKey<FormState>();
  late NutritionService _nutritionService;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _brandController = TextEditingController();
  final TextEditingController _caloriesController = TextEditingController();
  final TextEditingController _proteinController = TextEditingController();
  final TextEditingController _carbsController = TextEditingController();
  final TextEditingController _fatController = TextEditingController();

  final TextEditingController _servingUnitController = TextEditingController();
  final TextEditingController _servingWeightController = TextEditingController(
    text: '100',
  );

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _servingUnitController.text = _defaultUnit;
    _servingWeightController.text = _defaultReferenceAmount.toStringAsFixed(
      _defaultReferenceAmount.truncateToDouble() == _defaultReferenceAmount
          ? 0
          : 1,
    );
    _initService();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _servingUnitController.dispose();
    _servingWeightController.dispose();
    super.dispose();
  }

  bool get _isSupplement => widget.category == NutritionCategory.supplement;

  bool get _isDrink => widget.category == NutritionCategory.drink;

  Color get _categoryAccent {
    if (_isSupplement) return const Color(0xFFA855F7);
    if (_isDrink) return const Color(0xFF14B8A6);
    return const Color(0xFF38BDF8);
  }

  String get _defaultUnit {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'g';
      case NutritionCategory.drink:
        return 'ml';
      case NutritionCategory.supplement:
        return 'g';
    }
  }

  double get _defaultReferenceAmount {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 100;
      case NutritionCategory.drink:
        return 100;
      case NutritionCategory.supplement:
        return 1;
    }
  }

  List<String> get _allowedUnits {
    switch (widget.category) {
      case NutritionCategory.meal:
        return const ['g'];
      case NutritionCategory.drink:
        return const ['ml'];
      case NutritionCategory.supplement:
        return const ['g', 'mg', 'capsule', 'tablet', 'scoop', 'serving'];
    }
  }

  String get _screenTitle {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'Create Custom Food'.tr();
      case NutritionCategory.drink:
        return 'Create Custom Drink'.tr();
      case NutritionCategory.supplement:
        return 'Create Custom Supplement'.tr();
    }
  }

  String get _itemNameLabel {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'Food name'.tr();
      case NutritionCategory.drink:
        return 'Drink name'.tr();
      case NutritionCategory.supplement:
        return 'Supplement name'.tr();
    }
  }

  String get _referenceAmountLabel {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'Reference grams'.tr();
      case NutritionCategory.drink:
        return 'Reference volume'.tr();
      case NutritionCategory.supplement:
        return 'Reference dose'.tr();
    }
  }

  String get _referenceHelpText {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'Use grams so meal logging stays consistent and comparable.'
            .tr();
      case NutritionCategory.drink:
        return 'Use milliliters so hydration and drink logging matches the rest of the app.'
            .tr();
      case NutritionCategory.supplement:
        return 'Supplements can use grams or count-based units like capsules, tablets or scoops.'
            .tr();
    }
  }

  String get _guideDescription {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'Enter label values for a known gram amount, like 100 g or 30 g. We will scale everything automatically for logging.'
            .tr();
      case NutritionCategory.drink:
        return 'Enter nutrition for a known liquid volume, like 100 ml or 500 ml, so drink logging stays accurate.'
            .tr();
      case NutritionCategory.supplement:
        return 'Enter one real dose, like 5 g, 1 capsule or 2 tablets. We will keep that dose ready for quick logging later.'
            .tr();
    }
  }

  Future<void> _initService() async {
    final prefs = await SharedPreferences.getInstance();
    _nutritionService = NutritionService(prefs);
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const CyraScaffold(
        variant: AppBackgroundVariant.nutrition,
        body: SafeArea(child: CyraSkeletonList(count: 5)),
      );
    }

    final accent = _categoryAccent;

    return CyraScaffold(
      variant: AppBackgroundVariant.nutrition,
      bottomNavigationBar: ClipRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              12 + MediaQuery.paddingOf(context).bottom,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF131315).withValues(alpha: 0.90),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.10),
                  width: 1.0,
                ),
              ),
            ),
            child: CyraButton(
              label: 'Save to Personal Library'.tr(),
              icon: Icons.bookmark_add_rounded,
              variant: CyraButtonVariant.primary,
              accent: accent,
              expand: true,
              onPressed: _saveFood,
            ),
          ),
        ),
      ),
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: _screenTitle,
            eyebrow: widget.category.title.toUpperCase(),
            accent: accent,
          ),
          SliverPadding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: 100 + MediaQuery.of(context).viewInsets.bottom,
            ),
            sliver: SliverToBoxAdapter(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildGuideCard(accent),
                    const SizedBox(height: 20),
                    _buildLiveMacroCard(accent),
                    const SizedBox(height: 24),

                    Text(
                      'Základní informace',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: Colors.white,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildTextField(
                      _nameController,
                      _itemNameLabel,
                      _isDrink ? Icons.local_drink : widget.category.icon,
                      (val) =>
                          val == null || val.isEmpty ? 'Required'.tr() : null,
                    ),
                    const SizedBox(height: 14),
                    _buildTextField(
                      _brandController,
                      'Brand (Optional)'.tr(),
                      Icons.branding_watermark,
                      null,
                    ),

                    const SizedBox(height: 28),
                    Text(
                      'Serving Definition'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _referenceHelpText,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _buildNumberField(
                            _servingWeightController,
                            _referenceAmountLabel,
                            _isDrink ? 'ml' : null,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _servingUnitController.text,
                            dropdownColor: AppTheme.primaryLightGray,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                            items: _allowedUnits
                                .map(
                                  (unit) => DropdownMenuItem(
                                    value: unit,
                                    child: Text(
                                      unit,
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() {
                                _servingUnitController.text = value;
                              });
                            },
                            decoration: InputDecoration(
                              labelText: 'Unit'.tr(),
                              labelStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                              prefixIcon: const Icon(
                                Icons.straighten,
                                color: Colors.white54,
                              ),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.06),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: accent,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),
                    Text(
                      'Nutrients per {amount}{unit}'.trWith({
                        'amount': _servingWeightController.text,
                        'unit': _servingUnitController.text,
                      }),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _buildNumberField(
                            _caloriesController,
                            'Calories'.tr(),
                            'kcal',
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _buildNumberField(
                            _proteinController,
                            'Protein'.tr(),
                            'g',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _buildNumberField(
                            _carbsController,
                            'Carbs'.tr(),
                            'g',
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _buildNumberField(
                            _fatController,
                            'Fats'.tr(),
                            'g',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveMacroCard(Color accent) {
    final calories = double.tryParse(_caloriesController.text) ?? 0.0;
    final protein = double.tryParse(_proteinController.text) ?? 0.0;
    final carbs = double.tryParse(_carbsController.text) ?? 0.0;
    final fat = double.tryParse(_fatController.text) ?? 0.0;

    final proteinKcal = protein * 4.0;
    final carbsKcal = carbs * 4.0;
    final fatKcal = fat * 9.0;
    final totalMacroKcal = proteinKcal + carbsKcal + fatKcal;

    final pRatio = totalMacroKcal > 0 ? (proteinKcal / totalMacroKcal) : 0.33;
    final cRatio = totalMacroKcal > 0 ? (carbsKcal / totalMacroKcal) : 0.33;
    final fRatio = totalMacroKcal > 0 ? (fatKcal / totalMacroKcal) : 0.34;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131722).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ŽIVÝ NÁHLED MAKROŽIVIN',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: Color(0xFF64748B),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.goldAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${calories.toStringAsFixed(0)} kcal',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.goldAccent,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 6,
              child: Row(
                children: [
                  Expanded(
                    flex: (pRatio * 100).toInt().clamp(1, 100),
                    child: Container(color: const Color(0xFFFF6B6B)),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: (cRatio * 100).toInt().clamp(1, 100),
                    child: Container(color: const Color(0xFF38BDF8)),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: (fRatio * 100).toInt().clamp(1, 100),
                    child: Container(color: const Color(0xFFFBBF24)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMacroStat(
                'Bílkoviny',
                '${protein.toStringAsFixed(1)}g',
                const Color(0xFFFF6B6B),
              ),
              _buildMacroStat(
                'Sacharidy'.tr(),
                '${carbs.toStringAsFixed(1)}g',
                const Color(0xFF38BDF8),
              ),
              _buildMacroStat(
                'Tuky'.tr(),
                '${fat.toStringAsFixed(1)}g',
                const Color(0xFFFBBF24),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMacroStat(String label, String value, Color color) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.6),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label,
    IconData icon,
    String? Function(String?)? validator,
  ) {
    return TextFormField(
      controller: controller,
      validator: validator,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
        prefixIcon: Icon(icon, color: Colors.white54, size: 20),
        filled: true,
        fillColor: const Color(0xFF131722).withValues(alpha: 0.85),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: _categoryAccent, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildNumberField(
    TextEditingController controller,
    String label,
    String? suffix,
  ) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator: (val) => val == null || val.isEmpty ? 'Required'.tr() : null,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        fontFeatures: [ui.FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
        suffixText: suffix,
        suffixStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
        filled: true,
        fillColor: const Color(0xFF131722).withValues(alpha: 0.85),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: _categoryAccent, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildGuideCard(Color accent) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF131722).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.calculate_rounded, color: accent, size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                'Automatický přepočet na 100g / 1 dávku',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: Colors.white,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _guideDescription,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveFood() async {
    if (_formKey.currentState!.validate()) {
      HapticService.success();
      final refWeight = double.tryParse(_servingWeightController.text) ?? 100.0;
      final scale = 100.0 / refWeight;

      final food = Food(
        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
        name: _nameController.text,
        brand: _brandController.text.isEmpty ? null : _brandController.text,
        calories: double.parse(_caloriesController.text) * scale,
        protein: double.parse(_proteinController.text) * scale,
        carbs: double.parse(_carbsController.text) * scale,
        fat: double.parse(_fatController.text) * scale,
        servingUnit: _servingUnitController.text,
        servingSize: refWeight,
        quickAddAmount: refWeight,
        isCustom: true,
        isSupplement: _isSupplement,
      );

      await _nutritionService.saveCustomFood(food);
      await _nutritionService.addToPersonalLibrary(food);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Nutrition saved and added to Library!'.tr())),
        );
        Navigator.pop(context);
      }
    } else {
      HapticService.selection();
    }
  }
}
