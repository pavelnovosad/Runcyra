import '../../models/training_session.dart';

enum TrainingSportFilter { all, running, trail, cycling, walking, strength }

extension TrainingSportFilterX on TrainingSportFilter {
  String get label {
    switch (this) {
      case TrainingSportFilter.all:
        return 'Vše';
      case TrainingSportFilter.running:
        return 'Běh';
      case TrainingSportFilter.trail:
        return 'Trail';
      case TrainingSportFilter.cycling:
        return 'Kolo';
      case TrainingSportFilter.walking:
        return 'Chůze';
      case TrainingSportFilter.strength:
        return 'Posilování';
    }
  }

  bool matches(ActivityType type) {
    switch (this) {
      case TrainingSportFilter.all:
        return true;
      case TrainingSportFilter.running:
        return type == ActivityType.running;
      case TrainingSportFilter.trail:
        return type == ActivityType.trailRunning;
      case TrainingSportFilter.cycling:
        return type == ActivityType.cycling ||
            type == ActivityType.mountainBiking;
      case TrainingSportFilter.walking:
        return type == ActivityType.walking || type == ActivityType.hiking;
      case TrainingSportFilter.strength:
        return type == ActivityType.strengthTraining ||
            type == ActivityType.workout ||
            type == ActivityType.yoga;
    }
  }
}

class TrainingLogFilter {
  const TrainingLogFilter._();

  static List<TrainingSession> apply(
    List<TrainingSession> sessions, {
    required TrainingSportFilter sportFilter,
    String query = '',
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    if (sportFilter == TrainingSportFilter.all && normalizedQuery.isEmpty) {
      return sessions;
    }

    return sessions
        .where((session) {
          if (!sportFilter.matches(session.activityType)) {
            return false;
          }
          if (normalizedQuery.isEmpty) {
            return true;
          }
          final haystack = <String>[
            session.displayTitle,
            session.notes ?? '',
            session.activityTypeLabel ?? '',
            session.trainingTag ?? '',
            session.activityType.displayName,
          ].join(' ').toLowerCase();
          return haystack.contains(normalizedQuery);
        })
        .toList(growable: false);
  }

  static Set<String> findPersonalBestSessionIds(
    List<TrainingSession> sessions,
  ) {
    final runSessions = sessions
        .where(
          (s) =>
              (s.activityType == ActivityType.running ||
                  s.activityType == ActivityType.trailRunning) &&
              s.distance >= 1.0 &&
              s.duration.inSeconds > 0,
        )
        .toList(growable: false);

    if (runSessions.length < 2) {
      return const <String>{};
    }

    final pbIds = <String>{};
    final brackets = <String, List<TrainingSession>>{
      '1_5': <TrainingSession>[],
      '5_10': <TrainingSession>[],
      '10_21': <TrainingSession>[],
      '21_plus': <TrainingSession>[],
    };

    for (final session in runSessions) {
      final d = session.distance;
      if (d < 5.0) {
        brackets['1_5']!.add(session);
      } else if (d < 10.0) {
        brackets['5_10']!.add(session);
      } else if (d < 21.0) {
        brackets['10_21']!.add(session);
      } else {
        brackets['21_plus']!.add(session);
      }
    }

    for (final group in brackets.values) {
      if (group.length < 2) continue;
      TrainingSession? best;
      var bestPace = double.infinity;
      for (final s in group) {
        final paceSec = s.averagePaceSecondsPerKm;
        final pace = (paceSec != null && paceSec > 0)
            ? paceSec
            : (s.duration.inSeconds / s.distance);
        if (pace > 0 && pace < bestPace) {
          bestPace = pace;
          best = s;
        }
      }
      if (best != null) {
        pbIds.add(best.id);
      }
    }

    if (runSessions.length >= 3) {
      TrainingSession? longest;
      for (final s in runSessions) {
        if (longest == null || s.distance > longest.distance) {
          longest = s;
        }
      }
      if (longest != null && longest.distance >= 10.0) {
        pbIds.add(longest.id);
      }
    }

    return pbIds;
  }
}
