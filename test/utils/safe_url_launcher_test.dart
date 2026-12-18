import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/utils/safe_url_launcher.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');

  group(
    'Batch 144 SafeUrlLauncher & platform query scheme declarations (9ecfea99)',
    () {
      test(
        'SafeUrlLauncher.launch rejects unsafe and malformed URLs before invoking platform launcher',
        () async {
          var invoked = false;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(urlLauncherChannel, (call) async {
                invoked = true;
                return true;
              });
          addTearDown(() {
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(urlLauncherChannel, null);
          });

          for (final badUrl in const <String>[
            '',
            '   ',
            'javascript:alert(1)',
            'file:///etc/passwd',
            'data:text/html,hi',
            'ftp://example.com/file',
          ]) {
            expect(await SafeUrlLauncher.launch(badUrl), isFalse);
          }

          expect(invoked, isFalse);
        },
      );

      test(
        'SafeUrlLauncher.encodeMailtoQueryParameters encodes spaces as %20 instead of +',
        () {
          final query = SafeUrlLauncher.encodeMailtoQueryParameters(
            const <String, String>{
              'subject': 'RunCyra — Bug report',
              'body': 'Line 1\nLine 2',
            },
          );
          expect(query, isNot(contains('+')));
          expect(query, contains('%20'));
          final uri = Uri(
            scheme: 'mailto',
            path: 'support@runcyra.com',
            query: query,
          );
          expect(uri.toString(), startsWith('mailto:support@runcyra.com?'));
          expect(uri.toString(), isNot(contains('+')));
        },
      );

      test(
        'AndroidManifest and Info.plist declare https, http, mailto, and tel query schemes and HelpCenter provides clipboard fallback',
        () {
          final manifest = File(
            'android/app/src/main/AndroidManifest.xml',
          ).readAsStringSync();
          for (final scheme in const <String>[
            'https',
            'http',
            'mailto',
            'tel',
          ]) {
            expect(manifest, contains('<data android:scheme="$scheme" />'));
          }

          final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();
          expect(infoPlist, contains('<key>LSApplicationQueriesSchemes</key>'));
          for (final scheme in const <String>[
            'https',
            'http',
            'mailto',
            'tel',
          ]) {
            expect(infoPlist, contains('<string>$scheme</string>'));
          }

          final launcherSrc = File(
            'lib/utils/safe_url_launcher.dart',
          ).readAsStringSync();
          expect(launcherSrc, isNot(contains('canLaunchUrl(')));

          final helpSrc = File(
            'lib/screens/profile/help_center_screen.dart',
          ).readAsStringSync();
          expect(helpSrc, contains('SafeUrlLauncher.launch'));
          expect(helpSrc, contains('encodeMailtoQueryParameters'));
          expect(helpSrc, contains('Clipboard.setData'));
        },
      );
    },
  );
}
