import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../models/user_profile.dart';

enum ShoeWearAlertLevel { ok, warning85, critical100 }

@immutable
class ShoeWearAlert {
  const ShoeWearAlert({
    required this.equipment,
    required this.level,
    required this.usagePercent,
    required this.remainingKm,
    required this.headline,
    required this.detail,
  });

  final EquipmentItem equipment;
  final ShoeWearAlertLevel level;
  final double usagePercent;
  final double remainingKm;
  final String headline;
  final String detail;
}

class ShoeWearAlertEvaluator {
  const ShoeWearAlertEvaluator._();

  static const double warningThresholdPercent = 85.0;
  static const double criticalThresholdPercent = 100.0;

  static ShoeWearAlert evaluate(EquipmentItem item) {
    final maxKm = item.effectiveMaxDistanceKm > 0
        ? item.effectiveMaxDistanceKm
        : 700.0;
    final rawPercent = (item.totalDistance / maxKm) * 100.0;
    final usagePercent = math.max(0.0, rawPercent);
    final remainingKm = math.max(0.0, maxKm - item.totalDistance);

    if (usagePercent >= criticalThresholdPercent) {
      return ShoeWearAlert(
        equipment: item,
        level: ShoeWearAlertLevel.critical100,
        usagePercent: usagePercent,
        remainingKm: 0.0,
        headline:
            'Boty ${item.name} překročily životnost (${usagePercent.round()} %)',
        detail:
            'Naběháno ${item.totalDistance.toStringAsFixed(0)} / ${maxKm.toStringAsFixed(0)} km. Zvaž výměnu obuvi.',
      );
    }

    if (usagePercent >= warningThresholdPercent) {
      return ShoeWearAlert(
        equipment: item,
        level: ShoeWearAlertLevel.warning85,
        usagePercent: usagePercent,
        remainingKm: remainingKm,
        headline:
            'Boty ${item.name} se blíží konci životnosti (${usagePercent.round()} %)',
        detail:
            'Zbývá cca ${remainingKm.toStringAsFixed(0)} km z ${maxKm.toStringAsFixed(0)} km limitu.',
      );
    }

    return ShoeWearAlert(
      equipment: item,
      level: ShoeWearAlertLevel.ok,
      usagePercent: usagePercent,
      remainingKm: remainingKm,
      headline: '${item.name} v dobré kondici (${usagePercent.round()} %)',
      detail:
          'Zbývá ${remainingKm.toStringAsFixed(0)} km z ${maxKm.toStringAsFixed(0)} km limitu.',
    );
  }
}
