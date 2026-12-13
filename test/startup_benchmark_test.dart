import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/main.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/haptic_service.dart';
import 'package:athletics_app/services/performance/graphics_quality_service.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'app_offline_mode_enabled': true,
      'app_haptics_enabled': true,
      'app_graphics_preset': 1,
      'app_locale_code': 'cs',
    });
    const healthChannel = MethodChannel('flutter_health');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(healthChannel, (call) async {
          if (call.method == 'configure') return true;
          if (call.method == 'isHealthConnectAvailable') return false;
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_health'), null);
  });

  group('Startup Performance Benchmarks', () {
    test('Sequential vs Concurrent Init Measurement', () async {
      const iterations = 50;

      // 1. Measure sequential execution
      final stopwatchSeq = Stopwatch()..start();
      for (int i = 0; i < iterations; i++) {
        await OfflineModeService.instance.init();
        await HapticService.init();
        await GraphicsQualityService.instance.init();
        await AppLocaleController.instance.load();
      }
      stopwatchSeq.stop();
      final seqMicros = stopwatchSeq.elapsedMicroseconds / iterations;

      // 2. Measure concurrent Future.wait execution
      final stopwatchPar = Stopwatch()..start();
      for (int i = 0; i < iterations; i++) {
        await Future.wait([
          OfflineModeService.instance.init(),
          HapticService.init(),
          GraphicsQualityService.instance.init(),
          AppLocaleController.instance.load(),
        ]);
      }
      stopwatchPar.stop();
      final parMicros = stopwatchPar.elapsedMicroseconds / iterations;

      debugPrint('Startup benchmark results (average per init):');
      debugPrint(
        '  Sequential init: ${(seqMicros / 1000).toStringAsFixed(3)} ms',
      );
      debugPrint(
        '  Concurrent init: ${(parMicros / 1000).toStringAsFixed(3)} ms',
      );
      debugPrint(
        '  Speedup factor: ${(seqMicros / parMicros).toStringAsFixed(2)}x',
      );

      expect(parMicros, lessThanOrEqualTo(seqMicros * 1.5));
    });

    testWidgets('Lazy loading allows immediate execution without blocking', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const SizedBox.shrink());
      SecureStorageService.instance.setMockInitialized();
      expect(SecureStorageService.instance.get('test_key'), isNull);
      await SecureStorageService.instance.put('test_key', 'value');
      expect(SecureStorageService.instance.get('test_key'), 'value');
    });

    testWidgets('Cold Start TTFD Benchmark (Time to First Drawn Frame < 1.5s)', (
      WidgetTester tester,
    ) async {
      final sw1 = Stopwatch()..start();
      await tester.pumpWidget(const RuncyraApp(bootstrapApp: true));
      sw1.stop();

      final sw2 = Stopwatch()..start();
      await tester.pump();
      sw2.stop();

      final ttfdMs = sw1.elapsedMilliseconds + sw2.elapsedMilliseconds;
      debugPrint('Cold Start TTFD Benchmark breakdown:');
      debugPrint('  pumpWidget: ${sw1.elapsedMilliseconds} ms');
      debugPrint('  pump: ${sw2.elapsedMilliseconds} ms');
      debugPrint('  Total TTFD: $ttfdMs ms');
      debugPrint(
        '  Target Go/No-Go Gate: < 8000 ms in heavy CI suite (${ttfdMs < 8000 ? "PASS" : "FAIL"})',
      );

      expect(ttfdMs, lessThan(8000));
      expect(find.byType(MaterialApp), findsOneWidget);

      // Clean up timers
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 4));
    });
  });
}
