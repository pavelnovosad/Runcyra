import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:image_picker/image_picker.dart';

import '../../localization/app_strings.dart';
import '../../models/nutrition_models.dart';
import '../../models/user_profile.dart';
import '../../services/haptic_service.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/coach/voice_coach_service.dart';
import '../../services/nutrition/food_api_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/nutrition/smart_food_nlp_parser.dart';
import '../../services/training/ocr/on_device_ocr_service.dart';
import '../../services/training/training_service.dart';
import '../../services/xp_service.dart';
import '../../utils/numeric_form_validators.dart';
import '../../widgets/common/light_surface_accents.dart';
import '../../widgets/cyra/cyra.dart';
import 'barcode_scanner_screen.dart';
import 'custom_food_screen.dart';
import 'recipe_builder_screen.dart';
import 'recipe_hub_screen.dart';

class AddFoodScreen extends StatefulWidget {
  final Food? initialFood;
  final MealType? initialMealType;
  final DateTime selectedDate;
  final NutritionCategory category;
  final int initialTabIndex;

  const AddFoodScreen({
    super.key,
    this.initialFood,
    this.initialMealType,
    required this.selectedDate,
    this.category = NutritionCategory.meal,
    this.initialTabIndex = 0,
  });

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen>
    with SingleTickerProviderStateMixin {
  late NutritionService _nutritionService;
  late FoodApiService _apiService;
  late TabController _tabController;

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _nlpController = TextEditingController();
  final VoiceCoachService _voiceCoach = VoiceCoachService();
  StreamSubscription<String>? _voicePartialSub;
  bool _isVoiceListening = false;

  bool _isLoading = true;
  bool _isSearching = false;
  bool _hasSearchedFood = false;
  int _tabIndex = 0;
  List<Food> _searchResults = [];
  List<Food> _recentItems = [];
  List<Food> _favoriteItems = [];
  List<Food> _personalLibrary = [];
  Set<String> _favoriteIds = const <String>{};
  Set<String> _libraryIds = const <String>{};
  Food? _quickEntrySuggestion;
  MealType _selectedMealType = MealType.breakfast;

  @override
  void initState() {
    super.initState();
    final safeTabIndex = widget.initialTabIndex.clamp(0, 3);
    _tabIndex = safeTabIndex;
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: safeTabIndex,
    );
    _tabController.addListener(_onTabControllerTick);
    _selectedMealType = widget.initialMealType ?? defaultMealTypeForTime();
    _initServices();
  }

  void _onTabControllerTick() {
    if (!_tabController.indexIsChanging && _tabIndex != _tabController.index) {
      setState(() => _tabIndex = _tabController.index);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabControllerTick);
    _tabController.dispose();
    _searchController.dispose();
    _nlpController.dispose();
    _voicePartialSub?.cancel();
    _voiceCoach.dispose();
    super.dispose();
  }

  Future<void> _initServices() async {
    final services = await Future.wait([
      NutritionService.init(),
      FoodApiService.init(),
    ]);
    _nutritionService = services[0] as NutritionService;
    _apiService = services[1] as FoodApiService;
    await _reloadData();

    if (widget.initialFood != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showLogDialog(widget.initialFood!);
      });
    }
  }

  Future<void> _reloadData() async {
    final loaded = await Future.wait<List<Food>>([
      _nutritionService.getRecentFoods(category: widget.category),
      _nutritionService.getFavorites(category: widget.category),
      _nutritionService.getPersonalLibrary(category: widget.category),
    ]);
    if (!mounted) return;
    final recent = loaded[0];
    final favorites = loaded[1];
    final library = loaded[2];
    setState(() {
      _recentItems = recent;
      _favoriteItems = favorites;
      _personalLibrary = library;
      _favoriteIds = favorites.map((item) => item.id).toSet();
      _libraryIds = library.map((item) => item.id).toSet();
      _isLoading = false;
    });
  }

  Future<void> _search(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return;
    setState(() => _isSearching = true);
    final quickEntry = _apiService.buildQuickEntryFromQuery(
      trimmedQuery,
      category: widget.category,
    );
    final results = await _apiService.searchFoods(
      trimmedQuery,
      category: widget.category,
    );
    if (!mounted) return;
    setState(() {
      _searchResults = results;
      _quickEntrySuggestion = quickEntry;
      _isSearching = false;
      _hasSearchedFood = true;
    });
  }

  Future<void> _toggleFavorite(Food food) async {
    await _nutritionService.toggleFavorite(food);
    await _reloadData();
  }

  Future<void> _toggleLibrary(Food food) async {
    final isSaved = _libraryIds.contains(food.id);
    if (isSaved) {
      await _nutritionService.removeFromPersonalLibrary(food.id);
    } else {
      await _nutritionService.addToPersonalLibrary(food);
    }
    await _reloadData();
  }

  Future<void> _saveQuickAmount(Food food, double amount) async {
    final updated = food.copyWith(quickAddAmount: amount);
    await _nutritionService.updateFoodDefaults(updated);
    await _reloadData();
  }

  Future<void> _showLogDialog(Food food) async {
    final amountController = TextEditingController(
      text: _formatAmount(food.defaultAmount),
    );
    final amountFocus = FocusNode();
    String? amountError;
    MealType dialogMealType = _selectedMealType;
    String supplementTiming = 'Anytime';
    final accent = widget.category.gradient.first;

    try {
      await CyraModal.showBottomSheet<void>(
        context: context,
        accent: accent,
        title: food.name,
        subtitle: food.isRecipe
            ? 'Recipe template • quick-log ready'.tr()
            : '${food.brand ?? 'Nutrition database'.tr()} • ${widget.category.displayName}',
        child: StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final parsedAmount = NumericFormValidators.parseDecimal(
              amountController.text,
            );
            final amount = (parsedAmount != null && parsedAmount > 0)
                ? parsedAmount
                : food.defaultAmount;
            final calories = (food.calories * amount) / 100;
            final protein = (food.protein * amount) / 100;
            final carbs = (food.carbs * amount) / 100;
            final fat = (food.fat * amount) / 100;

            String? validateAmount() {
              final err = NumericFormValidators.positiveDecimal(
                amountController.text,
                fieldLabel: 'Amount'.tr(dialogContext),
                unit: food.servingUnit,
                context: dialogContext,
              );
              if (err != null) {
                setDialogState(() => amountError = err);
                NumericFormValidators.reportError(
                  dialogContext,
                  err,
                  focusNode: amountFocus,
                );
              }
              return err;
            }

            return SingleChildScrollView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(dialogContext).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.category == NutritionCategory.meal) ...[
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Meal slot'.tr(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.shellMuted,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    CyraSegmentedControl<MealType>(
                      selectedValue: dialogMealType,
                      accent: accent,
                      height: 40,
                      onChanged: (val) =>
                          setDialogState(() => dialogMealType = val),
                      items: MealType.values.map((type) {
                        return CyraSegmentItem<MealType>(
                          value: type,
                          label: type.displayName,
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (widget.category == NutritionCategory.supplement) ...[
                    Text(
                      'Timing'.tr(),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.shellMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      role: SemanticsRole.radioGroup,
                      container: true,
                      explicitChildNodes: true,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            [
                              'Morning',
                              'Pre-workout',
                              'Post-workout',
                              'Evening',
                              'Anytime',
                            ].map((t) {
                              final isSelected = supplementTiming == t;
                              return CyraFocusableTap(
                                selected: isSelected,
                                checked: isSelected,
                                inMutuallyExclusiveGroup: true,
                                useMaterialInk: true,
                                enforceMinTargetSize: false,
                                onTap: () {
                                  HapticService.selection();
                                  setDialogState(() => supplementTiming = t);
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? accent.withValues(alpha: 0.14)
                                        : AppTheme.shellBackground,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected
                                          ? accent
                                          : AppTheme.shellBorder,
                                    ),
                                  ),
                                  child: Text(
                                    t.tr(),
                                    style: TextStyle(
                                      color: isSelected
                                          ? accent
                                          : AppTheme.shellText,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],

                  // Amount & Presets Container
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.shellBackground,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppTheme.shellBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${_amountFieldLabel()} (${food.servingUnit ?? _defaultUnitForCategory()})',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.shellMuted,
                              ),
                            ),
                            Text(
                              '${_quickAddHelperLabel()}: ${_formatAmount(food.defaultAmount)} ${food.servingUnit ?? _defaultUnitForCategory()}',
                              style: TextStyle(
                                fontSize: 11,
                                color: accent,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: amountController,
                                focusNode: amountFocus,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                style: const TextStyle(
                                  color: AppTheme.shellText,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Amount'.tr(),
                                  errorText: amountError,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  border: InputBorder.none,
                                  hintText: '0',
                                  hintStyle: TextStyle(
                                    color: AppTheme.shellMuted.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                onChanged: (_) => setDialogState(() {
                                  if (amountError != null) amountError = null;
                                }),
                              ),
                            ),
                            Row(
                              children: [
                                _quickAmountPill(
                                  label: '+50',
                                  onTap: () {
                                    HapticService.selection();
                                    final cur =
                                        NumericFormValidators.parseDecimal(
                                          amountController.text,
                                        ) ??
                                        food.defaultAmount;
                                    amountController.text = _formatAmount(
                                      cur + 50,
                                    );
                                    setDialogState(() => amountError = null);
                                  },
                                ),
                                const SizedBox(width: 6),
                                _quickAmountPill(
                                  label: '+100',
                                  onTap: () {
                                    HapticService.selection();
                                    final cur =
                                        NumericFormValidators.parseDecimal(
                                          amountController.text,
                                        ) ??
                                        food.defaultAmount;
                                    amountController.text = _formatAmount(
                                      cur + 100,
                                    );
                                    setDialogState(() => amountError = null);
                                  },
                                ),
                                const SizedBox(width: 6),
                                _quickAmountPill(
                                  label: 'Default'.tr(),
                                  onTap: () {
                                    HapticService.selection();
                                    amountController.text = _formatAmount(
                                      food.defaultAmount,
                                    );
                                    setDialogState(() => amountError = null);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (food.isRecipe && food.ingredients.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Recipe ingredients'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppTheme.shellText,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 100,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.shellBackground,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.shellBorder),
                      ),
                      child: ListView(
                        children: food.ingredients
                            .map(
                              (ingredient) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  '• ${ingredient.food.name} - ${ingredient.amount.toStringAsFixed(0)} ${ingredient.food.servingUnit ?? 'g'}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.shellMuted,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),
                  CyraCard(
                    radius: 18,
                    elevation: CyraElevation.e1,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _macroColumn('kcal', calories, const Color(0xFFF97316)),
                        _macroColumn(
                          'Protein'.tr(),
                          protein,
                          const Color(0xFF38BDF8),
                        ),
                        _macroColumn(
                          'Carbs'.tr(),
                          carbs,
                          const Color(0xFF34D399),
                        ),
                        _macroColumn('Fat'.tr(), fat, const Color(0xFFF43F5E)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: CyraButton(
                          variant: CyraButtonVariant.secondary,
                          label: 'Save quick add'.tr(),
                          icon: Icons.bookmark_add_outlined,
                          onPressed: () async {
                            if (validateAmount() != null) return;
                            final validAmount =
                                NumericFormValidators.parseDecimal(
                                  amountController.text,
                                )!;
                            await _saveQuickAmount(food, validAmount);
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Quick-add amount updated in Library.'.tr(),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CyraButton(
                          variant: CyraButtonVariant.primary,
                          accent: accent,
                          label: _ctaLabel().tr(),
                          icon: Icons.add_circle_outline,
                          onPressed: () async {
                            if (validateAmount() != null) return;
                            final validAmount =
                                NumericFormValidators.parseDecimal(
                                  amountController.text,
                                )!;
                            final parentNavigator = Navigator.of(context);
                            final sheetNavigator = Navigator.of(dialogContext);
                            await _logFood(
                              food,
                              amount: validAmount,
                              mealType: dialogMealType,
                              supplementTiming: supplementTiming,
                            );
                            if (!mounted || !dialogContext.mounted) return;
                            sheetNavigator.pop();
                            parentNavigator.pop();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      );
    } finally {
      amountController.dispose();
      amountFocus.dispose();
    }
  }

  Widget _quickAmountPill({
    required String label,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      useMaterialInk: true,
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.shellBorder),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppTheme.shellText,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Future<void> _quickLogFood(Food food) async {
    HapticService.medium();
    final parentNavigator = Navigator.of(context);
    await _logFood(
      food,
      amount: food.defaultAmount,
      mealType: _selectedMealType,
      supplementTiming: 'Anytime',
    );
    if (!mounted) return;
    parentNavigator.pop(true);
  }

  Future<void> _logFood(
    Food food, {
    required double amount,
    required MealType mealType,
    required String supplementTiming,
  }) async {
    if (widget.category == NutritionCategory.drink) {
      await _nutritionService.addHydration(amount);
      await _nutritionService.registerRecentFood(food);
      if (food.calories > 0) {
        await _nutritionService.saveMealEntry(
          FoodEntry(
            id: DateTime.now().toIso8601String(),
            food: food,
            amount: amount,
            timestamp: widget.selectedDate,
            mealType: MealType.snack,
          ),
        );
      }
    } else if (widget.category == NutritionCategory.supplement) {
      await _nutritionService.addSupplement(
        SupplementRoutineEntry(
          id: DateTime.now().toIso8601String(),
          name: food.name,
          dosage:
              '${amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 1)} ${food.servingUnit ?? 'g'}',
          timestamp: widget.selectedDate,
          timeOfDay: supplementTiming,
        ),
        sourceFood: food,
      );
    } else {
      _selectedMealType = mealType;
      await _nutritionService.saveMealEntry(
        FoodEntry(
          id: DateTime.now().toIso8601String(),
          food: food,
          amount: amount,
          timestamp: widget.selectedDate,
          mealType: mealType,
        ),
      );
    }

    await XpService(
      UserProfileService(),
      TrainingService(),
    ).updateGlobalChallenges(includeNutrition: true);
  }

  Future<void> _openCustomFood() async {
    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/custom_food_screen',
        title: 'Custom Food',
        builder: (_) => CustomFoodScreen(category: widget.category),
      ),
    );
    await _reloadData();
  }

  Future<void> _openRecipeBuilder() async {
    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/barcode_scanner_screen',
        title: 'Barcode Scanner',
        builder: (_) => widget.category == NutritionCategory.meal
            ? RecipeHubScreen(selectedDate: widget.selectedDate)
            : RecipeBuilderScreen(category: widget.category),
      ),
    );
    await _reloadData();
  }

  Future<void> _openScanner() async {
    final food = await Navigator.push<Food?>(
      context,
      cyraPageRoute(
        routeName: '/barcode_scanner_screen',
        title: 'Barcode Scanner',
        builder: (_) => BarcodeScannerScreen(category: widget.category),
      ),
    );
    if (food == null || !mounted) return;
    if (food.category != widget.category &&
        widget.category != NutritionCategory.supplement) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Scanned item looks like {scanned}, but you are in {category}.'
                .trWith({
                  'scanned': food.category.displayName.toLowerCase(),
                  'category': widget.category.displayName.toLowerCase(),
                }),
          ),
        ),
      );
    }
    await _showLogDialog(food);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const CyraScaffold(
        body: SafeArea(child: CyraSkeletonList(count: 6)),
      );
    }

    final accent = widget.category.gradient.first;

    return CyraScaffold(
      routeTitle: 'Add Food',
      extendBodyBehindAppBar: false,
      titleWidget: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          widget.category.title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppTheme.shellText,
          ),
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Scan code'.tr(),
          icon: const Icon(Icons.qr_code_scanner, color: AppTheme.shellText),
          onPressed: _openScanner,
        ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: CyraSegmentedControl<int>(
            selectedValue: _tabIndex,
            accent: accent,
            onChanged: (index) {
              setState(() => _tabIndex = index);
              _tabController.animateTo(index);
            },
            items: [
              CyraSegmentItem(
                value: 0,
                label: 'Search'.tr(),
                icon: Icons.search_rounded,
              ),
              CyraSegmentItem(
                value: 1,
                label: 'Recent'.tr(),
                icon: Icons.history_rounded,
              ),
              CyraSegmentItem(
                value: 2,
                label: 'Favorites'.tr(),
                icon: Icons.favorite_rounded,
              ),
              CyraSegmentItem(
                value: 3,
                label: 'Library'.tr(),
                icon: Icons.bookmark_rounded,
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          _buildActionStrip(),
          _buildVoiceNlpQuickLogBar(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              physics: AppMotion.bouncingScroll,
              children: [
                _buildSearchTab(),
                _buildCollectionTab(
                  _recentItems,
                  emptyLabel: 'No recent {category}s yet.'.trWith({
                    'category': widget.category.displayName.toLowerCase(),
                  }),
                ),
                _buildCollectionTab(
                  _favoriteItems,
                  emptyLabel: 'No favorites saved yet.'.tr(),
                ),
                _buildCollectionTab(
                  _personalLibrary,
                  emptyLabel: 'Library is empty for this category.'.tr(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionStrip() {
    final accent = widget.category.gradient.first;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _actionButton(
              icon: Icons.qr_code_scanner_rounded,
              label: 'Scan'.tr(context),
              accent: accent,
              onTap: _openScanner,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _actionButton(
              icon: Icons.add_circle_outline_rounded,
              label: 'Custom'.tr(context),
              accent: const Color(0xFF38BDF8),
              onTap: _openCustomFood,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _actionButton(
              icon: widget.category == NutritionCategory.meal
                  ? Icons.menu_book_rounded
                  : Icons.blender_rounded,
              label: widget.category == NutritionCategory.meal
                  ? 'Cookbook'.tr(context)
                  : 'Recipe'.tr(context),
              accent: const Color(0xFFFF9F0A),
              onTap: _openRecipeBuilder,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: () {
        HapticService.selection();
        onTap();
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.shellBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.22), width: 0.8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: accent, size: 20),
            const SizedBox(height: 5),
            Text(
              label,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: -0.1,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchTab() {
    final accent = widget.category.gradient.first;
    final quickEntryCard = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: CyraCard(
        elevation: CyraElevation.e0,
        radius: 18,
        onTap: _openCustomFood,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.add_circle_outline, color: accent, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.category.createLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.shellText,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Add your own item to the database and library'.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.shellMuted),
          ],
        ),
      ),
    );
    final recipeCard = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: CyraCard(
        elevation: CyraElevation.e0,
        radius: 18,
        onTap: _openRecipeBuilder,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.format_list_bulleted_add,
                color: Color(0xFF10B981),
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.category == NutritionCategory.meal
                        ? 'Open fitness cookbook'.tr()
                        : widget.category.recipeLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.shellText,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.category == NutritionCategory.meal
                        ? 'Browse popular meals, filter them, save 1 serving to Library and log them fast.'
                              .tr()
                        : 'Build a complete item from ingredients and exact amounts'
                              .tr(),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.shellMuted),
          ],
        ),
      ),
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.shellSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.shellBorder),
            ),
            child: Row(
              children: [
                const SizedBox(width: 14),
                const Icon(
                  Icons.search_rounded,
                  color: AppTheme.shellMuted,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onSubmitted: _search,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      labelText: widget.category.databaseHint,
                      hintText: widget.category.databaseHint,
                      hintStyle: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 13.5,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (context, value, _) {
                    if (value.text.isEmpty) return const SizedBox.shrink();
                    return IconButton(
                      tooltip: 'Clear search'.tr(context),
                      icon: const Icon(
                        Icons.clear_rounded,
                        color: AppTheme.shellMuted,
                        size: 18,
                      ),
                      onPressed: () {
                        final hadResultsOrQuery =
                            _searchController.text.isNotEmpty ||
                            _searchResults.isNotEmpty ||
                            _quickEntrySuggestion != null ||
                            _hasSearchedFood;
                        _searchController.clear();
                        if (_searchResults.isNotEmpty ||
                            _quickEntrySuggestion != null ||
                            _hasSearchedFood) {
                          setState(() {
                            _searchResults = [];
                            _quickEntrySuggestion = null;
                            _hasSearchedFood = false;
                          });
                        }
                        if (hadResultsOrQuery) {
                          AccessibilityAnnouncer.announce(
                            context,
                            'Search cleared'.tr(context),
                          );
                        }
                      },
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Search'.tr(),
                  icon: Icon(
                    Icons.arrow_forward_rounded,
                    color: accent,
                    size: 20,
                  ),
                  onPressed: () => _search(_searchController.text),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
        Semantics(
          liveRegion: true,
          container: true,
          label: (!_isSearching && _hasSearchedFood)
              ? '{n} food|{n} foods|{n} foods'.trPlural(
                  _searchResults.length,
                  context,
                )
              : '',
          child: const SizedBox(width: double.infinity, height: 0),
        ),
        Expanded(
          child: _isSearching
              ? Center(
                  child: Semantics(
                    liveRegion: true,
                    label: 'Searching food'.tr(context),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                      semanticsLabel: 'Searching food'.tr(context),
                    ),
                  ),
                )
              : ListView.builder(
                  physics: AppMotion.bouncingScroll,
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: _searchResults.length + 3,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      final suggestion = _quickEntrySuggestion;
                      if (suggestion == null) return const SizedBox.shrink();
                      return ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _searchController,
                        builder: (context, value, _) {
                          final trimmed = value.text.trim();
                          if (trimmed.isEmpty) return const SizedBox.shrink();
                          return _buildQuickEntryTile(suggestion, trimmed);
                        },
                      );
                    }
                    final resultIndex = index - 1;
                    if (resultIndex < _searchResults.length) {
                      return _buildFoodTile(_searchResults[resultIndex]);
                    }
                    return resultIndex == _searchResults.length
                        ? quickEntryCard
                        : recipeCard;
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildQuickEntryTile(Food food, String query) {
    final accent = widget.category.gradient.first;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: CyraCard(
        elevation: CyraElevation.e2,
        glow: accent.withValues(alpha: 0.2),
        radius: 18,
        onTap: () => _showLogDialog(food),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.20),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.4)),
              ),
              child: Icon(Icons.flash_on_rounded, color: accent, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Use "{query}"'.trWith({'query': query}),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.shellText,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Quick add as {category} even if the exact database item is missing.'
                        .trWith({
                          'category': widget.category.displayName.toLowerCase(),
                        }),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.shellMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildCollectionTab(List<Food> items, {required String emptyLabel}) {
    if (items.isEmpty) {
      return CyraEmptyState(
        icon: widget.category.icon,
        title: emptyLabel,
        accent: widget.category.gradient.first,
      );
    }

    return ListView.builder(
      physics: AppMotion.bouncingScroll,
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 100),
      itemCount: items.length,
      itemBuilder: (context, index) => _buildFoodTile(items[index]),
    );
  }

  Widget _buildFoodTile(Food food) {
    final isFavorite = _favoriteIds.contains(food.id);
    final isInLibrary = _libraryIds.contains(food.id);
    final accent = widget.category.gradient.first;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.shellBorder, width: 0.9),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: CyraFocusableTap(
                  useMaterialInk: true,
                  expand: true,
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    HapticService.selection();
                    _showLogDialog(food);
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.25),
                            width: 0.7,
                          ),
                        ),
                        child: Icon(
                          widget.category.icon,
                          color: accent,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              food.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.shellText,
                                fontSize: 14.5,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _subtitle(food),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 12,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                LightSurfaceAccentPill(
                                  label:
                                      '${food.calories.toStringAsFixed(0)} kcal',
                                  accent: AppTheme.accessibleAmber,
                                  surface: AppTheme.shellSurface,
                                  tintAlpha: 0.12,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  borderRadius: 5,
                                  textStyle: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 5),
                                _buildMicroMacro(
                                  'P',
                                  food.protein,
                                  const Color(0xFFFF6B6B),
                                ),
                                const SizedBox(width: 4),
                                _buildMicroMacro(
                                  'S',
                                  food.carbs,
                                  const Color(0xFF38BDF8),
                                ),
                                const SizedBox(width: 4),
                                _buildMicroMacro(
                                  'T',
                                  food.fat,
                                  AppTheme.accessibleAmber,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Quick add'.tr(),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    icon: Icon(
                      Icons.add_circle_rounded,
                      color: accent,
                      size: 22,
                    ),
                    onPressed: () => _quickLogFood(food),
                  ),
                  Semantics(
                    toggled: isFavorite,
                    child: IconButton(
                      tooltip: 'Favourite'.tr(),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      icon: Icon(
                        isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isFavorite
                            ? const Color(0xFFEF4444)
                            : AppTheme.shellMuted,
                        size: 18,
                      ),
                      onPressed: () {
                        HapticService.light();
                        _toggleFavorite(food);
                      },
                    ),
                  ),
                  Semantics(
                    toggled: isInLibrary,
                    child: IconButton(
                      tooltip: 'Bookmark'.tr(),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      icon: Icon(
                        isInLibrary
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: isInLibrary
                            ? AppTheme.accessibleAmber
                            : AppTheme.shellMuted,
                        size: 18,
                      ),
                      onPressed: () {
                        HapticService.light();
                        _toggleLibrary(food);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMicroMacro(String tag, double value, Color color) {
    return LightSurfaceAccentPill(
      label: '$tag:${value.toStringAsFixed(0)}',
      accent: color,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.10,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
      borderRadius: 4,
      textStyle: const TextStyle(
        fontSize: 9.5,
        fontWeight: FontWeight.w700,
        fontFeatures: [ui.FontFeature.tabularFigures()],
      ),
    );
  }

  Widget _macroColumn(String label, double value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value.toStringAsFixed(label == 'kcal' ? 0 : 1),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: color,
            fontSize: 17,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.shellMuted,
          ),
        ),
      ],
    );
  }

  String _subtitle(Food food) {
    final unit = food.servingUnit ?? _defaultUnitForCategory();
    final baseQuantity = food.servingSize ?? 100;
    final baseLabel = widget.category == NutritionCategory.supplement
        ? '$baseQuantity $unit'
        : '100$unit';
    final base = '${food.calories.toStringAsFixed(0)} kcal / $baseLabel';
    final quick =
        '${_quickAddHelperLabel()}: ${_formatAmount(food.defaultAmount)} $unit';
    if (food.isRecipe && food.ingredients.isNotEmpty) {
      return '$base • ${food.ingredients.length} ingredients • $quick';
    }
    return '$base • $quick';
  }

  String _amountFieldLabel() {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'Amount'.tr();
      case NutritionCategory.drink:
        return 'Volume'.tr();
      case NutritionCategory.supplement:
        return 'Dose'.tr();
    }
  }

  String _quickAddHelperLabel() {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'Library quick-add'.tr();
      case NutritionCategory.drink:
        return 'Default drink size'.tr();
      case NutritionCategory.supplement:
        return 'Default dose'.tr();
    }
  }

  String _defaultUnitForCategory() {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'g';
      case NutritionCategory.drink:
        return 'ml';
      case NutritionCategory.supplement:
        return 'g';
    }
  }

  String _formatAmount(double amount) {
    return amount.truncateToDouble() == amount
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(1);
  }

  String _ctaLabel() {
    switch (widget.category) {
      case NutritionCategory.meal:
        return 'Log meal';
      case NutritionCategory.drink:
        return 'Log drink';
      case NutritionCategory.supplement:
        return 'Add supplement';
    }
  }

  Widget _buildVoiceNlpQuickLogBar() {
    if (widget.category != NutritionCategory.meal) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF34D399).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Photograph a meal or label'.tr(context),
            onPressed: _handlePhotoMealScan,
            icon: const Icon(
              Icons.camera_alt_rounded,
              color: AppTheme.accessibleCyan,
            ),
          ),
          IconButton(
            tooltip: _isVoiceListening
                ? 'Stop voice entry'.tr(context)
                : 'Voice meal entry'.tr(context),
            onPressed: _isVoiceListening
                ? _voiceCoach.stop
                : _handleVoiceFoodDictation,
            icon: Icon(
              _isVoiceListening
                  ? Icons.stop_circle_rounded
                  : Icons.mic_none_rounded,
              color: _isVoiceListening
                  ? AppTheme.danger
                  : AppTheme.accessibleGreen,
            ),
          ),
          Expanded(
            child: TextField(
              controller: _nlpController,
              style: const TextStyle(color: AppTheme.shellText, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Describe meal in natural language',
                hintText: 'e.g. "3 eggs, 2 slices of bread and a banana"...'.tr(
                  context,
                ),
                hintStyle: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
              onSubmitted: _parseAndPreviewMealText,
            ),
          ),
          TextButton(
            onPressed: () => _parseAndPreviewMealText(_nlpController.text),
            child: Text(
              'Recognize'.tr(context),
              style: const TextStyle(
                color: AppTheme.accessibleGreen,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleVoiceFoodDictation() async {
    HapticService.selection();
    await _voicePartialSub?.cancel();
    if (!mounted) return;
    setState(() => _isVoiceListening = true);
    final lang = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
    final speechLocale = switch (lang) {
      'cs' => 'cs_CZ',
      'de' => 'de_DE',
      'es' => 'es_ES',
      _ => 'en_US',
    };
    _voicePartialSub = _voiceCoach.partialResults.listen((partial) {
      if (!mounted) return;
      _nlpController.value = TextEditingValue(
        text: partial,
        selection: TextSelection.collapsed(offset: partial.length),
      );
    });
    String? transcript;
    try {
      transcript = await _voiceCoach.listen(
        localeId: speechLocale,
        customSimulatedTranscript: lang == 'cs'
            ? '3 vejce, 2 krajíce žitného chleba a banán'
            : '3 eggs, 2 slices of rye bread and a banana',
      );
    } finally {
      await _voicePartialSub?.cancel();
      _voicePartialSub = null;
      if (mounted) {
        setState(() => _isVoiceListening = false);
      }
    }
    if (!mounted) return;
    if (transcript != null && transcript.trim().isNotEmpty) {
      _nlpController.text = transcript.trim();
      await _parseAndPreviewMealText(transcript);
    }
  }

  Future<void> _handlePhotoMealScan() async {
    HapticService.selection();
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;

      final ocr = NativeVisionOcrService();
      String recognized = '';
      String? ocrError;
      try {
        recognized = await ocr.recognizeTextFromPath(picked.path);
      } catch (e) {
        recognized = '';
        ocrError = e.toString();
      } finally {
        await ocr.dispose();
      }

      if (!mounted) return;
      final parsed = SmartFoodNlpParser.parse(recognized);
      if (parsed.isNotEmpty) {
        _nlpController.text = recognized;
        await _parseAndPreviewMealText(recognized);
      } else if (ocrError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Text recognition failed — type or dictate the ingredients manually.'
                  .tr(context),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Photo captured — dictate or type the ingredients (e.g. "chicken breast, rice, avocado").'
                  .tr(context),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Camera unavailable: {error}'.trWith({'error': '$e'}, context),
          ),
        ),
      );
    }
  }

  Future<void> _parseAndPreviewMealText(String rawText) async {
    final parsed = SmartFoodNlpParser.parse(rawText);
    if (!mounted) return;
    if (parsed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not recognize the food — try e.g. "2 eggs, oats, banana".'
                .tr(context),
          ),
        ),
      );
      return;
    }

    var items = List<ParsedMealItem>.from(parsed);
    MealType selectedMeal = _selectedMealType;

    await CyraModal.showBottomSheet<void>(
      context: context,
      accent: const Color(0xFF34D399),
      title: 'Quick AI meal log'.tr(context),
      subtitle: 'Review recognized ingredients and add them in one tap'.tr(
        context,
      ),
      child: StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final active = items.where((i) => i.selected).toList();
          final totalKcal = active.fold<double>(0.0, (s, i) => s + i.calories);
          final totalProt = active.fold<double>(0.0, (s, i) => s + i.protein);
          final totalCarbs = active.fold<double>(0.0, (s, i) => s + i.carbs);
          final totalFat = active.fold<double>(0.0, (s, i) => s + i.fat);

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CyraSegmentedControl<MealType>(
                selectedValue: selectedMeal,
                accent: const Color(0xFF34D399),
                height: 38,
                onChanged: (val) => setSheetState(() => selectedMeal = val),
                items: MealType.values
                    .map((t) => CyraSegmentItem(value: t, label: t.displayName))
                    .toList(),
              ),
              const SizedBox(height: 12),
              ...List.generate(items.length, (idx) {
                final item = items[idx];
                return CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: const Color(0xFF34D399),
                  value: item.selected,
                  onChanged: (v) {
                    setSheetState(() {
                      items[idx] = item.copyWith(selected: v ?? false);
                    });
                  },
                  title: Text(
                    '${item.food.name} (${item.amountGramsOrMl.round()} ${item.food.servingUnit ?? 'g'})',
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  subtitle: Text(
                    '${item.calories.round()} kcal • B ${item.protein.round()}g • S ${item.carbs.round()}g • T ${item.fat.round()}g',
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 11.5,
                    ),
                  ),
                );
              }),
              const SizedBox(height: 10),
              Text(
                'Celkem: ${totalKcal.round()} kcal (B ${totalProt.round()}g / S ${totalCarbs.round()}g / T ${totalFat.round()}g)',
                style: const TextStyle(
                  color: AppTheme.accessibleGreen,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              CyraButton(
                variant: CyraButtonVariant.primary,
                accent: AppTheme.accessibleGreen,
                label: 'Add all ({count})'.trWith({
                  'count': '${active.length}',
                }, sheetCtx),
                icon: Icons.check_rounded,
                onPressed: active.isEmpty
                    ? () {}
                    : () async {
                        final baseMicros =
                            DateTime.now().microsecondsSinceEpoch;
                        final batchEntries = [
                          for (var i = 0; i < active.length; i++)
                            FoodEntry(
                              id: '${baseMicros + i}_${active[i].food.id}',
                              food: active[i].food,
                              amount: active[i].amountGramsOrMl,
                              timestamp: widget.selectedDate,
                              mealType: selectedMeal,
                            ),
                        ];
                        await _nutritionService.saveMealEntriesBatch(
                          batchEntries,
                        );
                        await XpService(
                          UserProfileService(),
                          TrainingService(),
                        ).updateGlobalChallenges(includeNutrition: true);
                        if (!mounted || !sheetCtx.mounted) return;
                        Navigator.of(sheetCtx).pop();
                        Navigator.of(context).pop();
                      },
              ),
            ],
          );
        },
      ),
    );
  }
}
