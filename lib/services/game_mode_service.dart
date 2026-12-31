import '../models/game_mode_athlete.dart';
import 'aws/aws_backup_service.dart';
import 'json_local_store.dart';

class GameModeService {
  static const String _athleteKey = 'game_mode_athlete_v2';
  static final JsonLocalStore<GameModeAthlete?> _athleteStore =
      JsonLocalStore<GameModeAthlete?>(
        key: _athleteKey,
        fromJson: (decoded) => decoded is Map
            ? GameModeAthlete.fromJson(Map<String, dynamic>.from(decoded))
            : null,
        toJson: (athlete) => athlete?.toJson(),
        empty: () => null,
        cacheInMemory: false,
      );
  static GameModeAthlete? _athleteCache;

  static void clearCache() {
    _athleteCache = null;
    _athleteStore.clearCache();
  }

  Future<GameModeAthlete> getAthlete({required String profileName}) async {
    final cached = _athleteCache;
    if (cached != null) {
      final athlete = cached.ensureDailyCounters(DateTime.now());
      _athleteCache = athlete;
      return athlete;
    }

    final loaded = await _athleteStore.load();
    final athlete = (loaded ?? GameModeAthlete.defaultFor(profileName))
        .ensureDailyCounters(DateTime.now());
    _athleteCache = athlete;
    return athlete;
  }

  Future<void> saveAthlete(GameModeAthlete athlete) async {
    await _athleteStore.save(athlete);
    _athleteCache = athlete;
    AwsBackupService.instance.scheduleSync();
  }
}
