import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/game_mode_athlete.dart';
import '../../models/user_profile.dart'
    show SubscriptionTier, SubscriptionTierEntitlements;
import '../monetization/monetization_service.dart';
import '../../utils/calorie_calculator.dart';
import '../aws/aws_config.dart';
import '../training/training_service.dart';
import '../weather/weather_service.dart';
import 'unity_sync_queue_service.dart';

class UnitySyncManager {
  UnitySyncManager._();
  static final UnitySyncManager instance = UnitySyncManager._();

  final TrainingService _trainingService = TrainingService();
  static const String _secretKey = AwsConfig.hmacSecretKey;
  static final String _ephemeralSessionKey = _generateEphemeralKey();
  static const MethodChannel _bridgeSecurityChannel = MethodChannel(
    'com.runcyra.unity_bridge_security',
  );

  static String _generateEphemeralKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Active HMAC key shared with Unity for this session.
  /// Uses compile-time [AwsConfig.hmacSecretKey] when present, otherwise a
  /// per-session 256-bit CSPRNG key for signing bridge envelopes.
  String get activeBridgeKey =>
      _secretKey.isNotEmpty ? _secretKey : _ephemeralSessionKey;

  /// Provisions [activeBridgeKey] once per native process via trusted host channel
  /// so the embedded Unity runtime verifies signed envelopes without trusting
  /// unauthenticated Unity message-bus provisioning.
  Future<bool> provisionNativeBridgeKey() async {
    try {
      final result = await _bridgeSecurityChannel.invokeMethod<bool>(
        'setBridgeHmacKey',
        <String, dynamic>{'key': activeBridgeKey},
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Securely hashes a payload using HMAC-SHA256.
  String _generateHMACSignature(String payload) {
    final keyBytes = utf8.encode(activeBridgeKey);
    final payloadBytes = utf8.encode(payload);
    final hmacSha256 = Hmac(sha256, keyBytes);
    final digest = hmacSha256.convert(payloadBytes);
    return digest.toString();
  }

  /// Computes a raw HMAC-SHA256 hex digest for a canonical JSON envelope.
  String signPayload(String payload) => _generateHMACSignature(payload);

  Future<Map<String, dynamic>> buildSyncPayload(
    GameModeAthlete athlete, {
    SubscriptionTier? subscriptionTier,
  }) async {
    final tier =
        subscriptionTier ??
        MonetizationService.instance.subscriptionTierNotifier.value;
    final isPro = tier.isProOrHigher;
    final today = DateTime.now();
    final startOfWeek = today.subtract(const Duration(days: 7));

    // Start all independent I/O concurrently instead of awaiting weather before local reads.
    final weatherFuture = WeatherService.instance
        .getCurrentWeather()
        .then<dynamic>((w) => w, onError: (Object _) => null);
    final prefsFuture = SharedPreferences.getInstance();
    final todaySessionsFuture = _trainingService.getSessionsForDate(today);
    final weekSessionsFuture = _trainingService.getSessionsForWeek(startOfWeek);
    final pendingTxFuture = UnitySyncQueueService.instance.getTransactions();

    final weather = await weatherFuture;
    final prefs = await prefsFuture;
    final todaySessions = await todaySessionsFuture;
    final thisWeekSessions = await weekSessionsFuture;
    final pendingTransactions = await pendingTxFuture;

    String mappedWeather = "clear";
    double windMps = 0.0;
    if (weather != null) {
      try {
        if (weather.temperature > 28) {
          mappedWeather = "hot";
        } else if (weather.temperature < 5) {
          mappedWeather = "cold";
        } else if ((weather.weatherCode >= 51 && weather.weatherCode <= 55) ||
            (weather.weatherCode >= 61 && weather.weatherCode <= 65) ||
            (weather.weatherCode >= 80 && weather.weatherCode <= 82) ||
            (weather.weatherCode >= 95 && weather.weatherCode <= 99)) {
          mappedWeather = "rain";
        }
        windMps = double.parse((weather.windSpeed / 3.6).toStringAsFixed(1));
      } catch (_) {
        // Fallback
      }
    }

    final activeSkills =
        prefs.getStringList('unlocked_active_skills') ?? <String>[];
    final unlockedTalents =
        prefs.getStringList('unlocked_talent_node_ids') ?? <String>[];

    double totalCalories = 0;
    double totalDistance = 0;
    final todaySessionIds = <String>{};

    for (final session in todaySessions) {
      todaySessionIds.add(session.id);
      totalCalories += CalorieCalculator.estimate(session);
      totalDistance += session.distance;
    }

    // Read pending transaction queue to flush unprocessed runs (O(1) Set dedup)
    final unprocessed = pendingTransactions
        .where((t) => !t.isProcessed)
        .toList();

    for (final transaction in unprocessed) {
      if (!todaySessionIds.contains(transaction.workoutId)) {
        totalCalories += transaction.calories;
        totalDistance += transaction.distance;
      }
    }

    // Scale rewards on double boost multiplier for PRO subscription tier
    final multiplier = isPro ? 2.0 : 1.0;
    final int coinsEarned = (totalCalories * 0.1 * multiplier).floor().clamp(
      0,
      isPro ? 400 : 150,
    );
    final int staminaRestored = (totalCalories * 0.08 * multiplier)
        .floor()
        .clamp(0, isPro ? 100 : 50);

    double weeklyKmTotal = 0;
    final weekSessionIds = <String>{};
    for (final session in thisWeekSessions) {
      weekSessionIds.add(session.id);
      weeklyKmTotal += session.distance;
    }

    for (final transaction in unprocessed) {
      if (!weekSessionIds.contains(transaction.workoutId)) {
        weeklyKmTotal += transaction.distance;
      }
    }

    // Construct nested sync block
    final syncData = <String, dynamic>{
      "lastSyncTimestamp": today.toIso8601String(),
      "todayCalories": double.parse(totalCalories.toStringAsFixed(1)),
      "todayDistanceKm": double.parse(totalDistance.toStringAsFixed(1)),
      "pendingSponsorCoins": coinsEarned,
      "pendingEnergyRestored": staminaRestored,
      "activeSponsorshipId": isPro ? "aura_gold_30k" : "aura_bronze_8k",
      "weeklyAccumulatedKm": double.parse(weeklyKmTotal.toStringAsFixed(1)),
    };

    final payload = <String, dynamic>{
      "type": "InitializeWorld",
      "athleteName": athlete.name,
      "focusEvent": athlete.focusEvent,
      "raceStrategy": athlete.raceStrategy,
      "runnerGender": athlete.runnerGender,
      "runnerKitKey": athlete.runnerKitKey,
      "runnerKitColorValue": athlete.runnerKitColorValue,
      "season": athlete.season,
      "seasonWeek": athlete.seasonWeek,
      "energy": athlete.energy,
      "morale": athlete.morale,
      "form": athlete.form,
      "prestige": athlete.prestige,
      "fans": athlete.fans,
      "dailyMeetDate": athlete.dailyMeetDate,
      "initialAtmosphere": isPro ? "golden_hour" : "midday",
      "isPro": isPro,
      "currentWeather": mappedWeather,
      "currentWind": windMps,
      "syncData": syncData,
      "activeSkills": activeSkills,
      "unlockedTalents": unlockedTalents,
      "rnaShards": athlete.rnaShards,
      "glycogenCores": athlete.glycogenCores,
      "talentPoints": athlete.talentPoints,
      "actn3Level": athlete.actn3Level,
      "pparLevel": athlete.pparLevel,
      "mct1Level": athlete.mct1Level,
      "aceLevel": athlete.aceLevel,
      "mstnLevel": athlete.mstnLevel,
      "reaction": athlete.reaction,
    };

    // Generate secure cryptographic HMAC signature based on the data payload
    final jsonStr = json.encode(payload);
    payload["signature"] = _generateHMACSignature(jsonStr);

    // Flush all processed transactions in a single write instead of U+1 rewrites.
    if (unprocessed.isNotEmpty) {
      await UnitySyncQueueService.instance.removeProcessedIds(
        unprocessed.map((t) => t.id).toSet(),
      );
    }

    return payload;
  }
}
