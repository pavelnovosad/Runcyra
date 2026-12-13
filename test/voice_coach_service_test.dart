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
  });
}
