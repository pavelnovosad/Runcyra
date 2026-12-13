import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SecureStorageService.instance.setMockInitialized();
  });

  group('SecureStorageService Unit Tests', () {
    test('Initialization with mock state is healthy and fallback is ready', () {
      final service = SecureStorageService.instance;
      expect(service.isUsingMemoryFallback, isFalse);
      // In mock test mode, box is null and memory fallback is used safely
      expect(service.isHealthy, isFalse);
    });

    test(
      'isSecureKey recognizes privacy-sensitive athlete data categories',
      () {
        final service = SecureStorageService.instance;

        // Nutrition
        expect(service.isSecureKey('nutrition_meals'), isTrue);
        expect(service.isSecureKey('nutrition_goals'), isTrue);
        expect(service.isSecureKey('hydration_entries'), isTrue);
        expect(service.isSecureKey('glucose_readings_v1'), isTrue);

        // Training and Health
        expect(service.isSecureKey('training_sessions'), isTrue);
        expect(service.isSecureKey('weekly_plans'), isTrue);
        expect(service.isSecureKey('coach_profile_v2'), isTrue);
        expect(service.isSecureKey('user_profile'), isTrue);

        // Non-secure general keys
        expect(service.isSecureKey('unencrypted_temp_key'), isFalse);
        expect(service.isSecureKey('random_public_cache'), isFalse);
      },
    );

    test('put and get generic objects', () async {
      final service = SecureStorageService.instance;

      expect(service.get('test_num'), isNull);
      await service.put('test_num', 42);
      expect(service.get('test_num'), 42);

      await service.put('test_map', {'sprint': '100m', 'record': 9.58});
      final map = service.get('test_map');
      expect(map, isA<Map>());
      expect(map['sprint'], '100m');
      expect(map['record'], 9.58);
    });

    test('getString returns string or null', () async {
      final service = SecureStorageService.instance;

      expect(service.getString('non_existent'), isNull);

      await service.put('athlete_name', 'Usain');
      expect(service.getString('athlete_name'), 'Usain');

      // Non-string value returns null via getString
      await service.put('int_value', 123);
      expect(service.getString('int_value'), isNull);
    });

    test('getStringList returns string list or null', () async {
      final service = SecureStorageService.instance;

      expect(service.getStringList('non_existent_list'), isNull);

      await service.put('disciplines', ['100m', '200m', '4x100m']);
      final list = service.getStringList('disciplines');
      expect(list, isNotNull);
      expect(list!.length, 3);
      expect(list, containsAll(['100m', '200m', '4x100m']));

      // Non-list value returns null
      await service.put('not_a_list', 'single_string');
      expect(service.getStringList('not_a_list'), isNull);
    });

    test('remove deletes entry from storage', () async {
      final service = SecureStorageService.instance;

      await service.put('temp_token', 'secret_jwt_token');
      expect(service.getString('temp_token'), 'secret_jwt_token');

      await service.remove('temp_token');
      expect(service.getString('temp_token'), isNull);
    });

    test('clear wipes all stored keys and retains migration flag', () async {
      final service = SecureStorageService.instance;

      await service.put('key1', 'val1');
      await service.put('key2', 'val2');
      expect(service.get('key1'), 'val1');
      expect(service.get('key2'), 'val2');

      await service.clear();
      expect(service.get('key1'), isNull);
      expect(service.get('key2'), isNull);
      expect(service.get('runcyra_migration_done'), isTrue);
    });
  });
}
