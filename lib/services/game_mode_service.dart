import 'dart:async';
import 'crash_reporting_service.dart';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_mode_athlete.dart';
import '../models/user_profile.dart';
import 'aws/aws_backup_service.dart';

class GameModeService {
  static const String _athleteKey = 'game_mode_athlete_v2';
  static GameModeAthlete? _athleteCache;

  static void clearCache() {
    _athleteCache = null;
  }

  Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  Future<GameModeAthlete> getAthlete({required String profileName}) async {
    // Sync with UserProfile.isPro status
    bool isPro = false;
    try {
      final profile = await UserProfileService().getProfile();
      isPro = profile.isPro;
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'game_mode_service_error',
        ),
      );
    }

    final cached = _athleteCache;
    if (cached != null) {
      final athlete = cached.ensureDailyCounters(DateTime.now());
      final synced = athlete.isPro == isPro
          ? athlete
          : athlete.copyWith(isPro: isPro);
      _athleteCache = synced;
      return synced;
    }

    final prefs = await _prefs();
    final raw = prefs.getString(_athleteKey);

    if (raw == null) {
      final athlete = GameModeAthlete.defaultFor(
        profileName,
      ).copyWith(isPro: isPro);
      _athleteCache = athlete;
      return athlete;
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      var athlete = GameModeAthlete.fromJson(
        decoded,
      ).ensureDailyCounters(DateTime.now());
      if (athlete.isPro != isPro) {
        athlete = athlete.copyWith(isPro: isPro);
      }
      _athleteCache = athlete;
      return athlete;
    } catch (_) {
      final athlete = GameModeAthlete.defaultFor(
        profileName,
      ).copyWith(isPro: isPro);
      _athleteCache = athlete;
      return athlete;
    }
  }

  Future<void> saveAthlete(GameModeAthlete athlete) async {
    final prefs = await _prefs();
    await prefs.setString(_athleteKey, jsonEncode(athlete.toJson()));
    _athleteCache = athlete;
    AwsBackupService.instance.scheduleSync();
  }
}
