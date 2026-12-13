import 'dart:math' as math;
import '../../models/nutrition/race_fueling_strategy.dart';
import '../../models/training_session.dart';

class DailyFuelingAdjustment {
  final double extraCarbsGrams;
  final double extraFluidMl;
  final double extraSodiumMg;
  final double totalDistanceKm;
  final int totalDurationMinutes;
  final String recommendationCzech;

  const DailyFuelingAdjustment({
    required this.extraCarbsGrams,
    required this.extraFluidMl,
    required this.extraSodiumMg,
    required this.totalDistanceKm,
    required this.totalDurationMinutes,
    required this.recommendationCzech,
  });

  bool get hasTrainingLoad =>
      totalDistanceKm > 0.2 || totalDurationMinutes >= 15;
}

class RaceFuelingService {
  static final RaceFuelingService instance = RaceFuelingService._internal();
  RaceFuelingService._internal();

  factory RaceFuelingService() => instance;

  /// Vypočítá vědecky podloženou nutriční a hydratační strategii pro závod
  RaceFuelingStrategy generateStrategy({
    required double distanceKm,
    required Duration targetDuration,
    double bodyWeightKg = 70.0,
    double ambientTempC = 20.0,
    bool highSodiumSweater = false,
    bool sensitiveStomach = false,
    String? customRaceName,
  }) {
    final double hours = targetDuration.inSeconds / 3600.0;
    final double targetPaceMinutesPerKm = distanceKm > 0
        ? (targetDuration.inSeconds / 60.0) / distanceKm
        : 5.0;

    // 1. Závodní název a kategorie
    final String raceName = customRaceName ?? _resolveRaceName(distanceKm);

    // 2. Sacharidová absorpční kapacita (g/h)
    double carbsPerHour;
    if (hours < 0.75) {
      // Běhy pod 45 minut: Glykogen ve svalech je plně dostačující
      carbsPerHour = 0.0;
    } else if (hours <= 1.25) {
      // 45–75 min (např. rychlá 10k, zátěž u laktátového prahu)
      carbsPerHour = sensitiveStomach ? 25.0 : 35.0;
    } else if (hours <= 2.25) {
      // Půlmaraton: 45–60 g/h
      carbsPerHour = sensitiveStomach ? 40.0 : 60.0;
    } else {
      // Maraton & ultra: 60–90 g/h (duální transportéry SGLT1 + GLUT5)
      carbsPerHour = sensitiveStomach ? 60.0 : 80.0;
    }

    final double totalCarbsGrams = carbsPerHour * hours;

    // 3. Hydratace & Sodík (s vlivem teploty)
    final double heatFactor = math.max(0.0, ambientTempC - 18.0) * 0.025;
    double fluidPerHourMl =
        (500.0 + (bodyWeightKg - 65.0) * 3.5) * (1.0 + heatFactor);
    fluidPerHourMl = fluidPerHourMl.clamp(400.0, 950.0);
    final double totalFluidMl = fluidPerHourMl * hours;

    double sodiumPerHourMg = highSodiumSweater ? 850.0 : 550.0;
    if (ambientTempC > 24.0) sodiumPerHourMg += 150.0;
    final double totalSodiumMg = sodiumPerHourMg * hours;

    // 4. Počet gelů a kofeinu
    final double standardGelCarbs = 25.0; // standardní gel má 22-25g sacharidů
    int totalGels = 0;
    int caffeineGels = 0;
    double totalCaffeineMg = 0.0;

    if (hours >= 1.0) {
      totalGels = math.max(1, (totalCarbsGrams / standardGelCarbs).round());
      // Kofeinové gely: 1-2 v druhé polovině závodu pro stimulaci CNS
      if (hours >= 1.5) {
        caffeineGels = math.min(2, (totalGels * 0.35).ceil());
        totalCaffeineMg = caffeineGels * 75.0; // 75mg kofeinu na gel
      }
    }

    // 5. Generování časové osy a checkpointů
    final checkpoints = _buildCheckpoints(
      distanceKm: distanceKm,
      totalDuration: targetDuration,
      hours: hours,
      carbsPerHour: carbsPerHour,
      fluidPerHourMl: fluidPerHourMl,
      sodiumPerHourMg: sodiumPerHourMg,
      totalGels: totalGels,
      caffeineGels: caffeineGels,
      sensitiveStomach: sensitiveStomach,
    );

    // 6. Předzávodní protokol nakarbování
    final preRaceProtocol = _buildPreRaceProtocol(
      distanceKm: distanceKm,
      bodyWeightKg: bodyWeightKg,
    );

    // 7. Taktické rady
    final tacticalGuidance = _buildTacticalGuidance(
      distanceKm: distanceKm,
      ambientTempC: ambientTempC,
      sensitiveStomach: sensitiveStomach,
      carbsPerHour: carbsPerHour,
    );

    return RaceFuelingStrategy(
      raceName: raceName,
      distanceKm: distanceKm,
      targetDuration: targetDuration,
      targetPaceMinutesPerKm: targetPaceMinutesPerKm,
      bodyWeightKg: bodyWeightKg,
      ambientTempC: ambientTempC,
      carbsPerHourGrams: carbsPerHour,
      totalCarbsGrams: totalCarbsGrams,
      totalGelsCount: totalGels,
      totalCaffeineGelsCount: caffeineGels,
      totalCaffeineMg: totalCaffeineMg,
      fluidPerHourMl: fluidPerHourMl,
      totalFluidMl: totalFluidMl,
      sodiumPerHourMg: sodiumPerHourMg,
      totalSodiumMg: totalSodiumMg,
      preRaceProtocol: preRaceProtocol,
      checkpoints: checkpoints,
      tacticalGuidance: tacticalGuidance,
    );
  }

  String _resolveRaceName(double distanceKm) {
    if ((distanceKm - 5.0).abs() < 0.5) return '5K Sprint';
    if ((distanceKm - 10.0).abs() < 0.8) return '10K Road Race';
    if ((distanceKm - 21.0975).abs() < 1.0) return 'Půlmaraton';
    if ((distanceKm - 42.195).abs() < 1.5) return 'Maraton';
    if (distanceKm > 45.0) return 'Ultra Marathon (${distanceKm.toInt()} km)';
    return '${distanceKm.toStringAsFixed(1)} km Race';
  }

  List<RaceFuelingCheckpoint> _buildCheckpoints({
    required double distanceKm,
    required Duration totalDuration,
    required double hours,
    required double carbsPerHour,
    required double fluidPerHourMl,
    required double sodiumPerHourMg,
    required int totalGels,
    required int caffeineGels,
    required bool sensitiveStomach,
  }) {
    final checkpoints = <RaceFuelingCheckpoint>[];
    final double paceSecondsPerKm = distanceKm > 0
        ? totalDuration.inSeconds / distanceKm
        : 300.0;

    // A) 15 minut před startem (Pre-start Gel & Hydratace)
    if (hours >= 1.0) {
      checkpoints.add(
        RaceFuelingCheckpoint(
          kilometer: 0.0,
          estimatedTime: const Duration(minutes: -15),
          type: FuelingType.energyGel,
          title: 'Startovní nakopnutí (-15 min)',
          instruction:
              '1x hydrogel (25g sacharidů) + 150 ml vody. Zvedne hladinu krevní glukózy přesně v momentě výstřelu.',
          carbsGrams: 25.0,
          fluidMl: 150.0,
          sodiumMg: 100.0,
        ),
      );
    }

    if (hours < 1.0) {
      // 5k / 10k: Pouze hydratační stanice uprostřed
      final midKm = (distanceKm / 2.0).roundToDouble();
      checkpoints.add(
        RaceFuelingCheckpoint(
          kilometer: midKm,
          estimatedTime: Duration(seconds: (midKm * paceSecondsPerKm).round()),
          type: FuelingType.water,
          title: 'Občerstvovačka na ${midKm.toInt()}. km',
          instruction:
              'Pouze 2–3 malé doušky vody (100 ml) pro svlažení úst a snížení vnímaného úsilí (RPE).',
          fluidMl: 100.0,
        ),
      );
      return checkpoints;
    }

    // Pro půlmaraton a maraton: intervaly každých 5 km nebo cca každých 25–30 minut
    final double intervalKm = distanceKm >= 40.0
        ? 5.0
        : (distanceKm >= 20.0 ? 5.0 : 4.0);
    final int availableStops = ((distanceKm - 1.5) / intervalKm).floor();
    final int gelsOnCourse = math.min(totalGels, availableStops);
    final int caffeineCountOnCourse = math.min(caffeineGels, gelsOnCourse);
    final int firstCaffeineStopIndex = gelsOnCourse - caffeineCountOnCourse + 1;

    int currentGel = 1;

    for (double km = intervalKm; km < distanceKm - 1.5; km += intervalKm) {
      final checkpointSec = (km * paceSecondsPerKm).round();
      final estTime = Duration(seconds: checkpointSec);

      final bool isCaffeineGel =
          caffeineCountOnCourse > 0 && currentGel >= firstCaffeineStopIndex;
      final bool takeGel = currentGel <= gelsOnCourse;

      if (takeGel) {
        checkpoints.add(
          RaceFuelingCheckpoint(
            kilometer: km,
            estimatedTime: estTime,
            type: isCaffeineGel
                ? FuelingType.caffeineGel
                : FuelingType.energyGel,
            title: isCaffeineGel
                ? 'Kofeinový gel (km ${km.toInt()})'
                : 'Energetický gel #$currentGel (km ${km.toInt()})',
            instruction: isCaffeineGel
                ? 'Kofeinový gel + 150 ml vody. Zablokuje adenosinové receptory a oddálí centrální únavu v závěru.'
                : '1x gel pomalu zapíjet vodou (ne izotonikem, předejdeš žaludečním křečím).',
            carbsGrams: 25.0,
            fluidMl: 180.0,
            sodiumMg: 150.0,
            caffeineMg: isCaffeineGel ? 75.0 : 0.0,
          ),
        );
        currentGel++;
      } else {
        // Hydratační stanice
        checkpoints.add(
          RaceFuelingCheckpoint(
            kilometer: km,
            estimatedTime: estTime,
            type: FuelingType.electrolytes,
            title: 'Iontová stanice (km ${km.toInt()})',
            instruction:
                '150–200 ml iontového nápoje po malých doušcích pro doplnění sodíku a draslíku.',
            carbsGrams: 8.0,
            fluidMl: 180.0,
            sodiumMg: 160.0,
          ),
        );
      }
    }

    return checkpoints;
  }

  PreRaceProtocol _buildPreRaceProtocol({
    required double distanceKm,
    required double bodyWeightKg,
  }) {
    if (distanceKm < 15.0) {
      return PreRaceProtocol(
        carboLoadingDurationDays: '1 den předem',
        dailyCarbsPerKg: 5.0,
        targetDailyCarbsGrams: (bodyWeightKg * 5.0).roundToDouble(),
        preRaceBreakfastTiming: '2.5 hodiny před startem',
        preRaceBreakfastCarbsGrams: (bodyWeightKg * 1.5).roundToDouble(),
        recommendedRecipeIds: ['overnight_oats_jar', 'banana_oat_shake_light'],
        crucialTips: [
          'Den před závodem nepřejídat se, pouze mírně navýšit čisté sacharidy (rýže, oves, těstoviny).',
          'Vynechat těžká tučná jídla a nadýmavou vlákninu.',
          'Před startem popíjet 300–500 ml vody s trochou elektrolytů.',
        ],
      );
    }

    final bool isMarathon = distanceKm >= 35.0;
    final double carbMultiplier = isMarathon ? 8.5 : 7.0;

    return PreRaceProtocol(
      carboLoadingDurationDays: isMarathon
          ? '3 dny před závodem (72h)'
          : '2 dny před závodem (48h)',
      dailyCarbsPerKg: carbMultiplier,
      targetDailyCarbsGrams: (bodyWeightKg * carbMultiplier).roundToDouble(),
      preRaceBreakfastTiming: '3 hodiny před startem',
      preRaceBreakfastCarbsGrams: (bodyWeightKg * 2.0).roundToDouble(),
      recommendedRecipeIds: [
        'overnight_oats_jar',
        'jam_rice_cake_stack',
        'mango_honey_rice_bowl',
        'pasta_bowl_024',
      ],
      crucialTips: [
        'Pravidlo 8-10g sacharidů / kg / den: Cílem je plně nasytit jaterní (100g) a svalový (400-500g) glykogen.',
        'Snížit vlákninu na minimum (bílá rýže místo celozrnné, bílé pečivo s džemem), ušetříš až 1 kg hmotnosti ve střevech.',
        'Hydratace s elektrolyty: Každý 1 gram uloženého glykogenu na sebe váže cca 3 g vody.',
        'Ranní předzávodní snídaně: 120–150g lehkých sacharidů (ovesná kaše s banánem a medem) 3h před výstřelem.',
      ],
    );
  }

  List<String> _buildTacticalGuidance({
    required double distanceKm,
    required double ambientTempC,
    required bool sensitiveStomach,
    required double carbsPerHour,
  }) {
    final tips = <String>[];

    tips.add(
      'Nikdy nezapíjej koncentrovaný gel izotonickým nápojem. Příliš vysoká osmolalita v žaludku (>300 mOsm/kg) způsobí nevolnost.',
    );

    if (ambientTempC >= 22.0) {
      tips.add(
        'Teplota trati je ${ambientTempC.toStringAsFixed(0)} °C: Ztráty sodíku stoupají o 30%. Využij každou občerstvovací stanici a chlaď zátylek vodou.',
      );
    }

    if (sensitiveStomach) {
      tips.add(
        'Citlivý žaludek: Gely konzumuj v menších dávkách rozdělených do 2-3 doušků v průběhu 500 metrů.',
      );
    }

    if (distanceKm >= 21.0) {
      tips.add(
        'Závodní kofein načasuj na 25.–30. kilometr, kdy hladina endorfinů klesá a nastupuje nejhlubší krize centrálního nervového systému.',
      );
    }

    return tips;
  }

  /// Vypočítá dynamické navýšení denního příjmu sacharidů, tekutin a sodíku
  /// podle dnešních zaznamenaných tréninků.
  DailyFuelingAdjustment computeDailyFuelingAdjustment({
    required List<TrainingSession> todaySessions,
    double bodyWeightKg = 70.0,
  }) {
    if (todaySessions.isEmpty) {
      return const DailyFuelingAdjustment(
        extraCarbsGrams: 0.0,
        extraFluidMl: 0.0,
        extraSodiumMg: 0.0,
        totalDistanceKm: 0.0,
        totalDurationMinutes: 0,
        recommendationCzech:
            'Dnes zatím bez tréninkové zátěže — drž standardní denní příjem makroživin a tekutin.',
      );
    }

    double totalDist = 0.0;
    int totalMinutes = 0;
    double intensityWeightedHours = 0.0;

    for (final s in todaySessions) {
      totalDist += s.distance;
      final mins = s.duration.inMinutes;
      totalMinutes += mins;
      final hours = mins / 60.0;
      final zoneBoost = (s.heartRateZone >= 4 || s.isRace) ? 1.25 : 1.0;
      intensityWeightedHours += hours * zoneBoost;
    }

    final weightFactor = (bodyWeightKg / 70.0).clamp(0.7, 1.45);
    final extraCarbs = double.parse(
      (intensityWeightedHours * 48.0 * weightFactor)
          .clamp(0.0, 220.0)
          .toStringAsFixed(0),
    );
    final extraFluid = double.parse(
      (intensityWeightedHours * 550.0 * weightFactor)
          .clamp(0.0, 2200.0)
          .toStringAsFixed(0),
    );
    final extraSodium = double.parse(
      (intensityWeightedHours * 450.0).clamp(0.0, 1800.0).toStringAsFixed(0),
    );

    final String advice;
    if (extraCarbs >= 75) {
      advice =
          'Náročný dnešní blok (${totalDist.toStringAsFixed(1)} km): doplň +${extraCarbs.toInt()} g sacharidů a ${extraFluid.toInt()} ml tekutin s elektrolyty pro obnovu glykogenu.';
    } else if (extraCarbs >= 20) {
      advice =
          'Po dnešním tréninku (${totalDist.toStringAsFixed(1)} km) přidej +${extraCarbs.toInt()} g sacharidů a +${extraFluid.toInt()} ml vody.';
    } else {
      advice =
          'Lehká dnešní zátěž ($totalMinutes min): stačí +${extraFluid.toInt()} ml vody a vyvážené regenerační jídlo.';
    }

    return DailyFuelingAdjustment(
      extraCarbsGrams: extraCarbs,
      extraFluidMl: extraFluid,
      extraSodiumMg: extraSodium,
      totalDistanceKm: totalDist,
      totalDurationMinutes: totalMinutes,
      recommendationCzech: advice,
    );
  }
}
