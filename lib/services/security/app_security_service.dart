import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:athletics_app/services/crash_reporting_service.dart';
import 'package:athletics_app/services/security/memory_scrubber_service.dart';
import 'runtime_anti_cheat_service.dart';

/// Central security guard for the app.
///
/// Covers:
///  - Jailbreak / root detection (multi-indicator heuristics: paths, SELinux, process, read-only mount)
///  - Emulator detection (Android build props, QEMU drivers, iOS simulator)
///  - Active debugger detection in release mode (TracerPid, VM service, debugger flags)
///  - Fail-closed biometric authentication
///  - Session inactivity timeout
///  - HMAC key validation
///  - Secure storage bootstrap check
///  - Background privacy snapshot guard & memory scrubber integration
class AppSecurityService {
  AppSecurityService._();
  static final AppSecurityService instance = AppSecurityService._();

  AppPrivacyGuardService get privacyGuard => AppPrivacyGuardService.instance;

  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static const Duration sessionTimeout = Duration(minutes: 30);
  static const int defaultSessionTimeoutMinutes = 30;
  static const String _sessionTimeoutMinutesPrefKey =
      'security_session_timeout_minutes';
  static const String _lastActivityKey = 'security_last_activity';
  final ValueNotifier<int?> sessionTimeoutMinutesNotifier = ValueNotifier<int?>(
    defaultSessionTimeoutMinutes,
  );
  static final RegExp _tracerPidRe = RegExp(r'TracerPid:\s*(\d+)');

  @visibleForTesting
  Future<String?> Function(String key)? secureReadOverride;

  @visibleForTesting
  Future<void> Function(String key, String value)? secureWriteOverride;

  @visibleForTesting
  Future<void> Function(String key)? secureDeleteOverride;

  Future<String?> _storageRead(String key) {
    final override = secureReadOverride;
    if (override != null) return override(key);
    return _secureStorage.read(key: key);
  }

  Future<void> _storageWrite(String key, String value) {
    final override = secureWriteOverride;
    if (override != null) return override(key, value);
    return _secureStorage.write(key: key, value: value);
  }

  Future<void> _storageDelete(String key) {
    final override = secureDeleteOverride;
    if (override != null) return override(key);
    return _secureStorage.delete(key: key);
  }

  DateTime? _lastActivity;

  // ─── Jailbreak / root / anti-tamper heuristics ─────────────────────────────

  /// Returns true when the device shows signs of jailbreak (iOS), root (Android),
  /// emulator execution (in release mode), or active debugger attachment (in release mode).
  Future<bool> isDeviceCompromised({
    bool enforceEmulatorInDebug = false,
    bool enforceDebuggerInDebug = false,
    bool allowOfflineTesting = false,
  }) async {
    if (kIsWeb || kDebugMode) return false;
    if (allowOfflineTesting &&
        (Platform.isMacOS || Platform.isLinux || Platform.isWindows)) {
      return false;
    }
    try {
      // Run independent device integrity checks concurrently instead of sequentially
      final shouldCheckEmulator =
          !allowOfflineTesting && (enforceEmulatorInDebug || !kDebugMode);
      final shouldCheckDebugger =
          !allowOfflineTesting && (enforceDebuggerInDebug || kReleaseMode);

      // Start /system/build.prop read concurrently with all other checks
      final buildPropFuture = Platform.isAndroid
          ? _readBuildPropRaw()
          : Future<String?>.value(null);

      final checks = <Future<bool>>[
        if (Platform.isIOS) isJailbroken(),
        if (Platform.isAndroid) isRooted(buildPropFuture: buildPropFuture),
        if (shouldCheckEmulator) isEmulator(buildPropFuture: buildPropFuture),
        if (shouldCheckDebugger) isDebuggerAttached(),
        if (!allowOfflineTesting) isDynamicInstrumentationDetected(),
      ];
      if (checks.isNotEmpty) {
        final results = await Future.wait(checks);
        if (results.any((hit) => hit)) return true;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[Security] Error checking device compromised status: $e');
      }
      if (kReleaseMode) return true;
    }
    return false;
  }

  /// Evaluates multi-indicator heuristics for iOS jailbreak detection.
  Future<bool> isJailbroken() async {
    if (kIsWeb) return false;
    try {
      // 1. Common rootful and modern rootless (/var/jb) jailbreak paths & tools
      final suspiciousPaths = [
        '/Applications/Cydia.app',
        '/Applications/Sileo.app',
        '/Applications/Zebra.app',
        '/Library/MobileSubstrate/MobileSubstrate.dylib',
        '/Library/MobileSubstrate/DynamicLibraries',
        '/bin/bash',
        '/bin/sh',
        '/usr/sbin/sshd',
        '/etc/apt',
        '/private/var/lib/apt/',
        '/usr/bin/ssh',
        '/private/var/stash',
        '/var/jb',
        '/var/jb/Applications',
        '/var/jb/usr/bin',
        '/var/jb/bin/sh',
        '/var/jb/Library/MobileSubstrate',
        '/private/var/jb',
        '/var/binpack',
        '/var/checkra1n.dmg',
      ];

      final pathChecks = await Future.wait(
        suspiciousPaths.map((path) async {
          try {
            return await File(path).exists() || await Directory(path).exists();
          } catch (_) {
            return false;
          }
        }),
      );
      if (pathChecks.any((exists) => exists)) {
        return true;
      }

      // 2. Sandbox escape / write test outside designated sandbox directory
      final probePaths = [
        '/private/.runcyra_jb_probe',
        '/var/jb/.runcyra_jb_probe',
        '/var/mobile/Library/.runcyra_jb_probe',
      ];
      final probeResults = await Future.wait(
        probePaths.map((probe) async {
          try {
            final file = File(probe);
            await file.writeAsString(
              'probe_${DateTime.now().millisecondsSinceEpoch}',
            );
            await file.delete();
            return true; // Succeeded writing outside app sandbox — device is jailbroken
          } catch (_) {
            // Blocked by sandbox as expected on stock device
            return false;
          }
        }),
      );
      if (probeResults.any((hit) => hit)) return true;
    } on FileSystemException catch (e) {
      if (kDebugMode) {
        debugPrint('[Security] Jailbreak probe skipped: $e');
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_jailbreak_check_error',
        ),
      );
    }

    return false;
  }

  /// Evaluates multi-indicator heuristics for Android root detection.
  Future<bool> isRooted({
    String? buildPropContent,
    Future<String?>? buildPropFuture,
  }) async {
    if (kIsWeb) return false;
    try {
      // 1. Standard binaries, busybox paths, and modern root environments (Magisk, KernelSU, APatch)
      final suspiciousPaths = [
        '/system/app/Superuser.apk',
        '/sbin/su',
        '/system/bin/su',
        '/system/xbin/su',
        '/data/local/xbin/su',
        '/data/local/bin/su',
        '/system/sd/xbin/su',
        '/system/bin/failsafe/su',
        '/data/local/su',
        '/su/bin/su',
        '/data/adb/magisk',
        '/data/adb/ksu',
        '/data/adb/ap',
        '/data/adb/modules',
        '/sbin/.magisk',
        '/system/addon.d',
        '/system/xbin/busybox',
        '/system/bin/busybox',
        '/init.magisk.rc',
      ];

      final pathChecks = await Future.wait(
        suspiciousPaths.map((path) async {
          try {
            return await File(path).exists() || await Directory(path).exists();
          } catch (_) {
            return false;
          }
        }),
      );
      if (pathChecks.any((exists) => exists)) {
        return true;
      }

      // Run SELinux, `which su`, read-only /system write probes, and build.prop checks concurrently
      const roProbePaths = [
        '/system/.runcyra_ro_probe',
        '/system/bin/.runcyra_ro_probe',
      ];
      final secondaryChecks = await Future.wait<bool>([
        // 2. SELinux enforcement status check
        () async {
          try {
            final selinuxFile = File('/sys/fs/selinux/enforce');
            if (await selinuxFile.exists()) {
              final status = (await selinuxFile.readAsString()).trim();
              if (status == '0') {
                // SELinux is set to Permissive (0) — indicator of custom kernel or root
                return true;
              }
            }
          } on FileSystemException catch (e) {
            if (kDebugMode) {
              debugPrint('[Security] SELinux check unavailable: $e');
            }
          } catch (e, st) {
            unawaited(
              CrashReportingService.instance.recordError(
                e,
                st,
                reason: 'app_security_selinux_check_error',
              ),
            );
          }
          return false;
        }(),
        // 3. Command execution check: which su / su -c id
        () async {
          try {
            final whichResult = await Process.run('which', ['su']);
            if (whichResult.exitCode == 0 &&
                whichResult.stdout.toString().trim().isNotEmpty) {
              return true;
            }
          } on ProcessException catch (e) {
            if (kDebugMode) {
              debugPrint('[Security] which su check unavailable: $e');
            }
          } catch (e, st) {
            unawaited(
              CrashReportingService.instance.recordError(
                e,
                st,
                reason: 'app_security_which_su_error',
              ),
            );
          }
          return false;
        }(),
        // 4. Read-only /system filesystem mount tests
        ...roProbePaths.map((probe) async {
          try {
            final file = File(probe);
            await file.writeAsString(
              'probe_${DateTime.now().millisecondsSinceEpoch}',
            );
            await file.delete();
            return true; // System partition is writable — root mount manipulation detected
          } catch (_) {
            // Expected: read-only partition rejects write
            return false;
          }
        }),
        // 5. Test-keys indicator in build properties
        () async {
          try {
            final content =
                buildPropContent ??
                await (buildPropFuture ?? _readBuildPropRaw());
            if (content != null &&
                content.contains('ro.build.tags=test-keys')) {
              return true;
            }
          } on FileSystemException catch (e) {
            if (kDebugMode) {
              debugPrint('[Security] build.prop check unavailable: $e');
            }
          }
          return false;
        }(),
      ]);
      if (secondaryChecks.any((hit) => hit)) return true;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_root_check_error',
        ),
      );
    }

    return false;
  }

  // ─── Emulator & Simulator Detection ───────────────────────────────────────

  /// Evaluates emulator and simulator indicators.
  /// Supports injected [testProperties] and [testEnvironment] for automated testing.
  Future<bool> isEmulator({
    Map<String, String>? testProperties,
    Map<String, String>? testEnvironment,
    String? buildPropContent,
    Future<String?>? buildPropFuture,
  }) async {
    if (kIsWeb) return false;

    // 1. iOS Simulator indicators
    final env = testEnvironment ?? Platform.environment;
    if (Platform.isIOS || testEnvironment != null) {
      if (env.containsKey('SIMULATOR_DEVICE_NAME') ||
          env.containsKey('SIMULATOR_ROOT') ||
          env.containsKey('SIMULATOR_HOST_HOME')) {
        return true;
      }
    }

    // 2. Android Emulator indicators
    if (Platform.isAndroid || testProperties != null) {
      // Check known QEMU / emulator pipe and driver files
      if (testProperties == null) {
        final qemuFiles = [
          '/dev/qemu_pipe',
          '/dev/socket/qemud',
          '/system/lib/libc_malloc_debug_qemu.so',
          '/sys/qemu_trace',
        ];
        final qemuChecks = await Future.wait(
          qemuFiles.map((path) async {
            try {
              return await File(path).exists();
            } on FileSystemException catch (e) {
              if (kDebugMode) {
                debugPrint('[Security] QEMU probe failed for $path: $e');
              }
              return false;
            }
          }),
        );
        if (qemuChecks.any((exists) => exists)) return true;
      }

      // Check build properties (via injected test properties or reading /system/build.prop)
      Map<String, String> props = testProperties ?? {};
      if (props.isEmpty) {
        final resolvedRaw =
            buildPropContent ??
            (buildPropFuture != null ? await buildPropFuture : null);
        props = resolvedRaw != null
            ? _parseBuildProperties(resolvedRaw)
            : await _readBuildProperties();
      }

      if (_matchesEmulatorProps(props)) {
        return true;
      }
    }

    return false;
  }

  /// Reads raw contents of `/system/build.prop` once, or null if unavailable.
  Future<String?> _readBuildPropRaw() async {
    try {
      final file = File('/system/build.prop');
      if (await file.exists()) {
        return await file.readAsString();
      }
    } on FileSystemException catch (e) {
      if (kDebugMode) {
        debugPrint('[Security] Unable to read build.prop: $e');
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_build_props_read_error',
        ),
      );
    }
    return null;
  }

  /// Parses raw `/system/build.prop` text into a key-value dictionary.
  Map<String, String> _parseBuildProperties(String raw) {
    final map = <String, String>{};
    for (final line in raw.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final split = trimmed.split('=');
      if (split.length >= 2) {
        map[split[0].trim()] = split.sublist(1).join('=').trim();
      }
    }
    return map;
  }

  /// Parses `/system/build.prop` into a key-value dictionary.
  Future<Map<String, String>> _readBuildProperties() async {
    final raw = await _readBuildPropRaw();
    if (raw == null) return <String, String>{};
    return _parseBuildProperties(raw);
  }

  /// Checks whether Android build properties match known emulator profiles.
  bool _matchesEmulatorProps(Map<String, String> props) {
    final fingerprint = (props['ro.build.fingerprint'] ?? '').toLowerCase();
    final hardware = (props['ro.hardware'] ?? '').toLowerCase();
    final model = (props['ro.product.model'] ?? '').toLowerCase();
    final manufacturer = (props['ro.product.manufacturer'] ?? '').toLowerCase();
    final brand = (props['ro.product.brand'] ?? '').toLowerCase();
    final qemu = props['ro.kernel.qemu'] ?? '';

    if (qemu == '1') return true;

    if (fingerprint.startsWith('generic') ||
        fingerprint.startsWith('unknown') ||
        fingerprint.contains('vbox86p') ||
        fingerprint.contains('test-keys')) {
      return true;
    }

    if (hardware.contains('goldfish') ||
        hardware.contains('ranchu') ||
        hardware.contains('vbox86')) {
      return true;
    }

    if (model.contains('google_sdk') ||
        model.contains('emulator') ||
        model.contains('android sdk built for x86') ||
        model.contains('sdk_gphone')) {
      return true;
    }

    if (manufacturer.contains('genymotion')) return true;
    if (brand.startsWith('generic') &&
        (props['ro.product.device'] ?? '').startsWith('generic')) {
      return true;
    }

    return false;
  }

  // ─── Active Debugger Detection ─────────────────────────────────────────────

  /// Detects whether an active debugger or tracer is attached to the process.
  /// Enforced in release mode or when [isReleaseModeOverride] is set to true.
  Future<bool> isDebuggerAttached({
    bool? isReleaseModeOverride,
    String? testTracerPidContent,
  }) async {
    if (kIsWeb) return false;
    final enforce = isReleaseModeOverride ?? kReleaseMode;
    if (!enforce) {
      // In development/debug mode, debuggers are expected
      return false;
    }

    try {
      // 1. Linux/Android TracerPid inspection (/proc/self/status)
      String? statusContent = testTracerPidContent;
      if (statusContent == null && (Platform.isAndroid || Platform.isLinux)) {
        try {
          final statusFile = File('/proc/self/status');
          if (await statusFile.exists()) {
            statusContent = await statusFile.readAsString();
          }
        } on FileSystemException catch (e) {
          if (kDebugMode) {
            debugPrint('[Security] /proc/self/status read failed: $e');
          }
        }
      }

      if (statusContent != null) {
        final match = _tracerPidRe.firstMatch(statusContent);
        if (match != null) {
          final pid = int.tryParse(match.group(1) ?? '0') ?? 0;
          if (pid > 0) {
            return true; // Process is actively being traced by ptrace/lldb/gdb
          }
        }
      }

      // Skip live host VM-service / CLI flag inspection when testing synthetic TracerPid parsing
      if (testTracerPidContent == null) {
        // 2. VM service / Dart observatory attachment check
        final vmInfo = await developer.Service.getInfo();
        if (vmInfo.serverUri != null) {
          return true;
        }

        // 3. Executable arguments check for debug flags
        for (final arg in Platform.executableArguments) {
          if (arg.contains('--observe') ||
              arg.contains('--enable-vm-service') ||
              arg.contains('--pause-isolates-on-start')) {
            return true;
          }
        }
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_debugger_check_error',
        ),
      );
    }

    return false;
  }

  // ─── Dynamic Instrumentation (Frida / Substrate / Xposed) Detection ───────

  /// Detects presence of dynamic instrumentation frameworks (Frida, Substrate, Xposed)
  /// through memory map analysis, suspicious daemon paths, and default Frida ports.
  Future<bool> isDynamicInstrumentationDetected({
    List<String>? testMapsLines,
    String? testFridaServerPath,
    bool? testPortOpen,
  }) async {
    if (kIsWeb) return false;

    try {
      // 1. Process memory maps inspection (/proc/self/maps)
      List<String>? mapsLines = testMapsLines;
      if (mapsLines == null && (Platform.isAndroid || Platform.isLinux)) {
        try {
          final mapsFile = File('/proc/self/maps');
          if (await mapsFile.exists()) {
            mapsLines = await mapsFile.readAsLines();
          }
        } on FileSystemException catch (e) {
          if (kDebugMode) {
            debugPrint('[Security] /proc/self/maps read failed: $e');
          }
        }
      }

      if (mapsLines != null) {
        final suspiciousModules = [
          'frida-agent',
          'frida-gadget',
          'libsubstrate',
          'libxposed',
          'edxposed',
          'lsposed',
        ];
        for (final line in mapsLines) {
          final lower = line.toLowerCase();
          for (final mod in suspiciousModules) {
            if (lower.contains(mod)) {
              return true; // Memory map contains injected instrumentation library
            }
          }
        }
      }

      // 2. Common Frida daemon server binary locations
      if (testFridaServerPath != null) {
        return true;
      }
      if (Platform.isAndroid) {
        final fridaPaths = [
          '/data/local/tmp/frida-server',
          '/data/local/tmp/re.frida.server',
          '/data/local/tmp/frida-x86',
          '/data/local/tmp/frida-arm64',
        ];
        final fridaChecks = await Future.wait(
          fridaPaths.map((p) async {
            try {
              return await File(p).exists();
            } on FileSystemException catch (e) {
              if (kDebugMode) {
                debugPrint('[Security] Frida path probe skipped for $p: $e');
              }
              return false;
            }
          }),
        );
        if (fridaChecks.any((exists) => exists)) return true;
      }

      // 3. Port check (Default Frida server runs on TCP 27042)
      if (testPortOpen == true) return true;
      if (Platform.isAndroid && testPortOpen == null) {
        try {
          final socket = await Socket.connect(
            '127.0.0.1',
            27042,
            timeout: const Duration(milliseconds: 150),
          );
          socket.destroy();
          return true; // Frida default server port is actively responding
        } on SocketException catch (e) {
          if (kDebugMode) {
            debugPrint('[Security] Frida port probe unreachable: $e');
          }
        }
      }

      // 4. Hooking environment variable & library injection check
      if (RuntimeAntiCheatService.instance.checkHookingEnvironment() != null) {
        return true;
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_instrumentation_check_error',
        ),
      );
    }

    return false;
  }

  /// Official iOS & Android package identifiers for this application.
  static const Set<String> officialPackageIds = {
    'com.athletics.athleticsApp',
    'com.athletics.athletics_app',
  };

  /// Verifies package identity consistency against expected official package identifiers.
  bool isPackageTampered({
    String? expectedPackageId,
    String? currentPackageId,
  }) {
    if (currentPackageId == null) return false;
    if (expectedPackageId != null) {
      return currentPackageId != expectedPackageId;
    }
    return !officialPackageIds.contains(currentPackageId);
  }

  // ─── Session inactivity timeout ────────────────────────────────────────────

  DateTime? _lastStorageActivityWrite;

  /// Call on every significant user interaction to reset the inactivity clock.
  Future<void> recordActivity() async {
    _lastActivity = DateTime.now();
    try {
      await _storageWrite(_lastActivityKey, _lastActivity!.toIso8601String());
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_record_activity_failed',
        ),
      );
    }
  }

  /// Throttled activity recording intended for user touch/tap event streams.
  /// Updates memory timestamp immediately, but only writes to persistent storage
  /// once every 60 seconds to conserve I/O cycles and battery.
  void recordActivityThrottled() {
    final now = DateTime.now();
    _lastActivity = now;
    if (_lastStorageActivityWrite == null ||
        now.difference(_lastStorageActivityWrite!) >
            const Duration(seconds: 60)) {
      _lastStorageActivityWrite = now;
      unawaited(
        _storageWrite(
          _lastActivityKey,
          now.toIso8601String(),
        ).catchError((_) {}),
      );
    }
  }

  /// Detects whether a touch event is obscured by an overlay window (tapjacking defense).
  bool isTouchObscured(PointerDownEvent event) {
    return event.obscured;
  }

  /// Effective session inactivity timeout, or `null` when disabled by user preference.
  Duration? get effectiveSessionTimeout {
    final minutes = sessionTimeoutMinutesNotifier.value;
    if (minutes == null || minutes <= 0) return null;
    return Duration(minutes: minutes);
  }

  /// Loads user-configured session inactivity timeout (`0` / negative disables timeout).
  Future<void> loadSessionTimeoutPreference() async {
    try {
      final raw = await _storageRead(_sessionTimeoutMinutesPrefKey);
      if (raw == null || raw.isEmpty) {
        sessionTimeoutMinutesNotifier.value = defaultSessionTimeoutMinutes;
        return;
      }
      final saved = int.tryParse(raw);
      if (saved == null || saved <= 0) {
        sessionTimeoutMinutesNotifier.value = null;
      } else {
        sessionTimeoutMinutesNotifier.value = saved;
      }
    } catch (_) {
      sessionTimeoutMinutesNotifier.value = defaultSessionTimeoutMinutes;
    }
  }

  /// Persists the user's preferred session inactivity timeout in minutes.
  /// Pass `null` or `<= 0` to turn off automatic inactivity locking (WCAG 2.2 SC 2.2.1).
  /// Returns `true` when persisted cleanly; rolls back and reports telemetry on failure.
  Future<bool> setSessionTimeoutMinutes(int? minutes) async {
    final normalized = (minutes == null || minutes <= 0) ? null : minutes;
    final previous = sessionTimeoutMinutesNotifier.value;
    try {
      await _storageWrite(
        _sessionTimeoutMinutesPrefKey,
        (normalized ?? 0).toString(),
      );
    } catch (e, st) {
      sessionTimeoutMinutesNotifier.value = previous;
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'session_timeout_persist_failed',
        ),
      );
      return false;
    }
    sessionTimeoutMinutesNotifier.value = normalized;
    if (normalized != null) {
      await recordActivity();
    }
    return true;
  }

  /// Extends the active session by resetting the inactivity clock immediately.
  Future<void> extendSession() => recordActivity();

  /// Returns the time remaining before the session expires, or `null` if disabled
  /// or no activity timestamp is recorded yet.
  Future<Duration?> remainingBeforeTimeout() async {
    final timeout = effectiveSessionTimeout;
    if (timeout == null) return null;
    DateTime? last = _lastActivity;
    if (last == null) {
      try {
        final raw = await _storageRead(_lastActivityKey);
        if (raw == null) return null;
        last = DateTime.tryParse(raw);
      } catch (_) {
        return null;
      }
    }
    if (last == null) return null;
    final remaining = timeout - DateTime.now().difference(last);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Returns true when the session has exceeded [effectiveSessionTimeout] since the last
  /// recorded activity. Returns `false` when the user has disabled session timeout.
  Future<bool> isSessionExpired() async {
    final timeout = effectiveSessionTimeout;
    if (timeout == null) return false;
    if (_lastActivity != null) {
      return DateTime.now().difference(_lastActivity!) > timeout;
    }
    try {
      final raw = await _storageRead(_lastActivityKey);
      if (raw == null) return false;
      final last = DateTime.tryParse(raw);
      if (last == null) return false;
      return DateTime.now().difference(last) > timeout;
    } catch (_) {
      if (kReleaseMode) return true;
      return false;
    }
  }

  /// Hydrates persisted lockout state and checks whether the app must remain
  /// locked behind the privacy shield on cold start or resume.
  Future<bool> requiresSessionUnlock() async {
    final lockoutLoaded = await loadLockoutState();
    if (!lockoutLoaded && kReleaseMode) return true;
    if (isLockedOut) return true;
    return isSessionExpired();
  }

  /// Clears the stored activity timestamp (call on sign-out).
  Future<void> clearSession() async {
    _lastActivity = null;
    _lastStorageActivityWrite = null;
    sessionTimeoutMinutesNotifier.value = defaultSessionTimeoutMinutes;
    try {
      await _storageDelete(_lastActivityKey);
      await _storageDelete(_sessionTimeoutMinutesPrefKey);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_clear_session_failed',
        ),
      );
    }
  }

  // ─── HMAC key validation ───────────────────────────────────────────────────

  /// Validates that the HMAC key has been injected at build time.
  /// Logs a warning in debug mode; in release, an empty key silently disables
  /// request signing (requests still go through, just without the HMAC header).
  static void validateHmacKey(String key) {
    if (key.isEmpty || key == 'REDACTED_HMAC_KEY') {
      if (kDebugMode) {
        debugPrint(
          '[Security] WARNING: HMAC_SECRET_KEY is using a placeholder or empty. '
          'Build with --dart-define=HMAC_SECRET_KEY=<secret> for secure production signature verification.',
        );
      }
    }
  }

  // ─── Biometric authentication (Fail-Closed & Brute-Force Protected) ─────────

  static final LocalAuthentication _localAuth = LocalAuthentication();

  static const String _kFailedAuthAttemptsKey =
      '__security_failed_auth_attempts__';
  static const String _kLockoutUntilMsKey = '__security_lockout_until_ms__';

  int _failedAuthAttempts = 0;
  DateTime? _lockoutUntil;
  bool _lockoutLoaded = false;

  int get failedAuthAttempts => _failedAuthAttempts;
  bool get isLockedOut =>
      _lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!);
  Duration get remainingLockoutDuration =>
      isLockedOut ? _lockoutUntil!.difference(DateTime.now()) : Duration.zero;

  /// Loads persisted biometric lockout counters from secure storage.
  Future<bool> loadLockoutState() => _loadLockoutState();

  Future<bool> _loadLockoutState() async {
    if (_lockoutLoaded) return true;
    try {
      final attemptsRaw = await _storageRead(_kFailedAuthAttemptsKey);
      final untilRaw = await _storageRead(_kLockoutUntilMsKey);
      final parsedAttempts = int.tryParse(attemptsRaw ?? '');
      final parsedUntilMs = int.tryParse(untilRaw ?? '');
      if (parsedAttempts != null && parsedAttempts > 0) {
        _failedAuthAttempts = parsedAttempts;
      }
      if (parsedUntilMs != null) {
        final until = DateTime.fromMillisecondsSinceEpoch(parsedUntilMs);
        if (DateTime.now().isBefore(until)) {
          _lockoutUntil = until;
        } else {
          _failedAuthAttempts = 0;
          _lockoutUntil = null;
          if (!await _persistLockoutState()) {
            return false;
          }
        }
      }
      _lockoutLoaded = true;
      return true;
    } catch (e, st) {
      _lockoutLoaded = false;
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_lockout_load_failed',
        ),
      );
      return false; // Fail closed when secure storage lockout state cannot be loaded
    }
  }

  Future<bool> _persistLockoutState() async {
    try {
      if (_failedAuthAttempts <= 0 && _lockoutUntil == null) {
        await _storageDelete(_kFailedAuthAttemptsKey);
        await _storageDelete(_kLockoutUntilMsKey);
      } else {
        await _storageWrite(
          _kFailedAuthAttemptsKey,
          _failedAuthAttempts.toString(),
        );
        if (_lockoutUntil != null) {
          await _storageWrite(
            _kLockoutUntilMsKey,
            _lockoutUntil!.millisecondsSinceEpoch.toString(),
          );
        } else {
          await _storageDelete(_kLockoutUntilMsKey);
        }
      }
      return true;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_lockout_persist_failed',
        ),
      );
      return false; // Fail closed when lockout state cannot be persisted
    }
  }

  /// Clears in-memory session and lockout state (simulating a cold restart)
  /// without erasing underlying storage.
  @visibleForTesting
  void resetStateForTesting() {
    _lastActivity = null;
    _lastStorageActivityWrite = null;
    _failedAuthAttempts = 0;
    _lockoutUntil = null;
    _lockoutLoaded = false;
  }

  @visibleForTesting
  void resetLockoutForTesting() {
    _failedAuthAttempts = 0;
    _lockoutUntil = null;
    _lockoutLoaded = false;
    _storageDelete(_kFailedAuthAttemptsKey).catchError((_) {});
    _storageDelete(_kLockoutUntilMsKey).catchError((_) {});
  }

  /// Returns true when the device supports biometric or PIN authentication.
  Future<bool> isBiometricAvailable() async {
    if (kIsWeb) return false;
    try {
      return await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_biometric_availability_failed',
        ),
      );
      return false; // Fail closed: never claim biometrics available on probe error
    }
  }

  /// Prompts the user to authenticate using biometrics or device PIN.
  ///
  /// STRICT SECURITY REQUIREMENT:
  /// Must return false if biometrics or PIN authentication is unavailable,
  /// unenrolled, locked out due to failed attempts, or if the prompt fails/is canceled.
  /// Never bypass or return true when biometrics are unavailable.
  Future<bool> authenticateWithBiometrics({
    String reason = 'Ověřte svoji identitu pro přístup k citlivým datům',
  }) async {
    if (kIsWeb) return false; // Fail closed on unsupported web environments

    final loaded = await _loadLockoutState();
    if (!loaded) {
      return false;
    }

    // Brute-force lockout enforcement
    if (isLockedOut) {
      if (kDebugMode) {
        debugPrint(
          '[Security] Biometric authentication rejected: locked out until $_lockoutUntil '
          '(${remainingLockoutDuration.inSeconds}s remaining)',
        );
      }
      return false;
    }

    try {
      final available = await isBiometricAvailable();
      if (!available) {
        // Fail-closed: Never allow access if biometrics/PIN are unavailable or unenrolled
        return false;
      }

      final success = await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false, // Allow PIN/pattern fallback
        ),
      );

      if (success) {
        _failedAuthAttempts = 0;
        _lockoutUntil = null;
        final persisted = await _persistLockoutState();
        if (!persisted) {
          return false;
        }
        return true;
      } else {
        _failedAuthAttempts++;
        if (_failedAuthAttempts >= 5) {
          final backoffSeconds = math.min(
            300,
            30 * math.pow(2, _failedAuthAttempts - 5).toInt(),
          );
          _lockoutUntil = DateTime.now().add(Duration(seconds: backoffSeconds));
          debugPrint(
            '[Security] Rate-limiting biometric attempts: lockout for ${backoffSeconds}s '
            'due to $_failedAuthAttempts consecutive failures.',
          );
        }
        await _persistLockoutState();
        return false;
      }
    } catch (e) {
      _failedAuthAttempts++;
      if (_failedAuthAttempts >= 5) {
        _lockoutUntil = DateTime.now().add(const Duration(seconds: 30));
      }
      await _persistLockoutState();
      if (kDebugMode) debugPrint('[Security] Biometric auth error: $e');
      return false;
    }
  }

  // ─── Secure storage health check ──────────────────────────────────────────

  /// Verifies that the secure storage is accessible.
  /// Returns false on first boot or after a factory reset.
  Future<bool> isSecureStorageAvailable() async {
    try {
      const testKey = '__security_probe__';
      await _secureStorage.write(key: testKey, value: '1');
      final val = await _secureStorage.read(key: testKey);
      await _secureStorage.delete(key: testKey);
      return val == '1';
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'app_security_secure_storage_probe_failed',
        ),
      );
      return false; // Fail closed: never claim secure storage available on error
    }
  }
}
