import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../data/nutrition_recipe_catalog.dart';
import '../../models/nutrition_models.dart';
import '../../models/nutrition_recipe_models.dart';
import '../../services/haptic_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../widgets/cyra/cyra.dart';
import 'add_food_screen.dart';

class RecipeHubScreen extends StatefulWidget {
  final DateTime selectedDate;

  const RecipeHubScreen({super.key, required this.selectedDate});

  @override
  State<RecipeHubScreen> createState() => _RecipeHubScreenState();
}

class _RecipeHubScreenState extends State<RecipeHubScreen> {
  static const List<String> _focusTokens = [
    'chicken',
    'rice',
    'oats',
    'pasta',
    'sweet',
    'vegetarian',
    'salmon',
    'portable',
    'banana',
    'berry',
  ];

  late NutritionService _nutritionService;
  late final TextEditingController _searchController;
  Timer? _searchDebounce;
  List<CookbookRecipe>? _cachedFilteredRecipes;
  String _cachedFilterKey = '';
  bool _isLoading = true;
  String _query = '';
  RecipeCourse? _selectedCourse;
  final Set<RecipeGoal> _selectedGoals = <RecipeGoal>{};
  RecipeTimeFilter _selectedTime = RecipeTimeFilter.any;
  final Set<String> _selectedFocusTokens = <String>{};
  RecipeSortOption _selectedSort = RecipeSortOption.bestMatch;
  Set<String> _libraryIds = <String>{};

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _init();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _nutritionService = NutritionService(prefs);
    await _reloadLibrary();
    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  Future<void> _reloadLibrary() async {
    final library = await _nutritionService.getPersonalLibrary(
      category: NutritionCategory.meal,
    );
    _libraryIds = library.map((food) => food.id).toSet();
  }

  List<CookbookRecipe> get _filteredRecipes {
    final goalsKey = (_selectedGoals.map((g) => g.index).toList()..sort()).join(
      ',',
    );
    final tokensKey = (_selectedFocusTokens.toList()..sort()).join(',');
    final filterKey =
        '$_query|${_selectedCourse?.index ?? -1}|$goalsKey|${_selectedTime.index}|$tokensKey|${_selectedSort.index}';
    if (_cachedFilteredRecipes != null && _cachedFilterKey == filterKey) {
      return _cachedFilteredRecipes!;
    }

    final filtered = nutritionRecipeCatalog.where((recipe) {
      final matchesCourse =
          _selectedCourse == null || recipe.course == _selectedCourse;
      final matchesGoals = recipe.matchesGoals(_selectedGoals);
      final matchesTime = _selectedTime.matches(recipe.minutes);
      final matchesQuery = recipe.matchesQuery(_query);
      final matchesFocus = recipe.matchesFocusTokens(_selectedFocusTokens);
      return matchesCourse &&
          matchesGoals &&
          matchesTime &&
          matchesQuery &&
          matchesFocus;
    }).toList();

    if (_selectedSort == RecipeSortOption.bestMatch) {
      final scores = <String, int>{
        for (final recipe in filtered) recipe.id: recipe.searchScore(_query),
      };
      filtered.sort((a, b) {
        final scoreDiff = (scores[b.id] ?? 0) - (scores[a.id] ?? 0);
        if (scoreDiff != 0) return scoreDiff;
        final proteinDiff = b.proteinPerServing.compareTo(a.proteinPerServing);
        if (proteinDiff != 0) return proteinDiff;
        return a.minutes.compareTo(b.minutes);
      });
    } else {
      filtered.sort((a, b) {
        switch (_selectedSort) {
          case RecipeSortOption.bestMatch:
            return 0;
          case RecipeSortOption.fastest:
            return a.minutes.compareTo(b.minutes);
          case RecipeSortOption.highestProtein:
            return b.proteinPerServing.compareTo(a.proteinPerServing);
          case RecipeSortOption.lowestCalories:
            return a.caloriesPerServing.compareTo(b.caloriesPerServing);
          case RecipeSortOption.fewestIngredients:
            return a.ingredients.length.compareTo(b.ingredients.length);
        }
      });
    }

    _cachedFilterKey = filterKey;
    _cachedFilteredRecipes = filtered;
    return filtered;
  }

  void _onRecipeSearchChanged(String value) {
    _searchDebounce?.cancel();
    if (value.isEmpty) {
      setState(() => _query = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() => _query = value);
    });
  }

  int get _activeFilterCount =>
      (_selectedCourse == null ? 0 : 1) +
      (_selectedTime == RecipeTimeFilter.any ? 0 : 1) +
      _selectedGoals.length +
      _selectedFocusTokens.length +
      (_selectedSort == RecipeSortOption.bestMatch ? 0 : 1);

  void _toggleGoal(RecipeGoal goal) {
    setState(() {
      if (_selectedGoals.contains(goal)) {
        _selectedGoals.remove(goal);
      } else {
        _selectedGoals.add(goal);
      }
    });
  }

  void _toggleFocusToken(String token) {
    setState(() {
      if (_selectedFocusTokens.contains(token)) {
        _selectedFocusTokens.remove(token);
      } else {
        _selectedFocusTokens.add(token);
      }
    });
  }

  void _resetFilters() {
    setState(() {
      _selectedCourse = null;
      _selectedGoals.clear();
      _selectedTime = RecipeTimeFilter.any;
      _selectedFocusTokens.clear();
      _selectedSort = RecipeSortOption.bestMatch;
      _searchDebounce?.cancel();
      _query = '';
      _searchController.clear();
    });
    final restoredCount = _filteredRecipes.length;
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        'Filters cleared: {count} shown'.trWith({
          'count': '{n} recipe|{n} recipes|{n} recipes'.trPlural(
            restoredCount,
            context,
          ),
        }, context),
      ),
    );
  }

  Future<void> _saveRecipePortion(CookbookRecipe recipe) async {
    final portionFood = recipe.toFoodPortion();
    await _nutritionService.saveCustomFood(portionFood);
    await _nutritionService.addToPersonalLibrary(portionFood);
    await _reloadLibrary();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${recipe.localizedName} ${'was saved to Library as 1 serving.'.tr()}',
        ),
      ),
    );
  }

  Future<void> _logRecipeNow(CookbookRecipe recipe) async {
    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/add_food_screen',
        title: 'Add Food',
        builder: (_) => AddFoodScreen(
          initialFood: recipe.toFoodPortion(),
          initialMealType: recipe.course.defaultMealType,
          selectedDate: widget.selectedDate,
          category: NutritionCategory.meal,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredRecipes;
    return CyraScaffold(
      routeTitle: 'Recipe Hub',
      body: _isLoading
          ? const SafeArea(child: CyraSkeletonList(count: 5))
          : CustomScrollView(
              physics: AppMotion.bouncingScroll,
              slivers: [
                CyraSliverNavigationBar(
                  largeTitle: 'Fitness Cookbook'.tr(),
                  eyebrow: 'NUTRITION & PERFORMANCE',
                  actions: [
                    if (_activeFilterCount > 0)
                      CyraButton(
                        label: 'Clear'.tr(),
                        variant: CyraButtonVariant.ghost,
                        compact: true,
                        onPressed: _resetFilters,
                      ),
                  ],
                ),
                SliverToBoxAdapter(child: _buildHero()),
                SliverToBoxAdapter(child: _buildSearchBar()),
                SliverToBoxAdapter(child: _buildFilterStrip()),
                if (filtered.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildEmptyState(),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                    sliver: SliverList.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final recipe = filtered[index];
                        return _RecipeCard(
                          recipe: recipe,
                          isSaved: _libraryIds.contains(
                            recipe.toFoodPortion().id,
                          ),
                          onTap: () =>
                              Navigator.push(
                                context,
                                cyraPageRoute(
                                  routeName: '/recipe_detail_screen',
                                  title: 'Recipe Detail',
                                  builder: (_) => RecipeDetailScreen(
                                    recipe: recipe,
                                    selectedDate: widget.selectedDate,
                                    isSaved: _libraryIds.contains(
                                      recipe.toFoodPortion().id,
                                    ),
                                    onSavePortion: () =>
                                        _saveRecipePortion(recipe),
                                  ),
                                ),
                              ).then((_) async {
                                await _reloadLibrary();
                                if (mounted) setState(() {});
                              }),
                          onSave: () => _saveRecipePortion(recipe),
                          onLogNow: () => _logRecipeNow(recipe),
                        );
                      },
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildHero() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              'Build meals that are actually good.'.tr(),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pick breakfast, snack, lunch, dinner, dessert or workout meals, narrow it down by goal and time, then save 1 serving straight to Library.'
                .tr(),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              height: 1.4,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CyraMetricPill(
                value: '${_filteredRecipes.length}',
                unit: 'Recipes'.tr(),
                icon: Icons.restaurant_menu_rounded,
                accent: const Color(0xFFFF9F0A),
                compact: true,
              ),
              CyraMetricPill(
                value: '${_libraryIds.length}',
                unit: 'Saved'.tr(),
                icon: Icons.bookmark_rounded,
                accent: AppTheme.accessibleBlue,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: CyraTextField(
        controller: _searchController,
        onChanged: _onRecipeSearchChanged,
        labelText: 'Search chicken, oats, sweet, pasta...'.tr(),
        hintText: 'Search chicken, oats, sweet, pasta...'.tr(),
        prefixIcon: Icons.search,
        accent: const Color(0xFFFF9F0A),
      ),
    );
  }

  Widget _buildChip({
    required Widget label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return FilterChip(
      label: label,
      selected: selected,
      onSelected: (value) {
        HapticService.selection();
        onSelected(value);
      },
      backgroundColor: AppTheme.shellSurface,
      selectedColor: const Color(0xFFFF9F0A).withValues(alpha: 0.16),
      checkmarkColor: AppTheme.accessibleAmber,
      side: BorderSide(
        color: selected
            ? const Color(0xFFFF9F0A).withValues(alpha: 0.5)
            : AppTheme.shellBorder,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: TextStyle(
        color: selected ? AppTheme.shellText : AppTheme.shellMuted,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }

  Widget _buildFilterStrip() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  '${_filteredRecipes.length} ${'recipes'.tr()}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.shellText,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const Spacer(),
              if (_activeFilterCount > 0)
                TextButton.icon(
                  onPressed: () {
                    HapticService.selection();
                    _resetFilters();
                  },
                  icon: const Icon(
                    Icons.filter_alt_off,
                    color: AppTheme.accessibleAmber,
                  ),
                  label: Text(
                    'Clear filters'.tr(),
                    style: const TextStyle(color: AppTheme.accessibleAmber),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildChip(
                  label: Text('All types'.tr()),
                  selected: _selectedCourse == null,
                  onSelected: (_) => setState(() => _selectedCourse = null),
                ),
                const SizedBox(width: 8),
                ...RecipeCourse.values.map(
                  (course) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildChip(
                      label: Text(course.displayName),
                      selected: _selectedCourse == course,
                      onSelected: (_) =>
                          setState(() => _selectedCourse = course),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: RecipeGoal.values
                .where((goal) => goal != RecipeGoal.all)
                .map(
                  (goal) => _buildChip(
                    label: Text(goal.displayName),
                    selected: _selectedGoals.contains(goal),
                    onSelected: (_) => _toggleGoal(goal),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _focusTokens
                .map(
                  (token) => _buildChip(
                    label: Text(token.tr()),
                    selected: _selectedFocusTokens.contains(token),
                    onSelected: (_) => _toggleFocusToken(token),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          _buildFilterPillRow<RecipeTimeFilter>(
            label: 'Time'.tr().toUpperCase(),
            values: RecipeTimeFilter.values,
            selected: _selectedTime,
            labelOf: (v) => v.displayName,
            onSelected: (v) => setState(() => _selectedTime = v),
          ),
          const SizedBox(height: 8),
          _buildFilterPillRow<RecipeSortOption>(
            label: 'Sort'.tr().toUpperCase(),
            values: RecipeSortOption.values,
            selected: _selectedSort,
            labelOf: (v) => v.displayName,
            onSelected: (v) {
              setState(() => _selectedSort = v);
              unawaited(
                AccessibilityAnnouncer.announce(
                  context,
                  'Sorted by {sort}'.trWith({'sort': v.displayName}, context),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPillRow<T>({
    required String label,
    required List<T> values,
    required T selected,
    required String Function(T) labelOf,
    required ValueChanged<T> onSelected,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    for (var index = 0; index < values.length; index++) ...[
                      if (index > 0) const SizedBox(width: 6),
                      Builder(
                        builder: (context) {
                          final item = values[index];
                          final isActive = item == selected;
                          return CyraFocusableTap(
                            selected: isActive,
                            inMutuallyExclusiveGroup: true,
                            onTap: () {
                              if (isActive) return;
                              HapticService.selection();
                              onSelected(item);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isActive
                                    ? const Color(
                                        0xFFFF9F0A,
                                      ).withValues(alpha: 0.16)
                                    : AppTheme.shellSurface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isActive
                                      ? AppTheme.resolveLightForeground(
                                          const Color(0xFFFF9F0A),
                                          AppTheme.shellBackground,
                                          minRatio: 3.0,
                                        )
                                      : AppTheme.shellBorder,
                                  width: isActive ? 1.1 : 0.8,
                                ),
                              ),
                              child: Text(
                                labelOf(item),
                                style: TextStyle(
                                  color: isActive
                                      ? AppTheme.resolveLightForeground(
                                          const Color(0xFFFF9F0A),
                                          AppTheme.shellBackground,
                                          tintAlpha: 0.16,
                                          minRatio: 4.5,
                                        )
                                      : AppTheme.shellText,
                                  fontSize: 12,
                                  fontWeight: isActive
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Semantics(
      liveRegion: true,
      child: CyraEmptyState(
        icon: Icons.menu_book_rounded,
        title: 'No recipes match'.tr(),
        message:
            'Try a different category, a softer goal filter or a shorter search.'
                .tr(),
        accent: const Color(0xFFFF9F0A),
      ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  final CookbookRecipe recipe;
  final bool isSaved;
  final VoidCallback onTap;
  final VoidCallback onSave;
  final VoidCallback onLogNow;

  const _RecipeCard({
    required this.recipe,
    required this.isSaved,
    required this.onTap,
    required this.onSave,
    required this.onLogNow,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CyraFocusableTap(
              useMaterialInk: true,
              expand: true,
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                HapticService.selection();
                onTap();
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _RecipeImage(
                          assetPath: recipe.resolvedImageAssetPath,
                          width: 110,
                          height: 110,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              recipe.localizedName,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                                color: AppTheme.shellText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              recipe.localizedSubtitle,
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 12.5,
                                height: 1.3,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  recipe.course.icon,
                                  size: 14,
                                  color: AppTheme.resolveLightForeground(
                                    const Color(0xFFFF9F0A),
                                    AppTheme.shellSurface,
                                    minRatio: 3.0,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  recipe.course.displayName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    color: AppTheme.accessibleAmber,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '{minutes} min • {kcal} kcal • {protein} g protein'
                                  .trWith({
                                    'minutes': recipe.minutes,
                                    'kcal': recipe.caloriesPerServing.round(),
                                    'protein': recipe.proteinPerServing
                                        .toStringAsFixed(0),
                                  }),
                              style: const TextStyle(
                                color: AppTheme.shellText,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isSaved)
                        const Icon(
                          Icons.bookmark,
                          color: AppTheme.accessibleAmber,
                          size: 20,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _miniStat(
                        '{grams} g carbs'.trWith({
                          'grams': recipe.carbsPerServing.toStringAsFixed(0),
                        }),
                      ),
                      _miniStat(
                        '{grams} g fat'.trWith({
                          'grams': recipe.fatPerServing.toStringAsFixed(0),
                        }),
                      ),
                      _miniStat(
                        '{grams} g portion'.trWith({
                          'grams': recipe.servingWeight.toStringAsFixed(0),
                        }),
                      ),
                      _miniStat(
                        '{count} ingredients'.trWith({
                          'count': '${recipe.ingredients.length}',
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: recipe.goals
                        .where((goal) => goal != RecipeGoal.all)
                        .take(3)
                        .map(
                          (goal) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.shellBackground,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppTheme.shellBorder,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              goal.displayName,
                              style: const TextStyle(
                                color: AppTheme.shellText,
                                fontWeight: FontWeight.w600,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: CyraButton(
                    label: isSaved ? 'Saved'.tr() : 'Save 1 serving'.tr(),
                    icon: isSaved ? Icons.check : Icons.bookmark_add_outlined,
                    variant: CyraButtonVariant.secondary,
                    compact: true,
                    expand: true,
                    onPressed: onSave,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CyraButton(
                    label: 'Eat now'.tr(),
                    icon: Icons.restaurant,
                    variant: CyraButtonVariant.primary,
                    accent: const Color(0xFFFF9F0A),
                    compact: true,
                    expand: true,
                    onPressed: onLogNow,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.shellBorder, width: 0.8),
      ),
      child: Text(
        value,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
          color: AppTheme.shellText,
          fontFeatures: [ui.FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class RecipeDetailScreen extends StatelessWidget {
  final CookbookRecipe recipe;
  final DateTime selectedDate;
  final bool isSaved;
  final Future<void> Function() onSavePortion;

  const RecipeDetailScreen({
    super.key,
    required this.recipe,
    required this.selectedDate,
    required this.isSaved,
    required this.onSavePortion,
  });

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Recipe Hub',
      bottomNavigationBar: _buildDetailBottomBar(context),
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: recipe.localizedName,
            eyebrow: recipe.course.displayName.toUpperCase(),
            actions: [
              if (isSaved)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.bookmark, color: AppTheme.accessibleAmber),
                ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate.fixed([
                CyraCard(
                  radius: 28,
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(28),
                          topRight: Radius.circular(28),
                        ),
                        child: _RecipeImage(
                          assetPath: recipe.resolvedImageAssetPath,
                          width: double.infinity,
                          height: 240,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              recipe.localizedSubtitle,
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                height: 1.35,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _detailChip(recipe.course.displayName),
                                _detailChip('${recipe.minutes} min'),
                                _detailChip(
                                  '{count} servings'.trWith({
                                    'count': '${recipe.servings}',
                                  }),
                                ),
                                _detailChip(
                                  '{kcal} kcal / serving'.trWith({
                                    'kcal':
                                        '${recipe.caloriesPerServing.round()}',
                                  }),
                                ),
                                _detailChip(
                                  '{grams} g protein'.trWith({
                                    'grams': recipe.proteinPerServing
                                        .toStringAsFixed(0),
                                  }),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFFFF9F0A,
                                ).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: const Color(
                                    0xFFFF9F0A,
                                  ).withValues(alpha: 0.2),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Library connection'.tr(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.accessibleAmber,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    isSaved
                                        ? 'This recipe is already stored in Library as 1 serving. From there the user can log it straight into the day.'
                                              .tr()
                                        : 'Save 1 serving to Library and it becomes a quick-log meal with all nutrition values pre-filled.'
                                              .tr(),
                                    style: const TextStyle(
                                      color: AppTheme.shellText,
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
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'Nutrition'.tr(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Per serving'.tr(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.shellText,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _nutritionBox(
                            'Calories'.tr(),
                            '${recipe.caloriesPerServing.round()} kcal',
                          ),
                          _nutritionBox(
                            'Protein'.tr(),
                            '${recipe.proteinPerServing.toStringAsFixed(1)} g',
                          ),
                          _nutritionBox(
                            'Carbs'.tr(),
                            '${recipe.carbsPerServing.toStringAsFixed(1)} g',
                          ),
                          _nutritionBox(
                            'Fat'.tr(),
                            '${recipe.fatPerServing.toStringAsFixed(1)} g',
                          ),
                          _nutritionBox(
                            'Serving size'.tr(),
                            '${recipe.servingWeight.toStringAsFixed(0)} g',
                          ),
                          _nutritionBox(
                            'Ingredients'.tr(),
                            '{count} items'.trWith({
                              'count': '${recipe.ingredients.length}',
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Whole recipe'.tr(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.shellText,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _nutritionBox(
                            'Calories'.tr(),
                            '${recipe.totalCalories.round()} kcal',
                          ),
                          _nutritionBox(
                            'Protein'.tr(),
                            '${recipe.totalProtein.toStringAsFixed(1)} g',
                          ),
                          _nutritionBox(
                            'Carbs'.tr(),
                            '${recipe.totalCarbs.toStringAsFixed(1)} g',
                          ),
                          _nutritionBox(
                            'Fat'.tr(),
                            '${recipe.totalFat.toStringAsFixed(1)} g',
                          ),
                          _nutritionBox(
                            'Recipe weight'.tr(),
                            '${recipe.totalWeight.toStringAsFixed(0)} g',
                          ),
                          _nutritionBox(
                            'Portions'.tr(),
                            '{count} servings'.trWith({
                              'count': '${recipe.servings}',
                            }),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'Ingredients'.tr(),
                  child: Column(
                    children: recipe.ingredients
                        .map(
                          (ingredient) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  margin: const EdgeInsets.only(top: 6),
                                  decoration: const BoxDecoration(
                                    color: AppTheme.accessibleAmber,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${ingredient.displayAmount} • ${ingredient.food.name}',
                                    style: const TextStyle(
                                      height: 1.35,
                                      color: AppTheme.shellText,
                                      fontFeatures: [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'Procedure'.tr(),
                  child: Column(
                    children: recipe.detailedSteps.asMap().entries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: AppTheme.accessibleAmber,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${entry.key + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                entry.value,
                                style: const TextStyle(
                                  height: 1.4,
                                  color: AppTheme.shellText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'Why this works'.tr(),
                  child: Text(
                    recipe.localizedFinish,
                    style: const TextStyle(
                      height: 1.45,
                      color: AppTheme.shellText,
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailBottomBar(BuildContext context) {
    return ClipRRect(
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.shellSurface.withValues(alpha: 0.92),
          border: const Border(
            top: BorderSide(color: AppTheme.shellBorder, width: 0.8),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          12 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Row(
          children: [
            Expanded(
              child: CyraButton(
                label: isSaved
                    ? 'Already in Library'.tr()
                    : 'Save 1 serving'.tr(),
                icon: isSaved
                    ? Icons.check_circle
                    : Icons.bookmark_add_outlined,
                variant: CyraButtonVariant.secondary,
                expand: true,
                onPressed: isSaved
                    ? null
                    : () async {
                        await onSavePortion();
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CyraButton(
                label: 'Eat now'.tr(),
                icon: Icons.add_circle_outline,
                variant: CyraButtonVariant.primary,
                accent: const Color(0xFFFF9F0A),
                expand: true,
                onPressed: () async {
                  await Navigator.push(
                    context,
                    cyraPageRoute(
                      routeName: '/add_food_screen',
                      title: 'Add Food',
                      builder: (_) => AddFoodScreen(
                        initialFood: recipe.toFoodPortion(),
                        initialMealType: recipe.course.defaultMealType,
                        selectedDate: selectedDate,
                        category: NutritionCategory.meal,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppTheme.shellText,
          fontWeight: FontWeight.w600,
          fontFeatures: [ui.FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _nutritionBox(String label, String value) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppTheme.shellText,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: AppTheme.shellMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _RecipeImage extends StatelessWidget {
  final String assetPath;
  final double width;
  final double height;

  const _RecipeImage({
    required this.assetPath,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final int? targetCacheWidth = (width.isFinite && width > 0)
        ? (width * dpr).round()
        : null;
    final int? targetCacheHeight = (height.isFinite && height > 0)
        ? (height * dpr).round()
        : null;

    return RepaintBoundary(
      child: Image.asset(
        assetPath,
        width: width,
        height: height,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.low,
        cacheWidth: targetCacheWidth,
        cacheHeight: targetCacheHeight,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: width,
            height: height,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.restaurant_menu_rounded,
              color: Colors.white,
              size: 40,
            ),
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      radius: 28,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.shellText,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
