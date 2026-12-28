import 'dart:async';
import '../crash_reporting_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/athlete_identity_profile.dart';
import '../security/secure_storage_service.dart';

class AthleteIdentityService {
  static const String _profileKey = 'athlete_identity_profile_v2';
  static const String _onboardingCompleteKey = 'welcome_onboarding_complete_v1';
  static const String _legacyGoalKey = 'welcome_onboarding_goal_v1';
  static const String _legacyFocusKey = 'welcome_onboarding_focus_v1';
  static const String _legacyCadenceKey = 'welcome_onboarding_cadence_v1';

  static AthleteIdentityProfile? _cache;
  static bool? _cachedOnboardingComplete;
  static SharedPreferences? _cachedPrefs;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cache = null;
    _cachedOnboardingComplete = null;
    _cachedPrefs = null;
  }

  Future<SharedPreferences> _prefs() async {
    return _cachedPrefs ??= await SharedPreferences.getInstance();
  }

  Future<bool> isOnboardingComplete() async {
    final cached = _cachedOnboardingComplete;
    if (cached != null) {
      return cached;
    }
    final epoch = _cacheEpoch;
    final clearEpoch = SecureStorageService.instance.clearEpoch;
    final prefs = await _prefs();
    final value = prefs.getBool(_onboardingCompleteKey) ?? false;
    if (_cacheEpoch == epoch &&
        SecureStorageService.instance.clearEpoch == clearEpoch) {
      _cachedOnboardingComplete = value;
    }
    return value;
  }

  Future<AthleteIdentityProfile> load({String? fallbackName}) async {
    final cached = _cache;
    if (cached != null) {
      return cached;
    }

    final epoch = _cacheEpoch;
    final clearEpoch = SecureStorageService.instance.clearEpoch;
    final raw = await SecureStorageService.instance.getStringMigrated(
      _profileKey,
    );
    if (_cacheEpoch != epoch ||
        SecureStorageService.instance.clearEpoch != clearEpoch) {
      return AthleteIdentityProfile.fromLegacy(athleteName: fallbackName);
    }
    if (raw != null) {
      try {
        final profile = AthleteIdentityProfile.decode(raw);
        if (_cacheEpoch == epoch &&
            SecureStorageService.instance.clearEpoch == clearEpoch) {
          _cache = profile;
        }
        return profile;
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'athlete_identity_service_error',
          ),
        );
      }
    }

    final prefs = await _prefs();
    final profile = AthleteIdentityProfile.fromLegacy(
      athleteName: fallbackName,
      primaryGoal: prefs.getString(_legacyGoalKey),
      primaryFocus: prefs.getString(_legacyFocusKey),
      weeklyCadence: prefs.getString(_legacyCadenceKey),
    );
    if (_cacheEpoch == epoch &&
        SecureStorageService.instance.clearEpoch == clearEpoch) {
      _cache = profile;
    }
    return profile;
  }

  Future<void> save(AthleteIdentityProfile profile) async {
    final epoch = _cacheEpoch;
    final clearEpoch = SecureStorageService.instance.clearEpoch;
    await SecureStorageService.instance.putAndPurgeLegacy(
      _profileKey,
      profile.encode(),
      expectedEpoch: clearEpoch,
    );
    if (_cacheEpoch != epoch ||
        SecureStorageService.instance.clearEpoch != clearEpoch) {
      return;
    }
    final prefs = await _prefs();
    if (_cacheEpoch != epoch ||
        SecureStorageService.instance.clearEpoch != clearEpoch) {
      return;
    }
    await prefs.setBool(_onboardingCompleteKey, true);
    await prefs.setString(_legacyGoalKey, profile.primaryGoal);
    await prefs.setString(_legacyFocusKey, profile.primaryFocus);
    await prefs.setString(_legacyCadenceKey, profile.weeklyCadence);
    if (_cacheEpoch == epoch &&
        SecureStorageService.instance.clearEpoch == clearEpoch) {
      _cache = profile;
      _cachedOnboardingComplete = true;
    }
  }
}
