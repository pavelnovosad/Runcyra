import 'package:athletics_app/models/habit_models.dart';
import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/streak_meaning_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/streak_meaning_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StreakMeaningService', () {
    test('prioritizes live protein streak when fuel support is strongest', () {
      final service = StreakMeaningService();
      final snapshot = service.build(
        sessions: <TrainingSession>[_session(dayOffset: -1)],
        meals: <FoodEntry>[
          _proteinEntry(dayOffset: 0, proteinGrams: 140),
          _proteinEntry(dayOffset: -1, proteinGrams: 138),
          _proteinEntry(dayOffset: -2, proteinGrams: 142),
          _proteinEntry(dayOffset: -3, proteinGrams: 135),
        ],
        proteinTarget: 150,
        recoveryCheckIns: <RecoveryCheckIn>[
          _checkIn(dayOffset: -1, readinessProxy: 70),
        ],
        now: DateTime(2026, 5, 22, 9),
      );

      expect(snapshot.lanes.first.type, MeaningfulStreakType.protein);
      expect(snapshot.lanes.first.isPrimary, isTrue);
      expect(snapshot.lanes.first.dayCount, 4);
      expect(snapshot.lanes.first.statusLabel, 'Live today');
      expect(snapshot.primaryLabel, '4-day protein streak');
    });

    test(
      'keeps recovery streak on the line when only yesterday is qualified',
      () {
        final service = StreakMeaningService();
        final snapshot = service.build(
          sessions: const <TrainingSession>[],
          meals: const <FoodEntry>[],
          proteinTarget: 150,
          recoveryCheckIns: <RecoveryCheckIn>[
            _checkIn(dayOffset: -1, readinessProxy: 74),
            _checkIn(dayOffset: -2, readinessProxy: 72),
            _checkIn(dayOffset: -3, readinessProxy: 69),
          ],
          now: DateTime(2026, 5, 22, 9),
        );

        final recoveryLane = snapshot.lanes.firstWhere(
          (lane) => lane.type == MeaningfulStreakType.recovery,
        );
        expect(recoveryLane.dayCount, 3);
        expect(recoveryLane.statusLabel, 'On the line');
        expect(recoveryLane.nextAction, contains('check-in'));
      },
    );

    test('falls back to discipline lane when no other streak is active', () {
      final service = StreakMeaningService();
      final snapshot = service.build(
        sessions: <TrainingSession>[
          _session(dayOffset: -1),
          _session(dayOffset: -2),
          _session(dayOffset: -3),
        ],
        meals: <FoodEntry>[_proteinEntry(dayOffset: -4, proteinGrams: 150)],
        proteinTarget: 150,
        recoveryCheckIns: <RecoveryCheckIn>[
          _checkIn(dayOffset: -4, readinessProxy: 70),
        ],
        now: DateTime(2026, 5, 22, 9),
      );

      expect(snapshot.lanes.first.type, MeaningfulStreakType.discipline);
      expect(snapshot.lanes.first.dayCount, 3);
      expect(snapshot.returnHook, contains('training signal'));
    });
  });
}

TrainingSession _session({required int dayOffset}) {
  return TrainingSession(
    id: 'session_$dayOffset',
    dateTime: DateTime(2026, 5, 22, 7).add(Duration(days: dayOffset)),
    distance: 8,
    duration: const Duration(minutes: 42),
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: 6,
    activityType: ActivityType.running,
  );
}

FoodEntry _proteinEntry({
  required int dayOffset,
  required double proteinGrams,
}) {
  return FoodEntry(
    id: 'meal_$dayOffset',
    food: Food(
      id: 'food_$dayOffset',
      name: 'Protein Bowl',
      calories: proteinGrams * 4,
      protein: proteinGrams,
      carbs: 0,
      fat: 0,
    ),
    amount: 100,
    timestamp: DateTime(2026, 5, 22, 12).add(Duration(days: dayOffset)),
    mealType: MealType.lunch,
  );
}

RecoveryCheckIn _checkIn({
  required int dayOffset,
  required int readinessProxy,
}) {
  final energy = readinessProxy >= 72 ? 5 : 4;
  final mood = readinessProxy >= 70 ? 4 : 3;
  final sleep = readinessProxy >= 70 ? 4 : 3;
  final soreness = readinessProxy >= 70 ? 2 : 3;
  final stress = readinessProxy >= 70 ? 2 : 3;
  return RecoveryCheckIn(
    date: DateTime(2026, 5, 22, 8).add(Duration(days: dayOffset)),
    energy: energy,
    mood: mood,
    soreness: soreness,
    stress: stress,
    sleepQuality: sleep,
    note: '',
  );
}
