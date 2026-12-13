import 'package:athletics_app/models/glucose_command_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app can create a CGM "connection" without any vendor integration behind
/// it, and derives a plausible glucose value from meals and training. That is
/// fine as an inference — but a hypoglycemia warning must never fire on it.
void main() {
  CgmConnection connection({bool isSimulated = true}) {
    return CgmConnection(
      provider: CgmProvider.dexcom,
      connectedAt: DateTime(2026, 3, 1, 7),
      sensorLabel: 'Dexcom G7 (odhad)',
      streamMinutesFresh: 8,
      wearHours: 6,
      isSimulated: isSimulated,
    );
  }

  group('CgmConnection', () {
    test('a connection is simulated unless something proves otherwise', () {
      expect(
        CgmConnection(
          provider: CgmProvider.libre,
          connectedAt: DateTime(2026, 3, 1),
          sensorLabel: 'Libre 3',
          streamMinutesFresh: 10,
          wearHours: 4,
        ).isSimulated,
        isTrue,
      );
    });

    test('the flag survives a round trip through storage', () {
      for (final simulated in <bool>[true, false]) {
        final restored = CgmConnection.fromJson(
          connection(isSimulated: simulated).toJson(),
        );
        expect(restored.isSimulated, simulated);
      }
    });

    test('a connection stored before the flag existed counts as simulated', () {
      final legacy = connection().toJson()..remove('isSimulated');

      expect(CgmConnection.fromJson(legacy).isSimulated, isTrue);
    });
  });
}
