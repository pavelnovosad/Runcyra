import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/nutrition_models.dart';
import '../../services/haptic_service.dart';
import '../../services/nutrition/food_api_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';

class RecipeBuilderScreen extends StatefulWidget {
  final NutritionCategory category;

  const RecipeBuilderScreen({super.key, required this.category});

  @override
  State<RecipeBuilderScreen> createState() => _RecipeBuilderScreenState();
}

class _RecipeBuilderScreenState extends State<RecipeBuilderScreen> {
  static const Color _accent = Color(0xFFEE6C4D);

  late NutritionService _nutritionService;
  late FoodApiService _apiService;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _brandController = TextEditingController();

  bool _isLoading = true;
  bool _isSearching = false;
  bool _isSaving = false;
  List<Food> _searchResults = [];
  final List<RecipeIngredient> _ingredients = [];

  String get _unit => widget.category == NutritionCategory.drink ? 'ml' : 'g';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    _brandController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _nutritionService = NutritionService(prefs);
    _apiService = FoodApiService(prefs);
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) return;
    setState(() => _isSearching = true);
    final results = await _apiService.searchFoods(
      query,
      category: widget.category,
    );
    if (!mounted) return;
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  Future<void> _addIngredient(Food food) async {
    final controller = TextEditingController(
      text: food.defaultAmount.toStringAsFixed(
        food.defaultAmount.truncateToDouble() == food.defaultAmount ? 0 : 1,
      ),
    );
    final amount = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xE60F172A),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border.all(
                  color: _accent.withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 14,
                bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    food.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${food.calories.toStringAsFixed(0)} kcal / 100${food.servingUnit ?? _unit}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 12,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Amount (${food.servingUnit ?? _unit})',
                      labelStyle: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.06),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: _accent,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  CyraButton(
                    label: 'Add ingredient'.tr(),
                    icon: Icons.add_rounded,
                    accent: _accent,
                    expand: true,
                    onPressed: () {
                      HapticService.selection();
                      Navigator.pop(context, double.tryParse(controller.text));
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (amount == null || amount <= 0) return;
    setState(() {
      _ingredients.add(RecipeIngredient(food: food, amount: amount));
    });
  }

  Future<void> _saveRecipe() async {
    if (_nameController.text.trim().isEmpty || _ingredients.isEmpty) {
      HapticService.error();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _nameController.text.trim().isEmpty
                ? 'Please enter a recipe name'.tr()
                : 'Please add at least one ingredient'.tr(),
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
      return;
    }

    final totalWeight = _ingredients.fold<double>(
      0,
      (sum, item) => sum + item.amount,
    );
    if (totalWeight <= 0) return;

    setState(() => _isSaving = true);
    HapticService.heavy();

    final totalCalories = _ingredients.fold<double>(
      0,
      (sum, item) => sum + (item.food.calories * item.amount / 100),
    );
    final totalProtein = _ingredients.fold<double>(
      0,
      (sum, item) => sum + (item.food.protein * item.amount / 100),
    );
    final totalCarbs = _ingredients.fold<double>(
      0,
      (sum, item) => sum + (item.food.carbs * item.amount / 100),
    );
    final totalFat = _ingredients.fold<double>(
      0,
      (sum, item) => sum + (item.food.fat * item.amount / 100),
    );

    final food = Food(
      id: 'recipe_${DateTime.now().millisecondsSinceEpoch}',
      name: _nameController.text.trim(),
      brand: _brandController.text.trim().isEmpty
          ? 'My Recipe'
          : _brandController.text.trim(),
      calories: totalCalories / totalWeight * 100,
      protein: totalProtein / totalWeight * 100,
      carbs: totalCarbs / totalWeight * 100,
      fat: totalFat / totalWeight * 100,
      servingUnit: widget.category == NutritionCategory.drink ? 'ml' : 'g',
      servingSize: totalWeight,
      quickAddAmount: totalWeight,
      isCustom: true,
      isSupplement: widget.category == NutritionCategory.supplement,
      isRecipe: true,
      ingredients: List<RecipeIngredient>.from(_ingredients),
    );

    await _nutritionService.saveCustomFood(food);
    await _nutritionService.addToPersonalLibrary(food);

    if (!mounted) return;
    HapticService.success();
    Navigator.pop(context, food);
  }

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      variant: AppBackgroundVariant.nutrition,
      body: _isLoading
          ? const CyraSkeletonList(count: 4)
          : CustomScrollView(
              physics: AppMotion.bouncingScroll,
              slivers: [
                CyraSliverNavigationBar(
                  largeTitle: widget.category.recipeLabel,
                  eyebrow: 'RECIPE BUILDER'.tr(),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: CyraCard(
                      radius: 24,
                      elevation: CyraElevation.e1,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _nameController,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Recipe name'.tr(),
                              labelStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                              prefixIcon: const Icon(
                                Icons.restaurant_rounded,
                                color: _accent,
                              ),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: _accent,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _brandController,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Note or collection (optional)'.tr(),
                              labelStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                              prefixIcon: const Icon(
                                Icons.label_outline_rounded,
                                color: Colors.white54,
                              ),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: _accent,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _searchController,
                            onSubmitted: _search,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Search ingredient database...'.tr(),
                              hintStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.4),
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: Colors.white54,
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Send'.tr(),
                                icon: const Icon(Icons.send_rounded),
                                color: _accent,
                                onPressed: () {
                                  HapticService.selection();
                                  _search(_searchController.text);
                                },
                              ),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: _accent,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _buildIngredientsSummary(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: CyraSectionHeader(
                      title: 'INGREDIENTS SEARCH'.tr(),
                      accent: _accent,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (_isSearching)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: CyraSkeletonList(
                        count: 4,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  )
                else if (_searchResults.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: CyraEmptyState(
                        icon: Icons.search_rounded,
                        title: 'Search the database'.tr(),
                        message:
                            'Find ingredients and add them with an exact amount.'
                                .tr(),
                        accent: _accent,
                        compact: true,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList.builder(
                      itemCount: _searchResults.length,
                      itemBuilder: (context, i) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _buildSearchTile(_searchResults[i]),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            ),
      bottomNavigationBar: _isLoading
          ? null
          : ClipRRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xCC09111D),
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 1,
                      ),
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    12 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: CyraButton(
                    label: 'Save recipe'.tr(),
                    icon: Icons.save_rounded,
                    variant: CyraButtonVariant.primary,
                    accent: _accent,
                    expand: true,
                    loading: _isSaving,
                    onPressed: _isSaving ? null : _saveRecipe,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildIngredientsSummary() {
    final totalAmount = _ingredients.fold<double>(
      0,
      (sum, item) => sum + item.amount,
    );
    final totalCalories = _ingredients.fold<double>(
      0,
      (sum, item) => sum + (item.food.calories * item.amount / 100),
    );

    return CyraCard(
      radius: 24,
      elevation: CyraElevation.e1,
      glow: _ingredients.isNotEmpty ? _accent.withValues(alpha: 0.2) : null,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CyraSectionHeader(
            title: 'Recipe composition'.tr(),
            accent: _accent,
            padding: const EdgeInsets.only(bottom: 14),
          ),
          if (_ingredients.isEmpty)
            Text(
              'Add ingredients with an exact amount so this can be logged fast later.'
                  .tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 13,
                height: 1.4,
              ),
            )
          else ...[
            Row(
              children: [
                _metric(_ingredients.length.toString(), 'items'.tr()),
                _metric(
                  '${totalAmount.toStringAsFixed(0)} $_unit',
                  'total'.tr(),
                ),
                _metric(totalCalories.toStringAsFixed(0), 'kcal'.tr()),
              ],
            ),
            const SizedBox(height: 14),
            ..._ingredients.asMap().entries.map((entry) {
              final index = entry.key;
              final ingredient = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CyraListTile(
                  title: ingredient.food.name,
                  subtitle:
                      '${ingredient.amount.toStringAsFixed(0)} ${ingredient.food.servingUnit ?? _unit}',
                  accent: _accent,
                  trailing: IconButton(
                    tooltip: 'Remove'.tr(),
                    icon: const Icon(Icons.close_rounded),
                    color: Colors.white60,
                    onPressed: () {
                      HapticService.selection();
                      setState(() => _ingredients.removeAt(index));
                    },
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _metric(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: _accent,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchTile(Food food) {
    return CyraListTile(
      title: food.name,
      subtitle:
          '${food.calories.toStringAsFixed(0)} kcal / 100${food.servingUnit ?? _unit}',
      icon: Icons.eco_rounded,
      accent: _accent,
      trailing: const Icon(Icons.add_circle_rounded, color: _accent, size: 24),
      onTap: () {
        HapticService.selection();
        _addIngredient(food);
      },
    );
  }
}
