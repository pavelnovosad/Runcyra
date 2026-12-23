import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted notification preferences controlling category toggles, daily
/// training reminder time, and optional quiet hours.
class NotificationPreferencesService {
  NotificationPreferencesService._();
  static final NotificationPreferencesService instance =
      NotificationPreferencesService._();

  static const String _kTrainingReminders = 'notif_pref_training_reminders';
  static const String _kPlanAdaptations = 'notif_pref_plan_adaptations';
  static const String _kWeeklySummary = 'notif_pref_weekly_summary';
  static const String _kCycleReminders = 'notif_pref_cycle_reminders';
  static const String _kDailyChallenges = 'notif_pref_daily_challenges';
  static const String _kReminderHour = 'notif_pref_reminder_hour';
  static const String _kReminderMinute = 'notif_pref_reminder_minute';
  static const String _kQuietHoursEnabled = 'notif_pref_quiet_hours_enabled';
  static const String _kQuietStartHour = 'notif_pref_quiet_start_hour';
  static const String _kQuietEndHour = 'notif_pref_quiet_end_hour';

  bool _loaded = false;
  bool _trainingRemindersEnabled = true;
  bool _planAdaptationsEnabled = true;
  bool _weeklySummaryEnabled = true;
  bool _cycleRemindersEnabled = true;
  bool _dailyChallengesEnabled = true;
  int _reminderHour = 7;
  int _reminderMinute = 0;
  bool _quietHoursEnabled = false;
  int _quietStartHour = 22;
  int _quietEndHour = 7;

  bool get isLoaded => _loaded;
  bool get trainingRemindersEnabled => _trainingRemindersEnabled;
  bool get planAdaptationsEnabled => _planAdaptationsEnabled;
  bool get weeklySummaryEnabled => _weeklySummaryEnabled;
  bool get cycleRemindersEnabled => _cycleRemindersEnabled;
  bool get dailyChallengesEnabled => _dailyChallengesEnabled;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;
  bool get quietHoursEnabled => _quietHoursEnabled;
  int get quietStartHour => _quietStartHour;
  int get quietEndHour => _quietEndHour;

  String get formattedReminderTime =>
      '${_reminderHour.toString().padLeft(2, '0')}:${_reminderMinute.toString().padLeft(2, '0')}';

  String get formattedQuietHours =>
      '${_quietStartHour.toString().padLeft(2, '0')}:00–${_quietEndHour.toString().padLeft(2, '0')}:00';

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    await reload();
  }

  Future<void> reload() async {
    final prefs = await SharedPreferences.getInstance();
    _trainingRemindersEnabled = prefs.getBool(_kTrainingReminders) ?? true;
    _planAdaptationsEnabled = prefs.getBool(_kPlanAdaptations) ?? true;
    _weeklySummaryEnabled = prefs.getBool(_kWeeklySummary) ?? true;
    _cycleRemindersEnabled = prefs.getBool(_kCycleReminders) ?? true;
    _dailyChallengesEnabled = prefs.getBool(_kDailyChallenges) ?? true;
    _reminderHour = (prefs.getInt(_kReminderHour) ?? 7).clamp(0, 23);
    _reminderMinute = (prefs.getInt(_kReminderMinute) ?? 0).clamp(0, 59);
    _quietHoursEnabled = prefs.getBool(_kQuietHoursEnabled) ?? false;
    _quietStartHour = (prefs.getInt(_kQuietStartHour) ?? 22).clamp(0, 23);
    _quietEndHour = (prefs.getInt(_kQuietEndHour) ?? 7).clamp(0, 23);
    _loaded = true;
  }

  Future<void> setTrainingRemindersEnabled(bool value) async {
    _trainingRemindersEnabled = value;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kTrainingReminders, value);
  }

  Future<void> setPlanAdaptationsEnabled(bool value) async {
    _planAdaptationsEnabled = value;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPlanAdaptations, value);
  }

  Future<void> setWeeklySummaryEnabled(bool value) async {
    _weeklySummaryEnabled = value;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kWeeklySummary, value);
  }

  Future<void> setCycleRemindersEnabled(bool value) async {
    _cycleRemindersEnabled = value;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kCycleReminders, value);
  }

  Future<void> setDailyChallengesEnabled(bool value) async {
    _dailyChallengesEnabled = value;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDailyChallenges, value);
  }

  Future<void> setReminderTime(int hour, int minute) async {
    _reminderHour = hour.clamp(0, 23);
    _reminderMinute = minute.clamp(0, 59);
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kReminderHour, _reminderHour);
    await prefs.setInt(_kReminderMinute, _reminderMinute);
  }

  Future<void> setQuietHours({
    bool? enabled,
    int? startHour,
    int? endHour,
  }) async {
    if (enabled != null) _quietHoursEnabled = enabled;
    if (startHour != null) _quietStartHour = startHour.clamp(0, 23);
    if (endHour != null) _quietEndHour = endHour.clamp(0, 23);
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kQuietHoursEnabled, _quietHoursEnabled);
    await prefs.setInt(_kQuietStartHour, _quietStartHour);
    await prefs.setInt(_kQuietEndHour, _quietEndHour);
  }

  /// Returns `true` when [dateTime] falls inside the configured quiet-hours
  /// window (handles overnight wraparound such as 22:00–07:00).
  bool isInQuietHours(DateTime dateTime) {
    if (!_quietHoursEnabled || _quietStartHour == _quietEndHour) {
      return false;
    }
    final h = dateTime.hour;
    if (_quietStartHour < _quietEndHour) {
      return h >= _quietStartHour && h < _quietEndHour;
    }
    // Overnight window, e.g. 22:00 -> 07:00
    return h >= _quietStartHour || h < _quietEndHour;
  }

  /// Shifts [target] out of quiet hours to `_quietEndHour:00` if needed.
  DateTime adjustForQuietHours(DateTime target) {
    if (!isInQuietHours(target)) return target;
    if (_quietStartHour < _quietEndHour || target.hour < _quietEndHour) {
      return DateTime(target.year, target.month, target.day, _quietEndHour, 0);
    }
    // Overnight window and target.hour >= _quietStartHour: defer to next morning.
    final nextDay = target.add(const Duration(days: 1));
    return DateTime(nextDay.year, nextDay.month, nextDay.day, _quietEndHour, 0);
  }

  /// Clears cached notification preferences so the next access reloads from
  /// storage (called on sign-out and account deletion).
  void clearCache() {
    _loaded = false;
    _trainingRemindersEnabled = true;
    _planAdaptationsEnabled = true;
    _weeklySummaryEnabled = true;
    _cycleRemindersEnabled = true;
    _dailyChallengesEnabled = true;
    _reminderHour = 7;
    _reminderMinute = 0;
    _quietHoursEnabled = false;
    _quietStartHour = 22;
    _quietEndHour = 7;
  }

  @visibleForTesting
  void resetForTesting() => clearCache();
}
