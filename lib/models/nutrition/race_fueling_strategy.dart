import 'package:flutter/material.dart';

enum FuelingType {
  water,
  electrolytes,
  energyGel,
  caffeineGel,
  energyChews,
  solidSnack,
}

extension FuelingTypeX on FuelingType {
  String get label {
    switch (this) {
      case FuelingType.water:
        return 'Čistá voda';
      case FuelingType.electrolytes:
        return 'Iontový nápoj';
      case FuelingType.energyGel:
        return 'Energetický gel';
      case FuelingType.caffeineGel:
        return 'Kofeinový gel';
      case FuelingType.energyChews:
        return 'Energetické želé';
      case FuelingType.solidSnack:
        return 'Pevná strava / tyčinka';
    }
  }

  IconData get icon {
    switch (this) {
      case FuelingType.water:
        return Icons.water_drop_outlined;
      case FuelingType.electrolytes:
        return Icons.opacity_rounded;
      case FuelingType.energyGel:
        return Icons.bolt_rounded;
      case FuelingType.caffeineGel:
        return Icons.electric_bolt_rounded;
      case FuelingType.energyChews:
        return Icons.cookie_outlined;
      case FuelingType.solidSnack:
        return Icons.restaurant_rounded;
    }
  }

  Color get color {
    switch (this) {
      case FuelingType.water:
        return const Color(0xFF38BDF8); // Apple Sky Blue
      case FuelingType.electrolytes:
        return const Color(0xFF30D158); // Apple Green
      case FuelingType.energyGel:
        return const Color(0xFFFF9F0A); // Apple Orange/Amber
      case FuelingType.caffeineGel:
        return const Color(0xFFFF453A); // Apple Red
      case FuelingType.energyChews:
        return const Color(0xFFBF5AF2); // Apple Purple
      case FuelingType.solidSnack:
        return const Color(0xFFFFD60A); // Apple Yellow
    }
  }
}

/// Jednotlivý kontrolní bod závodní výživy a hydratace
class RaceFuelingCheckpoint {
  final double kilometer;
  final Duration estimatedTime;
  final FuelingType type;
  final String title;
  final String instruction;
  final double carbsGrams;
  final double fluidMl;
  final double sodiumMg;
  final double caffeineMg;

  const RaceFuelingCheckpoint({
    required this.kilometer,
    required this.estimatedTime,
    required this.type,
    required this.title,
    required this.instruction,
    this.carbsGrams = 0.0,
    this.fluidMl = 0.0,
    this.sodiumMg = 0.0,
    this.caffeineMg = 0.0,
  });

  String get formattedTime {
    final h = estimatedTime.inHours;
    final m = estimatedTime.inMinutes.remainder(60);
    final s = estimatedTime.inSeconds.remainder(60);
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

/// Předzávodní protokol nakarbování a snídaně
class PreRaceProtocol {
  final String carboLoadingDurationDays;
  final double dailyCarbsPerKg;
  final double targetDailyCarbsGrams;
  final String preRaceBreakfastTiming;
  final double preRaceBreakfastCarbsGrams;
  final List<String> recommendedRecipeIds;
  final List<String> crucialTips;

  const PreRaceProtocol({
    required this.carboLoadingDurationDays,
    required this.dailyCarbsPerKg,
    required this.targetDailyCarbsGrams,
    required this.preRaceBreakfastTiming,
    required this.preRaceBreakfastCarbsGrams,
    required this.recommendedRecipeIds,
    required this.crucialTips,
  });
}

/// Kompletní závodní výživová a hydratační strategie
class RaceFuelingStrategy {
  final String raceName;
  final double distanceKm;
  final Duration targetDuration;
  final double targetPaceMinutesPerKm;
  final double bodyWeightKg;
  final double ambientTempC;

  // Souhrnné nutriční parametry
  final double carbsPerHourGrams;
  final double totalCarbsGrams;
  final int totalGelsCount;
  final int totalCaffeineGelsCount;
  final double totalCaffeineMg;
  final double fluidPerHourMl;
  final double totalFluidMl;
  final double sodiumPerHourMg;
  final double totalSodiumMg;

  // Itinerář a protokoly
  final PreRaceProtocol preRaceProtocol;
  final List<RaceFuelingCheckpoint> checkpoints;
  final List<String> tacticalGuidance;

  const RaceFuelingStrategy({
    required this.raceName,
    required this.distanceKm,
    required this.targetDuration,
    required this.targetPaceMinutesPerKm,
    required this.bodyWeightKg,
    required this.ambientTempC,
    required this.carbsPerHourGrams,
    required this.totalCarbsGrams,
    required this.totalGelsCount,
    required this.totalCaffeineGelsCount,
    required this.totalCaffeineMg,
    required this.fluidPerHourMl,
    required this.totalFluidMl,
    required this.sodiumPerHourMg,
    required this.totalSodiumMg,
    required this.preRaceProtocol,
    required this.checkpoints,
    required this.tacticalGuidance,
  });
}
