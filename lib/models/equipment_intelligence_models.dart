import 'training_session.dart';

enum EquipmentIntelligenceSignalTone { stable, opportunity, warning }

class EquipmentActivityBreakdownEntry {
  const EquipmentActivityBreakdownEntry({
    required this.activityType,
    required this.label,
    required this.distanceKm,
  });

  final ActivityType activityType;
  final String label;
  final double distanceKm;
}

enum RunnerWeightClass {
  lightweight, // < 65 kg (multiplier: 0.85)
  midweight, // 65-80 kg (multiplier: 1.0)
  heavyweight, // 80-95 kg (multiplier: 1.25)
  ultraheavy, // > 95 kg (multiplier: 1.5)
}

class EquipmentUsageSummary {
  const EquipmentUsageSummary({
    required this.equipmentId,
    required this.linkedDistanceKm,
    required this.displayDistanceKm,
    required this.activityCount,
    required this.lastUsedAt,
    required this.activityBreakdown,
    this.cushioningIntegrity = 1.0,
    this.effectiveDistanceKm = 0.0,
    this.wetRunCount = 0,
    this.isCarbonPlated = false,
    this.carbonPlateIntegrity,
    this.decayRateModifier = 1.0,
    this.wearPercentage = 0.0,
    this.weightClass = RunnerWeightClass.midweight,
  });

  final String equipmentId;
  final double linkedDistanceKm;
  final double displayDistanceKm;
  final int activityCount;
  final DateTime? lastUsedAt;
  final List<EquipmentActivityBreakdownEntry> activityBreakdown;

  // Dynamic cushioning & fatigue metrics
  final double cushioningIntegrity; // 0.0 to 1.0 (1.0 = brand new cushioning)
  final double
  effectiveDistanceKm; // Distance adjusted for weight, terrain, wetness
  final int wetRunCount; // Sessions logged under wet/muddy conditions
  final bool isCarbonPlated; // Premium carbon racing shoes (lower mileage life)
  final double? carbonPlateIntegrity; // Plate stiffness snap index (0.0 to 1.0)
  final double
  decayRateModifier; // Combined scaling factor of all environmental stresses
  final double wearPercentage; // Detailed physical wear: 0.0 to 100.0%+
  final RunnerWeightClass weightClass;
}

class EquipmentIntelligenceSignal {
  const EquipmentIntelligenceSignal({
    required this.title,
    required this.detail,
    required this.tone,
    this.equipmentId,
  });

  final String title;
  final String detail;
  final EquipmentIntelligenceSignalTone tone;
  final String? equipmentId;
}

class EquipmentIntelligenceSnapshot {
  const EquipmentIntelligenceSnapshot({
    required this.usageByEquipmentId,
    required this.totalTrackedDistanceKm,
    required this.totalLinkedActivities,
    required this.activeCount,
    required this.retiredCount,
    required this.defaultsCount,
    required this.gearInRotation,
    required this.highestMileageEquipmentId,
    required this.rotationCandidateEquipmentId,
    required this.unlinkedEquipmentIds,
    required this.staleEquipmentIds,
    required this.overloadedEquipmentIds,
    required this.missingRunningDefault,
    required this.missingCyclingDefault,
    required this.signals,
  });

  const EquipmentIntelligenceSnapshot.empty()
    : usageByEquipmentId = const <String, EquipmentUsageSummary>{},
      totalTrackedDistanceKm = 0,
      totalLinkedActivities = 0,
      activeCount = 0,
      retiredCount = 0,
      defaultsCount = 0,
      gearInRotation = 0,
      highestMileageEquipmentId = null,
      rotationCandidateEquipmentId = null,
      unlinkedEquipmentIds = const <String>[],
      staleEquipmentIds = const <String>[],
      overloadedEquipmentIds = const <String>[],
      missingRunningDefault = false,
      missingCyclingDefault = false,
      signals = const <EquipmentIntelligenceSignal>[];

  final Map<String, EquipmentUsageSummary> usageByEquipmentId;
  final double totalTrackedDistanceKm;
  final int totalLinkedActivities;
  final int activeCount;
  final int retiredCount;
  final int defaultsCount;
  final int gearInRotation;
  final String? highestMileageEquipmentId;
  final String? rotationCandidateEquipmentId;
  final List<String> unlinkedEquipmentIds;
  final List<String> staleEquipmentIds;
  final List<String> overloadedEquipmentIds;
  final bool missingRunningDefault;
  final bool missingCyclingDefault;
  final List<EquipmentIntelligenceSignal> signals;
}
