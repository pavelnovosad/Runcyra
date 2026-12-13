import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../weather/weather_service.dart';

enum GearLayerCategory {
  baseLayer,
  midLayer,
  outerShell,
  bottoms,
  footwearGrip,
  accessories;

  String get labelCzech {
    switch (this) {
      case GearLayerCategory.baseLayer:
        return 'Spodní vrstva (Base)';
      case GearLayerCategory.midLayer:
        return 'Střední zateplení (Mid)';
      case GearLayerCategory.outerShell:
        return 'Svrchní ochrana (Shell)';
      case GearLayerCategory.bottoms:
        return 'Kalhoty & šortky';
      case GearLayerCategory.footwearGrip:
        return 'Podešev & trakce';
      case GearLayerCategory.accessories:
        return 'Doplňky & bezpečnost';
    }
  }
}

enum GripSafetyLevel {
  optimal,
  acceptable,
  slipWarning,
  criticalHazard;

  Color get color {
    switch (this) {
      case GripSafetyLevel.optimal:
        return const Color(0xFF10B981); // Emerald
      case GripSafetyLevel.acceptable:
        return const Color(0xFF38BDF8); // Sky Blue
      case GripSafetyLevel.slipWarning:
        return const Color(0xFFF59E0B); // Amber Warning
      case GripSafetyLevel.criticalHazard:
        return const Color(0xFFEF4444); // Red Danger
    }
  }

  String get badgeText {
    switch (this) {
      case GripSafetyLevel.optimal:
        return 'OPTIMÁLNÍ TRAKCE';
      case GripSafetyLevel.acceptable:
        return 'DOBRÁ PŘILNAVOST';
      case GripSafetyLevel.slipWarning:
        return 'POZOR: SNÍŽENÁ ADHEZE';
      case GripSafetyLevel.criticalHazard:
        return 'NEBEZPEČÍ UKLOUZNUTÍ';
    }
  }
}

class GearLayerRecommendation {
  final String title;
  final GearLayerCategory category;
  final IconData icon;
  final String description;
  final String priority; // 'Nezbytné' | 'Doporučené' | 'Volitelné'
  final Color accentColor;

  const GearLayerRecommendation({
    required this.title,
    required this.category,
    required this.icon,
    required this.description,
    this.priority = 'Doporučené',
    this.accentColor = const Color(0xFF38BDF8),
  });
}

class OutsoleGripEvaluation {
  final String shoeName;
  final bool isRoadRacingSlick;
  final bool isTrailShoe;
  final bool isCarbonPlated;
  final bool isWetOrRainy;
  final bool isFreezingOrSnow;
  final GripSafetyLevel safetyLevel;
  final String headline;
  final String coachingAdvice;
  final String? alternativeSuggestion;

  const OutsoleGripEvaluation({
    required this.shoeName,
    required this.isRoadRacingSlick,
    required this.isTrailShoe,
    required this.isCarbonPlated,
    required this.isWetOrRainy,
    required this.isFreezingOrSnow,
    required this.safetyLevel,
    required this.headline,
    required this.coachingAdvice,
    this.alternativeSuggestion,
  });
}

class WeatherGearPlan {
  final WeatherData weather;
  final double perceivedRunningTemp;
  final String thermalComfortSummary;
  final List<GearLayerRecommendation> layers;
  final OutsoleGripEvaluation outsoleEvaluation;
  final String hydrationAdvice;
  final String pacingAdvice;

  const WeatherGearPlan({
    required this.weather,
    required this.perceivedRunningTemp,
    required this.thermalComfortSummary,
    required this.layers,
    required this.outsoleEvaluation,
    required this.hydrationAdvice,
    required this.pacingAdvice,
  });
}

class WeatherGearAdvisorService {
  WeatherGearAdvisorService._();
  static final WeatherGearAdvisorService instance =
      WeatherGearAdvisorService._();

  /// Evaluates weather parameters, selected equipment and workout characteristics
  /// to build an expert athletic apparel and outsole grip plan.
  WeatherGearPlan buildPlan({
    required WeatherData weather,
    required EquipmentItem shoe,
    required double targetDistanceKm,
    String terrainSurface = 'road',
  }) {
    final temp = weather.temperature;
    final wind = weather.windSpeed;
    final hum = weather.humidity;
    final isRain = _isRainy(weather.weatherCode);
    final isSnow = _isSnowy(weather.weatherCode);
    final isFreezing = temp <= 0;

    // Perceived running temperature (metabolic heat offset)
    // Running at tempo/steady generates substantial thermogenic heat (+8..+10°C)
    double runningOffset = 8.5;
    if (wind > 20) runningOffset -= 2.5;
    if (isRain) runningOffset -= 3.0;
    if (temp > 20 && hum > 70) runningOffset += 1.5;

    final perceivedTemp = (temp + runningOffset).clamp(-15.0, 45.0);

    // Thermal comfort category
    final thermalSummary = _generateThermalSummary(
      temp,
      perceivedTemp,
      isRain,
      wind,
    );

    // Build Layer Recommendations
    final layers = <GearLayerRecommendation>[];

    // 1. Base Layer
    if (temp < 0) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Zateplený termo nátělník (Brushed Fleece)',
          category: GearLayerCategory.baseLayer,
          icon: Icons.checkroom_rounded,
          description:
              'Hustě pletené vlákno s vnitřním počesem udrží svalové jádro v provozní teplotě.',
          priority: 'Nezbytné',
          accentColor: Color(0xFF60A5FA),
        ),
      );
    } else if (temp < 9) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Funkční triko s dlouhým rukávem (Merino / DryFit)',
          category: GearLayerCategory.baseLayer,
          icon: Icons.checkroom_rounded,
          description:
              'Aktivní odvod potu s mírnou termoregulací paží a hrudníku.',
          priority: 'Nezbytné',
          accentColor: Color(0xFF38BDF8),
        ),
      );
    } else if (temp < 18) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Prodyšné funkční triko s krátkým rukávem',
          category: GearLayerCategory.baseLayer,
          icon: Icons.checkroom_rounded,
          description:
              'Lehká syntetická tkanina se zónovým odvětráváním podpaží a zad.',
          priority: 'Doporučené',
          accentColor: Color(0xFF34D399),
        ),
      );
    } else {
      layers.add(
        const GearLayerRecommendation(
          title: 'Ultralehký závodní singlet / tílko',
          category: GearLayerCategory.baseLayer,
          icon: Icons.checkroom_rounded,
          description:
              'Maximální chladicí plocha těla a minimální tření bradavek při horkém tempu.',
          priority: 'Nezbytné',
          accentColor: Color(0xFFF59E0B),
        ),
      );
    }

    // 2. Mid Layer
    if (temp < 4) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Běžecká mikina se stojáčkem a 1/2 zipem',
          category: GearLayerCategory.midLayer,
          icon: Icons.layers_rounded,
          description:
              'Nastavitelná ventilace zipem při zahřátí organismu po 2. kilometru.',
          priority: 'Nezbytné',
          accentColor: Color(0xFF818CF8),
        ),
      );
    } else if (temp < 9 && wind > 18) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Tenká technická mezivrstva',
          category: GearLayerCategory.midLayer,
          icon: Icons.layers_rounded,
          description: 'Zabraňuje profouknutí potu studeným větrem.',
          priority: 'Volitelné',
          accentColor: Color(0xFF93C5FD),
        ),
      );
    }

    // 3. Outer Shell
    if (isRain) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Nepromokavá DWR membránová bunda (min. 10 000 mm)',
          category: GearLayerCategory.outerShell,
          icon: Icons.umbrella_rounded,
          description:
              'Lepené švy a kapuce s kšiltem chrání před promoknutím a následným podchlazením.',
          priority: 'Nezbytné',
          accentColor: Color(0xFF06B6D4),
        ),
      );
    } else if (wind > 20 || (temp < 6 && wind > 12)) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Větruodolná běžecká vesta (Windstopper)',
          category: GearLayerCategory.outerShell,
          icon: Icons.air_rounded,
          description:
              'Chrání plíce a střed těla před náporem studeného větru bez zapaření paží.',
          priority: 'Doporučené',
          accentColor: Color(0xFF38BDF8),
        ),
      );
    }

    // 4. Bottoms
    if (temp < 3) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Zimní zateplené legíny (Thermal Tights)',
          category: GearLayerCategory.bottoms,
          icon: Icons.airline_stops_rounded,
          description:
              'Chrání kolenní vazy a achillovky před chladovou ztuhlostí.',
          priority: 'Nezbytné',
          accentColor: Color(0xFF6366F1),
        ),
      );
    } else if (temp < 11) {
      layers.add(
        const GearLayerRecommendation(
          title: '3/4 capri nebo elastické kompresní legíny',
          category: GearLayerCategory.bottoms,
          icon: Icons.airline_stops_rounded,
          description:
              'Komprese svalů kvadricepsů a hamstringů s volnými kotníky.',
          priority: 'Doporučené',
          accentColor: Color(0xFF8B5CF6),
        ),
      );
    } else {
      layers.add(
        const GearLayerRecommendation(
          title: 'Běžecké split šortky / prodyšné 2v1 kraťasy',
          category: GearLayerCategory.bottoms,
          icon: Icons.airline_stops_rounded,
          description:
              'Úplná volnost kroku a maximální evaporace potu z nohou.',
          priority: 'Nezbytné',
          accentColor: Color(0xFF10B981),
        ),
      );
    }

    // 5. Accessories
    if (temp < 6) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Běžecké rukavice a větruodolná čelenka',
          category: GearLayerCategory.accessories,
          icon: Icons.sports_handball_rounded,
          description:
              'Až 30 % tělesného tepla uniká v chladu hlavou a neprokrvenými prsty.',
          priority: 'Nezbytné',
          accentColor: Color(0xFFEC4899),
        ),
      );
    } else if (temp > 19 || (!isRain && temp > 14)) {
      layers.add(
        const GearLayerRecommendation(
          title: 'Běžecká kšiltovka a UV sluneční brýle',
          category: GearLayerCategory.accessories,
          icon: Icons.wb_sunny_rounded,
          description:
              'Ochrana zraku před oslněním a zadržení stékajícího potu z čela.',
          priority: 'Doporučené',
          accentColor: Color(0xFFFBBF24),
        ),
      );
    }

    // 6. Outsole & Grip Evaluation
    final outsoleEvaluation = _evaluateOutsoleGrip(
      shoe: shoe,
      weather: weather,
      isRain: isRain,
      isSnow: isSnow,
      isFreezing: isFreezing,
      terrainSurface: terrainSurface,
    );

    // Hydration Advice
    final hydrationMl = weather.getRecommendedHydrationMlPerHour();
    final totalWorkoutMl = ((hydrationMl * (targetDistanceKm / 10.0))).round();
    final hydrationAdvice =
        'Doporučený příjem: ~$hydrationMl ml/hod (celkem ~$totalWorkoutMl ml na $targetDistanceKm km).'
        '${temp > 21 ? ' Nezapomeňte přidat elektrolyty/sodík proti křečím!' : ''}';

    // Pacing Advice
    final pacingDelta = weather.calculatePacingDelta();
    final pacingAdvice = pacingDelta > 0.5
        ? 'Vlivem počasí (teplota/vítr/vlhkost) AI odhaduje zpomalení o +${pacingDelta.toStringAsFixed(1)} s/km.'
        : 'Podmínky pro běh jsou ideální, tempo můžete držet bez klimatické penalizace.';

    return WeatherGearPlan(
      weather: weather,
      perceivedRunningTemp: perceivedTemp,
      thermalComfortSummary: thermalSummary,
      layers: layers,
      outsoleEvaluation: outsoleEvaluation,
      hydrationAdvice: hydrationAdvice,
      pacingAdvice: pacingAdvice,
    );
  }

  OutsoleGripEvaluation _evaluateOutsoleGrip({
    required EquipmentItem shoe,
    required WeatherData weather,
    required bool isRain,
    required bool isSnow,
    required bool isFreezing,
    required String terrainSurface,
  }) {
    final nameLower = shoe.name.toLowerCase();

    final isRoadRacingSlick =
        nameLower.contains('vaporfly') ||
        nameLower.contains('alphafly') ||
        nameLower.contains('adios pro') ||
        nameLower.contains('metaspeed') ||
        nameLower.contains('endorphin elite') ||
        nameLower.contains('rocket x') ||
        nameLower.contains('takumi');

    final isTrailShoe =
        nameLower.contains('trail') ||
        nameLower.contains('peregrine') ||
        nameLower.contains('speedcross') ||
        nameLower.contains('trabuco') ||
        nameLower.contains('mafate') ||
        nameLower.contains('torrent') ||
        nameLower.contains('catamount') ||
        nameLower.contains('tecton');

    final isCarbon =
        isRoadRacingSlick ||
        nameLower.contains('carbon') ||
        nameLower.contains('pro 3') ||
        nameLower.contains('next%');

    // Hazard Scenario 1: Snow / Ice / Below Freezing with road shoes
    if (isSnow || (isFreezing && isRain)) {
      if (!isTrailShoe) {
        return OutsoleGripEvaluation(
          shoeName: shoe.name,
          isRoadRacingSlick: isRoadRacingSlick,
          isTrailShoe: false,
          isCarbonPlated: isCarbon,
          isWetOrRainy: true,
          isFreezingOrSnow: true,
          safetyLevel: GripSafetyLevel.criticalHazard,
          headline: 'KRITICKÉ RIZIKO UKLOUZNUTÍ NA NÁMRAZE',
          coachingAdvice:
              'Bota ${shoe.name} má hladkou silniční pryž. Na namrzlém asfaltu či uježděném sněhu hrozí pád a poranění třísel/kotníků.',
          alternativeSuggestion:
              'Přezujte na trailovou obuv s hlubokým vzorkem nebo použijte běžecké nesmeky.',
        );
      } else {
        return OutsoleGripEvaluation(
          shoeName: shoe.name,
          isRoadRacingSlick: false,
          isTrailShoe: true,
          isCarbonPlated: isCarbon,
          isWetOrRainy: true,
          isFreezingOrSnow: true,
          safetyLevel: GripSafetyLevel.acceptable,
          headline: 'TRAILOVÝ GRIP DO SNĚHU',
          coachingAdvice:
              'Trailové výstupky na ${shoe.name} zajistí solidní záběr ve sněhové břečce. Na čistém ledu buďte opatrní.',
        );
      }
    }

    // Hazard Scenario 2: Rain / Wet Asphalt with road racing slicks
    if (isRain || weather.humidity > 88) {
      if (isRoadRacingSlick) {
        return OutsoleGripEvaluation(
          shoeName: shoe.name,
          isRoadRacingSlick: true,
          isTrailShoe: false,
          isCarbonPlated: isCarbon,
          isWetOrRainy: true,
          isFreezingOrSnow: false,
          safetyLevel: GripSafetyLevel.slipWarning,
          headline: 'ZÁVODNÍ HLADKÁ PODEŠEV NA MOKRÉM ASFALTU',
          coachingAdvice:
              'Bota ${shoe.name} využívá ultratenkou pryž bez lamel pro suchou silnici. V zatáčkách, na mokrém listí a bílých vodorovných přechodech hrozí podklouznutí.',
          alternativeSuggestion:
              'Doporučujeme tréninkovou botu s plnohodnotnou pryží (Continental / PumaGrip).',
        );
      } else if (isTrailShoe && terrainSurface == 'road') {
        return OutsoleGripEvaluation(
          shoeName: shoe.name,
          isRoadRacingSlick: false,
          isTrailShoe: true,
          isCarbonPlated: isCarbon,
          isWetOrRainy: true,
          isFreezingOrSnow: false,
          safetyLevel: GripSafetyLevel.acceptable,
          headline: 'TRAILOVÝ DEZÉN NA SILNICI',
          coachingAdvice:
              'Měkké trailové špunty se na mokrém asfaltu rychleji opotřebovávají, ale poskytují bezpečný protismykový grip.',
        );
      } else {
        return OutsoleGripEvaluation(
          shoeName: shoe.name,
          isRoadRacingSlick: false,
          isTrailShoe: isTrailShoe,
          isCarbonPlated: isCarbon,
          isWetOrRainy: true,
          isFreezingOrSnow: false,
          safetyLevel: GripSafetyLevel.acceptable,
          headline: 'STABILNÍ ADHEZE ZA MOKRA',
          coachingAdvice:
              'Podešev ${shoe.name} má dostatečný vzorek pro bezpečný odraz i na vlhkém povrchu.',
        );
      }
    }

    // Scenario 3: Dry surface
    return OutsoleGripEvaluation(
      shoeName: shoe.name,
      isRoadRacingSlick: isRoadRacingSlick,
      isTrailShoe: isTrailShoe,
      isCarbonPlated: isCarbon,
      isWetOrRainy: false,
      isFreezingOrSnow: false,
      safetyLevel: GripSafetyLevel.optimal,
      headline: 'OPTIMÁLNÍ SUCHÁ TRAKCE & NÁVRATNOST ENERGIE',
      coachingAdvice:
          'Výborné podmínky. Směs podešve ${shoe.name} zaručuje minimální valivý odpor a maximální účinnost odrazu.',
    );
  }

  String _generateThermalSummary(
    double temp,
    double perceivedTemp,
    bool isRain,
    double wind,
  ) {
    if (temp < 0) {
      return 'Mrazivé klima (${temp.toStringAsFixed(0)}°C) • Pocitově při běhu ~${perceivedTemp.toStringAsFixed(0)}°C. Nutný 3-vrstvý systém a zateplení periferií.';
    } else if (temp < 10) {
      return 'Chladné počasí (${temp.toStringAsFixed(0)}°C) • Pocitově při zátěži příjemných ~${perceivedTemp.toStringAsFixed(0)}°C. Zvolte 2 vrstvy s regulací zipem.';
    } else if (temp < 18) {
      return 'Běžecký ideál (${temp.toStringAsFixed(0)}°C) • Pocitově ~${perceivedTemp.toStringAsFixed(0)}°C. Stačí 1 lehká vrstva (krátký rukáv / kraťasy).';
    } else {
      return 'Teplé klima (${temp.toStringAsFixed(0)}°C) • Pocitově ~${perceivedTemp.toStringAsFixed(0)}°C. Zvýšený odpar potu, nutná lehká hydratace.';
    }
  }

  bool _isRainy(int code) {
    // WMO rain & drizzle codes
    return (code >= 51 && code <= 67) ||
        (code >= 80 && code <= 82) ||
        (code >= 95 && code <= 99);
  }

  bool _isSnowy(int code) {
    // WMO snow codes
    return (code >= 71 && code <= 77) || (code >= 85 && code <= 86);
  }
}
