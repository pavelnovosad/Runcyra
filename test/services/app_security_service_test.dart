import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/security/app_security_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppSecurityService', () {
    final security = AppSecurityService.instance;

    setUp(() {
      security.resetLockoutForTesting();
    });

    test('isPackageTampered returns true on mismatched package identity', () {
      expect(
        security.isPackageTampered(
          expectedPackageId: 'com.runcyra.athletics',
          currentPackageId: 'com.runcyra.athletics',
        ),
        isFalse,
      );

      expect(
        security.isPackageTampered(
          expectedPackageId: 'com.runcyra.athletics',
          currentPackageId: 'com.hacked.fakeapp',
        ),
        isTrue,
      );

      expect(
        security.isPackageTampered(
          expectedPackageId: 'com.runcyra.athletics',
          currentPackageId: null,
        ),
        isFalse,
      );
    });

    test('isTouchObscured detects overlay and tapjacking attempts', () {
      const normalEvent = PointerDownEvent(
        position: Offset(100, 200),
        obscured: false,
      );
      expect(security.isTouchObscured(normalEvent), isFalse);

      const obscuredEvent = PointerDownEvent(
        position: Offset(100, 200),
        obscured: true,
      );
      expect(security.isTouchObscured(obscuredEvent), isTrue);
    });

    test(
      'isDebuggerAttached detects active ptrace/TracerPid in release mode',
      () async {
        const benignStatus = '''
Name:	flutter_app
State:	S (sleeping)
Tgid:	1234
Pid:	1234
PPid:	1
TracerPid:	0
Uid:	1000	1000	1000	1000
''';

        const debuggedStatus = '''
Name:	flutter_app
State:	t (tracing stop)
Tgid:	1234
Pid:	1234
PPid:	1
TracerPid:	9876
Uid:	1000	1000	1000	1000
''';

        final cleanCheck = await security.isDebuggerAttached(
          isReleaseModeOverride: true,
          testTracerPidContent: benignStatus,
        );
        expect(cleanCheck, isFalse);

        final tracedCheck = await security.isDebuggerAttached(
          isReleaseModeOverride: true,
          testTracerPidContent: debuggedStatus,
        );
        expect(tracedCheck, isTrue);

        final debugModeBypass = await security.isDebuggerAttached(
          isReleaseModeOverride: false,
          testTracerPidContent: debuggedStatus,
        );
        expect(debugModeBypass, isFalse);
      },
    );

    test(
      'isDynamicInstrumentationDetected detects injected Frida & LSPosed libraries',
      () async {
        final cleanMaps = [
          '7f8b1c0000-7f8b1c1000 r-xp 00000000 fd:01 1234 /lib/x86_64-linux-gnu/ld-linux-x86-64.so.2',
          '7f8b1c2000-7f8b1c3000 rw-p 00000000 00:00 0 [stack]',
        ];

        final fridaMaps = [
          '7f8b1c0000-7f8b1c1000 r-xp 00000000 fd:01 1234 /data/local/tmp/frida-agent-64.so',
          '7f8b1c2000-7f8b1c3000 rw-p 00000000 00:00 0 [stack]',
        ];

        final lsposedMaps = [
          '7f8b1c0000-7f8b1c1000 r-xp 00000000 fd:01 1234 /data/adb/lspd/liblsposed.so',
        ];

        expect(
          await security.isDynamicInstrumentationDetected(
            testMapsLines: cleanMaps,
          ),
          isFalse,
        );

        expect(
          await security.isDynamicInstrumentationDetected(
            testMapsLines: fridaMaps,
          ),
          isTrue,
        );

        expect(
          await security.isDynamicInstrumentationDetected(
            testMapsLines: lsposedMaps,
          ),
          isTrue,
        );

        expect(
          await security.isDynamicInstrumentationDetected(
            testMapsLines: cleanMaps,
            testFridaServerPath: '/data/local/tmp/frida-server',
          ),
          isTrue,
        );

        expect(
          await security.isDynamicInstrumentationDetected(
            testMapsLines: cleanMaps,
            testPortOpen: true,
          ),
          isTrue,
        );
      },
    );

    test('isEmulator correctly identifies emulator build properties', () async {
      final realDeviceProps = {
        'ro.build.fingerprint':
            'google/husky/husky:14/UD1A.230803.041/10705445:user/release-keys',
        'ro.hardware': 'tensor-g3',
        'ro.product.model': 'Pixel 8 Pro',
        'ro.product.manufacturer': 'Google',
        'ro.product.brand': 'google',
        'ro.kernel.qemu': '0',
      };

      final qemuProps = {
        'ro.build.fingerprint':
            'google/sdk_gphone64_arm64/sdk_gphone64_arm64:13/TE1A:userdebug/test-keys',
        'ro.hardware': 'ranchu',
        'ro.product.model': 'sdk_gphone64_arm64',
        'ro.product.manufacturer': 'Google',
        'ro.product.brand': 'google',
        'ro.kernel.qemu': '1',
      };

      final genymotionProps = {
        'ro.build.fingerprint':
            'generic/vbox86p/vbox86p:10/QQ2A:userdebug/test-keys',
        'ro.hardware': 'vbox86',
        'ro.product.model': 'Samsung Galaxy S10',
        'ro.product.manufacturer': 'Genymotion',
        'ro.product.brand': 'generic',
        'ro.kernel.qemu': '0',
      };

      expect(
        await security.isEmulator(testProperties: realDeviceProps),
        isFalse,
      );

      expect(await security.isEmulator(testProperties: qemuProps), isTrue);

      expect(
        await security.isEmulator(testProperties: genymotionProps),
        isTrue,
      );
    });

    test('recordActivityThrottled records activity in memory immediately', () {
      security.recordActivityThrottled();
      // Should not throw and session should be considered active
      expect(security.isLockedOut, isFalse);
    });

    test(
      'isBiometricAvailable and isSecureStorageAvailable fail closed on probe failure',
      () async {
        // Without a platform channel implementation in headless unit tests,
        // both security probes must fail closed (return false, never true).
        expect(await security.isBiometricAvailable(), isFalse);
        expect(await security.isSecureStorageAvailable(), isFalse);
      },
    );
  });
}
