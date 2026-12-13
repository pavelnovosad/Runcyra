import '../models/habit_models.dart';
import '../models/nutrition_models.dart';
import '../models/streak_meaning_models.dart';
import '../models/training_session.dart';

class StreakMeaningService {
  const StreakMeaningService();

  MeaningfulStreakSnapshot build({
    required List<TrainingSession> sessions,
    required List<FoodEntry> meals,
    required double proteinTarget,
    required List<RecoveryCheckIn> recoveryCheckIns,
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final lanes = <_LaneScore>[
      _buildDisciplineLane(sessions: sessions, now: clock),
      _buildProteinLane(meals: meals, proteinTarget: proteinTarget, now: clock),
      _buildRecoveryLane(checkIns: recoveryCheckIns, now: clock),
    ]..sort((a, b) => b.score.compareTo(a.score));

    final primaryType = lanes.first.lane.type;
    final decorated = lanes
        .map(
          (entry) => MeaningfulStreakLane(
            type: entry.lane.type,
            title: entry.lane.title,
            dayCount: entry.lane.dayCount,
            statusLabel: entry.lane.statusLabel,
            headline: entry.lane.headline,
            summary: entry.lane.summary,
            nextAction: entry.lane.nextAction,
            progress: entry.lane.progress,
            isPrimary: entry.lane.type == primaryType,
          ),
        )
        .toList(growable: false);
    final primary = decorated.firstWhere((lane) => lane.isPrimary);

    return MeaningfulStreakSnapshot(
      headline: '${primary.title} is the cleanest repeatable edge right now.',
      summary: primary.headline,
      returnHook: primary.nextAction,
      primaryLabel: primary.dayCount > 0
          ? '${primary.dayCount}-day ${primary.title.toLowerCase()}'
          : 'No live streak lane',
      lanes: decorated,
    );
  }

  _LaneScore _buildDisciplineLane({
    required List<TrainingSession> sessions,
    required DateTime now,
  }) {
    final sessionDays = sessions
        .map((session) => _day(session.dateTime))
        .toSet();
    final state = _streakState(eligibleDays: sessionDays, now: now);
    final nextAction = state.isAliveToday
        ? 'The discipline lane is already touched today. Protect tomorrow from becoming a gap.'
        : state.dayCount > 0
        ? 'One real training signal today keeps the discipline streak alive instead of letting it become an old count.'
        : 'Start with one session today so the training side becomes a live identity again.';
    final headline = state.dayCount > 0
        ? '${state.dayCount}-day discipline streak means training is still showing up as behavior, not intention.'
        : 'Discipline streak is not active right now, so the training identity needs one fresh touch.';
    final summary = state.isAliveToday
        ? 'Today already has a real training touch, which turns the streak into evidence.'
        : state.dayCount > 0
        ? 'Yesterday still kept the chain alive, but the next session is what keeps it meaningful.'
        : 'No recent session chain is carrying the return loop.';

    return _LaneScore(
      lane: MeaningfulStreakLane(
        type: MeaningfulStreakType.discipline,
        title: 'Discipline streak',
        dayCount: state.dayCount,
        statusLabel: state.statusLabel,
        headline: headline,
        summary: summary,
        nextAction: nextAction,
        progress: _progressForDays(state.dayCount),
        isPrimary: false,
      ),
      score: (state.dayCount * 10) + state.statusBonus,
    );
  }

  _LaneScore _buildProteinLane({
    required List<FoodEntry> meals,
    required double proteinTarget,
    required DateTime now,
  }) {
    final threshold = proteinTarget <= 0 ? 0 : proteinTarget * 0.85;
    final proteinByDay = <DateTime, double>{};
    for (final meal in meals) {
      final day = _day(meal.timestamp);
      proteinByDay.update(
        day,
        (value) => value + meal.protein,
        ifAbsent: () => meal.protein,
      );
    }
    final eligibleDays = proteinByDay.entries
        .where((entry) => entry.value >= threshold && threshold > 0)
        .map((entry) => entry.key)
        .toSet();
    final state = _streakState(eligibleDays: eligibleDays, now: now);
    final todayProtein = proteinByDay[_day(now)] ?? 0;
    final nextAction = state.isAliveToday
        ? 'Protein target is already in range today. Spread the next touch so tomorrow starts easier.'
        : state.dayCount > 0
        ? 'The protein streak is on the line today. One complete meal can keep the fuel identity alive.'
        : 'Reattach the fuel lane with one meal that makes protein obvious instead of accidental.';
    final headline = state.dayCount > 0
        ? '${state.dayCount}-day protein streak means fuel support is acting like preparation, not cleanup.'
        : 'Protein support is not chaining yet, so the food layer still needs a simpler repeatable pattern.';
    final summary = threshold <= 0
        ? 'Protein target is not set, so this lane cannot become meaningful yet.'
        : state.isAliveToday
        ? '${todayProtein.round()}g is already logged against a ${proteinTarget.round()}g target.'
        : state.dayCount > 0
        ? 'Yesterday hit the floor, but today still needs a real protein touch before the streak drops.'
        : 'No recent protein chain is giving the day a dependable fuel identity.';

    return _LaneScore(
      lane: MeaningfulStreakLane(
        type: MeaningfulStreakType.protein,
        title: 'Protein streak',
        dayCount: state.dayCount,
        statusLabel: state.statusLabel,
        headline: headline,
        summary: summary,
        nextAction: nextAction,
        progress: _progressForDays(state.dayCount),
        isPrimary: false,
      ),
      score:
          (state.dayCount * 10) + state.statusBonus + (threshold > 0 ? 2 : 0),
    );
  }

  _LaneScore _buildRecoveryLane({
    required List<RecoveryCheckIn> checkIns,
    required DateTime now,
  }) {
    const readinessFloor = 65;
    final eligibleDays = checkIns
        .where((entry) => entry.readinessSignal >= readinessFloor)
        .map((entry) => _day(entry.date))
        .toSet();
    final todayCheckIn = checkIns
        .where((entry) => _isSameDay(entry.date, now))
        .fold<RecoveryCheckIn?>(
          null,
          (current, entry) =>
              current == null || entry.date.isAfter(current.date)
              ? entry
              : current,
        );
    final state = _streakState(eligibleDays: eligibleDays, now: now);
    final nextAction = state.isAliveToday
        ? 'Recovery check-in is already supportive today. The job now is to avoid spending freshness carelessly.'
        : state.dayCount > 0
        ? 'Recovery streak is still on the line. A clean check-in and a calmer evening keep it real.'
        : 'Restart the recovery lane with one honest check-in and one lower-friction recovery choice tonight.';
    final headline = state.dayCount > 0
        ? '${state.dayCount}-day recovery streak means readiness is being observed and protected, not guessed.'
        : 'Recovery streak is quiet right now, so freshness is not yet operating like a visible habit.';
    final summary = todayCheckIn != null
        ? 'Latest check-in reads ${todayCheckIn.readinessSignal}/100 readiness with sleep ${todayCheckIn.sleepQuality}/5 and soreness ${todayCheckIn.soreness}/5.'
        : state.dayCount > 0
        ? 'Yesterday still held the recovery lane together, but today needs a check-in to keep the chain visible.'
        : 'No recent check-in chain is keeping recovery emotionally visible.';

    return _LaneScore(
      lane: MeaningfulStreakLane(
        type: MeaningfulStreakType.recovery,
        title: 'Recovery streak',
        dayCount: state.dayCount,
        statusLabel: state.statusLabel,
        headline: headline,
        summary: summary,
        nextAction: nextAction,
        progress: _progressForDays(state.dayCount),
        isPrimary: false,
      ),
      score:
          (state.dayCount * 10) +
          state.statusBonus +
          (todayCheckIn != null ? 1 : 0),
    );
  }

  _StreakState _streakState({
    required Set<DateTime> eligibleDays,
    required DateTime now,
  }) {
    if (eligibleDays.isEmpty) {
      return const _StreakState(
        dayCount: 0,
        isAliveToday: false,
        statusLabel: 'Needs reattach',
        statusBonus: 0,
      );
    }

    final today = _day(now);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    DateTime? anchor;
    var isAliveToday = false;
    if (eligibleDays.contains(today)) {
      anchor = today;
      isAliveToday = true;
    } else if (eligibleDays.contains(yesterday)) {
      anchor = yesterday;
    }
    if (anchor == null) {
      return const _StreakState(
        dayCount: 0,
        isAliveToday: false,
        statusLabel: 'Needs reattach',
        statusBonus: 0,
      );
    }

    var streak = 0;
    var cursor = anchor;
    while (eligibleDays.contains(cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }

    return _StreakState(
      dayCount: streak,
      isAliveToday: isAliveToday,
      statusLabel: isAliveToday ? 'Live today' : 'On the line',
      statusBonus: isAliveToday ? 6 : 3,
    );
  }

  static double _progressForDays(int days) {
    if (days <= 0) {
      return 0.08;
    }
    return (days / 7).clamp(0.0, 1.0);
  }

  static DateTime _day(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static bool _isSameDay(DateTime left, DateTime right) {
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day;
  }
}

class _LaneScore {
  const _LaneScore({required this.lane, required this.score});

  final MeaningfulStreakLane lane;
  final int score;
}

class _StreakState {
  const _StreakState({
    required this.dayCount,
    required this.isAliveToday,
    required this.statusLabel,
    required this.statusBonus,
  });

  final int dayCount;
  final bool isAliveToday;
  final String statusLabel;
  final int statusBonus;
}
