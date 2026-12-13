import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    HapticService.resetForTesting();
    await HapticService.init();
  });

  group('HapticService Unit Tests', () {
    test('Default configuration is enabled', () {
      expect(HapticService.isEnabled, isTrue);
    });

    test(
      'Toggling enabled persists to SharedPreferences and updates state',
      () async {
        await HapticService.setEnabled(false);
        expect(HapticService.isEnabled, isFalse);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('app_haptics_enabled'), isFalse);

        await HapticService.setEnabled(true);
        expect(HapticService.isEnabled, isTrue);
        expect(prefs.getBool('app_haptics_enabled'), isTrue);
      },
    );

    test('Concurrent init calls resolve safely with memoization', () async {
      HapticService.resetForTesting();
      await Future.wait([
        HapticService.init(),
        HapticService.init(),
        HapticService.init(),
      ]);
      expect(HapticService.isEnabled, isTrue);
    });

    test(
      'All direct haptic triggers execute cleanly without throwing',
      () async {
        await HapticService.selection();
        await HapticService.light();
        await HapticService.medium();
        await HapticService.heavy();
        await HapticService.success();
        await HapticService.warning();
        await HapticService.error();
      },
    );

    test('All dynamic string triggers execute cleanly', () async {
      final triggerNames = [
        'selection',
        'light',
        'medium',
        'heavy',
        'success',
        'warning',
        'error',
        'unrecognized_type_fallback',
      ];

      for (final name in triggerNames) {
        await HapticService.trigger(name);
      }
    });

    test('When disabled, triggers no-op and do not throw', () async {
      await HapticService.setEnabled(false);
      expect(HapticService.isEnabled, isFalse);

      await HapticService.selection();
      await HapticService.light();
      await HapticService.medium();
      await HapticService.heavy();
      await HapticService.success();
      await HapticService.warning();
      await HapticService.error();
      await HapticService.trigger('selection');
    });

    test('resetForTesting restores initial state', () async {
      await HapticService.setEnabled(false);
      expect(HapticService.isEnabled, isFalse);

      HapticService.resetForTesting();
      // After reset, reading isEnabled triggers lazy load which defaults to true if prefs empty
      expect(HapticService.isEnabled, isTrue);
    });
  });
}
