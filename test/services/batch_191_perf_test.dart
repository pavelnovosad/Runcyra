import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/wellness/wellness_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    await SecureStorageService.instance.clear();
  });

  group('Batch 191 dynamic Hive key pruning & wellness cleanup', () {
    test(
      'pruneKeysWithPrefix caps wellness_day_annotation_* keeping newest dates descending',
      () async {
        final storage = SecureStorageService.instance;
        await storage.put('wellness_day_annotation_2025-01-01', '{"note":"a"}');
        await storage.put('wellness_day_annotation_2025-06-15', '{"note":"b"}');
        await storage.put('wellness_day_annotation_2026-03-10', '{"note":"c"}');
        await storage.put('wellness_day_annotation_2026-12-20', '{"note":"d"}');

        final deleted = await storage.pruneKeysWithPrefix(
          'wellness_day_annotation_',
          maxEntries: 2,
          sortDescending: true,
        );

        expect(deleted, 2);
        final remaining = storage.keysWithPrefix('wellness_day_annotation_')
          ..sort();
        expect(remaining, <String>[
          'wellness_day_annotation_2026-03-10',
          'wellness_day_annotation_2026-12-20',
        ]);
      },
    );

    test(
      'pruneKeysWithPrefix caps ai_chat_messages_cache_* honoring keepKeys LRU order',
      () async {
        final storage = SecureStorageService.instance;
        await storage.put('ai_chat_messages_cache_s1', '[]');
        await storage.put('ai_chat_messages_cache_s2', '[]');
        await storage.put('ai_chat_messages_cache_s3', '[]');
        await storage.put('ai_chat_messages_cache_s4', '[]');

        final deleted = await storage.pruneKeysWithPrefix(
          'ai_chat_messages_cache_',
          maxEntries: 2,
          keepKeys: const <String>[
            'ai_chat_messages_cache_s1',
            'ai_chat_messages_cache_s3',
            'ai_chat_messages_cache_s2',
          ],
        );

        expect(deleted, 2);
        final remaining = storage.keysWithPrefix('ai_chat_messages_cache_')
          ..sort();
        // Reversed keepKeys keeps s2 (most recent) and s3 (second most recent).
        expect(remaining, <String>[
          'ai_chat_messages_cache_s2',
          'ai_chat_messages_cache_s3',
        ]);
      },
    );

    test(
      'WellnessService saveDayAnnotation removes empty annotation instead of storing tombstone',
      () async {
        final service = WellnessService.instance;
        final date = DateTime(2026, 12, 20);
        const key = 'wellness_day_annotation_2026-12-20';

        await service.saveDayAnnotation(
          WellnessDayAnnotation(
            date: date,
            tags: const <String>['Stress'],
            note: 'Heavy workday',
          ),
        );
        expect(SecureStorageService.instance.getString(key), isNotNull);

        await service.saveDayAnnotation(
          WellnessDayAnnotation(
            date: date,
            tags: const <String>[],
            note: '   ',
          ),
        );
        expect(SecureStorageService.instance.getString(key), isNull);
      },
    );
  });
}
