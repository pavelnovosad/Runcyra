import 'package:athletics_app/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DisciplineRecord personal best progression', () {
    test('ignores newer non-PR results when resolving previous record', () {
      final record = DisciplineRecord(
        discipline: '1000m',
        entries: [
          RecordEntry(performance: '3:30.0', date: DateTime(2024, 1, 10)),
          RecordEntry(performance: '3:20.0', date: DateTime(2024, 2, 10)),
          RecordEntry(performance: '3:25.0', date: DateTime(2024, 3, 10)),
          RecordEntry(performance: '3:15.0', date: DateTime(2024, 4, 10)),
        ],
      );

      expect(record.current?.performance, '3:15.0');
      expect(record.previous?.performance, '3:20.0');
      expect(record.previous?.date, DateTime(2024, 2, 10));
    });

    test('uses activity date even when older best is imported later', () {
      final record = DisciplineRecord(
        discipline: '1000m',
        entries: [
          RecordEntry(performance: '3:20.0', date: DateTime(2024, 5, 10)),
          RecordEntry(performance: '3:25.0', date: DateTime(2024, 6, 10)),
          RecordEntry(performance: '3:15.0', date: DateTime(2024, 4, 10)),
        ],
      );

      expect(record.current?.performance, '3:15.0');
      expect(record.current?.date, DateTime(2024, 4, 10));
      expect(record.previous, isNull);
    });

    test('supports higher-is-better disciplines', () {
      final record = DisciplineRecord(
        discipline: 'Long Jump',
        entries: [
          RecordEntry(performance: '6.40', date: DateTime(2024, 1, 10)),
          RecordEntry(performance: '6.55', date: DateTime(2024, 2, 10)),
          RecordEntry(performance: '6.48', date: DateTime(2024, 3, 10)),
          RecordEntry(performance: '6.72', date: DateTime(2024, 4, 10)),
        ],
      );

      expect(record.current?.performance, '6.72');
      expect(record.previous?.performance, '6.55');
    });

    test('supports cycling power records with watt suffixes', () {
      final record = DisciplineRecord(
        discipline: 'Bike Power 5m',
        entries: [
          RecordEntry(performance: '310 W', date: DateTime(2024, 1, 10)),
          RecordEntry(performance: '305 W', date: DateTime(2024, 2, 10)),
          RecordEntry(performance: '325 W', date: DateTime(2024, 3, 10)),
        ],
      );

      expect(record.current?.performance, '325 W');
      expect(record.previous?.performance, '310 W');
    });
  });
}
