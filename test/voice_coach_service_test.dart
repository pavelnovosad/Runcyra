import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/coach/voice_coach_service.dart';

void main() {
  group('VoiceCoachService', () {
    late VoiceCoachService service;

    setUp(() {
      service = VoiceCoachService();
    });

    tearDown(() {
      service.dispose();
    });

    test('initial state is not initialized', () {
      expect(service.isInitialized, isFalse);
      expect(service.isListening, isFalse);
      expect(service.isAvailable, isFalse);
    });

    test('initialize sets isInitialized to true', () async {
      // In test environment, SpeechToText may not be available
      // but initialize should still succeed gracefully
      await service.initialize();
      expect(service.isInitialized, isTrue);
    });

    test('stop sets isListening to false', () {
      service.stop();
      expect(service.isListening, isFalse);
    });

    test('partialResults stream emits values', () async {
      // Listen for partial results before calling listen
      final partials = <String>[];
      final sub = service.partialResults.listen(partials.add);

      // Initialize first (will likely fail in test env, giving simulated mode)
      await service.initialize();

      // If not available, listen will use simulated mode
      if (!service.isAvailable) {
        final result = await service.listen(localeId: 'cs_CZ');
        expect(result, isNotNull);
        expect(partials, isNotEmpty);
      }

      await sub.cancel();
    });

    test('customSimulatedTranscript overrides default', () async {
      await service.initialize();

      if (!service.isAvailable) {
        const custom = 'Vlastní testovací text';
        final result = await service.listen(customSimulatedTranscript: custom);
        expect(result, custom);
      }
    });

    test(
      'stop resolves simulated listen with accumulated partial text',
      () async {
        await service.initialize();

        if (!service.isAvailable) {
          final future = service.listen(
            customSimulatedTranscript: 'one two three four five six',
          );
          await Future<void>.delayed(const Duration(milliseconds: 450));
          service.stop();
          final result = await future;
          expect(service.isListening, isFalse);
          expect(result, isNotNull);
          expect(result!.isNotEmpty, isTrue);
        }
      },
    );

    test('cancel aborts simulated listen and resolves with null', () async {
      await service.initialize();

      if (!service.isAvailable) {
        final future = service.listen(
          customSimulatedTranscript: 'one two three four five six',
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        service.cancel();
        final result = await future;
        expect(service.isListening, isFalse);
        expect(result, isNull);
      }
    });

    test(
      'listen defaults to unlimited duration (maxDuration is nullable)',
      () async {
        await service.initialize();
        if (!service.isAvailable) {
          final result = await service.listen(
            maxDuration: null,
            customSimulatedTranscript: 'alpha beta',
          );
          expect(result, 'alpha beta');
        }
      },
    );
  });

  group('Voice input SC 2.2.1 contract guards (acc85ce4)', () {
    test(
      'VoiceCoachService has no forced default timeout and uses dictation mode',
      () {
        final src = File(
          'lib/services/coach/voice_coach_service.dart',
        ).readAsStringSync();
        expect(src, contains('Duration? maxDuration,'));
        expect(src, contains('listenMode: ListenMode.dictation'));
        expect(src, contains('void cancel()'));
        expect(src, isNot(contains('Duration(seconds: 10)')));
        expect(src, isNot(contains('Future.delayed(maxDuration')));
      },
    );

    test(
      'AiCoachChatScreen removes auto-submit/dismiss and exposes Stop/Send/Retry/Cancel',
      () {
        final src = File(
          'lib/screens/training/ai_coach_chat_screen.dart',
        ).readAsStringSync();
        final modalSrc = src.substring(
          src.indexOf('class _LiveVoiceRecordingModalState'),
        );
        expect(
          modalSrc,
          isNot(contains('maxDuration: const Duration(seconds: 10)')),
        );
        expect(modalSrc, isNot(contains('Duration(milliseconds: 800)')));
        expect(modalSrc, isNot(contains('Duration(milliseconds: 500)')));
        expect(modalSrc, contains("'Stop'.tr(context)"));
        expect(modalSrc, contains("'Retry'.tr(context)"));
        expect(modalSrc, contains("'Send'.tr(context)"));
        expect(modalSrc, contains("'Review transcript'.tr(context)"));
        expect(
          modalSrc,
          contains("'No speech detected. Tap Retry to try again.'.tr(context)"),
        );
        expect(modalSrc, contains('widget.voiceService.cancel()'));
      },
    );

    test(
      'AddFoodScreen keeps mic enabled as Stop control and disposes service',
      () {
        final src = File(
          'lib/screens/nutrition/add_food_screen.dart',
        ).readAsStringSync();
        expect(src, contains('_voiceCoach.stop'));
        expect(src, contains("'Stop voice entry'.tr(context)"));
        expect(src, contains('_voiceCoach.partialResults.listen'));
        expect(src, contains('_voiceCoach.dispose()'));
      },
    );
  });
}
