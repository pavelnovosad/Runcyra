import 'dart:io';

import 'package:athletics_app/main.dart' show parseAthleteDeepLinkUserId;
import 'package:athletics_app/services/social/athlete_connection_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Batch 776/778C athlete QR deep link & consent hardening', () {
    test('parseAthleteDeepLinkUserId enforces strict allowlist', () {
      expect(
        parseAthleteDeepLinkUserId(Uri.parse('runcyra://athlete/usr_pavel-01')),
        'usr_pavel-01',
      );
      expect(
        parseAthleteDeepLinkUserId(
          Uri.parse('runcyra://athlete/usr_pavel?x=1'),
        ),
        'usr_pavel',
      );
      expect(
        parseAthleteDeepLinkUserId(
          Uri.parse('runcyra://athlete/usr_jan%20novak'),
        ),
        isNull,
      );
      expect(
        parseAthleteDeepLinkUserId(
          Uri.parse('runcyra://athlete/usr_pavel#frag'),
        ),
        isNull,
      );
      expect(
        parseAthleteDeepLinkUserId(Uri.parse('runcyra://athlete/a/b')),
        isNull,
      );
      expect(
        parseAthleteDeepLinkUserId(Uri.parse('runcyra://athlete/${'a' * 65}')),
        isNull,
      );
      expect(
        parseAthleteDeepLinkUserId(Uri.parse('runcyra://athlete/')),
        isNull,
      );
      expect(
        parseAthleteDeepLinkUserId(Uri.parse('runcyra://athlete')),
        isNull,
      );
      expect(
        parseAthleteDeepLinkUserId(Uri.parse('runcyra://run/quick_start')),
        isNull,
      );
      expect(
        parseAthleteDeepLinkUserId(
          Uri.parse('https://runcyra.com/athlete/usr_pavel'),
        ),
        isNull,
      );
    });

    test(
      'connectViaQr validates ID, rejects self-scan, and honors canViewLiveTraining',
      () async {
        final service = AthleteConnectionService.instance;
        service.resetForTesting();

        final selfScan = await service.connectViaQr(
          'usr_pavel',
          'runcyra://athlete/usr_pavel',
        );
        expect(selfScan, isNull);

        final badScan = await service.connectViaQr(
          'usr_pavel',
          'runcyra://athlete/bad%20id',
        );
        expect(badScan, isNull);

        final connected = await service.connectViaQr(
          'usr_pavel',
          'demo_david',
          canViewLiveTraining: false,
        );
        expect(connected, isNotNull);
        expect(connected!.userId, 'demo_david');
        expect(connected.canViewLiveTraining, isFalse);
      },
    );

    test(
      'main.dart drops athlete deep links fail-closed when locked and runs _handleInitialLink post-unlock',
      () {
        final mainSrc = File('lib/main.dart').readAsStringSync();
        expect(
          mainSrc,
          contains('if (_isDeviceCompromised || _isPrivacyShieldActive)'),
        );
        expect(mainSrc, contains('canViewLiveTraining: allowLiveTraining'));
        expect(
          mainSrc,
          contains(
            'if (!_isDeviceCompromised && !_isPrivacyShieldActive) {\n        await _handleInitialLink();\n      }',
          ),
        );

        final manifest = File(
          'android/app/src/main/AndroidManifest.xml',
        ).readAsStringSync();
        expect(manifest, contains('android:host="athlete"'));
        expect(manifest, contains('android:host="run"'));
        expect(manifest, isNot(contains('android:host="widget"')));
        expect(manifest, isNot(contains('android:host="live"')));

        final qrSheet = File(
          'lib/widgets/social/athlete_qr_sheet.dart',
        ).readAsStringSync();
        expect(qrSheet, isNot(contains('generateShareableProfileUrl')));
        expect(qrSheet, isNot(contains('runcyra.app/athlete/')));
        expect(qrSheet, contains(".replaceAll('{link}', payload)"));

        final planner = File(
          'lib/screens/map/mapy_route_planner_screen.dart',
        ).readAsStringSync();
        expect(planner, isNot(contains('runcyra.com/live/route')));
      },
    );
  });
}
