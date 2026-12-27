import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/nutrition_models.dart';
import '../../services/haptic_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../localization/app_strings.dart';
import '../../utils/numeric_form_validators.dart';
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
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _servingWeightFocus = FocusNode();
  final FocusNode _caloriesFocus = FocusNode();
  final FocusNode _proteinFocus = FocusNode();
  final FocusNode _carbsFocus = FocusNode();
  final FocusNode _fatFocus = FocusNode();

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
    _nameFocus.dispose();
    _servingWeightFocus.dispose();
    _caloriesFocus.dispose();
    _proteinFocus.dispose();
    _carbsFocus.dispose();
    _fatFocus.dispose();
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
      routeTitle: 'Custom Food',
      variant: AppBackgroundVariant.nutrition,
      bottomNavigationBar: ClipRect(
        child: Container(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            12 + MediaQuery.paddingOf(context).bottom,
          ),
          decoration: BoxDecoration(
            color: AppTheme.shellSurface.withValues(alpha: 0.94),
            border: const Border(
              top: BorderSide(color: AppTheme.shellBorder, width: 1.0),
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
                        color: AppTheme.shellText,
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
                      focusNode: _nameFocus,
                    ),
                    const SizedBox(height: 14),
                    _buildTextField(
                      _brandController,
                      'Brand (Optional)'.tr(),
                      Icons.branding_watermark,
                      null,
                    ),

                    const SizedBox(height: 28),
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Serving Definition'.tr(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          color: AppTheme.shellText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _referenceHelpText,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.shellMuted,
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
                            focusNode: _servingWeightFocus,
                            validator: (val) =>
                                NumericFormValidators.positiveDecimal(
                                  val,
                                  fieldLabel: _referenceAmountLabel,
                                  unit: _servingUnitController.text,
                                  context: context,
                                ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _servingUnitController.text,
                            dropdownColor: AppTheme.shellSurface,
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontWeight: FontWeight.w600,
                            ),
                            items: _allowedUnits
                                .map(
                                  (unit) => DropdownMenuItem(
                                    value: unit,
                                    child: Text(
                                      unit,
                                      style: const TextStyle(
                                        color: AppTheme.shellText,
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
                              labelStyle: const TextStyle(
                                color: AppTheme.shellMuted,
                              ),
                              prefixIcon: const Icon(
                                Icons.straighten,
                                color: AppTheme.shellMuted,
                              ),
                              filled: true,
                              fillColor: AppTheme.shellSurface,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: AppTheme.shellBorder,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: AppTheme.shellBorder,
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
                            focusNode: _caloriesFocus,
                            validator: (val) =>
                                NumericFormValidators.nonNegativeDecimal(
                                  val,
                                  fieldLabel: 'Calories'.tr(context),
                                  unit: 'kcal',
                                  context: context,
                                ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _buildNumberField(
                            _proteinController,
                            'Protein'.tr(),
                            'g',
                            focusNode: _proteinFocus,
                            validator: (val) =>
                                NumericFormValidators.nonNegativeDecimal(
                                  val,
                                  fieldLabel: 'Protein'.tr(context),
                                  unit: 'g',
                                  context: context,
                                ),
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
                            focusNode: _carbsFocus,
                            validator: (val) =>
                                NumericFormValidators.nonNegativeDecimal(
                                  val,
                                  fieldLabel: 'Carbs'.tr(context),
                                  unit: 'g',
                                  context: context,
                                ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _buildNumberField(
                            _fatController,
                            'Fats'.tr(),
                            'g',
                            focusNode: _fatFocus,
                            validator: (val) =>
                                NumericFormValidators.nonNegativeDecimal(
                                  val,
                                  fieldLabel: 'Fats'.tr(context),
                                  unit: 'g',
                                  context: context,
                                ),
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
    final calories =
        NumericFormValidators.parseDecimal(_caloriesController.text) ?? 0.0;
    final protein =
        NumericFormValidators.parseDecimal(_proteinController.text) ?? 0.0;
    final carbs =
        NumericFormValidators.parseDecimal(_carbsController.text) ?? 0.0;
    final fat = NumericFormValidators.parseDecimal(_fatController.text) ?? 0.0;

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
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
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
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.shellMuted,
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
            color: AppTheme.shellText,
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
    String? Function(String?)? validator, {
    FocusNode? focusNode,
  }) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      validator: validator,
      style: const TextStyle(color: AppTheme.shellText, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppTheme.shellMuted),
        prefixIcon: Icon(icon, color: AppTheme.shellMuted, size: 20),
        filled: true,
        fillColor: AppTheme.shellSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppTheme.shellBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppTheme.shellBorder),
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
    String? suffix, {
    FocusNode? focusNode,
    FormFieldValidator<String>? validator,
  }) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator:
          validator ??
          (val) => val == null || val.isEmpty ? 'Required'.tr() : null,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(
        color: AppTheme.shellText,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        fontFeatures: [ui.FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppTheme.shellMuted),
        suffixText: suffix,
        suffixStyle: const TextStyle(color: AppTheme.shellMuted),
        filled: true,
        fillColor: AppTheme.shellSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppTheme.shellBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppTheme.shellBorder),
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
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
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
                  color: AppTheme.shellText,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _guideDescription,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppTheme.shellMuted,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveFood() async {
    if (_formKey.currentState!.validate()) {
      HapticService.success();
      final refWeight = NumericFormValidators.parseDecimal(
        _servingWeightController.text,
      )!;
      final scale = 100.0 / refWeight;

      final food = Food(
        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
        name: _nameController.text,
        brand: _brandController.text.isEmpty ? null : _brandController.text,
        calories:
            NumericFormValidators.parseDecimal(_caloriesController.text)! *
            scale,
        protein:
            NumericFormValidators.parseDecimal(_proteinController.text)! *
            scale,
        carbs:
            NumericFormValidators.parseDecimal(_carbsController.text)! * scale,
        fat: NumericFormValidators.parseDecimal(_fatController.text)! * scale,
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
      final checks = <(String?, FocusNode)>[
        (
          _nameController.text.trim().isEmpty ? 'Required'.tr(context) : null,
          _nameFocus,
        ),
        (
          NumericFormValidators.positiveDecimal(
            _servingWeightController.text,
            fieldLabel: _referenceAmountLabel,
            unit: _servingUnitController.text,
            context: context,
          ),
          _servingWeightFocus,
        ),
        (
          NumericFormValidators.nonNegativeDecimal(
            _caloriesController.text,
            fieldLabel: 'Calories'.tr(context),
            unit: 'kcal',
            context: context,
          ),
          _caloriesFocus,
        ),
        (
          NumericFormValidators.nonNegativeDecimal(
            _proteinController.text,
            fieldLabel: 'Protein'.tr(context),
            unit: 'g',
            context: context,
          ),
          _proteinFocus,
        ),
        (
          NumericFormValidators.nonNegativeDecimal(
            _carbsController.text,
            fieldLabel: 'Carbs'.tr(context),
            unit: 'g',
            context: context,
          ),
          _carbsFocus,
        ),
        (
          NumericFormValidators.nonNegativeDecimal(
            _fatController.text,
            fieldLabel: 'Fats'.tr(context),
            unit: 'g',
            context: context,
          ),
          _fatFocus,
        ),
      ];
      for (final (err, node) in checks) {
        if (err != null) {
          NumericFormValidators.reportError(context, err, focusNode: node);
          break;
        }
      }
    }
  }
}
