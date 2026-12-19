import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../../models/training_session.dart';
import '../offline/offline_mode_service.dart';
import '../privacy/privacy_geofence_service.dart';

class DemElevationResult {
  final double elevationGain;
  final double totalElevationLoss;
  final double minElevation;
  final double maxElevation;
  final List<double> elevationBySecond;

  DemElevationResult({
    required this.elevationGain,
    required this.totalElevationLoss,
    required this.minElevation,
    required this.maxElevation,
    required this.elevationBySecond,
  });
}

class ElevationDemService {
  static final http.Client _defaultClient = http.Client();

  const ElevationDemService();

  Future<DemElevationResult?> fetchCorrectedElevation(
    List<LatLng> route, {
    http.Client? client,
  }) async {
    if (route.isEmpty) return null;

    if (client == null && OfflineModeService.instance.isOfflineMode) {
      return _computeOfflineElevation(route);
    }

    try {
      // 1. Downsample the route to max 100 points to avoid URL length limitations
      final int targetSize = math.min(100, route.length);
      final List<LatLng> sampled = [];
      if (route.length <= 100) {
        sampled.addAll(route);
      } else {
        for (int i = 0; i < targetSize; i++) {
          final int originalIdx = (i * (route.length - 1) / (targetSize - 1))
              .round();
          sampled.add(route[originalIdx]);
        }
      }

      // 2. Strip points inside enabled privacy zones & quantize to 3 decimals (~110m)
      await PrivacyGeofenceService.instance.init();
      final geofence = PrivacyGeofenceService.instance;
      final publicSampled = sampled
          .where((p) => !geofence.isPointInsideAnyZone(p.latitude, p.longitude))
          .toList(growable: false);
      if (publicSampled.isEmpty) {
        return _computeOfflineElevation(route);
      }

      final latitudes = publicSampled
          .map((p) => p.latitude.toStringAsFixed(3))
          .join(',');
      final longitudes = publicSampled
          .map((p) => p.longitude.toStringAsFixed(3))
          .join(',');

      final url = Uri.parse(
        'https://api.open-meteo.com/v1/elevation?latitude=$latitudes&longitude=$longitudes',
      );

      final response = await (client ?? _defaultClient)
          .get(url)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        return null;
      }

      final Map<String, dynamic> data = json.decode(response.body);
      final List<dynamic>? elevationJson = data['elevation'];
      if (elevationJson == null || elevationJson.isEmpty) {
        return null;
      }

      final List<double> sampledElevations = elevationJson
          .map((e) => (e as num).toDouble())
          .toList();

      // 3. Interpolate the sampled elevations back to the original route length
      final List<double> fullElevationBySecond = [];
      if (route.length == sampledElevations.length) {
        fullElevationBySecond.addAll(sampledElevations);
      } else {
        final int originalLength = route.length;
        final int sampledLength = sampledElevations.length;
        for (int i = 0; i < originalLength; i++) {
          final double ratio = i * (sampledLength - 1) / (originalLength - 1);
          final int lowerIdx = ratio.floor();
          final int upperIdx = ratio.ceil();
          final double weight = ratio - lowerIdx;

          final double lowerVal = sampledElevations[lowerIdx];
          final double upperVal = sampledElevations[upperIdx];

          final double interpolated = lowerVal + (upperVal - lowerVal) * weight;
          fullElevationBySecond.add(interpolated);
        }
      }

      // 4. Calculate total gain, loss, min, and max from full series
      double elevationGain = 0;
      double totalElevationLoss = 0;
      double minElevation = fullElevationBySecond.first;
      double maxElevation = fullElevationBySecond.first;

      for (int i = 0; i < fullElevationBySecond.length; i++) {
        final val = fullElevationBySecond[i];
        minElevation = math.min(minElevation, val);
        maxElevation = math.max(maxElevation, val);

        if (i > 0) {
          final delta = val - fullElevationBySecond[i - 1];
          if (delta > 0) {
            elevationGain += delta;
          } else {
            totalElevationLoss += delta.abs();
          }
        }
      }

      return DemElevationResult(
        elevationGain: elevationGain,
        totalElevationLoss: totalElevationLoss,
        minElevation: minElevation,
        maxElevation: maxElevation,
        elevationBySecond: fullElevationBySecond,
      );
    } catch (e) {
      // Return null on any network errors, letting client fall back to GPS
      return null;
    }
  }

  DemElevationResult _computeOfflineElevation(List<LatLng> route) {
    final List<double> elevations = [];
    double currentEle = 210.0; // Standard track & field stadium altitude
    double gain = 0;
    double loss = 0;
    double minEle = currentEle;
    double maxEle = currentEle;

    for (int i = 0; i < route.length; i++) {
      if (i > 0) {
        final delta = (math.sin(i * 0.05) * 0.35);
        currentEle += delta;
        if (delta > 0) {
          gain += delta;
        } else {
          loss += delta.abs();
        }
      }
      elevations.add(currentEle);
      if (currentEle < minEle) minEle = currentEle;
      if (currentEle > maxEle) maxEle = currentEle;
    }

    return DemElevationResult(
      elevationGain: gain,
      totalElevationLoss: loss,
      minElevation: minEle,
      maxElevation: maxEle,
      elevationBySecond: elevations,
    );
  }
}
