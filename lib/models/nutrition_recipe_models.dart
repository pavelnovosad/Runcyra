import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import 'nutrition_models.dart';

enum RecipeCourse {
  breakfast,
  snack,
  lunch,
  dinner,
  dessert,
  preWorkout,
  postWorkout;

  String get displayName {
    switch (this) {
      case RecipeCourse.breakfast:
        return 'Breakfast'.tr();
      case RecipeCourse.snack:
        return 'Snack'.tr();
      case RecipeCourse.lunch:
        return 'Lunch'.tr();
      case RecipeCourse.dinner:
        return 'Dinner'.tr();
      case RecipeCourse.dessert:
        return 'Dessert / Buchta'.tr();
      case RecipeCourse.preWorkout:
        return 'Pre-workout'.tr();
      case RecipeCourse.postWorkout:
        return 'Post-workout'.tr();
    }
  }

  IconData get icon {
    switch (this) {
      case RecipeCourse.breakfast:
        return Icons.sunny;
      case RecipeCourse.snack:
        return Icons.apple;
      case RecipeCourse.lunch:
        return Icons.lunch_dining;
      case RecipeCourse.dinner:
        return Icons.dinner_dining;
      case RecipeCourse.dessert:
        return Icons.cake_outlined;
      case RecipeCourse.preWorkout:
        return Icons.directions_run;
      case RecipeCourse.postWorkout:
        return Icons.bolt;
    }
  }

  MealType get defaultMealType {
    switch (this) {
      case RecipeCourse.breakfast:
        return MealType.breakfast;
      case RecipeCourse.snack:
      case RecipeCourse.dessert:
        return MealType.snack;
      case RecipeCourse.lunch:
        return MealType.lunch;
      case RecipeCourse.dinner:
        return MealType.dinner;
      case RecipeCourse.preWorkout:
        return MealType.preWorkout;
      case RecipeCourse.postWorkout:
        return MealType.postWorkout;
    }
  }
}

enum RecipeGoal {
  all,
  highProtein,
  quick,
  mealPrep,
  lowCalorie,
  vegetarian,
  sweet,
  recovery,
  comfortFood;

  String get displayName {
    switch (this) {
      case RecipeGoal.all:
        return 'All'.tr();
      case RecipeGoal.highProtein:
        return 'High protein'.tr();
      case RecipeGoal.quick:
        return 'Quick'.tr();
      case RecipeGoal.mealPrep:
        return 'Meal prep'.tr();
      case RecipeGoal.lowCalorie:
        return 'Lean'.tr();
      case RecipeGoal.vegetarian:
        return 'Vegetarian'.tr();
      case RecipeGoal.sweet:
        return 'Sweet'.tr();
      case RecipeGoal.recovery:
        return 'Recovery'.tr();
      case RecipeGoal.comfortFood:
        return 'Comfort'.tr();
    }
  }
}

enum RecipeTimeFilter {
  any,
  under15,
  under30,
  over30;

  String get displayName {
    switch (this) {
      case RecipeTimeFilter.any:
        return 'Any time'.tr();
      case RecipeTimeFilter.under15:
        return '< 15 min';
      case RecipeTimeFilter.under30:
        return '< 30 min';
      case RecipeTimeFilter.over30:
        return '30+ min';
    }
  }

  bool matches(int minutes) {
    switch (this) {
      case RecipeTimeFilter.any:
        return true;
      case RecipeTimeFilter.under15:
        return minutes <= 15;
      case RecipeTimeFilter.under30:
        return minutes <= 30;
      case RecipeTimeFilter.over30:
        return minutes > 30;
    }
  }
}

enum RecipeSortOption {
  bestMatch,
  fastest,
  highestProtein,
  lowestCalories,
  fewestIngredients;

  String get displayName {
    switch (this) {
      case RecipeSortOption.bestMatch:
        return 'Best match'.tr();
      case RecipeSortOption.fastest:
        return 'Fastest'.tr();
      case RecipeSortOption.highestProtein:
        return 'Most protein'.tr();
      case RecipeSortOption.lowestCalories:
        return 'Lowest kcal'.tr();
      case RecipeSortOption.fewestIngredients:
        return 'Few ingredients'.tr();
    }
  }
}

class CookbookIngredient {
  final Food food;
  final double amount;
  final String displayAmount;

  const CookbookIngredient({
    required this.food,
    required this.amount,
    required this.displayAmount,
  });

  double get calories => (food.calories * amount) / 100;
  double get protein => (food.protein * amount) / 100;
  double get carbs => (food.carbs * amount) / 100;
  double get fat => (food.fat * amount) / 100;

  RecipeIngredient toRecipeIngredient({double divisor = 1}) {
    return RecipeIngredient(food: food, amount: amount / divisor);
  }
}

class CookbookRecipe {
  final String id;
  final String name;
  final String subtitle;
  final String imageAssetPath;
  final RecipeCourse course;
  final int minutes;
  final int servings;
  final List<RecipeGoal> goals;
  final List<String> tags;
  final List<CookbookIngredient> ingredients;
  final List<String> steps;
  final String finish;
  final String bestFor;
  final List<String> chefTips;

  const CookbookRecipe({
    required this.id,
    required this.name,
    required this.subtitle,
    this.imageAssetPath = '',
    required this.course,
    required this.minutes,
    required this.servings,
    required this.goals,
    required this.tags,
    required this.ingredients,
    required this.steps,
    required this.finish,
    this.bestFor = '',
    this.chefTips = const [],
  });

  double get totalWeight =>
      ingredients.fold<double>(0, (sum, ingredient) => sum + ingredient.amount);

  double get totalCalories => ingredients.fold<double>(
    0,
    (sum, ingredient) => sum + ingredient.calories,
  );

  double get totalProtein => ingredients.fold<double>(
    0,
    (sum, ingredient) => sum + ingredient.protein,
  );

  double get totalCarbs =>
      ingredients.fold<double>(0, (sum, ingredient) => sum + ingredient.carbs);

  double get totalFat =>
      ingredients.fold<double>(0, (sum, ingredient) => sum + ingredient.fat);

  double get servingWeight => totalWeight / servings;
  double get caloriesPerServing => totalCalories / servings;
  double get proteinPerServing => totalProtein / servings;
  double get carbsPerServing => totalCarbs / servings;
  double get fatPerServing => totalFat / servings;
  String get resolvedImageAssetPath =>
      imageAssetPath.isNotEmpty ? imageAssetPath : 'assets/recipes/$id.webp';
  String get localizedName => name.tr();
  String get localizedSubtitle => subtitle.tr();
  String get localizedFinish => finish.tr();
  List<String> get localizedTags => tags.map((tag) => tag.tr()).toList();

  List<String> get detailedSteps {
    final lowerSteps = steps.map((step) => step.toLowerCase()).join(' ');
    final usesOven =
        lowerSteps.contains('bake') ||
        lowerSteps.contains('oven') ||
        lowerSteps.contains('roast');
    final usesMicrowave = lowerSteps.contains('microwave');
    final usesBlender =
        lowerSteps.contains('blend') || lowerSteps.contains('blender');
    final usesPan =
        lowerSteps.contains('pan') ||
        lowerSteps.contains('scramble') ||
        lowerSteps.contains('fry') ||
        lowerSteps.contains('sear') ||
        lowerSteps.contains('toast') ||
        lowerSteps.contains('cook');
    final needsChilling =
        lowerSteps.contains('chill') ||
        lowerSteps.contains('freeze') ||
        lowerSteps.contains('cold');

    final intro = switch ((usesOven, usesMicrowave, usesBlender, usesPan)) {
      (true, _, _, _) =>
        'Measure the ingredients first and preheat the oven before you start.',
      (_, true, _, _) =>
        'Measure the ingredients first and use a microwave-safe bowl or mug.',
      (_, _, true, _) =>
        'Measure the ingredients first and get the blender ready.',
      (_, _, _, true) =>
        'Measure the ingredients first and heat a pan or pot if the recipe needs it.',
      _ =>
        'Measure the ingredients first and get your bowl, tray or plate ready.',
    };

    final finishStep = switch ((needsChilling, usesOven, usesBlender)) {
      (true, _, _) =>
        'Let it chill or set fully before serving so the texture comes out right.',
      (_, true, _) =>
        'Check that the center is cooked through, then let it rest briefly before serving.',
      (_, _, true) => 'Blend until smooth, then serve straight away.',
      _ =>
        'Taste, adjust if needed, and serve while the texture is at its best.',
    };

    return [
      intro.tr(),
      ...steps.map((step) => step.tr().trim()),
      finishStep.tr(),
      if (servings > 1)
        'Divide into {servings} servings, about {weight} g each.'.trWith({
          'servings': '$servings',
          'weight': servingWeight.toStringAsFixed(0),
        }),
    ];
  }

  bool matchesGoal(RecipeGoal goal) {
    if (goal == RecipeGoal.all) return true;
    return goals.contains(goal);
  }

  bool matchesGoals(Set<RecipeGoal> selectedGoals) {
    if (selectedGoals.isEmpty) return true;
    return selectedGoals.every(goals.contains);
  }

  bool matchesFocusTokens(Set<String> selectedTokens) {
    if (selectedTokens.isEmpty) return true;
    final haystack = [
      name,
      subtitle,
      ...tags,
      ...ingredients.map((ingredient) => ingredient.food.name),
    ].join(' ').toLowerCase();
    return selectedTokens.every(haystack.contains);
  }

  bool matchesQuery(String query) {
    return searchScore(query) > 0;
  }

  int searchScore(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return 1;

    final nameText = '$name $localizedName'.toLowerCase();
    final subtitleText = '$subtitle $localizedSubtitle'.toLowerCase();
    final tagText = [...tags, ...localizedTags].join(' ').toLowerCase();
    final ingredientText = [
      ...ingredients.map((ingredient) => ingredient.food.name),
      ...ingredients.map((ingredient) => ingredient.food.name.tr()),
    ].join(' ').toLowerCase();
    final courseText = course.displayName.toLowerCase();

    var score = 0;
    if (nameText.contains(normalized)) score += 6;
    if (nameText.startsWith(normalized)) score += 4;
    if (subtitleText.contains(normalized)) score += 3;
    if (tagText.contains(normalized)) score += 3;
    if (ingredientText.contains(normalized)) score += 5;
    if (courseText.contains(normalized)) score += 2;
    return score;
  }

  Food toFoodPortion() {
    final portionWeight = servingWeight;
    final caloriesPer100 = portionWeight <= 0
        ? 0.0
        : (caloriesPerServing / portionWeight) * 100;
    final proteinPer100 = portionWeight <= 0
        ? 0.0
        : (proteinPerServing / portionWeight) * 100;
    final carbsPer100 = portionWeight <= 0
        ? 0.0
        : (carbsPerServing / portionWeight) * 100;
    final fatPer100 = portionWeight <= 0
        ? 0.0
        : (fatPerServing / portionWeight) * 100;

    return Food(
      id: 'cookbook_recipe_$id',
      name: name,
      brand: 'Fitness Cookbook',
      calories: caloriesPer100,
      protein: proteinPer100,
      carbs: carbsPer100,
      fat: fatPer100,
      servingUnit: 'g',
      servingSize: portionWeight,
      quickAddAmount: portionWeight,
      isCustom: true,
      isRecipe: true,
      ingredients: ingredients
          .map(
            (ingredient) =>
                ingredient.toRecipeIngredient(divisor: servings.toDouble()),
          )
          .toList(),
    );
  }
}
