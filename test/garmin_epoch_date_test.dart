import 'package:athletics_app/services/garmin/garmin_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Garmin's Wellness API reports timestamps as Unix epoch seconds.
///
/// They used to be handed to `DateTime.tryParse`, which does not reject a bare
/// number — it reads '1712345678' as year 171234 — so every synced activity was
/// filed roughly 169,000 years in the future and vanished from every window the
/// app queries.
void main() {
  final service = GarminService.instance;

  group('dateFromEpochSeconds', () {
    test('reads epoch seconds as a real date', () {
      final parsed = service.dateFromEpochSeconds(1772323200);

      expect(parsed.year, 2026);
      expect(parsed.isAfter(DateTime(2020)), isTrue);
      expect(parsed.isBefore(DateTime(2100)), isTrue);
    });

    test('accepts the value as a string too', () {
      final fromNumber = service.dateFromEpochSeconds(1772323200);
      final fromString = service.dateFromEpochSeconds('1772323200');

      expect(fromString, fromNumber);
    });

    test('applies the local offset Garmin sends alongside it', () {
      final base = service.dateFromEpochSeconds(1772323200);
      final shifted = service.dateFromEpochSeconds(
        1772323200,
        offsetSeconds: 3600,
      );

      expect(shifted.difference(base), const Duration(hours: 1));
    });

    test('falls back to now for a missing or nonsensical value', () {
      final before = DateTime.now().subtract(const Duration(seconds: 5));

      for (final value in <Object?>[null, '', 'not-a-date', 0, -1]) {
        final parsed = service.dateFromEpochSeconds(value);
        expect(parsed.isAfter(before), isTrue, reason: 'for input $value');
        expect(
          parsed.isBefore(DateTime.now().add(const Duration(seconds: 5))),
          isTrue,
          reason: 'for input $value',
        );
      }
    });

    test('never returns a date thousands of years away', () {
      final parsed = service.dateFromEpochSeconds(1712345678);

      expect(parsed.year, lessThan(2100));
    });
  });
}
