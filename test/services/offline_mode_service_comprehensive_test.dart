import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    OfflineModeService.instance.resetForTesting();
    await OfflineModeService.instance.init();
  });

  group('OfflineModeService Comprehensive Unit Tests', () {
    test('Default mode is standalone offline-first', () {
      expect(OfflineModeService.instance.isOfflineMode, isTrue);
      expect(OfflineModeService.instance.isOffline, isTrue);
      expect(OfflineModeService.instance.isOnline, isFalse);
      expect(OfflineModeService.instance.isInitialized, isTrue);
    });

    test('Concurrent init calls resolve safely with memoization', () async {
      OfflineModeService.instance.resetForTesting();
      await Future.wait([
        OfflineModeService.instance.init(),
        OfflineModeService.instance.init(),
        OfflineModeService.instance.init(),
      ]);
      expect(OfflineModeService.instance.isInitialized, isTrue);
      expect(OfflineModeService.instance.isOfflineMode, isTrue);
    });

    test('Toggling to online mode updates notifier and persists', () async {
      final service = OfflineModeService.instance;
      bool? notified;
      service.offlineModeNotifier.addListener(() {
        notified = service.offlineModeNotifier.value;
      });

      await service.setOfflineMode(false);
      expect(service.isOfflineMode, isFalse);
      expect(service.isOnline, isTrue);
      expect(service.isOffline, isFalse);
      expect(notified, isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('app_offline_mode_enabled'), isFalse);

      await service.setOfflineMode(true);
      expect(service.isOfflineMode, isTrue);
      expect(service.isOnline, isFalse);
      expect(service.isOffline, isTrue);
      expect(notified, isTrue);
      expect(prefs.getBool('app_offline_mode_enabled'), isTrue);
    });

    test('Restores persisted offline preference correctly on init', () async {
      SharedPreferences.setMockInitialValues({
        'app_offline_mode_enabled': false,
      });
      OfflineModeService.instance.resetForTesting();
      await OfflineModeService.instance.init();

      expect(OfflineModeService.instance.isOfflineMode, isFalse);
      expect(OfflineModeService.instance.isOnline, isTrue);
    });

    test(
      'Status title and description provide informative descriptions',
      () async {
        final service = OfflineModeService.instance;

        await service.setOfflineMode(true);
        expect(service.statusTitle, contains('Offline'));
        expect(service.statusDescription, contains('100% offline'));

        await service.setOfflineMode(false);
        expect(service.statusTitle, contains('Online'));
        expect(
          service.statusDescription,
          contains('allowlisted cloud backups'),
        );
        expect(service.statusDescription, isNot(contains('localhost')));
      },
    );

    test('resetForTesting restores compile-time default state', () async {
      await OfflineModeService.instance.setOfflineMode(false);
      expect(OfflineModeService.instance.isOfflineMode, isFalse);

      OfflineModeService.instance.resetForTesting();
      expect(OfflineModeService.instance.isOfflineMode, isTrue);
      expect(OfflineModeService.instance.isInitialized, isFalse);
    });
  });
}
