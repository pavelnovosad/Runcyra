import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../training/training_service.dart';
import '../../models/training_session.dart';
import '../../models/wellness_snapshot.dart';
import '../sync/wearable_workout_sync_service.dart';
import 'garmin_auth_service.dart';
import '../aws/aws_backup_service.dart';
import '../offline/offline_mode_service.dart';

DateTime _garminDateFromEpochSeconds(Object? value, {Object? offsetSeconds}) {
  final seconds = value is num
      ? value.toInt()
      : int.tryParse(value?.toString() ?? '');
  if (seconds == null || seconds <= 0) return DateTime.now();

  final offset = offsetSeconds is num ? offsetSeconds.toInt() : 0;
  return DateTime.fromMillisecondsSinceEpoch(
    (seconds + offset) * 1000,
    isUtc: true,
  ).toLocal();
}

List<TrainingSession> _parseGarminActivitiesIsolate(String body) {
  final List<dynamic> data = jsonDecode(body) as List<dynamic>;
  final sessions = <TrainingSession>[];
  final fallbackMicros = DateTime.now().microsecondsSinceEpoch;
  for (final act in data) {
    if (act is Map<String, dynamic>) {
      sessions.add(
        TrainingSession(
          id: 'garmin_${act['activityId'] ?? fallbackMicros}',
          dateTime: _garminDateFromEpochSeconds(
            act['startTimeInSeconds'],
            offsetSeconds: act['startTimeOffsetInSeconds'],
          ),
          distance:
              ((act['distanceInMeters'] as num?)?.toDouble() ?? 0.0) / 1000.0,
          duration: Duration(
            seconds: (act['durationInSeconds'] as num?)?.toInt() ?? 0,
          ),
          movingTime: Duration(
            seconds: (act['activeDurationInSeconds'] as num?)?.toInt() ?? 0,
          ),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 5,
          notes: act['activityName'] ?? 'Garmin Connect Běh 🏃',
          activityType: ActivityType.running,
          activityTypeLabel: 'Running',
          averageHeartRate:
              (act['averageHeartRateInBeatsPerMinute'] as num?)?.toDouble() ??
              145.0,
          maxHeartRate:
              (act['maxHeartRateInBeatsPerMinute'] as num?)?.toDouble() ??
              170.0,
          elevationGain:
              (act['elevationGainInMeters'] as num?)?.toDouble() ?? 0.0,
          avgSpeed:
              ((act['averageSpeedInMetersPerSecond'] as num?)?.toDouble() ??
                  0.0) *
              3.6,
        ),
      );
    }
  }
  return sessions;
}

class GarminService {
  GarminService._internal();
  static final GarminService instance = GarminService._internal();

  /// Feature flag to control whether to generate mock activities if real sync fails.
  static const bool enableMockFallback = bool.fromEnvironment(
    'ENABLE_GARMIN_MOCK_FALLBACK',
    defaultValue: false,
  );

  factory GarminService() => instance;

  static final http.Client _sharedClient = http.Client();
  final GarminAuthService _authService = GarminAuthService.instance;
  final TrainingService _trainingService = TrainingService();

  /// Check if Garmin is connected
  bool get isConnected => _authService.isConnected;

  /// Trigger sync of FIT activities and wellness data
  Future<int> triggerSync() async {
    if (OfflineModeService.instance.isOfflineMode) return 0;
    if (!isConnected) return 0;

    final trainingEpoch = TrainingService.cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;

    try {
      final token = await _authService.getValidAuthToken();
      if (trainingEpoch != TrainingService.cacheEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return 0;
      }
      List<TrainingSession> importedSessions = [];

      if (token != null && !token.startsWith('mock_')) {
        try {
          // Real cloud sync request to official Garmin Developer Wellness API
          final response = await _sharedClient
              .get(
                Uri.parse(
                  'https://apis.garmin.com/wellness-api/rest/activities',
                ),
                headers: {
                  'Authorization': 'Bearer $token',
                  'Accept': 'application/json',
                },
              )
              .timeout(const Duration(seconds: 5));

          if (response.statusCode == 200) {
            importedSessions = await compute(
              _parseGarminActivitiesIsolate,
              response.body,
            );
          }
        } catch (_) {
          // Fallback if real request fails (e.g. rate-limit or no internet)
        }
      }

      if (trainingEpoch != TrainingService.cacheEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return 0;
      }

      // Get existing sessions to prevent duplicates
      final existingSessions = await _trainingService.getAllTrainingSessions();
      if (trainingEpoch != TrainingService.cacheEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return 0;
      }
      final existingIds = existingSessions.map((s) => s.id).toSet();

      final newSessions = <TrainingSession>[];
      for (final session in importedSessions) {
        if (!existingIds.contains(session.id)) {
          newSessions.add(session);
        }
      }

      if (newSessions.isNotEmpty) {
        await _trainingService.saveTrainingSessionsBatchWithCoachSync(
          newSessions,
          reason: 'Imported from Garmin Connect',
        );
      }

      if (trainingEpoch != TrainingService.cacheEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return 0;
      }

      // 2. Synchronize backup
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);

      return newSessions.length;
    } catch (e) {
      debugPrint('[GarminService] Garmin synchronization failed: $e');
      return 0;
    }
  }

  /// Push structured workout to Garmin Connect cloud API.
  /// Returns true only when an authenticated cloud request succeeds (HTTP 200/201).
  Future<bool> uploadWorkout(WearableStructuredWorkout workout) async {
    if (!isConnected) {
      debugPrint(
        '[GarminService] Skipping workout upload "${workout.title}": Garmin Connect is not connected.',
      );
      return false;
    }

    try {
      final token = await _authService.getValidAuthToken();
      if (token == null || token.isEmpty || token.startsWith('mock_')) {
        debugPrint(
          '[GarminService] Skipping workout upload "${workout.title}": missing real OAuth token.',
        );
        return false;
      }

      final payload = workout.toGarminConnectPayload();
      final encodedPayload = jsonEncode(payload);

      if (kDebugMode) {
        debugPrint(
          '[GarminService] Uploading workout "${workout.title}" to Garmin Connect: $encodedPayload',
        );
      }

      final response = await _sharedClient
          .post(
            Uri.parse(
              'https://connect.garmin.com/modern/proxy/workout-service/workout',
            ),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: encodedPayload,
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint(
          '[GarminService] Workout uploaded successfully to Garmin Connect',
        );
        return true;
      }

      debugPrint(
        '[GarminService] Garmin Connect upload returned ${response.statusCode}: ${response.body}',
      );
      return false;
    } catch (e) {
      debugPrint('[GarminService] Workout upload failed: $e');
      return false;
    }
  }

  /// Garmin timestamps are Unix epoch seconds, not ISO-8601 strings.
  ///
  /// Feeding the raw number to DateTime.tryParse does not fail — it reads
  /// '1712345678' as year 171234, month 56, day 78 and returns a date roughly
  /// 169,000 years in the future, so the `?? DateTime.now()` fallback never
  /// fired and every synced activity landed outside every window the app
  /// queries.
  @visibleForTesting
  DateTime dateFromEpochSeconds(Object? value, {Object? offsetSeconds}) {
    return _garminDateFromEpochSeconds(value, offsetSeconds: offsetSeconds);
  }

  /// Wellness data for WellnessService.
  List<WellnessDailySummary> getWellnessDailySummaries() {
    return const [];
  }
}
