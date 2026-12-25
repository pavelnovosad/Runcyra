import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../models/training_session.dart';
import '../aws/aws_auth_service.dart';
import '../aws/aws_backup_service.dart';

@immutable
class WatchConnectionStatus {
  const WatchConnectionStatus({
    required this.isSupported,
    required this.isPaired,
    required this.isWatchAppInstalled,
    required this.isReachable,
  });

  const WatchConnectionStatus.unavailable()
    : isSupported = false,
      isPaired = false,
      isWatchAppInstalled = false,
      isReachable = false;

  final bool isSupported;
  final bool isPaired;
  final bool isWatchAppInstalled;
  final bool isReachable;

  factory WatchConnectionStatus.fromMap(Map<Object?, Object?>? raw) {
    if (raw == null || raw.isEmpty) {
      return const WatchConnectionStatus.unavailable();
    }
    return WatchConnectionStatus(
      isSupported: raw['isSupported'] == true,
      isPaired: raw['isPaired'] == true,
      isWatchAppInstalled: raw['isWatchAppInstalled'] == true,
      isReachable: raw['isReachable'] == true,
    );
  }
}

enum WatchCommandType {
  pause,
  resume,
  lap,
  startRun,
  stopRun,
  completedWorkout,
}

@immutable
class WatchIncomingCommand {
  const WatchIncomingCommand({
    required this.type,
    this.distanceKm,
    this.durationSeconds,
    this.heartRate,
    this.userId,
    this.sessionEpoch,
  });

  final WatchCommandType type;
  final double? distanceKm;
  final int? durationSeconds;
  final int? heartRate;
  final String? userId;
  final int? sessionEpoch;

  static WatchIncomingCommand? tryFromMap(Map<Object?, Object?>? raw) {
    if (raw == null || raw.isEmpty) return null;
    final command = raw['command']?.toString().trim();
    if (command == null || command.isEmpty) return null;

    final distanceKm = (raw['distanceKm'] as num?)?.toDouble();
    final durationSeconds = (raw['durationSeconds'] as num?)?.toInt();
    final heartRate = (raw['heartRate'] as num?)?.toInt();
    final rawUserId = raw['userId']?.toString().trim();
    final userId = (rawUserId != null && rawUserId.isNotEmpty)
        ? rawUserId
        : null;
    final sessionEpoch = (raw['sessionEpoch'] as num?)?.toInt();

    switch (command) {
      case 'pause':
        return const WatchIncomingCommand(type: WatchCommandType.pause);
      case 'resume':
        return const WatchIncomingCommand(type: WatchCommandType.resume);
      case 'lap':
        return const WatchIncomingCommand(type: WatchCommandType.lap);
      case 'start_run':
        return const WatchIncomingCommand(type: WatchCommandType.startRun);
      case 'stop_run':
        return const WatchIncomingCommand(type: WatchCommandType.stopRun);
      case 'completed_workout':
        return WatchIncomingCommand(
          type: WatchCommandType.completedWorkout,
          distanceKm: distanceKm,
          durationSeconds: durationSeconds,
          heartRate: heartRate,
          userId: userId,
          sessionEpoch: sessionEpoch,
        );
      default:
        return null;
    }
  }
}

class WatchConnectivityService {
  WatchConnectivityService._({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('runcyra/watch_connectivity');

  static final WatchConnectivityService instance = WatchConnectivityService._();

  @visibleForTesting
  static WatchConnectivityService createForTesting(MethodChannel channel) {
    return WatchConnectivityService._(channel: channel);
  }

  final MethodChannel _channel;
  final StreamController<WatchIncomingCommand> _controller =
      StreamController<WatchIncomingCommand>.broadcast();
  bool _handlerRegistered = false;

  Stream<WatchIncomingCommand> get commands {
    ensureListening();
    return _controller.stream;
  }

  void ensureListening() {
    if (_handlerRegistered) return;
    try {
      _channel.setMethodCallHandler(_handleMethodCall);
      _handlerRegistered = true;
    } catch (_) {
      // Pure-Dart unit tests without ServicesBinding / WidgetsFlutterBinding
      // cannot register a platform channel handler; degrade safely and retry
      // if a binding is initialized later.
    }
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    if (call.method != 'onWatchCommand') return;
    final args = call.arguments;
    if (args is Map<Object?, Object?>) {
      final parsed = WatchIncomingCommand.tryFromMap(args);
      if (parsed != null) {
        _controller.add(parsed);
      }
    }
  }

  Future<WatchConnectionStatus> getStatus() async {
    ensureListening();
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>('getStatus');
      return WatchConnectionStatus.fromMap(raw);
    } on MissingPluginException {
      return const WatchConnectionStatus.unavailable();
    } catch (e) {
      debugPrint('[WatchConnectivityService] getStatus failed: $e');
      return const WatchConnectionStatus.unavailable();
    }
  }

  Future<bool> syncReadinessSnapshot({
    int? recoveryScore,
    required double weeklyDistanceKm,
    required List<double> weeklyVolumes,
    required String priorityLabel,
    required String summary,
  }) async {
    ensureListening();
    try {
      final result = await _channel.invokeMethod<bool>(
        'syncReadinessSnapshot',
        <String, Object?>{
          if (recoveryScore != null)
            'recoveryScore': recoveryScore.clamp(0, 100),
          'weeklyDistanceKm': double.parse(weeklyDistanceKm.toStringAsFixed(2)),
          'weeklyVolumes': weeklyVolumes
              .take(7)
              .map(
                (v) => v.isFinite && v > 0
                    ? double.parse(v.toStringAsFixed(2))
                    : 0.0,
              )
              .toList(growable: false),
          'priorityLabel': priorityLabel,
          'summary': summary,
          if (AwsAuthService.instance.currentUser?.id != null)
            'userId': AwsAuthService.instance.currentUser!.id,
          'sessionEpoch': AwsBackupService.instance.wipeEpoch,
        },
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('[WatchConnectivityService] syncReadinessSnapshot failed: $e');
      return false;
    }
  }

  bool _liveTelemetryUnavailable = false;
  DateTime? _watchUnavailableUntil;

  Future<bool> sendLiveWorkoutTelemetry({
    required double distanceKm,
    required String pace,
    required String formattedDuration,
    required int heartRate,
    required int heartRateZone,
    required bool isPaused,
    required String activityType,
    String? currentIntervalLabel,
  }) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.iOS ||
        _liveTelemetryUnavailable) {
      return false;
    }
    if (_watchUnavailableUntil != null &&
        DateTime.now().isBefore(_watchUnavailableUntil!)) {
      return false;
    }
    ensureListening();
    try {
      final result = await _channel
          .invokeMethod<bool>('sendLiveWorkoutTelemetry', <String, Object?>{
            'distanceKm': double.parse(distanceKm.toStringAsFixed(3)),
            'pace': pace,
            'formattedDuration': formattedDuration,
            if (AwsAuthService.instance.currentUser?.id != null)
              'userId': AwsAuthService.instance.currentUser!.id,
            'sessionEpoch': AwsBackupService.instance.wipeEpoch,
            'heartRate': heartRate,
            'heartRateZone': heartRateZone.clamp(1, 5),
            'isPaused': isPaused,
            'activityType': activityType,
            'currentIntervalLabel': ?currentIntervalLabel,
          });
      if (result == true) {
        _watchUnavailableUntil = null;
        return true;
      }
      _watchUnavailableUntil = DateTime.now().add(const Duration(seconds: 60));
      return false;
    } on MissingPluginException {
      _liveTelemetryUnavailable = true;
      return false;
    } catch (e) {
      debugPrint(
        '[WatchConnectivityService] sendLiveWorkoutTelemetry failed: $e',
      );
      return false;
    }
  }

  Future<bool> clearLiveWorkoutTelemetry() async {
    ensureListening();
    try {
      final result = await _channel.invokeMethod<bool>(
        'clearLiveWorkoutTelemetry',
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint(
        '[WatchConnectivityService] clearLiveWorkoutTelemetry failed: $e',
      );
      return false;
    }
  }

  /// Clears merged watch context, cancels queued workout transfers, ends active
  /// gym rest timer Live Activities, and instructs watchOS to wipe its App
  /// Group snapshot on sign-out or account deletion.
  Future<bool> clearUserContextOnSignOut() async {
    ensureListening();
    try {
      final result = await _channel.invokeMethod<bool>(
        'clearUserContextOnSignOut',
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint(
        '[WatchConnectivityService] clearUserContextOnSignOut failed: $e',
      );
      return false;
    }
  }

  /// Attempts direct native WorkoutKit push of a structured workout payload to Apple Watch.
  Future<bool> pushStructuredWorkout(
    Map<String, dynamic> workoutKitPayload,
  ) async {
    ensureListening();
    try {
      final result = await _channel.invokeMethod<bool>(
        'pushStructuredWorkout',
        workoutKitPayload,
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('[WatchConnectivityService] pushStructuredWorkout failed: $e');
      return false;
    }
  }

  /// Updates the iOS Gym Rest Timer Live Activity / Dynamic Island countdown.
  Future<bool> syncGymRestTimer({
    required String exerciseName,
    required int secondsRemaining,
    required bool isActive,
  }) async {
    ensureListening();
    try {
      final result = await _channel
          .invokeMethod<bool>('syncGymRestTimer', <String, Object?>{
            'exerciseName': exerciseName,
            'secondsRemaining': secondsRemaining.clamp(0, 3600),
            'isActive': isActive,
          });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('[WatchConnectivityService] syncGymRestTimer failed: $e');
      return false;
    }
  }

  /// Builds a deduplicated [TrainingSession] from a standalone Watch workout.
  static TrainingSession? buildStandaloneSession(
    WatchIncomingCommand command, {
    DateTime? now,
  }) {
    if (command.type != WatchCommandType.completedWorkout) return null;
    final rawDuration = command.durationSeconds ?? 0;
    final rawDistance = command.distanceKm ?? 0.0;
    if (rawDuration <= 0 && rawDistance <= 0) return null;

    final timestamp = now ?? DateTime.now();
    final distanceKm = rawDistance.isFinite
        ? rawDistance.clamp(0.0, 500.0).toDouble()
        : 0.0;
    final durationSeconds = rawDuration.clamp(1, 86400 * 2);
    final minuteBucket = timestamp.toUtc().millisecondsSinceEpoch ~/ 60000;
    final distanceMeters = (distanceKm * 1000).round();
    final id = 'watch_${minuteBucket}_${distanceMeters}_$durationSeconds';

    final averagePace = distanceKm > 0.05
        ? (durationSeconds / 60.0) / distanceKm
        : null;
    final averageHeartRate =
        command.heartRate != null && command.heartRate! > 30
        ? command.heartRate!.toDouble()
        : null;

    return TrainingSession(
      id: id,
      dateTime: timestamp,
      distance: double.parse(distanceKm.toStringAsFixed(3)),
      duration: Duration(seconds: durationSeconds),
      heartRateZone: _estimateHeartRateZone(averageHeartRate),
      paceZone: 2,
      perceivedExertion: 5,
      averageHeartRate: averageHeartRate,
      averagePace: averagePace,
      activityType: ActivityType.running,
      activityTypeLabel: 'Apple Watch Run',
      notes: 'Synced from Apple Watch',
    );
  }

  static int _estimateHeartRateZone(double? avgHeartRate) {
    if (avgHeartRate == null) return 2;
    if (avgHeartRate >= 170) return 5;
    if (avgHeartRate >= 155) return 4;
    if (avgHeartRate >= 140) return 3;
    if (avgHeartRate >= 120) return 2;
    return 1;
  }
}
