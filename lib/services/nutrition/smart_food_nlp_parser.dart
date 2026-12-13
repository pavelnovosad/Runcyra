import 'dart:math' as math;

import '../../models/nutrition_models.dart';

/// Nutrition catalog item with Central European / athlete micronutrient data per 100g/ml.
class CuratedFoodEntry {
  final String id;
  final String czechName;
  final List<String> aliases;
  final double caloriesPer100;
  final double proteinPer100;
  final double carbsPer100;
  final double fatPer100;
  final double fiberPer100;
  final double defaultUnitGrams;
  final String servingUnit;
  final bool isSupplement;
  // Micronutrients per 100g/ml
  final double ironMgPer100;
  final double magnesiumMgPer100;
  final double sodiumMgPer100;
  final double caffeineMgPer100;

  const CuratedFoodEntry({
    required this.id,
    required this.czechName,
    required this.aliases,
    required this.caloriesPer100,
    required this.proteinPer100,
    required this.carbsPer100,
    required this.fatPer100,
    this.fiberPer100 = 0.0,
    this.defaultUnitGrams = 100.0,
    this.servingUnit = 'g',
    this.isSupplement = false,
    this.ironMgPer100 = 0.0,
    this.magnesiumMgPer100 = 0.0,
    this.sodiumMgPer100 = 0.0,
    this.caffeineMgPer100 = 0.0,
  });

  Food toFood() {
    return Food(
      id: 'nlp_$id',
      name: czechName,
      brand: 'RunCyra CZ Databáze',
      calories: caloriesPer100,
      protein: proteinPer100,
      carbs: carbsPer100,
      fat: fatPer100,
      fiber: fiberPer100,
      servingUnit: servingUnit,
      servingSize: defaultUnitGrams,
      isCustom: true,
      isSupplement: isSupplement,
      quickAddAmount: defaultUnitGrams,
    );
  }
}

/// One parsed item extracted from natural language or voice transcript.
class ParsedMealItem {
  final Food food;
  final double amountGramsOrMl;
  final String rawSegment;
  final double ironMg;
  final double magnesiumMg;
  final double sodiumMg;
  final double caffeineMg;
  final bool selected;

  const ParsedMealItem({
    required this.food,
    required this.amountGramsOrMl,
    required this.rawSegment,
    required this.ironMg,
    required this.magnesiumMg,
    required this.sodiumMg,
    required this.caffeineMg,
    this.selected = true,
  });

  double get calories => (food.calories * amountGramsOrMl) / 100.0;
  double get protein => (food.protein * amountGramsOrMl) / 100.0;
  double get carbs => (food.carbs * amountGramsOrMl) / 100.0;
  double get fat => (food.fat * amountGramsOrMl) / 100.0;

  ParsedMealItem copyWith({double? amountGramsOrMl, bool? selected}) {
    return ParsedMealItem(
      food: food,
      amountGramsOrMl: amountGramsOrMl ?? this.amountGramsOrMl,
      rawSegment: rawSegment,
      ironMg: ironMg,
      magnesiumMg: magnesiumMg,
      sodiumMg: sodiumMg,
      caffeineMg: caffeineMg,
      selected: selected ?? this.selected,
    );
  }
}

/// Offline-first Czech & English NLP meal parser turning natural speech/text into
/// structured [Food] entries with sports micronutrients.
class SmartFoodNlpParser {
  SmartFoodNlpParser._();

  static final RegExp _whitespaceRe = RegExp(r'\s+');

  static const List<CuratedFoodEntry> catalog = [
    CuratedFoodEntry(
      id: 'vejce',
      czechName: 'Vejce slepičí',
      aliases: [
        'vejce',
        'vajicka',
        'vajíčka',
        'egg',
        'eggs',
        'míchaná vejce',
        'volské oko',
      ],
      caloriesPer100: 143,
      proteinPer100: 12.6,
      carbsPer100: 0.7,
      fatPer100: 9.5,
      defaultUnitGrams: 55,
      ironMgPer100: 1.8,
      magnesiumMgPer100: 12,
      sodiumMgPer100: 142,
    ),
    CuratedFoodEntry(
      id: 'zitny_chleb',
      czechName: 'Žitný chléb',
      aliases: [
        'zitny chleb',
        'žitný chléb',
        'chleb',
        'chléb',
        'krajic',
        'toast',
        'rye bread',
        'pecivo',
      ],
      caloriesPer100: 259,
      proteinPer100: 8.5,
      carbsPer100: 48.0,
      fatPer100: 3.3,
      fiberPer100: 5.8,
      defaultUnitGrams: 50,
      ironMgPer100: 2.8,
      magnesiumMgPer100: 40,
      sodiumMgPer100: 520,
    ),
    CuratedFoodEntry(
      id: 'ovesne_vlocky',
      czechName: 'Ovesné vločky',
      aliases: [
        'ovesne vlocky',
        'ovesné vločky',
        'vlocky',
        'kase',
        'ovesna kase',
        'oats',
        'oatmeal',
      ],
      caloriesPer100: 379,
      proteinPer100: 13.2,
      carbsPer100: 67.7,
      fatPer100: 6.5,
      fiberPer100: 10.1,
      defaultUnitGrams: 60,
      ironMgPer100: 4.3,
      magnesiumMgPer100: 138,
      sodiumMgPer100: 6,
    ),
    CuratedFoodEntry(
      id: 'banan',
      czechName: 'Banán',
      aliases: ['banan', 'banán', 'banana', 'banany'],
      caloriesPer100: 89,
      proteinPer100: 1.1,
      carbsPer100: 22.8,
      fatPer100: 0.3,
      fiberPer100: 2.6,
      defaultUnitGrams: 120,
      magnesiumMgPer100: 27,
      sodiumMgPer100: 1,
    ),
    CuratedFoodEntry(
      id: 'tvaroh',
      czechName: 'Tvaroh polotučný',
      aliases: ['tvaroh', 'polotucny tvaroh', 'odtučněný tvaroh', 'quark'],
      caloriesPer100: 95,
      proteinPer100: 12.0,
      carbsPer100: 3.8,
      fatPer100: 3.5,
      defaultUnitGrams: 250,
      magnesiumMgPer100: 11,
      sodiumMgPer100: 40,
    ),
    CuratedFoodEntry(
      id: 'skyr',
      czechName: 'Skyr / Řecký jogurt',
      aliases: ['skyr', 'recky jogurt', 'řecký jogurt', 'jogurt', 'yogurt'],
      caloriesPer100: 63,
      proteinPer100: 11.0,
      carbsPer100: 4.0,
      fatPer100: 0.2,
      defaultUnitGrams: 150,
      magnesiumMgPer100: 11,
      sodiumMgPer100: 47,
    ),
    CuratedFoodEntry(
      id: 'kureci_prsa',
      czechName: 'Kuřecí prsa',
      aliases: [
        'kureci prsa',
        'kuřecí prsa',
        'kureci',
        'kuře',
        'kure',
        'chicken',
        'chicken breast',
      ],
      caloriesPer100: 165,
      proteinPer100: 31.0,
      carbsPer100: 0.0,
      fatPer100: 3.6,
      defaultUnitGrams: 150,
      ironMgPer100: 1.0,
      magnesiumMgPer100: 29,
      sodiumMgPer100: 74,
    ),
    CuratedFoodEntry(
      id: 'losos',
      czechName: 'Losos filet',
      aliases: ['losos', 'salmon'],
      caloriesPer100: 208,
      proteinPer100: 20.4,
      carbsPer100: 0.0,
      fatPer100: 13.4,
      defaultUnitGrams: 150,
      ironMgPer100: 0.8,
      magnesiumMgPer100: 29,
      sodiumMgPer100: 59,
    ),
    CuratedFoodEntry(
      id: 'ryze',
      czechName: 'Vařená rýže basmati',
      aliases: ['ryze', 'rýže', 'basmati', 'rice', 'jasminova ryze'],
      caloriesPer100: 130,
      proteinPer100: 2.7,
      carbsPer100: 28.2,
      fatPer100: 0.3,
      defaultUnitGrams: 200,
      magnesiumMgPer100: 12,
      sodiumMgPer100: 1,
    ),
    CuratedFoodEntry(
      id: 'testoviny',
      czechName: 'Těstoviny vařené',
      aliases: ['testoviny', 'těstoviny', 'spagety', 'špagety', 'pasta'],
      caloriesPer100: 158,
      proteinPer100: 5.8,
      carbsPer100: 30.9,
      fatPer100: 0.9,
      fiberPer100: 1.8,
      defaultUnitGrams: 220,
      ironMgPer100: 1.3,
      magnesiumMgPer100: 18,
    ),
    CuratedFoodEntry(
      id: 'brambory',
      czechName: 'Brambory vařené',
      aliases: ['brambory', 'brambor', 'bataty', 'potatoes'],
      caloriesPer100: 87,
      proteinPer100: 1.9,
      carbsPer100: 20.1,
      fatPer100: 0.1,
      fiberPer100: 1.8,
      defaultUnitGrams: 250,
      magnesiumMgPer100: 22,
    ),
    CuratedFoodEntry(
      id: 'protein_whey',
      czechName: 'Syrovátkový protein (Whey)',
      aliases: ['protein', 'whey', 'odmerka proteinu', 'protein shake'],
      caloriesPer100: 390,
      proteinPer100: 78.0,
      carbsPer100: 6.5,
      fatPer100: 5.5,
      defaultUnitGrams: 30,
      isSupplement: true,
      magnesiumMgPer100: 60,
      sodiumMgPer100: 220,
    ),
    CuratedFoodEntry(
      id: 'energeticky_gel',
      czechName: 'Běžecký energetický gel',
      aliases: ['gel', 'energeticky gel', 'energy gel', 'maurten', 'sis gel'],
      caloriesPer100: 185,
      proteinPer100: 0.0,
      carbsPer100: 45.0,
      fatPer100: 0.0,
      defaultUnitGrams: 60,
      isSupplement: true,
      sodiumMgPer100: 350,
    ),
    CuratedFoodEntry(
      id: 'iontovy_napoj',
      czechName: 'Iontový nápoj s elektrolyty',
      aliases: ['iontovy napoj', 'iontak', 'iont', 'elektrolyty', 'isotonic'],
      caloriesPer100: 26,
      proteinPer100: 0.0,
      carbsPer100: 6.2,
      fatPer100: 0.0,
      defaultUnitGrams: 500,
      servingUnit: 'ml',
      isSupplement: true,
      magnesiumMgPer100: 12,
      sodiumMgPer100: 75,
    ),
    CuratedFoodEntry(
      id: 'kava',
      czechName: 'Káva / Espresso s mlékem',
      aliases: [
        'kava',
        'káva',
        'kafe',
        'espresso',
        'cappuccino',
        'coffee',
        'latte',
      ],
      caloriesPer100: 35,
      proteinPer100: 1.8,
      carbsPer100: 2.5,
      fatPer100: 1.8,
      defaultUnitGrams: 150,
      servingUnit: 'ml',
      caffeineMgPer100: 45,
      magnesiumMgPer100: 5,
    ),
    CuratedFoodEntry(
      id: 'maslo',
      czechName: 'Máslo',
      aliases: ['maslo', 'máslo', 'butter'],
      caloriesPer100: 717,
      proteinPer100: 0.9,
      carbsPer100: 0.1,
      fatPer100: 81.1,
      defaultUnitGrams: 10,
    ),
    CuratedFoodEntry(
      id: 'arasidove_maslo',
      czechName: 'Arašídové máslo',
      aliases: ['arasidove maslo', 'arašídové máslo', 'peanut butter'],
      caloriesPer100: 588,
      proteinPer100: 25.0,
      carbsPer100: 20.0,
      fatPer100: 50.0,
      fiberPer100: 6.0,
      defaultUnitGrams: 20,
      ironMgPer100: 1.9,
      magnesiumMgPer100: 154,
    ),
    CuratedFoodEntry(
      id: 'avokado',
      czechName: 'Avokádo',
      aliases: ['avokado', 'avokádo', 'avocado'],
      caloriesPer100: 160,
      proteinPer100: 2.0,
      carbsPer100: 8.5,
      fatPer100: 14.7,
      fiberPer100: 6.7,
      defaultUnitGrams: 130,
      magnesiumMgPer100: 29,
    ),
    CuratedFoodEntry(
      id: 'jablko',
      czechName: 'Jablko',
      aliases: ['jablko', 'apple', 'jablka'],
      caloriesPer100: 52,
      proteinPer100: 0.3,
      carbsPer100: 13.8,
      fatPer100: 0.2,
      fiberPer100: 2.4,
      defaultUnitGrams: 150,
    ),
    CuratedFoodEntry(
      id: 'mandle',
      czechName: 'Mandle / Ořechy',
      aliases: ['mandle', 'orechy', 'ořechy', 'almonds', 'nuts'],
      caloriesPer100: 579,
      proteinPer100: 21.2,
      carbsPer100: 21.6,
      fatPer100: 49.9,
      fiberPer100: 12.5,
      defaultUnitGrams: 30,
      ironMgPer100: 3.7,
      magnesiumMgPer100: 270,
    ),
    CuratedFoodEntry(
      id: 'sunka',
      czechName: 'Šunka nejvyšší jakosti',
      aliases: ['sunka', 'šunka', 'ham', 'kureci sunka'],
      caloriesPer100: 105,
      proteinPer100: 19.0,
      carbsPer100: 1.0,
      fatPer100: 2.5,
      defaultUnitGrams: 50,
      sodiumMgPer100: 850,
    ),
    CuratedFoodEntry(
      id: 'syr',
      czechName: 'Sýr Eidam 30%',
      aliases: ['syr', 'sýr', 'eidam', 'cheese', 'gouda'],
      caloriesPer100: 263,
      proteinPer100: 27.0,
      carbsPer100: 1.5,
      fatPer100: 16.5,
      defaultUnitGrams: 40,
      sodiumMgPer100: 680,
    ),
    CuratedFoodEntry(
      id: 'mleko',
      czechName: 'Mléko polotučné',
      aliases: ['mleko', 'mléko', 'milk'],
      caloriesPer100: 47,
      proteinPer100: 3.3,
      carbsPer100: 4.8,
      fatPer100: 1.5,
      defaultUnitGrams: 250,
      servingUnit: 'ml',
      magnesiumMgPer100: 11,
      sodiumMgPer100: 43,
    ),
  ];

  /// Parses natural Czech or English meal text into structured [ParsedMealItem]s.
  static List<ParsedMealItem> parse(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return const [];

    final segments = trimmed
        .split(RegExp(r'[,;\n+]+|\s+(?:a|s|with|and)\s+', caseSensitive: false))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final parsed = <ParsedMealItem>[];

    for (final segment in segments) {
      final entry = _matchCatalogEntry(segment);
      if (entry == null) continue;

      final grams = _extractGramsOrMl(segment, entry);
      final ratio = grams / 100.0;

      parsed.add(
        ParsedMealItem(
          food: entry.toFood(),
          amountGramsOrMl: grams,
          rawSegment: segment,
          ironMg: entry.ironMgPer100 * ratio,
          magnesiumMg: entry.magnesiumMgPer100 * ratio,
          sodiumMg: entry.sodiumMgPer100 * ratio,
          caffeineMg: entry.caffeineMgPer100 * ratio,
        ),
      );
    }

    return parsed;
  }

  static CuratedFoodEntry? _matchCatalogEntry(String segment) {
    final norm = _normalize(segment);
    if (norm.isEmpty) return null;

    CuratedFoodEntry? best;
    int bestAliasLength = 0;

    for (final entry in catalog) {
      for (final alias in entry.aliases) {
        final normAlias = _normalize(alias);
        if (norm.contains(normAlias) && normAlias.length > bestAliasLength) {
          best = entry;
          bestAliasLength = normAlias.length;
        }
      }
    }
    return best;
  }

  static double _extractGramsOrMl(String segment, CuratedFoodEntry entry) {
    final lower = _normalize(segment);

    // Explicit grams or ml: "200g", "200 g", "250 ml"
    final massMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(g|gr|gramu|ml|l)\b',
    ).firstMatch(lower);
    if (massMatch != null) {
      final numVal =
          double.tryParse(massMatch.group(1)!.replaceAll(',', '.')) ??
          entry.defaultUnitGrams;
      final unit = massMatch.group(2)!;
      if (unit == 'l') return numVal * 1000.0;
      return math.max(1.0, numVal);
    }

    // Half portion
    if (lower.startsWith('pul ') || lower.contains(' pul ')) {
      return entry.defaultUnitGrams * 0.5;
    }

    // Leading or inline piece count: "3 michana vejce", "2 krajice", "2x banan"
    final countMatch = RegExp(
      r'(?:^|\s)(\d+(?:[.,]\d+)?)\s*(?:x|ks|kusu|krajice|krajic|odmerka|odmerky|porce|lzice|lzicky)?\b',
    ).firstMatch(lower);
    if (countMatch != null) {
      final count =
          double.tryParse(countMatch.group(1)!.replaceAll(',', '.')) ?? 1.0;
      // Avoid interpreting large numbers like "150" without unit as 150 eggs
      if (count <= 12) {
        return count * entry.defaultUnitGrams;
      }
      return count;
    }

    return entry.defaultUnitGrams;
  }

  static String _normalize(String input) {
    var text = input.toLowerCase().trim();
    const withDiacritics = 'áéíóúýčďěňřšťůž';
    const withoutDiacritics = 'aeiouycdenrstuz';
    for (int i = 0; i < withDiacritics.length; i++) {
      text = text.replaceAll(withDiacritics[i], withoutDiacritics[i]);
    }
    return text.replaceAll(_whitespaceRe, ' ').trim();
  }
}
