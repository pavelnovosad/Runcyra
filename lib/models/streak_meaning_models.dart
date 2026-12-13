enum MeaningfulStreakType { discipline, protein, recovery }

class MeaningfulStreakLane {
  const MeaningfulStreakLane({
    required this.type,
    required this.title,
    required this.dayCount,
    required this.statusLabel,
    required this.headline,
    required this.summary,
    required this.nextAction,
    required this.progress,
    required this.isPrimary,
  });

  final MeaningfulStreakType type;
  final String title;
  final int dayCount;
  final String statusLabel;
  final String headline;
  final String summary;
  final String nextAction;
  final double progress;
  final bool isPrimary;
}

class MeaningfulStreakSnapshot {
  const MeaningfulStreakSnapshot({
    required this.headline,
    required this.summary,
    required this.returnHook,
    required this.primaryLabel,
    required this.lanes,
  });

  final String headline;
  final String summary;
  final String returnHook;
  final String primaryLabel;
  final List<MeaningfulStreakLane> lanes;
}
