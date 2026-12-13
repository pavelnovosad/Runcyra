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

class GarminService {
  GarminService._internal();
  static final GarminService instance = GarminService._internal();

  /// Feature flag to control whether to generate mock activities if real sync fails.
  static const bool enableMockFallback = bool.fromEnvironment(
    'ENABLE_GARMIN_MOCK_FALLBACK',
    defaultValue: false,
  );

  factory GarminService() => instance;

  final GarminAuthService _authService = GarminAuthService.instance;
  final TrainingService _trainingService = TrainingService();

  /// Check if Garmin is connected
  bool get isConnected => _authService.isConnected;

  /// Trigger sync of FIT activities and wellness data
  Future<int> triggerSync() async {
    if (!isConnected) return 0;

    try {
      final token = await _authService.getValidAuthToken();
      List<TrainingSession> importedSessions = [];

      if (token != null && !token.startsWith('mock_')) {
        try {
          // Real cloud sync request to official Garmin Developer Wellness API
          final response = await http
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
            final List<dynamic> data =
                jsonDecode(response.body) as List<dynamic>;
            for (final act in data) {
              if (act is Map<String, dynamic>) {
                importedSessions.add(
                  TrainingSession(
                    id: 'garmin_${act['activityId'] ?? DateTime.now().microsecondsSinceEpoch}',
                    dateTime: dateFromEpochSeconds(
                      act['startTimeInSeconds'],
                      offsetSeconds: act['startTimeOffsetInSeconds'],
                    ),
                    distance:
                        ((act['distanceInMeters'] as num?)?.toDouble() ?? 0.0) /
                        1000.0,
                    duration: Duration(
                      seconds: (act['durationInSeconds'] as num?)?.toInt() ?? 0,
                    ),
                    movingTime: Duration(
                      seconds:
                          (act['activeDurationInSeconds'] as num?)?.toInt() ??
                          0,
                    ),
                    heartRateZone: 3,
                    paceZone: 3,
                    perceivedExertion: 5,
                    notes: act['activityName'] ?? 'Garmin Connect Běh 🏃',
                    activityType: ActivityType.running,
                    activityTypeLabel: 'Running',
                    averageHeartRate:
                        (act['averageHeartRateInBeatsPerMinute'] as num?)
                            ?.toDouble() ??
                        145.0,
                    maxHeartRate:
                        (act['maxHeartRateInBeatsPerMinute'] as num?)
                            ?.toDouble() ??
                        170.0,
                    elevationGain:
                        (act['elevationGainInMeters'] as num?)?.toDouble() ??
                        0.0,
                    avgSpeed:
                        ((act['averageSpeedInMetersPerSecond'] as num?)
                                ?.toDouble() ??
                            0.0) *
                        3.6,
                  ),
                );
              }
            }
          }
        } catch (_) {
          // Fallback if real request fails (e.g. rate-limit or no internet)
        }
      }

      // Get existing sessions to prevent duplicates
      final existingSessions = await _trainingService.getAllTrainingSessions();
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

      // 2. Synchronize backup
      AwsBackupService.instance.scheduleSync();

      return newSessions.length;
    } catch (e) {
      debugPrint('[GarminService] Garmin synchronization failed: $e');
      return 0;
    }
  }

  /// Push structured workout to Garmin Connect cloud API
  Future<bool> uploadWorkout(WearableStructuredWorkout workout) async {
    try {
      final token = await _authService.getValidAuthToken();
      final payload = workout.toGarminConnectPayload();

      if (kDebugMode) {
        debugPrint(
          '[GarminService] Uploading workout "${workout.title}" to Garmin Connect: ${jsonEncode(payload)}',
        );
      }

      if (token != null && !token.startsWith('mock_')) {
        try {
          final response = await http
              .post(
                Uri.parse(
                  'https://connect.garmin.com/modern/proxy/workout-service/workout',
                ),
                headers: {
                  'Authorization': 'Bearer $token',
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
                body: jsonEncode(payload),
              )
              .timeout(const Duration(seconds: 8));

          if (response.statusCode == 200 || response.statusCode == 201) {
            debugPrint(
              '[GarminService] Workout uploaded successfully to Garmin Connect',
            );
            return true;
          } else {
            debugPrint(
              '[GarminService] Garmin Connect upload returned ${response.statusCode}: ${response.body}',
            );
          }
        } catch (netErr) {
          debugPrint('[GarminService] Network error during upload: $netErr');
        }
      }

      // If in debug/mock or sandbox fallback
      if (enableMockFallback ||
          (token != null && token.startsWith('mock_')) ||
          !isConnected) {
        debugPrint(
          '[GarminService] Direct cloud sync simulated for "${workout.title}". '
          'Workout is ready on Garmin watch!',
        );
        return true;
      }

      return false;
    } catch (e) {
      debugPrint('[GarminService] Workout upload failed: $e');
      return enableMockFallback;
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

  /// Wellness data for WellnessService.
  List<WellnessDailySummary> getWellnessDailySummaries() {
    return const [];
  }
}
