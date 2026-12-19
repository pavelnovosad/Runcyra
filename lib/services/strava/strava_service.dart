import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../api/api_config.dart';
import '../api/api_client.dart';
import '../api/endpoints.dart';
import 'strava_auth_service.dart';
import '../crash_reporting_service.dart';

/// Service for interacting with synced activities from the backend
class StravaService {
  static final http.Client _httpClient = http.Client();
  static const Duration _stravaTimeout = Duration(seconds: 12);

  final StravaAuthService _authService;

  StravaService(this._authService);

  ApiClient get _apiClient => _authService.apiClient;

  /// Minetti 5th-order polynomial cost curve for running metabolic cost (J/kg/m)
  /// Used by Strava for Grade Adjusted Pace (GAP).
  static double calculateMinettiGapSpeed(
    double actualSpeedMps,
    double gradePercent,
  ) {
    final double i = gradePercent / 100.0;
    final double cr =
        155.4 * math.pow(i, 5) -
        30.4 * math.pow(i, 4) -
        43.3 * math.pow(i, 3) +
        46.3 * math.pow(i, 2) +
        19.5 * i +
        3.6;
    final double costRatio = cr / 3.6;
    return actualSpeedMps * costRatio;
  }

  /// Calculates Minetti Grade Adjusted Pace (GAP) in seconds/km.
  static double? calculateMinettiGapPace(
    double? actualPaceSeconds,
    double gradePercent,
  ) {
    if (actualPaceSeconds == null || actualPaceSeconds <= 0) return null;
    final actualSpeedMps = 1000.0 / actualPaceSeconds;
    final gapSpeed = calculateMinettiGapSpeed(actualSpeedMps, gradePercent);
    if (gapSpeed <= 0) return null;
    return 1000.0 / gapSpeed;
  }

  List<Map<String, dynamic>> _decodePolyline(String encoded) {
    final points = <Map<String, dynamic>>[];
    var index = 0;
    var lat = 0;
    var lng = 0;

    while (index < encoded.length) {
      var shift = 0;
      var result = 0;
      int byte;
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);
      final deltaLat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += deltaLat;

      shift = 0;
      result = 0;
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);
      final deltaLng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += deltaLng;

      points.add({'latitude': lat / 1e5, 'longitude': lng / 1e5});
    }

    return points;
  }

  Map<String, dynamic>? _latLngFromList(dynamic value) {
    if (value is! List || value.length < 2) {
      return null;
    }

    final lat = value[0];
    final lng = value[1];
    if (lat is! num || lng is! num) {
      return null;
    }

    return {'latitude': lat.toDouble(), 'longitude': lng.toDouble()};
  }

  /// Resolves splits with priority: 1. Strava metric (1km) splits, 2. manual laps
  List<Map<String, dynamic>>? _resolveSplits({
    dynamic splitsMetric,
    dynamic laps,
  }) {
    if (splitsMetric is List && splitsMetric.isNotEmpty) {
      final mapped = splitsMetric
          .whereType<Map>()
          .toList(growable: false)
          .asMap()
          .entries
          .map((entry) {
            final split = Map<String, dynamic>.from(entry.value);
            final averageSpeed = (split['average_speed'] as num?)?.toDouble();
            final distance = (split['distance'] as num?)?.toDouble() ?? 1000.0;
            final elapsedTime = (split['elapsed_time'] as num?)?.toInt() ?? 0;
            final movingTime = (split['moving_time'] as num?)?.toInt();
            final paceSeconds = averageSpeed != null && averageSpeed > 0
                ? 1000 / averageSpeed
                : (distance > 0 && elapsedTime > 0
                      ? elapsedTime / (distance / 1000)
                      : null);
            return {
              'splitNumber':
                  (split['split'] as num?)?.toInt() ?? (entry.key + 1),
              'distance': distance,
              'elapsedTime': elapsedTime,
              'movingTime': movingTime,
              'paceSeconds': paceSeconds,
              'elevationDifference': (split['elevation_difference'] as num?)
                  ?.toDouble(),
              'averageHeartrate': (split['average_heartrate'] as num?)
                  ?.toDouble(),
              'avgSpeed': averageSpeed != null ? averageSpeed * 3.6 : null,
              'avgPower': (split['average_watts'] as num?)?.round(),
              'cadence': (split['average_cadence'] as num?)?.toDouble(),
            };
          })
          .where((s) => (s['distance'] as double) > 0)
          .toList(growable: false);

      if (mapped.isNotEmpty) {
        return mapped;
      }
    }

    return _mapManualSplits(laps);
  }

  List<Map<String, dynamic>>? _mapManualSplits(dynamic laps) {
    if (laps is! List) {
      return null;
    }

    final mapped = laps
        .whereType<Map>()
        .toList(growable: false)
        .asMap()
        .entries
        .map((entry) {
          final lap = entry.value;
          final map = Map<String, dynamic>.from(lap);
          final averageSpeed = (map['average_speed'] as num?)?.toDouble();
          return {
            'splitNumber': entry.key + 1,
            'distance': (map['distance'] as num?)?.toDouble() ?? 0,
            'elapsedTime': (map['elapsed_time'] as num?)?.toInt() ?? 0,
            'movingTime': (map['moving_time'] as num?)?.toInt(),
            'paceSeconds': averageSpeed != null && averageSpeed > 0
                ? 1000 / averageSpeed
                : null,
            'elevationDifference':
                (map['total_elevation_gain'] as num?)?.toDouble() ??
                (map['elevation_difference'] as num?)?.toDouble(),
            'averageHeartrate': (map['average_heartrate'] as num?)?.toDouble(),
            'avgSpeed': averageSpeed != null ? averageSpeed * 3.6 : null,
            'avgPower': (map['average_watts'] as num?)?.round(),
            'cadence': (map['average_cadence'] as num?)?.toDouble(),
          };
        })
        .where((split) => (split['distance'] as double) > 0)
        .toList(growable: false);

    if (mapped.length <= 1) {
      return null;
    }

    return mapped;
  }

  Map<String, dynamic>? _computeSplitAnalysis(
    List<Map<String, dynamic>> splits,
  ) {
    if (splits.isEmpty) return null;

    Map<String, dynamic>? fastest;
    Map<String, dynamic>? slowest;
    double? minPace;
    double? maxPace;
    final paces = <double>[];

    for (final s in splits) {
      final pace = (s['paceSeconds'] as num?)?.toDouble();
      if (pace != null && pace > 0) {
        paces.add(pace);
        if (minPace == null || pace < minPace) {
          minPace = pace;
          fastest = {
            'splitNumber': s['splitNumber'],
            'pace': pace,
            'distance': s['distance'],
          };
        }
        if (maxPace == null || pace > maxPace) {
          maxPace = pace;
          slowest = {
            'splitNumber': s['splitNumber'],
            'pace': pace,
            'distance': s['distance'],
          };
        }
      }
    }

    if (paces.isEmpty) return null;

    String splitTrend = 'even_pace';
    if (paces.length >= 2) {
      final half = paces.length ~/ 2;
      final firstHalfPaces = paces.sublist(0, half);
      final secondHalfPaces = paces.sublist(paces.length - half);

      final avgFirstHalf =
          firstHalfPaces.reduce((a, b) => a + b) / firstHalfPaces.length;
      final avgSecondHalf =
          secondHalfPaces.reduce((a, b) => a + b) / secondHalfPaces.length;

      if (avgSecondHalf < avgFirstHalf * 0.97) {
        splitTrend = 'negative_split';
      } else if (avgSecondHalf > avgFirstHalf * 1.03) {
        splitTrend = 'positive_split';
      }
    }

    final meanPace = paces.reduce((a, b) => a + b) / paces.length;
    final variance =
        paces.map((p) => math.pow(p - meanPace, 2)).reduce((a, b) => a + b) /
        paces.length;
    final stdDev = math.sqrt(variance);

    String paceConsistency = 'Vyrovnané tempo';
    if (stdDev < 8) {
      paceConsistency = 'Vysoce konzistentní tempo (±${stdDev.round()} s/km)';
    } else if (stdDev < 20) {
      paceConsistency = 'Dobré vyrovnané tempo (±${stdDev.round()} s/km)';
    } else {
      paceConsistency =
          'Dynamické / intervalové tempo (±${stdDev.round()} s/km)';
    }

    return {
      'fastestSplit': fastest,
      'slowestSplit': slowest,
      'splitTrend': splitTrend,
      'paceConsistency': paceConsistency,
    };
  }

  Map<String, dynamic> _mapDirectActivity(Map<String, dynamic> activity) {
    final activityId = activity['id']?.toString() ?? '';
    final polyline = activity['map'] is Map
        ? (activity['map']['summary_polyline'] as String?)
        : null;
    final rawSportType =
        (activity['sport_type'] ?? activity['type'])?.toString() ?? 'Workout';

    final workoutType = (activity['workout_type'] as num?)?.toInt();
    final isRace = workoutType == 1;
    String? trainingTag;
    if (workoutType == 1) {
      trainingTag = 'race';
    } else if (workoutType == 2) {
      trainingTag = 'long_run';
    } else if (workoutType == 3) {
      trainingTag = 'workout';
    }

    final sufferScore = (activity['suffer_score'] as num?)?.toInt();
    final avgCadence = (activity['average_cadence'] as num?)?.toDouble();
    final gearId = activity['gear_id']?.toString();
    final deviceName = activity['device_name']?.toString();

    return {
      'id': 'strava_$activityId',
      'stravaActivityId': activityId,
      'name': activity['name'] ?? 'Activity',
      'startDate': activity['start_date_local'] ?? activity['start_date'],
      'startDateSource': activity['start_date_local'] != null ? 'local' : 'utc',
      'activityType': rawSportType,
      'activityTypeLabel': rawSportType,
      'distance': (activity['distance'] as num?)?.toDouble() ?? 0,
      'movingTime': activity['moving_time'] ?? 0,
      'elapsedTime': activity['elapsed_time'] ?? 0,
      'totalElevationGain':
          (activity['total_elevation_gain'] as num?)?.toDouble() ?? 0,
      'averageSpeed': (activity['average_speed'] as num?)?.toDouble(),
      'maxSpeed': (activity['max_speed'] as num?)?.toDouble(),
      'averageHeartrate': (activity['average_heartrate'] as num?)?.toDouble(),
      'maxHeartrate': (activity['max_heartrate'] as num?)?.toDouble(),
      'averagePower': (activity['average_watts'] as num?)?.toDouble(),
      'maxPower': (activity['max_watts'] as num?)?.toDouble(),
      'averageCadence': avgCadence,
      'sufferScore': sufferScore,
      'isRace': isRace,
      'trainingTag': trainingTag,
      'gearId': gearId,
      'deviceName': deviceName,
      'routePoints': polyline != null && polyline.isNotEmpty
          ? _decodePolyline(polyline)
          : [],
      'startLatlng': _latLngFromList(activity['start_latlng']),
      'endLatlng': _latLngFromList(activity['end_latlng']),
      'splits': null,
      'splitAnalysis': null,
    };
  }

  Future<Map<String, dynamic>?> _getDetailedActivityDirect(
    Map<String, dynamic> summary,
  ) async {
    if (_authService.isRateLimited) {
      debugPrint(
        '[StravaService] Direct detailed fetch skipped: Strava rate limited.',
      );
      return summary;
    }

    final token = await _authService.getValidAuthToken();
    final stravaId = summary['stravaActivityId']?.toString();
    if (token == null ||
        token.isEmpty ||
        stravaId == null ||
        stravaId.isEmpty) {
      return summary;
    }

    try {
      final detailUri = Uri.parse(
        '${ApiConfig.stravaApiUrl}/activities/$stravaId',
      ).replace(queryParameters: {'include_all_efforts': 'true'});
      final streamsUri =
          Uri.parse(
            '${ApiConfig.stravaApiUrl}/activities/$stravaId/streams',
          ).replace(
            queryParameters: {
              'keys':
                  'time,distance,altitude,heartrate,velocity_smooth,watts,latlng,cadence,grade_smooth,moving',
              'key_by_type': 'true',
            },
          );
      final authHeaders = {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      };

      // Fetch activity detail and streams concurrently instead of serially
      final responses = await Future.wait([
        _httpClient
            .get(detailUri, headers: authHeaders)
            .timeout(_stravaTimeout),
        _httpClient
            .get(streamsUri, headers: authHeaders)
            .timeout(_stravaTimeout),
      ]);
      final detailResponse = responses[0];
      final streamsResponse = responses[1];

      if (detailResponse.headers.isNotEmpty) {
        _authService.updateRateLimitsFromHeaders(detailResponse.headers);
      }
      if (streamsResponse.headers.isNotEmpty) {
        _authService.updateRateLimitsFromHeaders(streamsResponse.headers);
      }

      if (detailResponse.statusCode == 429 ||
          streamsResponse.statusCode == 429) {
        _authService.markRateLimited();
        if (detailResponse.statusCode == 429) {
          debugPrint(
            '[StravaService] Strava rate limit (429) hit on activity $stravaId',
          );
          return summary;
        }
      }

      if (detailResponse.statusCode < 200 || detailResponse.statusCode >= 300) {
        return summary;
      }

      final detail = Map<String, dynamic>.from(
        jsonDecode(detailResponse.body) as Map,
      );

      Map<String, dynamic> streams = {};
      if (streamsResponse.statusCode >= 200 &&
          streamsResponse.statusCode < 300) {
        streams = Map<String, dynamic>.from(
          jsonDecode(streamsResponse.body) as Map,
        );
      }

      final detailData = _buildDetailedArrays(detail, streams);
      final resolvedSplits = _resolveSplits(
        splitsMetric: detail['splits_metric'],
        laps: detail['laps'],
      );
      final splitAnalysis = resolvedSplits != null
          ? _computeSplitAnalysis(resolvedSplits)
          : summary['splitAnalysis'];

      final workoutType =
          (detail['workout_type'] as num?)?.toInt() ??
          (summary['workout_type'] as num?)?.toInt();
      final isRace = workoutType == 1 || summary['isRace'] == true;
      String? trainingTag;
      if (workoutType == 1) {
        trainingTag = 'race';
      } else if (workoutType == 2) {
        trainingTag = 'long_run';
      } else if (workoutType == 3) {
        trainingTag = 'workout';
      } else {
        trainingTag = summary['trainingTag'] as String?;
      }

      final sufferScore =
          (detail['suffer_score'] as num?)?.toInt() ??
          (summary['sufferScore'] as int?);
      final avgCadence =
          (detail['average_cadence'] as num?)?.toDouble() ??
          detailData['averageCadence'] ??
          (summary['averageCadence'] as double?);
      final gearId =
          detail['gear_id']?.toString() ??
          detail['gear']?['id']?.toString() ??
          summary['gearId']?.toString();
      final deviceName =
          detail['device_name']?.toString() ??
          summary['deviceName']?.toString();

      return {
        ...summary,
        'name': detail['name'] ?? summary['name'],
        'activityType':
            detail['sport_type'] ?? detail['type'] ?? summary['activityType'],
        'activityTypeLabel':
            detail['sport_type'] ??
            detail['type'] ??
            summary['activityTypeLabel'],
        'distance':
            (detail['distance'] as num?)?.toDouble() ?? summary['distance'],
        'movingTime': detail['moving_time'] ?? summary['movingTime'],
        'elapsedTime': detail['elapsed_time'] ?? summary['elapsedTime'],
        'totalElevationGain':
            (detail['total_elevation_gain'] as num?)?.toDouble() ??
            summary['totalElevationGain'],
        'averageSpeed':
            (detail['average_speed'] as num?)?.toDouble() ??
            summary['averageSpeed'],
        'maxSpeed':
            (detail['max_speed'] as num?)?.toDouble() ?? summary['maxSpeed'],
        'averageHeartrate':
            (detail['average_heartrate'] as num?)?.toDouble() ??
            summary['averageHeartrate'],
        'maxHeartrate':
            (detail['max_heartrate'] as num?)?.toDouble() ??
            summary['maxHeartrate'],
        'averagePower':
            (detail['average_watts'] as num?)?.toDouble() ??
            detailData['averagePower'],
        'maxPower': detailData['maxPower'],
        'bestPace': detailData['bestPace'],
        'minElevation': detailData['minElevation'],
        'maxElevation': detailData['maxElevation'],
        'totalElevationLoss': detailData['totalElevationLoss'],
        'routePoints': detailData['routePoints'],
        'startLatlng':
            _latLngFromList(detail['start_latlng']) ?? summary['startLatlng'],
        'endLatlng':
            _latLngFromList(detail['end_latlng']) ?? summary['endLatlng'],
        'heartRateBySecond': detailData['heartRateBySecond'],
        'paceBySecond': detailData['paceBySecond'],
        'speedBySecond': detailData['speedBySecond'],
        'powerBySecond': detailData['powerBySecond'],
        'elevationBySecond': detailData['elevationBySecond'],
        'distanceBySecond': detailData['distanceBySecond'],
        'averageCadence': avgCadence,
        'averageGapPace': detailData['averageGapPace'],
        'isRace': isRace,
        'trainingTag': trainingTag,
        'sufferScore': sufferScore,
        'gearId': gearId,
        'deviceName': deviceName,
        'splits': resolvedSplits,
        'splitAnalysis': splitAnalysis,
      };
    } catch (e) {
      debugPrint(
        '[StravaService] Failed to get detailed activity directly: $e',
      );
      return summary;
    }
  }

  Map<String, dynamic> _buildDetailedArrays(
    Map<String, dynamic> detail,
    Map<String, dynamic> streams,
  ) {
    final routePoints = <Map<String, dynamic>>[];
    final heartRateBySecond = <double>[];
    final paceBySecond = <double>[];
    final speedBySecond = <double>[];
    final powerBySecond = <double>[];
    final elevationBySecond = <double>[];
    final distanceBySecond = <double>[];

    final timeSeries =
        ((streams['time'] as Map?)?['data'] as List?) ?? const [];
    final distanceSeries =
        ((streams['distance'] as Map?)?['data'] as List?) ?? const [];
    final altitudeSeries =
        ((streams['altitude'] as Map?)?['data'] as List?) ?? const [];
    final heartrateSeries =
        ((streams['heartrate'] as Map?)?['data'] as List?) ?? const [];
    final speedSeries =
        ((streams['velocity_smooth'] as Map?)?['data'] as List?) ?? const [];
    final wattsSeries =
        ((streams['watts'] as Map?)?['data'] as List?) ?? const [];
    final latlngSeries =
        ((streams['latlng'] as Map?)?['data'] as List?) ?? const [];
    final cadenceSeries =
        ((streams['cadence'] as Map?)?['data'] as List?) ?? const [];
    final gradeSeries =
        ((streams['grade_smooth'] as Map?)?['data'] as List?) ?? const [];

    for (final point in latlngSeries) {
      if (point is List && point.length >= 2) {
        final lat = point[0];
        final lng = point[1];
        if (lat is num && lng is num) {
          routePoints.add({
            'latitude': lat.toDouble(),
            'longitude': lng.toDouble(),
          });
        }
      }
    }

    final totalSeconds = [
      detail['elapsed_time'] is num
          ? (detail['elapsed_time'] as num).toInt()
          : 0,
      timeSeries.isNotEmpty && timeSeries.last is num
          ? (timeSeries.last as num).round()
          : 0,
    ].reduce((a, b) => a > b ? a : b);

    final sampleBySecond = <int, Map<String, double?>>{};
    for (var i = 0; i < timeSeries.length; i++) {
      final time = timeSeries[i];
      if (time is! num) continue;
      final second = time.round();
      final distanceKm = i < distanceSeries.length && distanceSeries[i] is num
          ? (distanceSeries[i] as num).toDouble() / 1000
          : null;
      final elevation = i < altitudeSeries.length && altitudeSeries[i] is num
          ? (altitudeSeries[i] as num).toDouble()
          : null;
      final heartRate = i < heartrateSeries.length && heartrateSeries[i] is num
          ? (heartrateSeries[i] as num).toDouble()
          : null;
      final speedMs = i < speedSeries.length && speedSeries[i] is num
          ? (speedSeries[i] as num).toDouble()
          : null;
      final power = i < wattsSeries.length && wattsSeries[i] is num
          ? (wattsSeries[i] as num).toDouble()
          : null;
      final cadence = i < cadenceSeries.length && cadenceSeries[i] is num
          ? (cadenceSeries[i] as num).toDouble()
          : null;
      final grade = i < gradeSeries.length && gradeSeries[i] is num
          ? (gradeSeries[i] as num).toDouble()
          : null;

      sampleBySecond[second] = {
        'distanceKm': distanceKm,
        'elevation': elevation,
        'heartRate': heartRate,
        'speedKmh': speedMs != null ? speedMs * 3.6 : null,
        'paceSeconds': speedMs != null && speedMs > 0 ? 1000 / speedMs : null,
        'power': power,
        'cadence': cadence,
        'grade': grade,
      };
    }

    double lastDistanceKm = 0;
    double? lastElevation;
    double lastHeartRate = 0;
    double lastSpeedKmh = 0;
    double lastPaceSeconds = 0;
    double lastPower = 0;
    double? minElevation;
    double? maxElevation;
    double totalElevationLoss = 0;
    double? bestPace;
    double? maxPower;
    double powerSum = 0;
    int powerCount = 0;
    double cadenceSum = 0;
    int cadenceCount = 0;
    double gapPaceSum = 0;
    int gapPaceCount = 0;

    for (var second = 0; second <= totalSeconds; second++) {
      final sample = sampleBySecond[second];
      final distanceKm = sample?['distanceKm'];
      final elevation = sample?['elevation'];
      final heartRate = sample?['heartRate'];
      final speedKmh = sample?['speedKmh'];
      final paceSeconds = sample?['paceSeconds'];
      final power = sample?['power'];
      final cadence = sample?['cadence'];
      final grade = sample?['grade'];

      if (distanceKm != null) lastDistanceKm = distanceKm;
      if (elevation != null) {
        if (lastElevation != null && elevation < lastElevation - 2) {
          totalElevationLoss += lastElevation - elevation;
        }
        lastElevation = elevation;
        minElevation = minElevation == null
            ? elevation
            : (elevation < minElevation ? elevation : minElevation);
        maxElevation = maxElevation == null
            ? elevation
            : (elevation > maxElevation ? elevation : maxElevation);
      }
      if (heartRate != null) lastHeartRate = heartRate;
      if (speedKmh != null) lastSpeedKmh = speedKmh;
      if (paceSeconds != null) {
        lastPaceSeconds = paceSeconds;
        if (paceSeconds > 0) {
          bestPace = bestPace == null || paceSeconds < bestPace
              ? paceSeconds
              : bestPace;

          // Minetti GAP calculation
          if (grade != null) {
            final gapPace = calculateMinettiGapPace(paceSeconds, grade);
            if (gapPace != null && gapPace > 0) {
              gapPaceSum += gapPace;
              gapPaceCount++;
            }
          }
        }
      }
      if (power != null) {
        lastPower = power;
        maxPower = maxPower == null || power > maxPower ? power : maxPower;
        powerSum += power;
        powerCount++;
      }
      if (cadence != null && cadence > 0) {
        cadenceSum += cadence;
        cadenceCount++;
      }

      distanceBySecond.add(lastDistanceKm);
      elevationBySecond.add(lastElevation ?? 0);
      heartRateBySecond.add(lastHeartRate);
      speedBySecond.add(lastSpeedKmh);
      paceBySecond.add(lastPaceSeconds);
      powerBySecond.add(lastPower);
    }

    return {
      'routePoints': routePoints,
      'minElevation': minElevation,
      'maxElevation': maxElevation,
      'totalElevationLoss': totalElevationLoss > 0 ? totalElevationLoss : null,
      'averagePower': powerCount > 0 ? powerSum / powerCount : null,
      'maxPower': maxPower,
      'bestPace': bestPace,
      'averageCadence': cadenceCount > 0 ? cadenceSum / cadenceCount : null,
      'averageGapPace': gapPaceCount > 0 ? gapPaceSum / gapPaceCount : null,
      'heartRateBySecond': heartRateBySecond.any((v) => v > 0)
          ? heartRateBySecond
          : null,
      'paceBySecond': paceBySecond.any((v) => v > 0) ? paceBySecond : null,
      'speedBySecond': speedBySecond.any((v) => v > 0) ? speedBySecond : null,
      'powerBySecond': powerBySecond.any((v) => v > 0) ? powerBySecond : null,
      'elevationBySecond': elevationBySecond.any((v) => v != 0)
          ? elevationBySecond
          : null,
      'distanceBySecond': distanceBySecond.any((v) => v > 0)
          ? distanceBySecond
          : null,
    };
  }

  bool _hasDetailedStreamPayload(Map<String, dynamic> activity) {
    bool hasNonEmptyList(String key) {
      final value = activity[key];
      return value is List && value.isNotEmpty;
    }

    return hasNonEmptyList('heartRateBySecond') ||
        hasNonEmptyList('paceBySecond') ||
        hasNonEmptyList('speedBySecond') ||
        hasNonEmptyList('powerBySecond') ||
        hasNonEmptyList('elevationBySecond') ||
        hasNonEmptyList('distanceBySecond');
  }

  Future<Map<String, dynamic>> hydrateActivity(
    Map<String, dynamic> activity,
  ) async {
    if (_hasDetailedStreamPayload(activity)) {
      return activity;
    }

    final token = await _authService.getValidAuthToken();
    final isMock =
        (_authService.currentUserId?.contains('sandbox') ?? false) ||
        (token?.startsWith('mock_') ?? false);
    if (isMock) {
      return activity;
    }

    if (_authService.usesDirectStravaToken) {
      return await _getDetailedActivityDirect(activity) ?? activity;
    }

    final id = activity['id']?.toString();
    if (id == null || id.isEmpty) {
      return activity;
    }

    final detailed = await getActivity(id);
    return detailed ?? activity;
  }

  Future<List<Map<String, dynamic>>> _getActivitiesDirect({
    int limit = 100,
    int offset = 0,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (_authService.isRateLimited) {
      debugPrint(
        '[StravaService] Skipping direct activities fetch: Strava rate limited.',
      );
      return [];
    }

    final token = await _authService.getValidAuthToken();
    if (token == null || token.isEmpty) {
      return [];
    }

    final results = <Map<String, dynamic>>[];
    final totalLimit = limit <= 0 ? 100 : limit;
    var remaining = totalLimit;
    var page = (offset ~/ 200) + 1;

    while (remaining > 0) {
      final perPage = remaining > 200 ? 200 : remaining;
      final query = <String, String>{
        'per_page': perPage.toString(),
        'page': page.toString(),
      };

      if (startDate != null) {
        query['after'] = (startDate.millisecondsSinceEpoch ~/ 1000).toString();
      }
      if (endDate != null) {
        query['before'] = (endDate.millisecondsSinceEpoch ~/ 1000).toString();
      }

      final uri = Uri.parse(
        '${ApiConfig.stravaApiUrl}/athlete/activities',
      ).replace(queryParameters: query);

      final response = await _httpClient
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(_stravaTimeout);

      if (response.headers.isNotEmpty) {
        _authService.updateRateLimitsFromHeaders(response.headers);
      }

      if (response.statusCode == 429) {
        _authService.markRateLimited();
        debugPrint(
          '[StravaService] Strava rate limit hit (429) while fetching activities.',
        );
        break;
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Strava direct fetch failed: ${response.statusCode}');
      }

      final body = jsonDecode(response.body);
      if (body is! List || body.isEmpty) {
        break;
      }

      final mapped = body
          .whereType<Map>()
          .map((item) => _mapDirectActivity(Map<String, dynamic>.from(item)))
          .toList();
      results.addAll(mapped);

      remaining -= mapped.length;
      if (mapped.length < perPage) {
        break;
      }
      page++;
    }

    return results;
  }

  List<Map<String, dynamic>> _generateMockStravaActivities() {
    final now = DateTime.now();

    final splits101 = [
      {
        'splitNumber': 1,
        'distance': 1000.0,
        'elapsedTime': 270,
        'movingTime': 270,
        'paceSeconds': 270.0, // 4:30
        'elevationDifference': 8.0,
        'averageHeartrate': 148.0,
        'avgSpeed': 13.3,
        'avgPower': 270,
        'cadence': 172.0,
      },
      {
        'splitNumber': 2,
        'distance': 1000.0,
        'elapsedTime': 264,
        'movingTime': 264,
        'paceSeconds': 264.0, // 4:24
        'elevationDifference': 6.0,
        'averageHeartrate': 152.0,
        'avgSpeed': 13.6,
        'avgPower': 280,
        'cadence': 174.0,
      },
      {
        'splitNumber': 3,
        'distance': 1000.0,
        'elapsedTime': 260,
        'movingTime': 260,
        'paceSeconds': 260.0, // 4:20
        'elevationDifference': 12.0,
        'averageHeartrate': 156.0,
        'avgSpeed': 13.8,
        'avgPower': 288,
        'cadence': 174.0,
      },
      {
        'splitNumber': 4,
        'distance': 1000.0,
        'elapsedTime': 255,
        'movingTime': 255,
        'paceSeconds': 255.0, // 4:15
        'elevationDifference': 5.0,
        'averageHeartrate': 159.0,
        'avgSpeed': 14.1,
        'avgPower': 295,
        'cadence': 176.0,
      },
      {
        'splitNumber': 5,
        'distance': 1000.0,
        'elapsedTime': 250,
        'movingTime': 250,
        'paceSeconds': 250.0, // 4:10
        'elevationDifference': 8.0,
        'averageHeartrate': 163.0,
        'avgSpeed': 14.4,
        'avgPower': 305,
        'cadence': 178.0,
      },
      {
        'splitNumber': 6,
        'distance': 1200.0,
        'elapsedTime': 295,
        'movingTime': 295,
        'paceSeconds': 245.8, // 4:05
        'elevationDifference': 6.0,
        'averageHeartrate': 166.0,
        'avgSpeed': 14.6,
        'avgPower': 315,
        'cadence': 180.0,
      },
    ];

    return [
      {
        'id': 'strava_mock_101',
        'stravaActivityId': 'mock_101',
        'name': 'Ranní tempový běh 🏃⚡',
        'startDate': now.subtract(const Duration(hours: 4)).toIso8601String(),
        'startDateSource': 'local',
        'activityType': 'Run',
        'activityTypeLabel': 'Running',
        'distance': 6200.0,
        'movingTime': 1620, // 27 min
        'elapsedTime': 1650,
        'totalElevationGain': 45.0,
        'averageSpeed': 3.83, // ~4:21 min/km
        'maxSpeed': 4.72,
        'averageHeartrate': 156.0,
        'maxHeartrate': 178.0,
        'averagePower': 285.0,
        'maxPower': 340.0,
        'averageCadence': 175.0,
        'sufferScore': 78,
        'workout_type': 3,
        'isRace': false,
        'trainingTag': 'workout',
        'routePoints': [
          {'latitude': 50.0878, 'longitude': 14.4205},
          {'latitude': 50.0885, 'longitude': 14.4220},
          {'latitude': 50.0910, 'longitude': 14.4250},
          {'latitude': 50.0930, 'longitude': 14.4210},
          {'latitude': 50.0878, 'longitude': 14.4205},
        ],
        'startLatlng': {'latitude': 50.0878, 'longitude': 14.4205},
        'endLatlng': {'latitude': 50.0878, 'longitude': 14.4205},
        'splits': splits101,
        'splitAnalysis': _computeSplitAnalysis(splits101),
      },
      {
        'id': 'strava_mock_102',
        'stravaActivityId': 'mock_102',
        'name': 'Intervalový trénink na stadionu 🏟️',
        'startDate': now
            .subtract(const Duration(days: 2, hours: 2))
            .toIso8601String(),
        'startDateSource': 'local',
        'activityType': 'Run',
        'activityTypeLabel': 'Running',
        'distance': 8500.0,
        'movingTime': 2340, // 39 min
        'elapsedTime': 2520,
        'totalElevationGain': 15.0,
        'averageSpeed': 3.63, // ~4:35 min/km
        'maxSpeed': 5.50,
        'averageHeartrate': 164.0,
        'maxHeartrate': 186.0,
        'averagePower': 310.0,
        'maxPower': 420.0,
        'averageCadence': 182.0,
        'sufferScore': 94,
        'workout_type': 3,
        'isRace': false,
        'trainingTag': 'workout',
        'routePoints': [
          {'latitude': 50.0800, 'longitude': 14.4100},
          {'latitude': 50.0820, 'longitude': 14.4130},
          {'latitude': 50.0840, 'longitude': 14.4110},
          {'latitude': 50.0800, 'longitude': 14.4100},
        ],
        'startLatlng': {'latitude': 50.0800, 'longitude': 14.4100},
        'endLatlng': {'latitude': 50.0800, 'longitude': 14.4100},
        'splits': null,
        'splitAnalysis': null,
      },
      {
        'id': 'strava_mock_103',
        'stravaActivityId': 'mock_103',
        'name': 'Dlouhý vytrvalostní běh 🌲',
        'startDate': now
            .subtract(const Duration(days: 4, hours: 5))
            .toIso8601String(),
        'startDateSource': 'local',
        'activityType': 'Run',
        'activityTypeLabel': 'Running',
        'distance': 14200.0,
        'movingTime': 4260, // 71 min (~5:00 min/km)
        'elapsedTime': 4380,
        'totalElevationGain': 185.0,
        'averageSpeed': 3.33,
        'maxSpeed': 4.10,
        'averageHeartrate': 144.0,
        'maxHeartrate': 162.0,
        'averagePower': 255.0,
        'maxPower': 310.0,
        'averageCadence': 170.0,
        'sufferScore': 115,
        'workout_type': 2,
        'isRace': false,
        'trainingTag': 'long_run',
        'routePoints': [
          {'latitude': 50.0750, 'longitude': 14.4000},
          {'latitude': 50.0650, 'longitude': 14.3900},
          {'latitude': 50.0550, 'longitude': 14.3850},
          {'latitude': 50.0750, 'longitude': 14.4000},
        ],
        'startLatlng': {'latitude': 50.0750, 'longitude': 14.4000},
        'endLatlng': {'latitude': 50.0750, 'longitude': 14.4000},
        'splits': null,
        'splitAnalysis': null,
      },
    ];
  }

  /// Get all synced activities for the current user
  Future<List<Map<String, dynamic>>> getActivities({
    int limit = 100,
    int offset = 0,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (!_authService.isConnected || _authService.currentUserId == null) {
      return [];
    }

    final token = await _authService.getValidAuthToken();
    final isMock =
        (_authService.currentUserId?.contains('sandbox') ?? false) ||
        (token?.startsWith('mock_') ?? false);
    if (isMock) {
      return _authService.isMockSandboxAllowed
          ? _generateMockStravaActivities()
          : [];
    }

    if (_authService.usesDirectStravaToken) {
      try {
        return await _getActivitiesDirect(
          limit: limit,
          offset: offset,
          startDate: startDate,
          endDate: endDate,
        );
      } catch (e, st) {
        debugPrint(
          '[StravaService] Failed to get activities directly from Strava: $e',
        );
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'Strava getActivities direct failed',
        );
        return [];
      }
    }

    try {
      final queryParams = <String, String>{
        'limit': limit.toString(),
        'offset': offset.toString(),
      };

      if (startDate != null) {
        queryParams['startDate'] = startDate.toIso8601String();
      }
      if (endDate != null) {
        queryParams['endDate'] = endDate.toIso8601String();
      }

      final response = await _apiClient.get(
        Endpoints.activities(_authService.currentUserId!),
        queryParams: queryParams,
      );

      final activities = response['activities'] as List? ?? [];
      return activities.cast<Map<String, dynamic>>();
    } catch (e, st) {
      debugPrint('[StravaService] Failed to get activities: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'Strava getActivities backend failed',
      );
      return [];
    }
  }

  /// Get a single activity by ID
  Future<Map<String, dynamic>?> getActivity(String activityId) async {
    if (!_authService.isConnected) return null;

    try {
      if (_authService.usesDirectStravaToken) {
        return await _getDetailedActivityDirect({
          'id': 'strava_$activityId',
          'stravaActivityId': activityId,
        });
      }
      final response = await _apiClient.get(Endpoints.activity(activityId));
      return response as Map<String, dynamic>?;
    } catch (e) {
      debugPrint('[StravaService] Failed to get activity: $e');
      return null;
    }
  }

  /// Get activity by Strava ID
  Future<Map<String, dynamic>?> getActivityByStravaId(String stravaId) async {
    if (!_authService.isConnected) return null;

    try {
      final response = await _apiClient.get(
        Endpoints.activityByStrava(stravaId),
      );
      return response as Map<String, dynamic>?;
    } catch (e) {
      debugPrint('[StravaService] Failed to get activity by Strava ID: $e');
      return null;
    }
  }

  /// Trigger a sync of all activities
  Future<bool> triggerSync() async {
    if (!_authService.isConnected) return false;

    try {
      if (_authService.usesDirectStravaToken) {
        return true;
      }
      await _apiClient.post(Endpoints.syncActivities);
      return true;
    } catch (e) {
      debugPrint('[StravaService] Failed to trigger sync: $e');
      return false;
    }
  }

  /// Get stats for the current user
  Future<Map<String, dynamic>?> getStats({String period = 'week'}) async {
    if (!_authService.isConnected || _authService.currentUserId == null) {
      return null;
    }

    try {
      final response = await _apiClient.get(
        Endpoints.stats(_authService.currentUserId!),
        queryParams: {'period': period},
      );
      return response as Map<String, dynamic>?;
    } catch (e) {
      debugPrint('[StravaService] Failed to get stats: $e');
      return null;
    }
  }

  /// Get weekly stats
  Future<List<Map<String, dynamic>>?> getWeeklyStats() async {
    if (!_authService.isConnected || _authService.currentUserId == null) {
      return null;
    }

    try {
      final response = await _apiClient.get(
        Endpoints.weeklyStats(_authService.currentUserId!),
      );
      final weekly = response['weekly'] as List? ?? [];
      return weekly.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('[StravaService] Failed to get weekly stats: $e');
      return null;
    }
  }

  /// Get daily stats
  Future<List<Map<String, dynamic>>?> getDailyStats({int days = 30}) async {
    if (!_authService.isConnected || _authService.currentUserId == null) {
      return null;
    }

    try {
      final response = await _apiClient.get(
        Endpoints.dailyStats(_authService.currentUserId!),
        queryParams: {'days': days.toString()},
      );
      final daily = response['daily'] as List? ?? [];
      return daily.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('[StravaService] Failed to get daily stats: $e');
      return null;
    }
  }

  /// Get Strava stats for athlete (runs, rides, year-to-date, all-time totals)
  Future<Map<String, dynamic>?> getAthleteStats(String athleteId) async {
    if (!_authService.isConnected) return null;
    final token = await _authService.getValidAuthToken();
    if (token == null || token.isEmpty || _authService.isRateLimited) {
      return null;
    }

    try {
      final uri = Uri.parse(
        '${ApiConfig.stravaApiUrl}/athletes/$athleteId/stats',
      );
      final response = await _httpClient
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(_stravaTimeout);
      if (response.headers.isNotEmpty) {
        _authService.updateRateLimitsFromHeaders(response.headers);
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return jsonDecode(response.body) as Map<String, dynamic>?;
      }
      if (response.statusCode == 429) {
        _authService.markRateLimited();
      }
    } catch (e) {
      debugPrint('[StravaService] Failed to fetch athlete stats: $e');
    }
    return null;
  }
}
