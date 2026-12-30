import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_mode_athlete.dart';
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
    final cached = _athleteCache;
    if (cached != null) {
      final athlete = cached.ensureDailyCounters(DateTime.now());
      _athleteCache = athlete;
      return athlete;
    }

    final prefs = await _prefs();
    final raw = prefs.getString(_athleteKey);

    if (raw == null) {
      final athlete = GameModeAthlete.defaultFor(profileName);
      _athleteCache = athlete;
      return athlete;
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final athlete = GameModeAthlete.fromJson(
        decoded,
      ).ensureDailyCounters(DateTime.now());
      _athleteCache = athlete;
      return athlete;
    } catch (_) {
      final athlete = GameModeAthlete.defaultFor(profileName);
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
