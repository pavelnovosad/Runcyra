import 'package:athletics_app/services/json_local_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group(
    'JsonLocalStore, JsonLocalListStore & KeyedJsonLocalStore (932200ec)',
    () {
      test(
        'JsonLocalListStore persists, skips corrupt items, and clears',
        () async {
          final store = JsonLocalListStore<Map<String, dynamic>>(
            key: 'test_list_store',
            fromJson: (json) => json,
            toJson: (item) => item,
          );

          expect(await store.load(), isEmpty);

          await store.save([
            {'id': 'a', 'v': 1},
            {'id': 'b', 'v': 2},
          ]);
          final loaded = await store.load();
          expect(loaded.length, 2);
          expect(loaded.first['id'], 'a');

          // Inject corrupt entry alongside valid entry
          final prefs = await SharedPreferences.getInstance();
          await prefs.setStringList('test_list_store', [
            '{"id":"ok","v":9}',
            '{corrupt-json',
            '"not-a-map"',
          ]);
          final recovered = await store.load();
          expect(recovered, [
            {'id': 'ok', 'v': 9},
          ]);

          await store.clear();
          expect(await store.load(), isEmpty);
        },
      );

      test('KeyedJsonLocalStore isolates keys and clears all caches', () async {
        final store = KeyedJsonLocalStore<Map<String, dynamic>>(
          keyPrefix: 'daily_note_',
          fromJson: (json) => json is Map
              ? Map<String, dynamic>.from(json)
              : <String, dynamic>{},
          toJson: (value) => value,
          empty: () => <String, dynamic>{},
        );

        await store.save('2026-12-30', {'text': 'easy'});
        await store.save('2026-12-31', {'text': 'tempo'});
        expect((await store.load('2026-12-30'))['text'], 'easy');
        expect((await store.load('2026-12-31'))['text'], 'tempo');

        store.clearCache();
        expect((await store.load('2026-12-30'))['text'], 'easy');

        await store.clear('2026-12-30');
        expect(await store.load('2026-12-30'), isEmpty);
        expect((await store.load('2026-12-31'))['text'], 'tempo');
      });
    },
  );
}
