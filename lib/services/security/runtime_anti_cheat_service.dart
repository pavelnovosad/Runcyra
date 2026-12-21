import '../crash_reporting_service.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';

/// Sealed hierarchy of runtime security and anti-cheat threat levels (Dart 3).
sealed class RuntimeThreatAssessment {
  const RuntimeThreatAssessment();

  bool get isClean => this is CleanRuntime;
}

final class CleanRuntime extends RuntimeThreatAssessment {
  const CleanRuntime();
}

final class SpeedHackDetected extends RuntimeThreatAssessment {
  final double driftRatio;
  final String details;

  const SpeedHackDetected({required this.driftRatio, required this.details});
}

final class ReverseEngineeringToolDetected extends RuntimeThreatAssessment {
  final String tool;
  final String indicator;

  const ReverseEngineeringToolDetected({
    required this.tool,
    required this.indicator,
  });
}

final class HookingFrameworkDetected extends RuntimeThreatAssessment {
  final String framework;
  final String matchedPattern;

  const HookingFrameworkDetected({
    required this.framework,
    required this.matchedPattern,
  });
}

/// Comprehensive Runtime Anti-Cheat, Speed-Hack, and Anti-Hooking Engine.
///
/// Defends against:
/// 1. SpeedHack engines (GameGuardian / Cheat Engine speed multiplier).
/// 2. Frida server and dynamic binary instrumentation agents listening on loopback.
/// 3. Injected hooking frameworks (Xposed, substrate, LD_PRELOAD injections).
/// 4. System clock skewing and time manipulation.
class RuntimeAntiCheatService {
  RuntimeAntiCheatService._();
  static final RuntimeAntiCheatService instance = RuntimeAntiCheatService._();

  // Ports commonly opened by Frida, dynamic instrumentation, or unauthorized debug agents
  static const List<int> suspiciousDebugPorts = [
    27042, // Default frida-server
    27043, // Default frida-gadget
    23924, // Common Magisk / Zygisk debug bridge
  ];

  Stopwatch? _referenceStopwatch;
  DateTime? _referenceWallTime;
  Timer? _watchdogTimer;

  bool _isWatchdogRunning = false;
  RuntimeThreatAssessment _latestAssessment = const CleanRuntime();

  RuntimeThreatAssessment get latestAssessment => _latestAssessment;
  bool get isWatchdogRunning => _isWatchdogRunning;

  /// Starts the anti-cheat reference anchor.
  void initialize() {
    _referenceStopwatch = Stopwatch()..start();
    _referenceWallTime = DateTime.now();
  }

  /// Evaluates whether the system time has been distorted by a SpeedHack tool.
  /// Compares hardware CPU monotonic ticks ([Stopwatch]) against wall-clock time ([DateTime]).
  SpeedHackDetected? checkSpeedHackDrift({
    Duration measurementWindow = const Duration(seconds: 2),
    double maxPermissibleDrift =
        0.18, // 18% tolerance for normal OS CPU scheduling jitter
  }) {
    if (_referenceStopwatch == null || _referenceWallTime == null) {
      initialize();
      return null;
    }

    final currentMonotonicMs = _referenceStopwatch!.elapsedMilliseconds;
    final currentWallMs = DateTime.now()
        .difference(_referenceWallTime!)
        .inMilliseconds;

    // Minimum window of 1.5s required for meaningful statistical ratio
    if (currentMonotonicMs < 1500) {
      return null;
    }

    final ratio =
        currentWallMs / (currentMonotonicMs > 0 ? currentMonotonicMs : 1);
    final drift = (ratio - 1.0).abs();

    if (drift > maxPermissibleDrift) {
      final speedHack = SpeedHackDetected(
        driftRatio: ratio,
        details:
            'System clock divergence detected: wall=${currentWallMs}ms, '
            'monotonic=${currentMonotonicMs}ms (ratio=${ratio.toStringAsFixed(3)}, drift=${drift.toStringAsFixed(3)})',
      );
      _latestAssessment = speedHack;
      return speedHack;
    }

    return null;
  }

  /// Probes loopback ports to detect active reverse-engineering tools (e.g. Frida server).
  Future<ReverseEngineeringToolDetected?> probeSuspiciousPorts({
    Duration timeout = const Duration(milliseconds: 120),
  }) async {
    if (kIsWeb) return null;

    final results = await Future.wait<int?>(
      suspiciousDebugPorts.map((port) async {
        try {
          final socket = await Socket.connect(
            '127.0.0.1',
            port,
            timeout: timeout,
          );
          await socket.close();
          return port;
        } catch (_) {
          // Port closed / refused — expected on clean devices
          return null;
        }
      }),
    );
    for (final openPort in results) {
      if (openPort != null) {
        final detection = ReverseEngineeringToolDetected(
          tool: 'Frida / Dynamic Instrumentation Server',
          indicator: 'Loopback port $openPort accepted TCP handshake',
        );
        _latestAssessment = detection;
        return detection;
      }
    }

    return null;
  }

  /// Checks environment variables and known runtime hooking indicators.
  HookingFrameworkDetected? checkHookingEnvironment() {
    if (kIsWeb) return null;

    try {
      final env = Platform.environment;
      const suspiciousEnvKeys = [
        'LD_PRELOAD',
        'FRIDA_OPTIONS',
        'XPOSED_CONFIG',
        'MAGISK_INJECTION',
        'SUBSTRATE_DIR',
      ];

      for (final key in suspiciousEnvKeys) {
        if (env.containsKey(key)) {
          final detection = HookingFrameworkDetected(
            framework: key,
            matchedPattern:
                'Suspicious environment variable found: $key=${env[key]}',
          );
          _latestAssessment = detection;
          return detection;
        }
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'runtime_anti_cheat_service_error',
        ),
      );
    }

    return null;
  }

  /// Runs a comprehensive multi-factor runtime audit.
  Future<RuntimeThreatAssessment> performFullAudit() async {
    // 1. Check Hooking Environment
    final hookThreat = checkHookingEnvironment();
    if (hookThreat != null) return hookThreat;

    // 2. Check SpeedHack Clock Drift
    final speedThreat = checkSpeedHackDrift();
    if (speedThreat != null) return speedThreat;

    // 3. Check Reverse Engineering Ports
    final portThreat = await probeSuspiciousPorts();
    if (portThreat != null) return portThreat;

    _latestAssessment = const CleanRuntime();
    return _latestAssessment;
  }

  /// Starts the automated periodic security watchdog.
  void startWatchdog({
    Duration interval = const Duration(seconds: 15),
    void Function(RuntimeThreatAssessment threat)? onThreatDetected,
  }) {
    if (_isWatchdogRunning) return;
    _isWatchdogRunning = true;
    initialize();

    _watchdogTimer = Timer.periodic(interval, (_) async {
      final threat = await performFullAudit();
      if (!threat.isClean && onThreatDetected != null) {
        onThreatDetected(threat);
      }
    });
  }

  /// Stops the watchdog timer.
  void stopWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _isWatchdogRunning = false;
  }
}
