import 'package:athletics_app/services/json_local_store.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized(healthy: true);
  });

  group('JsonLocalStore (932200ec)', () {
    test(
      'SharedPreferences backend round-trips, recovers from corrupt JSON, and clears',
      () async {
        final store = JsonLocalStore<Map<String, int>>(
          key: 'test_json_store_prefs',
          fromJson: (raw) => Map<String, int>.from(raw! as Map),
          toJson: (value) => value,
          empty: () => <String, int>{},
        );

        expect(await store.load(), isEmpty);

        await store.save({'a': 1, 'b': 2});
        expect(await store.load(), {'a': 1, 'b': 2});

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('test_json_store_prefs', '{corrupt json');
        expect(await store.load(), isEmpty);

        await store.clear();
        expect(prefs.getString('test_json_store_prefs'), isNull);
      },
    );

    test(
      'SecureStorageService backend round-trips, migrates legacy, and respects clearEpoch',
      () async {
        final store = JsonLocalStore<List<String>>(
          key: 'test_json_store_secure',
          secure: true,
          fromJson: (raw) => List<String>.from(raw! as List),
          toJson: (value) => value,
          empty: () => <String>[],
        );

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('test_json_store_secure', '["legacy"]');
        expect(await store.load(), ['legacy']);

        await store.save(['v1', 'v2']);
        expect(prefs.getString('test_json_store_secure'), isNull);
        expect(await store.load(), ['v1', 'v2']);

        await SecureStorageService.instance.clear();
        expect(await store.load(), isEmpty);
      },
    );
  });
}
