enum GamePerformanceBridgeLaneType {
  trainingTransfer,
  eventFit,
  fuelSupport,
  returnPressure,
}

class GamePerformanceBridgeLane {
  const GamePerformanceBridgeLane({
    required this.type,
    required this.title,
    required this.score,
    required this.status,
    required this.summary,
  });

  final GamePerformanceBridgeLaneType type;
  final String title;
  final int score;
  final String status;
  final String summary;
}

class GamePerformanceBridgeSnapshot {
  const GamePerformanceBridgeSnapshot({
    required this.syncScore,
    required this.syncLabel,
    required this.summary,
    required this.projectedBoostLabel,
    required this.clubImpactLabel,
    required this.recommendedAction,
    required this.recommendedDetail,
    required this.lanes,
  });

  final int syncScore;
  final String syncLabel;
  final String summary;
  final String projectedBoostLabel;
  final String clubImpactLabel;
  final String recommendedAction;
  final String recommendedDetail;
  final List<GamePerformanceBridgeLane> lanes;
}
