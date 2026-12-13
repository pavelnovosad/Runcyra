import 'package:athletics_app/models/equipment_intelligence_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/equipment_intelligence_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EquipmentIntelligenceService', () {
    test('flags overload, stale gear, and missing defaults', () {
      final service = EquipmentIntelligenceService();
      final now = DateTime(2026, 5, 21);

      final snapshot = service.build(
        now: now,
        equipment: <EquipmentItem>[
          EquipmentItem(
            id: 'shoe_a',
            name: 'Tempo One',
            category: EquipmentCategory.runningShoes,
            addedAt: DateTime(2026, 1, 1),
          ),
          EquipmentItem(
            id: 'shoe_b',
            name: 'Recovery Pair',
            category: EquipmentCategory.runningShoes,
            addedAt: DateTime(2026, 1, 15),
          ),
          EquipmentItem(
            id: 'bike_a',
            name: 'Road Machine',
            category: EquipmentCategory.bike,
            addedAt: DateTime(2026, 1, 1),
          ),
        ],
        sessions: <TrainingSession>[
          _session(
            id: 'run_1',
            dateTime: now.subtract(const Duration(days: 2)),
            distance: 320,
            equipmentId: 'shoe_a',
          ),
          _session(
            id: 'run_2',
            dateTime: now.subtract(const Duration(days: 5)),
            distance: 310,
            equipmentId: 'shoe_a',
          ),
          _session(
            id: 'run_3',
            dateTime: now.subtract(const Duration(days: 35)),
            distance: 18,
            equipmentId: 'shoe_b',
          ),
        ],
      );

      expect(snapshot.totalTrackedDistanceKm, 648);
      expect(snapshot.gearInRotation, 2);
      expect(snapshot.highestMileageEquipmentId, 'shoe_a');
      expect(snapshot.rotationCandidateEquipmentId, 'shoe_b');
      expect(snapshot.overloadedEquipmentIds, contains('shoe_a'));
      expect(snapshot.staleEquipmentIds, contains('shoe_b'));
      expect(snapshot.unlinkedEquipmentIds, contains('bike_a'));
      expect(snapshot.missingRunningDefault, isTrue);
      expect(snapshot.missingCyclingDefault, isTrue);
      expect(
        snapshot.signals.any(
          (signal) =>
              signal.tone == EquipmentIntelligenceSignalTone.warning &&
              signal.title.contains('Tempo One'),
        ),
        isTrue,
      );
      expect(
        snapshot.signals.any(
          (signal) => signal.title.contains('Chybí výchozí vybavení'),
        ),
        isTrue,
      );
    });

    test('recognizes stable rotation when defaults and coverage exist', () {
      final service = EquipmentIntelligenceService();
      final now = DateTime(2026, 5, 21);

      final snapshot = service.build(
        now: now,
        equipment: <EquipmentItem>[
          EquipmentItem(
            id: 'shoe_a',
            name: 'Daily Trainer',
            category: EquipmentCategory.runningShoes,
            addedAt: DateTime(2026, 1, 1),
            isDefault: true,
            defaultFor: EquipmentDefaultFor.running,
          ),
          EquipmentItem(
            id: 'shoe_b',
            name: 'Long Run Pair',
            category: EquipmentCategory.runningShoes,
            addedAt: DateTime(2026, 1, 10),
          ),
        ],
        sessions: <TrainingSession>[
          _session(
            id: 'run_1',
            dateTime: now.subtract(const Duration(days: 1)),
            distance: 26,
            equipmentId: 'shoe_a',
          ),
          _session(
            id: 'run_2',
            dateTime: now.subtract(const Duration(days: 3)),
            distance: 22,
            equipmentId: 'shoe_b',
          ),
        ],
      );

      expect(snapshot.missingRunningDefault, isFalse);
      expect(snapshot.missingCyclingDefault, isFalse);
      expect(snapshot.unlinkedEquipmentIds, isEmpty);
      expect(snapshot.staleEquipmentIds, isEmpty);
      expect(
        snapshot.signals.first.tone,
        EquipmentIntelligenceSignalTone.stable,
      );
      expect(snapshot.signals[1].title, contains('Long Run Pair'));
    });

    test('flags warning for shoes over 500km', () {
      final service = EquipmentIntelligenceService();
      final now = DateTime(2026, 5, 21);

      final snapshot = service.build(
        now: now,
        equipment: <EquipmentItem>[
          EquipmentItem(
            id: 'shoe_over_500',
            name: 'Old Reliable',
            category: EquipmentCategory.runningShoes,
            addedAt: DateTime(2026, 1, 1),
          ),
        ],
        sessions: <TrainingSession>[
          _session(
            id: 'long_run',
            dateTime: now.subtract(const Duration(days: 1)),
            distance: 510.0,
            equipmentId: 'shoe_over_500',
          ),
        ],
      );

      expect(
        snapshot.signals.any(
          (s) =>
              s.title.contains('Old Reliable') &&
              s.title.contains('překročila 500 km'),
        ),
        isTrue,
      );
      expect(
        snapshot.signals.any(
          (s) => s.tone == EquipmentIntelligenceSignalTone.warning,
        ),
        isTrue,
      );
    });
  });
}

TrainingSession _session({
  required String id,
  required DateTime dateTime,
  required double distance,
  required String equipmentId,
}) {
  return TrainingSession(
    id: id,
    dateTime: dateTime,
    distance: distance,
    duration: const Duration(hours: 1),
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: 6,
    equipmentId: equipmentId,
  );
}
