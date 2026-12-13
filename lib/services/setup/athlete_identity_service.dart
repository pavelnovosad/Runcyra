import 'dart:async';
import '../crash_reporting_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/athlete_identity_profile.dart';

class AthleteIdentityService {
  static const String _profileKey = 'athlete_identity_profile_v2';
  static const String _onboardingCompleteKey = 'welcome_onboarding_complete_v1';
  static const String _legacyGoalKey = 'welcome_onboarding_goal_v1';
  static const String _legacyFocusKey = 'welcome_onboarding_focus_v1';
  static const String _legacyCadenceKey = 'welcome_onboarding_cadence_v1';

  static AthleteIdentityProfile? _cache;
  static bool? _cachedOnboardingComplete;
  static SharedPreferences? _cachedPrefs;

  static void clearCache() {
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
    final prefs = await _prefs();
    final value = prefs.getBool(_onboardingCompleteKey) ?? false;
    _cachedOnboardingComplete = value;
    return value;
  }

  Future<AthleteIdentityProfile> load({String? fallbackName}) async {
    final cached = _cache;
    if (cached != null) {
      return cached;
    }

    final prefs = await _prefs();
    final raw = prefs.getString(_profileKey);
    if (raw != null) {
      try {
        final profile = AthleteIdentityProfile.decode(raw);
        _cache = profile;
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

    final profile = AthleteIdentityProfile.fromLegacy(
      athleteName: fallbackName,
      primaryGoal: prefs.getString(_legacyGoalKey),
      primaryFocus: prefs.getString(_legacyFocusKey),
      weeklyCadence: prefs.getString(_legacyCadenceKey),
    );
    _cache = profile;
    return profile;
  }

  Future<void> save(AthleteIdentityProfile profile) async {
    final prefs = await _prefs();
    await prefs.setString(_profileKey, profile.encode());
    await prefs.setBool(_onboardingCompleteKey, true);
    await prefs.setString(_legacyGoalKey, profile.primaryGoal);
    await prefs.setString(_legacyFocusKey, profile.primaryFocus);
    await prefs.setString(_legacyCadenceKey, profile.weeklyCadence);
    _cache = profile;
    _cachedOnboardingComplete = true;
  }
}
