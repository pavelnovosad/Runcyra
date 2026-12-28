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

  group('Batch 776 athlete QR deep link & broken share pruning (447670cd)', () {
    test('parseAthleteDeepLinkUserId handles valid and invalid URIs', () {
      expect(
        parseAthleteDeepLinkUserId(Uri.parse('runcyra://athlete/usr_pavel')),
        'usr_pavel',
      );
      expect(
        parseAthleteDeepLinkUserId(
          Uri.parse('runcyra://athlete/usr_jan%20novak?src=qr'),
        ),
        'usr_jan novak',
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
        parseAthleteDeepLinkUserId(Uri.parse('runcyra://athlete/%20%20')),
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
      'connectViaQr accepts valid athlete URI and rejects self-scan',
      () async {
        final service = AthleteConnectionService.instance;
        service.resetForTesting();

        final selfScan = await service.connectViaQr(
          'usr_pavel',
          'runcyra://athlete/usr_pavel',
        );
        expect(selfScan, isNull);

        final connected = await service.connectViaQr(
          'usr_pavel',
          'runcyra://athlete/demo_david',
        );
        expect(connected, isNotNull);
        expect(connected!.userId, 'demo_david');
      },
    );

    test(
      'AndroidManifest declares only handled runcyra:// hosts and share flows omit dead URLs',
      () {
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
        expect(qrSheet, contains(r'$payload'));

        final planner = File(
          'lib/screens/map/mapy_route_planner_screen.dart',
        ).readAsStringSync();
        expect(planner, isNot(contains('runcyra.com/live/route')));
      },
    );
  });
}
