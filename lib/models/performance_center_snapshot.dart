import 'wellness_functional_age.dart';
import 'wellness_snapshot.dart';

class PerformanceCenterMetric {
  const PerformanceCenterMetric({
    required this.label,
    required this.value,
    required this.unit,
    required this.status,
    required this.summary,
    required this.progress,
  });

  final String label;
  final String value;
  final String unit;
  final String status;
  final String summary;
  final double progress;
}

class PerformanceCenterCallout {
  const PerformanceCenterCallout({
    required this.title,
    required this.body,
    required this.positive,
  });

  final String title;
  final String body;
  final bool positive;
}

class PerformanceCenterJournalPulse {
  const PerformanceCenterJournalPulse({
    required this.date,
    required this.tags,
    required this.note,
    required this.readinessScore,
  });

  final DateTime date;
  final List<String> tags;
  final String note;
  final int readinessScore;
}

class PerformanceCenterSnapshot {
  const PerformanceCenterSnapshot({
    required this.generatedAt,
    required this.edgeScore,
    required this.edgeLabel,
    required this.edgeSummary,
    required this.bodyEnergy,
    required this.loadAlignment,
    required this.fuelScore,
    required this.connectedSources,
    required this.metrics,
    required this.callouts,
    required this.journalPulses,
    required this.todaysTrainingLoad,
    required this.rollingTrainingLoad,
    required this.hydrationProgress,
    required this.proteinProgress,
    required this.carbProgress,
    required this.calorieProgress,
    required this.wellnessSnapshot,
    required this.functionalAgeInsight,
  });

  final DateTime generatedAt;
  final int edgeScore;
  final String edgeLabel;
  final String edgeSummary;
  final int bodyEnergy;
  final int loadAlignment;
  final int fuelScore;
  final int connectedSources;
  final List<PerformanceCenterMetric> metrics;
  final List<PerformanceCenterCallout> callouts;
  final List<PerformanceCenterJournalPulse> journalPulses;
  final double todaysTrainingLoad;
  final double rollingTrainingLoad;
  final double hydrationProgress;
  final double proteinProgress;
  final double carbProgress;
  final double calorieProgress;
  final WellnessSnapshot wellnessSnapshot;
  final WellnessFunctionalAgeInsight? functionalAgeInsight;
}
