import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../crash_reporting_service.dart';

/// Encrypted on-demand lazy Hive boxes for cold historical collections.
enum SecureStorageDomain {
  trainingHistory('runcyra_lazy_training_history'),
  mapRoutes('runcyra_lazy_map_routes'),
  nutritionHistory('runcyra_lazy_nutrition_history'),
  glucoseHistory('runcyra_lazy_glucose_history');

  const SecureStorageDomain(this.boxName);
  final String boxName;
}

class SecureStorageService {
  SecureStorageService._();
  static final SecureStorageService instance = SecureStorageService._();

  static const String _boxName = 'runcyra_secure_box';
  Box? _box;
  List<int>? _encryptionKey;
  final Map<SecureStorageDomain, LazyBox<dynamic>> _lazyBoxes = {};
  final Map<SecureStorageDomain, Future<LazyBox<dynamic>?>>
  _lazyBoxOpenFutures = {};
  final Map<SecureStorageDomain, Map<String, dynamic>> _fallbackLazyStorage =
      {};
  bool _initialized = false;
  int _clearEpoch = 0;
  final Map<SecureStorageDomain, int> _domainVersions = {};
  final Map<String, dynamic> _fallbackMemoryStorage = {};
  bool _usingMemoryFallback = false;

  /// Optional test hook recording `(op, domain, key)` mutations.
  @visibleForTesting
  List<(String, SecureStorageDomain, String)>? debugDomainMutationLog;

  int get clearEpoch => _clearEpoch;

  /// Monotonically incremented on every mutation to [domain].
  int domainVersion(SecureStorageDomain domain) => _domainVersions[domain] ?? 0;

  void _bumpDomainVersion(SecureStorageDomain domain) {
    _domainVersions[domain] = (_domainVersions[domain] ?? 0) + 1;
  }

  /// Synchronously invalidates any in-flight writes captured before sign-out.
  void bumpClearEpoch() {
    _clearEpoch++;
  }

  bool _mockHealthy = false;

  /// Whether the encrypted box actually opened.
  ///
  /// When it does not — a keychain that is not readable yet on a cold boot, a
  /// key lost in a device-to-device restore, a corrupt box — every read falls
  /// through to an empty in-memory map, so the athlete's meals, plans and
  /// personal records simply look absent. That is survivable on screen but it
  /// must never be mistaken for "the athlete has no data": anything that
  /// mirrors local state somewhere durable has to check this first.
  bool get isHealthy => _box != null || _mockHealthy;

  /// True when reads are being served from the empty in-memory fallback.
  bool get isUsingMemoryFallback => _usingMemoryFallback;

  Future<void>? _initFuture;

  @visibleForTesting
  void setMockInitialized({bool healthy = false}) {
    _initialized = true;
    _initFuture = Future.value();
    _box = null;
    _encryptionKey = null;
    _lazyBoxes.clear();
    _lazyBoxOpenFutures.clear();
    _fallbackLazyStorage.clear();
    _mockHealthy = healthy;
    _usingMemoryFallback = false;
    _fallbackMemoryStorage.clear();
    _purgedLegacyKeys.clear();
    debugDomainMutationLog = null;
  }

  @visibleForTesting
  bool isDomainBoxOpenForTesting(SecureStorageDomain domain) =>
      _lazyBoxes.containsKey(domain);

  final Set<String> _secureKeys = {
    // Nutrition
    'nutrition_meals',
    'nutrition_goals',
    'nutrition_daily_goal_overrides',
    'nutrition_my_foods',
    'nutrition_favorites',
    'nutrition_profile',
    'nutrition_personal_library',
    'nutrition_recent_items',
    'hydration_entries',
    'supplement_entries',
    'glucose_readings_v1',
    'glucose_checkpoints_v1',
    'glucose_cgm_connection_v1',
    'active_recording_checkpoint_v1',
    // Weekly Plans / Coach
    'weekly_plans',
    'coach_profile_v2',
    'coach_data_changed_at_v1',
    'coach_replan_reason_v1',
    'coach_daily_checkins_v1',
    // User Profile (Personal Records)
    'user_profile',
    // Training Sessions & GPS Routes (HIPAA/GDPR sensitive)
    'training_sessions',
    'gps_routes',
    'runcyra_offline_mutation_queue_v1',
    'runcyra_offline_conflicts_log_v1',
    // Identity, External OAuth Tokens & Health Profiles
    'athlete_id',
    'strava_tokens',
    'garmin_tokens',
    'emergency_contacts',
    'biometric_profile',
    'medical_notes',
    'auth_credentials',
    'runcyra_privacy_zones_v1',
    'cycle_command_settings_v1',
    'cycle_command_logs_v1',
    'hrv_readiness_history_v1',
    'wellness_last_detected_sources',
    'habit_definitions_v1',
    'habit_logs_v1',
    'recovery_checkins_v1',
    'cloud_account_profile_v1',
    'runcyra_plan_life_mode_v1',
    'review_submissions_v1',
    'athlete_identity_profile_v2',
    'runcyra_gym_workouts_v1',
    'map_areas',
    'runcyra_saved_routes_v1',
    'territory_capture_v1_player',
    'territory_capture_v1_rivals',
    'territory_capture_v1_events',
    'territory_capture_v1_processed',
    'territory_capture_v1_color',
    'territory_capture_v1_stolen_m2',
    'territory_capture_v2_anchor',
    'ai_chat_local_user_id',
    'ai_chat_sessions_cache',
    'ai_athlete_story_cache',
    'whoop_habit_impact_checkins_v1',
    'runcyra_matched_route_clusters_v1',
  };

  /// Keys containing credentials, OAuth tokens, or HIPAA/GDPR-sensitive health,
  /// biometric, nutrition, and raw-GPS records that must never be exported in
  /// plaintext cloud backup payloads.
  static const Set<String> deviceOnlySecretKeys = {
    'strava_tokens',
    'garmin_tokens',
    'auth_credentials',
    'biometric_profile',
    'medical_notes',
    'emergency_contacts',
    'runcyra_privacy_zones_v1',
    'glucose_readings_v1',
    'glucose_checkpoints_v1',
    'glucose_cgm_connection_v1',
    'active_recording_checkpoint_v1',
    'training_sessions',
    'gps_routes',
    'coach_daily_checkins_v1',
    'nutrition_meals',
    'nutrition_profile',
    'hydration_entries',
    'supplement_entries',
    'cycle_command_settings_v1',
    'cycle_command_logs_v1',
    'hrv_readiness_history_v1',
    'wellness_last_detected_sources',
    'habit_definitions_v1',
    'habit_logs_v1',
    'recovery_checkins_v1',
    'runcyra_plan_life_mode_v1',
    'review_submissions_v1',
    'athlete_identity_profile_v2',
    'runcyra_gym_workouts_v1',
    'map_areas',
    'runcyra_saved_routes_v1',
    'territory_capture_v1_player',
    'territory_capture_v1_rivals',
    'territory_capture_v1_events',
    'territory_capture_v1_processed',
    'territory_capture_v1_color',
    'territory_capture_v1_stolen_m2',
    'territory_capture_v2_anchor',
    'ai_chat_local_user_id',
    'ai_chat_sessions_cache',
    'ai_athlete_story_cache',
    'whoop_habit_impact_checkins_v1',
    'runcyra_matched_route_clusters_v1',
    'runcyra_offline_mutation_queue_v1',
    'runcyra_offline_conflicts_log_v1',
  };

  bool isDeviceOnlySecretKey(String key) =>
      deviceOnlySecretKeys.contains(key) ||
      key.startsWith('wellness_day_annotation_') ||
      key.startsWith('ai_chat_messages_cache_');

  Set<String> get secureKeys => _secureKeys;

  Future<void> init() {
    if (_initialized) return Future.value();
    return _initFuture ??= _doInit();
  }

  static const int maxWellnessAnnotationKeys = 365;
  static const int maxAiChatMessageCacheKeys = 20;

  static bool _compactionStrategy(int entries, int deletedEntries) =>
      deletedEntries > 50 || (entries > 0 && deletedEntries / entries > 0.25);

  Future<void> _doInit() async {
    try {
      await Hive.initFlutter();

      const secureStorage = FlutterSecureStorage(
        aOptions: AndroidOptions(encryptedSharedPreferences: true),
        iOptions: IOSOptions(
          accessibility: KeychainAccessibility.first_unlock_this_device,
        ),
      );
      String? hexKey = await secureStorage.read(
        key: 'runcyra_hive_encryption_key',
      );
      List<int> encryptionKey;

      if (hexKey == null) {
        final key = Hive.generateSecureKey();
        hexKey = base64UrlEncode(key);
        await secureStorage.write(
          key: 'runcyra_hive_encryption_key',
          value: hexKey,
        );
        encryptionKey = key;
      } else {
        encryptionKey = base64Url.decode(hexKey);
      }

      _encryptionKey = encryptionKey;
      _box = await Hive.openBox(
        _boxName,
        encryptionCipher: HiveAesCipher(encryptionKey),
        compactionStrategy: _compactionStrategy,
      );

      await _migrateLegacyData();
      await _pruneDynamicKeys();
      _initialized = true;
      debugPrint("Secure encrypted Hive storage initialized successfully.");
    } catch (e) {
      // Deliberately not rethrown: the app stays usable on an unreadable box.
      // The state is recorded instead, so callers that would otherwise treat
      // an empty read as truth can refuse to act on it.
      _encryptionKey = null;
      _usingMemoryFallback = true;
      _initialized = true;
      debugPrint("Failed to initialize secure encrypted Hive storage: $e");
    }
  }

  Map<String, dynamic> _fallbackMapFor(SecureStorageDomain domain) =>
      _fallbackLazyStorage.putIfAbsent(domain, () => <String, dynamic>{});

  Future<LazyBox<dynamic>?> _openLazyBox(SecureStorageDomain domain) async {
    await init();
    final existing = _lazyBoxes[domain];
    if (existing != null && existing.isOpen) return existing;
    if (_box == null || _encryptionKey == null) return null;
    final inFlight = _lazyBoxOpenFutures[domain];
    if (inFlight != null) return inFlight;

    final future = () async {
      try {
        final box = await Hive.openLazyBox(
          domain.boxName,
          encryptionCipher: HiveAesCipher(_encryptionKey!),
          compactionStrategy: _compactionStrategy,
        );
        _lazyBoxes[domain] = box;
        return box;
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'secure_storage_open_lazy_box_${domain.name}',
          ),
        );
        return null;
      } finally {
        _lazyBoxOpenFutures.remove(domain);
      }
    }();
    _lazyBoxOpenFutures[domain] = future;
    return future;
  }

  Future<List<String>> domainKeys(
    SecureStorageDomain domain, {
    String? prefix,
  }) async {
    final box = await _openLazyBox(domain);
    final Iterable<dynamic> rawKeys = box != null
        ? box.keys
        : _fallbackMapFor(domain).keys;
    return rawKeys
        .whereType<String>()
        .where((key) => prefix == null || key.startsWith(prefix))
        .toList(growable: false);
  }

  Future<dynamic> domainGet(SecureStorageDomain domain, String key) async {
    final box = await _openLazyBox(domain);
    if (box != null) return box.get(key);
    return _fallbackMapFor(domain)[key];
  }

  Future<String?> domainGetString(
    SecureStorageDomain domain,
    String key,
  ) async {
    final value = await domainGet(domain, key);
    return value is String ? value : null;
  }

  static const int _lazyReadChunkSize = 24;

  Future<Map<String, String>> domainGetAllStrings(
    SecureStorageDomain domain, {
    String? prefix,
  }) async {
    final box = await _openLazyBox(domain);
    final result = <String, String>{};
    if (box != null) {
      final keys = box.keys
          .whereType<String>()
          .where((key) => prefix == null || key.startsWith(prefix))
          .toList(growable: false);
      for (var i = 0; i < keys.length; i += _lazyReadChunkSize) {
        final end = (i + _lazyReadChunkSize < keys.length)
            ? i + _lazyReadChunkSize
            : keys.length;
        final chunk = keys.sublist(i, end);
        final values = await Future.wait(chunk.map((key) => box.get(key)));
        for (var j = 0; j < chunk.length; j++) {
          final value = values[j];
          if (value is String) {
            result[chunk[j]] = value;
          }
        }
        if (end < keys.length) {
          await Future<void>.delayed(Duration.zero);
        }
      }
      return result;
    }
    final fallback = _fallbackMapFor(domain);
    for (final entry in fallback.entries) {
      if (prefix != null && !entry.key.startsWith(prefix)) continue;
      final value = entry.value;
      if (value is String) {
        result[entry.key] = value;
      }
    }
    return result;
  }

  Future<void> domainPut(
    SecureStorageDomain domain,
    String key,
    dynamic value, {
    int? expectedEpoch,
  }) async {
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    final box = await _openLazyBox(domain);
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    debugDomainMutationLog?.add(('put', domain, key));
    if (box != null) {
      await box.put(key, value);
    } else {
      _fallbackMapFor(domain)[key] = value;
    }
    _bumpDomainVersion(domain);
  }

  Future<void> domainPutAll(
    SecureStorageDomain domain,
    Map<String, dynamic> entries, {
    int? expectedEpoch,
  }) async {
    if (entries.isEmpty) return;
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    final box = await _openLazyBox(domain);
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    final log = debugDomainMutationLog;
    if (log != null) {
      for (final key in entries.keys) {
        log.add(('put', domain, key));
      }
    }
    if (box != null) {
      await box.putAll(entries);
    } else {
      _fallbackMapFor(domain).addAll(entries);
    }
    _bumpDomainVersion(domain);
  }

  Future<void> domainRemove(
    SecureStorageDomain domain,
    String key, {
    int? expectedEpoch,
  }) async {
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    final box = await _openLazyBox(domain);
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    debugDomainMutationLog?.add(('remove', domain, key));
    if (box != null) {
      await box.delete(key);
    } else {
      _fallbackMapFor(domain).remove(key);
    }
    _bumpDomainVersion(domain);
  }

  Future<void> domainRemoveAll(
    SecureStorageDomain domain,
    Iterable<String> keys, {
    int? expectedEpoch,
  }) async {
    final keyList = keys.toList(growable: false);
    if (keyList.isEmpty) return;
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    final box = await _openLazyBox(domain);
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    final log = debugDomainMutationLog;
    if (log != null) {
      for (final key in keyList) {
        log.add(('remove', domain, key));
      }
    }
    if (box != null) {
      await box.deleteAll(keyList);
    } else {
      final map = _fallbackMapFor(domain);
      for (final key in keyList) {
        map.remove(key);
      }
    }
    _bumpDomainVersion(domain);
  }

  Future<void> domainClear(SecureStorageDomain domain) async {
    final box = await _openLazyBox(domain);
    debugDomainMutationLog?.add(('clear', domain, '*'));
    if (box != null) {
      await box.clear();
    }
    _fallbackLazyStorage.remove(domain);
    _bumpDomainVersion(domain);
  }

  static const String _migrationVersionKey = 'runcyra_migration_schema_version';
  static const int _migrationSchemaVersion = 4;

  Future<void> _migrateLegacyData() async {
    if (_box == null) return;

    final currentVersion =
        (_box!.get(_migrationVersionKey, defaultValue: 0) as num?)?.toInt() ??
        0;
    if (currentVersion >= _migrationSchemaVersion) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final keysToMigrate = prefs.getKeys().where(isSecureKey).toList();
      if (keysToMigrate.isEmpty) {
        await _box!.put(_migrationVersionKey, _migrationSchemaVersion);
        await _box!.put('runcyra_migration_done', true);
        return;
      }

      for (final key in keysToMigrate) {
        final val = prefs.get(key);
        if (val != null) {
          if (_box!.get(key) == null) {
            if (val is String ||
                val is List<String> ||
                val is bool ||
                val is int ||
                val is double) {
              await _box!.put(key, val);
            }
          }
          await prefs.remove(key);
        }
      }
      await _box!.put(_migrationVersionKey, _migrationSchemaVersion);
      await _box!.put('runcyra_migration_done', true);
      debugPrint(
        "Legacy plaintext SharedPreferences data securely migrated to encrypted Hive box (schema v$_migrationSchemaVersion).",
      );
    } catch (e) {
      debugPrint("Error migrating legacy data to secure Hive box: $e");
    }
  }

  bool isSecureKey(String key) =>
      _secureKeys.contains(key) ||
      key.startsWith('wellness_day_annotation_') ||
      key.startsWith('ai_chat_messages_cache_');

  Future<String?> getStringMigrated(String key) async {
    await init();
    final existing = getString(key);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(key);
      if (legacy != null) {
        if (legacy.isNotEmpty) {
          await put(key, legacy);
        }
        if (isHealthy) {
          await prefs.remove(key);
        }
        return legacy.isEmpty ? null : legacy;
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'secure_storage_migrate_string_list',
        ),
      );
    }
    return existing;
  }

  Future<List<String>?> getStringListMigrated(String key) async {
    await init();
    final existing = getStringList(key);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getStringList(key);
      if (legacy != null) {
        await put(key, legacy);
        if (isHealthy) {
          await prefs.remove(key);
        }
        return legacy;
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'secure_storage_migrate_string',
        ),
      );
    }
    return existing;
  }

  Future<double?> getDoubleMigrated(String key) async {
    await init();
    final existing = get(key);
    if (existing is double) return existing;
    if (existing is num) return existing.toDouble();
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getDouble(key);
      if (legacy != null) {
        await put(key, legacy);
        if (isHealthy) {
          await prefs.remove(key);
        }
        return legacy;
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'secure_storage_migrate_typed',
        ),
      );
    }
    return null;
  }

  Future<bool?> getBoolMigrated(String key) async {
    await init();
    final existing = get(key);
    if (existing is bool) return existing;
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getBool(key);
      if (legacy != null) {
        await put(key, legacy);
        if (isHealthy) {
          await prefs.remove(key);
        }
        return legacy;
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'secure_storage_migrate_typed',
        ),
      );
    }
    return null;
  }

  final Set<String> _purgedLegacyKeys = <String>{};

  Future<void> putAndPurgeLegacy(
    String key,
    dynamic value, {
    int? expectedEpoch,
  }) async {
    await init();
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    await put(key, value, expectedEpoch: expectedEpoch);
    if (!isHealthy || _purgedLegacyKeys.contains(key)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(key)) {
        await prefs.remove(key);
      }
      _purgedLegacyKeys.add(key);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'secure_storage_legacy_cleanup',
        ),
      );
    }
  }

  Future<void> removeBoth(String key) async {
    await init();
    await remove(key);
    if (_purgedLegacyKeys.contains(key)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(key)) {
        await prefs.remove(key);
      }
      _purgedLegacyKeys.add(key);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'secure_storage_legacy_cleanup',
        ),
      );
    }
  }

  dynamic get(String key) {
    if (_box != null) return _box!.get(key);
    return _fallbackMemoryStorage[key];
  }

  String? getString(String key) {
    final value = _box != null ? _box!.get(key) : _fallbackMemoryStorage[key];
    if (value is String) return value;
    return null;
  }

  List<String>? getStringList(String key) {
    final value = _box != null ? _box!.get(key) : _fallbackMemoryStorage[key];
    if (value is List) {
      return value.map((item) => item.toString()).toList();
    }
    return null;
  }

  Future<void> put(String key, dynamic value, {int? expectedEpoch}) async {
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    if (_box != null) {
      await _box!.put(key, value);
    } else {
      _fallbackMemoryStorage[key] = value;
    }
  }

  /// Writes multiple key-value pairs in a single encrypted Hive batch flush.
  Future<void> putAll(
    Map<String, dynamic> entries, {
    int? expectedEpoch,
  }) async {
    if (entries.isEmpty) return;
    if (expectedEpoch != null && expectedEpoch != _clearEpoch) return;
    if (_box != null) {
      await _box!.putAll(entries);
    } else {
      _fallbackMemoryStorage.addAll(entries);
    }
  }

  Future<void> remove(String key) async {
    if (_box != null) {
      await _box!.delete(key);
    } else {
      _fallbackMemoryStorage.remove(key);
    }
  }

  /// Removes multiple keys in a single encrypted Hive batch flush.
  Future<void> removeAll(Iterable<String> keys) async {
    if (_box != null) {
      await _box!.deleteAll(keys);
    } else {
      for (final key in keys) {
        _fallbackMemoryStorage.remove(key);
      }
    }
  }

  List<String> keysWithPrefix(String prefix) {
    final keys = _box != null ? _box!.keys : _fallbackMemoryStorage.keys;
    return keys
        .whereType<String>()
        .where((key) => key.startsWith(prefix))
        .toList(growable: false);
  }

  /// Removes excess dynamic keys matching [prefix] beyond [maxEntries].
  /// Keeps keys in [keepKeys] first (newest last or caller order), then
  /// fills remaining budget from sorted remaining keys.
  Future<int> pruneKeysWithPrefix(
    String prefix, {
    required int maxEntries,
    bool sortDescending = false,
    List<String> keepKeys = const <String>[],
  }) async {
    if (maxEntries < 0) return 0;
    final matching = keysWithPrefix(prefix);
    if (matching.length <= maxEntries) return 0;

    final keepSet = <String>{};
    for (final key in keepKeys.reversed) {
      if (keepSet.length >= maxEntries) break;
      if (matching.contains(key)) {
        keepSet.add(key);
      }
    }

    if (keepSet.length < maxEntries) {
      final remaining = matching.where((k) => !keepSet.contains(k)).toList()
        ..sort((a, b) => sortDescending ? b.compareTo(a) : a.compareTo(b));
      for (final key in remaining) {
        if (keepSet.length >= maxEntries) break;
        keepSet.add(key);
      }
    }

    final toDelete = matching.where((k) => !keepSet.contains(k)).toList();
    if (toDelete.isEmpty) return 0;

    if (_box != null) {
      await _box!.deleteAll(toDelete);
      if (toDelete.length >= 10) {
        await _box!.compact();
      }
    } else {
      for (final key in toDelete) {
        _fallbackMemoryStorage.remove(key);
      }
    }
    return toDelete.length;
  }

  Future<void> _pruneDynamicKeys() async {
    try {
      final prunedAnnotations = await pruneKeysWithPrefix(
        'wellness_day_annotation_',
        maxEntries: maxWellnessAnnotationKeys,
        sortDescending: true,
      );
      final prunedChat = await pruneKeysWithPrefix(
        'ai_chat_messages_cache_',
        maxEntries: maxAiChatMessageCacheKeys,
      );
      final totalPruned = prunedAnnotations + prunedChat;
      if (totalPruned > 0) {
        debugPrint(
          'Pruned $totalPruned dynamic Hive keys (wellness=$prunedAnnotations, chat=$prunedChat).',
        );
      }
    } catch (e) {
      debugPrint('Failed to prune dynamic Hive keys: $e');
    }
  }

  Future<void> compact() async {
    if (_box != null) {
      await _box!.compact();
    }
    for (final box in _lazyBoxes.values) {
      if (box.isOpen) {
        await box.compact();
      }
    }
  }

  Future<void> clear() async {
    _clearEpoch++;
    for (final domain in SecureStorageDomain.values) {
      _bumpDomainVersion(domain);
    }
    _purgedLegacyKeys.clear();
    _fallbackLazyStorage.clear();
    if (_box != null) {
      await _box!.clear();
      await _box!.put(_migrationVersionKey, _migrationSchemaVersion);
      await _box!.put('runcyra_migration_done', true);
      if (_encryptionKey != null) {
        for (final domain in SecureStorageDomain.values) {
          final lazyBox = await _openLazyBox(domain);
          if (lazyBox != null) {
            await lazyBox.clear();
          }
        }
      }
    } else {
      _fallbackMemoryStorage.clear();
      _fallbackMemoryStorage[_migrationVersionKey] = _migrationSchemaVersion;
      _fallbackMemoryStorage['runcyra_migration_done'] = true;
    }
  }
}
