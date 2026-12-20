import 'package:flutter/material.dart';

enum MealType {
  breakfast,
  lunch,
  dinner,
  snack,
  preWorkout,
  postWorkout;

  String get displayName {
    switch (this) {
      case MealType.breakfast:
        return 'Breakfast';
      case MealType.lunch:
        return 'Lunch';
      case MealType.dinner:
        return 'Dinner';
      case MealType.snack:
        return 'Snack';
      case MealType.preWorkout:
        return 'Pre-workout';
      case MealType.postWorkout:
        return 'Post-workout';
    }
  }

  IconData get icon {
    switch (this) {
      case MealType.breakfast:
        return Icons.wb_sunny_outlined;
      case MealType.lunch:
        return Icons.lunch_dining_outlined;
      case MealType.dinner:
        return Icons.dinner_dining_outlined;
      case MealType.snack:
        return Icons.apple_outlined;
      case MealType.preWorkout:
        return Icons.fitness_center_outlined;
      case MealType.postWorkout:
        return Icons.bolt_outlined;
    }
  }
}

/// Returns a time-aware default [MealType] so unspecific meal-logging taps
/// land on the athlete's likely meal slot instead of always [MealType.breakfast].
MealType defaultMealTypeForTime([DateTime? now]) {
  final hour = (now ?? DateTime.now()).hour;
  if (hour < 11) return MealType.breakfast;
  if (hour < 15) return MealType.lunch;
  if (hour < 18) return MealType.snack;
  return MealType.dinner;
}

enum NutritionCategory {
  meal,
  drink,
  supplement;

  String get displayName {
    switch (this) {
      case NutritionCategory.meal:
        return 'Meal';
      case NutritionCategory.drink:
        return 'Drink';
      case NutritionCategory.supplement:
        return 'Supplement';
    }
  }

  String get title {
    switch (this) {
      case NutritionCategory.meal:
        return 'Whole Food / Meal';
      case NutritionCategory.drink:
        return 'Hydration / Drink';
      case NutritionCategory.supplement:
        return 'Supplement';
    }
  }

  String get databaseHint {
    switch (this) {
      case NutritionCategory.meal:
        return 'Search foods, meals, recipes...';
      case NutritionCategory.drink:
        return 'Search water, sports drinks, shakes...';
      case NutritionCategory.supplement:
        return 'Search creatine, magnesium, protein...';
    }
  }

  String get createLabel {
    switch (this) {
      case NutritionCategory.meal:
        return 'Create custom food';
      case NutritionCategory.drink:
        return 'Create custom drink';
      case NutritionCategory.supplement:
        return 'Create custom supplement';
    }
  }

  String get recipeLabel {
    switch (this) {
      case NutritionCategory.meal:
        return 'Create full meal';
      case NutritionCategory.drink:
        return 'Create drink mix';
      case NutritionCategory.supplement:
        return 'Create stack / protocol';
    }
  }

  IconData get icon {
    switch (this) {
      case NutritionCategory.meal:
        return Icons.restaurant;
      case NutritionCategory.drink:
        return Icons.water_drop;
      case NutritionCategory.supplement:
        return Icons.auto_awesome;
    }
  }

  List<Color> get gradient {
    switch (this) {
      case NutritionCategory.meal:
        return const [Color(0xFF2563EB), Color(0xFF06B6D4)];
      case NutritionCategory.drink:
        return const [Color(0xFF0EA5E9), Color(0xFF14B8A6)];
      case NutritionCategory.supplement:
        return const [Color(0xFF7C3AED), Color(0xFFEC4899)];
    }
  }
}

enum SportType {
  endurance,
  strength,
  sprint,
  team;

  String get displayName {
    switch (this) {
      case SportType.endurance:
        return 'Endurance';
      case SportType.strength:
        return 'Strength / Hypertrophy';
      case SportType.sprint:
        return 'Sprint / Power';
      case SportType.team:
        return 'Team Sports';
    }
  }
}

enum TrainingPhase {
  offSeason,
  base,
  build,
  peak,
  competition,
  recovery;

  String get displayName {
    switch (this) {
      case TrainingPhase.offSeason:
        return 'Off-season';
      case TrainingPhase.base:
        return 'Base Phase';
      case TrainingPhase.build:
        return 'Build Phase';
      case TrainingPhase.peak:
        return 'Peak Phase';
      case TrainingPhase.competition:
        return 'Competition Week';
      case TrainingPhase.recovery:
        return 'Recovery / Deload';
    }
  }
}

class RecipeIngredient {
  final Food food;
  final double amount;

  const RecipeIngredient({required this.food, required this.amount});

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      food: Food.fromJson(json['food'] as Map<String, dynamic>),
      amount: (json['amount'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {'food': food.toJson(), 'amount': amount};
  }
}

class Food {
  final String id;
  final String name;
  final String? brand;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final double? fiber;
  final String? servingUnit;
  final double? servingSize;
  final String? barcode;
  final bool isCustom;
  final bool isSupplement;
  final bool isRecipe;
  final double? quickAddAmount;
  final List<RecipeIngredient> ingredients;

  Food({
    required this.id,
    required this.name,
    this.brand,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.fiber,
    this.servingUnit = 'g',
    this.servingSize,
    this.barcode,
    this.isCustom = false,
    this.isSupplement = false,
    this.isRecipe = false,
    this.quickAddAmount,
    this.ingredients = const [],
  });

  NutritionCategory get category {
    if (isSupplement) return NutritionCategory.supplement;
    if ((servingUnit ?? 'g').toLowerCase() == 'ml') {
      return NutritionCategory.drink;
    }
    return NutritionCategory.meal;
  }

  double get defaultAmount =>
      quickAddAmount ??
      servingSize ??
      (category == NutritionCategory.drink ? 250 : 100);

  Food copyWith({
    String? id,
    String? name,
    String? brand,
    double? calories,
    double? protein,
    double? carbs,
    double? fat,
    double? fiber,
    String? servingUnit,
    double? servingSize,
    String? barcode,
    bool? isCustom,
    bool? isSupplement,
    bool? isRecipe,
    double? quickAddAmount,
    List<RecipeIngredient>? ingredients,
  }) {
    return Food(
      id: id ?? this.id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      fiber: fiber ?? this.fiber,
      servingUnit: servingUnit ?? this.servingUnit,
      servingSize: servingSize ?? this.servingSize,
      barcode: barcode ?? this.barcode,
      isCustom: isCustom ?? this.isCustom,
      isSupplement: isSupplement ?? this.isSupplement,
      isRecipe: isRecipe ?? this.isRecipe,
      quickAddAmount: quickAddAmount ?? this.quickAddAmount,
      ingredients: ingredients ?? this.ingredients,
    );
  }

  factory Food.fromJson(Map<String, dynamic> json) {
    final rawIngredients = json['ingredients'] as List<dynamic>?;
    return Food(
      id: json['id'] as String,
      name: json['name'] as String,
      brand: json['brand'] as String?,
      calories: (json['calories'] as num).toDouble(),
      protein: (json['protein'] as num).toDouble(),
      carbs: (json['carbs'] as num).toDouble(),
      fat: (json['fat'] as num).toDouble(),
      fiber: (json['fiber'] as num?)?.toDouble(),
      servingUnit: json['servingUnit'] as String? ?? 'g',
      servingSize: (json['servingSize'] as num?)?.toDouble(),
      barcode: json['barcode'] as String?,
      isCustom: json['isCustom'] as bool? ?? false,
      isSupplement: json['isSupplement'] as bool? ?? false,
      isRecipe: json['isRecipe'] as bool? ?? false,
      quickAddAmount: (json['quickAddAmount'] as num?)?.toDouble(),
      ingredients: rawIngredients == null
          ? const []
          : rawIngredients
                .map(
                  (item) =>
                      RecipeIngredient.fromJson(item as Map<String, dynamic>),
                )
                .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'brand': brand,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'fiber': fiber,
      'servingUnit': servingUnit,
      'servingSize': servingSize,
      'barcode': barcode,
      'isCustom': isCustom,
      'isSupplement': isSupplement,
      'isRecipe': isRecipe,
      'quickAddAmount': quickAddAmount,
      'ingredients': ingredients
          .map((ingredient) => ingredient.toJson())
          .toList(),
    };
  }
}

class FoodEntry {
  final String id;
  final Food food;
  final double amount;
  final DateTime timestamp;
  final MealType mealType;

  FoodEntry({
    required this.id,
    required this.food,
    required this.amount,
    required this.timestamp,
    required this.mealType,
  });

  double get calories => (food.calories * amount) / 100;
  double get protein => (food.protein * amount) / 100;
  double get carbs => (food.carbs * amount) / 100;
  double get fat => (food.fat * amount) / 100;

  factory FoodEntry.fromJson(Map<String, dynamic> json) {
    return FoodEntry(
      id: json['id'] as String,
      food: Food.fromJson(json['food'] as Map<String, dynamic>),
      amount: (json['amount'] as num).toDouble(),
      timestamp: DateTime.parse(json['timestamp'] as String),
      mealType: MealType.values.firstWhere((e) => e.name == json['mealType']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'food': food.toJson(),
      'amount': amount,
      'timestamp': timestamp.toIso8601String(),
      'mealType': mealType.name,
    };
  }
}

class HydrationEntry {
  final String id;
  final double amountMl;
  final DateTime timestamp;

  HydrationEntry({
    required this.id,
    required this.amountMl,
    required this.timestamp,
  });

  factory HydrationEntry.fromJson(Map<String, dynamic> json) => HydrationEntry(
    id: json['id'],
    amountMl: (json['amountMl'] as num).toDouble(),
    timestamp: DateTime.parse(json['timestamp']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'amountMl': amountMl,
    'timestamp': timestamp.toIso8601String(),
  };
}

class SupplementRoutineEntry {
  final String id;
  final String name;
  final String dosage;
  final bool isTaken;
  final DateTime timestamp;
  final String? timeOfDay;

  SupplementRoutineEntry({
    required this.id,
    required this.name,
    required this.dosage,
    this.isTaken = false,
    required this.timestamp,
    this.timeOfDay,
  });

  factory SupplementRoutineEntry.fromJson(Map<String, dynamic> json) =>
      SupplementRoutineEntry(
        id: json['id'],
        name: json['name'],
        dosage: json['dosage'],
        isTaken: json['isTaken'] as bool,
        timestamp: DateTime.parse(json['timestamp']),
        timeOfDay: json['timeOfDay'],
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'dosage': dosage,
    'isTaken': isTaken,
    'timestamp': timestamp.toIso8601String(),
    'timeOfDay': timeOfDay,
  };
}

enum MacroMetric { calories, protein, carbs, fat, water }

class NutritionGoal {
  final MacroMetric metric;
  final double targetValue;
  final bool isActive;

  NutritionGoal({
    required this.metric,
    required this.targetValue,
    this.isActive = true,
  });

  factory NutritionGoal.fromJson(Map<String, dynamic> json) {
    return NutritionGoal(
      metric: MacroMetric.values.firstWhere((e) => e.name == json['metric']),
      targetValue: (json['targetValue'] as num).toDouble(),
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'metric': metric.name,
      'targetValue': targetValue,
      'isActive': isActive,
    };
  }
}

class UserNutritionProfile {
  final String gender;
  final int age;
  final double weightKg;
  final double heightCm;
  final String activityLevel;
  final String goal;
  final SportType sportType;
  final TrainingPhase trainingPhase;

  UserNutritionProfile({
    required this.gender,
    required this.age,
    required this.weightKg,
    required this.heightCm,
    required this.activityLevel,
    required this.goal,
    this.sportType = SportType.endurance,
    this.trainingPhase = TrainingPhase.base,
  });

  Map<String, dynamic> toJson() {
    return {
      'gender': gender,
      'age': age,
      'weightKg': weightKg,
      'heightCm': heightCm,
      'activityLevel': activityLevel,
      'goal': goal,
      'sportType': sportType.name,
      'trainingPhase': trainingPhase.name,
    };
  }

  factory UserNutritionProfile.fromJson(Map<String, dynamic> json) {
    return UserNutritionProfile(
      gender: json['gender'] as String,
      age: json['age'] as int,
      weightKg: (json['weightKg'] as num).toDouble(),
      heightCm: (json['heightCm'] as num).toDouble(),
      activityLevel: json['activityLevel'] as String,
      goal: json['goal'] as String,
      sportType: SportType.values.firstWhere(
        (e) => e.name == (json['sportType'] ?? 'endurance'),
        orElse: () => SportType.endurance,
      ),
      trainingPhase: TrainingPhase.values.firstWhere(
        (e) => e.name == (json['trainingPhase'] ?? 'base'),
        orElse: () => TrainingPhase.base,
      ),
    );
  }
}

class GlucoseReading {
  final String id;
  final double valueMmol;
  final DateTime timestamp;
  final String state; // e.g. 'fasting', 'postprandial', 'exercise'

  const GlucoseReading({
    required this.id,
    required this.valueMmol,
    required this.timestamp,
    required this.state,
  });

  factory GlucoseReading.fromJson(Map<String, dynamic> json) {
    return GlucoseReading(
      id: json['id'] as String? ?? '',
      valueMmol: (json['valueMmol'] as num? ?? 5.5).toDouble(),
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
      state: json['state'] as String? ?? 'fasting',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'valueMmol': valueMmol,
      'timestamp': timestamp.toIso8601String(),
      'state': state,
    };
  }
}
