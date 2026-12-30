import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../app_routes.dart';
import '../localization/app_strings.dart';
import 'crash_reporting_service.dart';
import 'notifications/local_notification_service.dart';
import 'notifications/notification_preferences_service.dart';

/// Flutter-side push notification handler.
///
/// Receives `notification_schedule` and `notification_cancel` messages
/// forwarded from Unity's PushNotificationService.cs via the Flutter/Unity
/// bridge MethodChannel.
///
/// Scheduling is delegated to the OS via `flutter_local_notifications`.
/// This handler wraps that plugin and provides a single entry point that
/// any screen can call after parsing a Unity bridge message.
///
/// Supported notification IDs (must match PushNotificationService.cs constants):
///   runcyra_daily_challenge
///   runcyra_meet_reminder
///   runcyra_energy
///   runcyra_fan_milestone
///   runcyra_offline
///   runcyra_injury_healed
///   runcyra_sponsor
///   runcyra_weekly_challenge
///
/// Usage:
///   // In your bridge message handler:
///   final msg = jsonDecode(rawMessage);
///   await PushNotificationHandler.instance.handleBridgeMessage(msg);
///
/// Initialise once at app startup:
///   await PushNotificationHandler.instance.init();
class PushNotificationHandler {
  PushNotificationHandler._();
  static final instance = PushNotificationHandler._();

  bool _initialised = false;
  String notificationPersonality = 'mentor'; // 'mentor' nebo 'serzant'

  void setPersonality(String personality) {
    if (personality == 'serzant' || personality == 'mentor') {
      notificationPersonality = personality;
    }
  }

  /// Resets in-memory notification state to defaults (called on sign-out).
  void clearCache() {
    notificationPersonality = 'mentor';
  }

  // ── Stable notification integer IDs (Android needs int IDs) ──────────────────
  static const Map<String, int> _idMap = {
    'runcyra_daily_challenge': 1,
    'runcyra_meet_reminder': 2,
    'runcyra_energy': 3,
    'runcyra_fan_milestone': 4,
    'runcyra_offline': 5,
    'runcyra_injury_healed': 6,
    'runcyra_sponsor': 7,
    'runcyra_weekly_challenge': 8,
    'runcyra_training_reminder': 9,
    'runcyra_plan_adapt': 10,
    'runcyra_weekly_summary': 11,
    'runcyra_cycle_reminder': 12,
  };

  static const Map<String, String> _routeByNotificationId = {
    'runcyra_daily_challenge': AppRoutes.dailyChallenges,
    'runcyra_weekly_challenge': AppRoutes.dailyChallenges,
    'runcyra_meet_reminder': AppRoutes.eventsHub,
    'runcyra_energy': AppRoutes.career,
    'runcyra_fan_milestone': AppRoutes.career,
    'runcyra_offline': AppRoutes.career,
    'runcyra_injury_healed': AppRoutes.training,
    'runcyra_sponsor': AppRoutes.sponsor,
    'runcyra_training_reminder': AppRoutes.trainingPlan,
    'runcyra_plan_adapt': AppRoutes.trainingPlan,
    'runcyra_weekly_summary': AppRoutes.trainingLoad,
    'runcyra_cycle_reminder': AppRoutes.calendar,
  };

  static const Set<String> _allowedRoutes = {
    AppRoutes.career,
    AppRoutes.shop,
    AppRoutes.training,
    AppRoutes.stats,
    AppRoutes.calendar,
    AppRoutes.rivals,
    AppRoutes.sponsor,
    AppRoutes.dailyChallenges,
    AppRoutes.achievements,
    AppRoutes.meetLobby,
    AppRoutes.gymAnatomy,
    AppRoutes.trainingPlan,
    AppRoutes.trainingLoad,
    AppRoutes.eventsHub,
  };

  /// Maps a notification tap [payload] JSON string to an allowlisted [AppRoutes] path.
  static String? resolveRouteForPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) return null;
      final explicitRoute = decoded['route'];
      if (explicitRoute is String && _allowedRoutes.contains(explicitRoute)) {
        return explicitRoute;
      }
      final notificationId = decoded['notificationId'];
      if (notificationId is String) {
        if (notificationId.startsWith('runcyra_meet_reminder_')) {
          return AppRoutes.eventsHub;
        }
        return _routeByNotificationId[notificationId];
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  // ── Init ───────────────────────────────────────────────────────────────────────
  Future<void> init() async {
    if (_initialised) return;
    try {
      await LocalNotificationService.instance.initialize();
      _initialised = LocalNotificationService.instance.isInitialized;
      debugPrint(
        '[PushNotificationHandler] Initialised (native=$_initialised)',
      );
    } catch (e, st) {
      debugPrint('[PushNotificationHandler] Init error: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'PushNotificationHandler init failed',
      );
    }
  }

  // ── Main entry point — called with a decoded Unity bridge JSON payload ─────────
  Future<bool> handleBridgeMessage(Map<String, dynamic> payload) async {
    final type = payload['type'] as String? ?? '';
    switch (type) {
      case 'notification_schedule':
        return _schedule(payload);
      case 'notification_cancel':
        await _cancel(payload['notificationId'] as String? ?? '');
        return true;
      default:
        // Not a notification message — ignore
        return false;
    }
  }

  // ── Schedule ───────────────────────────────────────────────────────────────────
  Future<bool> _schedule(Map<String, dynamic> p) async {
    final id = p['id'] as String? ?? '';
    final title = p['title'] as String? ?? 'RunCyra';
    final body = p['body'] as String? ?? '';
    final delaySeconds = p['delaySeconds'] as int? ?? 0;
    final repeatsDaily = p['repeatsDaily'] as bool? ?? false;

    if (id.isEmpty || delaySeconds <= 0) return false;

    final intId = _idMap[id] ?? id.hashCode.abs() % 10000;

    try {
      await NotificationPreferencesService.instance.ensureLoaded();
      final rawScheduledAt = DateTime.now().add(
        Duration(seconds: delaySeconds),
      );
      final scheduledAt = NotificationPreferencesService.instance
          .adjustForQuietHours(rawScheduledAt);
      final ok = await LocalNotificationService.instance.scheduleReminder(
        id: intId,
        title: title,
        body: body,
        scheduledAt: scheduledAt,
        repeatsDaily: repeatsDaily,
        payload: jsonEncode({'notificationId': id}),
      );
      debugPrint(
        '[PushNotificationHandler] Scheduled $id in ${delaySeconds}s (ok=$ok)',
      );
      return ok;
    } catch (e, st) {
      debugPrint('[PushNotificationHandler] Schedule error for $id: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'PushNotificationHandler schedule failed for $id',
      );
      return false;
    }
  }

  // ── Cancel ─────────────────────────────────────────────────────────────────────
  Future<void> _cancel(String id) async {
    if (id.isEmpty) return;
    final intId = _idMap[id] ?? id.hashCode.abs() % 10000;
    try {
      await LocalNotificationService.instance.cancel(intId);
      debugPrint('[PushNotificationHandler] Cancelled $id');
    } catch (e, st) {
      debugPrint('[PushNotificationHandler] Cancel error for $id: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'PushNotificationHandler cancel failed for $id',
      );
    }
  }

  /// Cancel helpers for real-world athlete reminders toggled in Settings.
  Future<void> cancelTrainingReminder() => _cancel('runcyra_training_reminder');
  Future<void> cancelPlanAdapted() => _cancel('runcyra_plan_adapt');
  Future<void> cancelWeeklySummary() => _cancel('runcyra_weekly_summary');

  // ── Cancel all ─────────────────────────────────────────────────────────────────
  Future<void> cancelAll() async {
    try {
      await LocalNotificationService.instance.cancelAll();
      debugPrint('[PushNotificationHandler] Cancelled all notifications');
    } catch (e, st) {
      debugPrint('[PushNotificationHandler] CancelAll error: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'PushNotificationHandler cancelAll failed',
      );
    }
  }

  // ── Schedule helpers — callable directly from Dart ─────────────────────────────

  /// Schedule the daily challenge reminder for next midnight UTC.
  Future<bool> scheduleDailyChallenge() async {
    await NotificationPreferencesService.instance.ensureLoaded();
    if (!NotificationPreferencesService.instance.dailyChallengesEnabled) {
      return false;
    }
    final now = DateTime.now().toUtc();
    final nextMidnight = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));
    final delay = nextMidnight.difference(now).inSeconds;
    return _schedule({
      'id': 'runcyra_daily_challenge',
      'title': 'Daily Challenges Reset',
      'body': 'Three new challenges are ready. Complete them for XP and coins.',
      'delaySeconds': delay,
      'repeatsDaily': true,
    });
  }

  /// Schedule energy recovery notification.
  Future<void> scheduleEnergyRecovery(int currentEnergy) async {
    if (currentEnergy >= 80) return;
    final minutesToRestore = (80 - currentEnergy) * 3;
    await _schedule({
      'id': 'runcyra_energy',
      'title': "You're Ready to Train",
      'body': 'Your energy has recovered. Jump back in and push for a PB.',
      'delaySeconds': minutesToRestore * 60,
    });
  }

  /// Schedule meet reminder. Returns `true` when the OS accepted the reminder.
  Future<bool> scheduleMeetReminder(
    String meetId,
    String meetName,
    DateTime meetDate, {
    int daysBeforeReminder = 1,
  }) async {
    final reminder = meetDate.subtract(Duration(days: daysBeforeReminder));
    if (reminder.isBefore(DateTime.now())) return false;
    final delay = reminder.difference(DateTime.now()).inSeconds;
    return _schedule({
      'id': 'runcyra_meet_reminder_$meetId',
      'title': 'Meet Tomorrow: $meetName',
      'body': 'Rest up and make sure your equipment is ready.',
      'delaySeconds': delay,
    });
  }

  /// Cancel meet reminder.
  Future<void> cancelMeetReminder(String meetId) async {
    await _cancel('runcyra_meet_reminder_$meetId');
  }

  /// Schedule offline progress summary.
  Future<void> scheduleOfflineProgress(double targetHours) async {
    final delay = (targetHours * 3600).toInt();
    if (delay < 3600) return;
    await _schedule({
      'id': 'runcyra_offline',
      'title': 'Your training continued while you were away',
      'body': 'Tap to see your offline gains — stats improved and fans grew.',
      'delaySeconds': delay,
    });
  }

  /// Schedule injury healed notification.
  Future<void> scheduleInjuryHealed(double weeksRemaining) async {
    if (weeksRemaining <= 0) return;
    final delay = (weeksRemaining * 7 * 24 * 3600).toInt();
    await _schedule({
      'id': 'runcyra_injury_healed',
      'title': "You're back! Injury healed.",
      'body': 'Your recovery is complete. Time to get back on the track.',
      'delaySeconds': delay,
    });
  }

  /// Schedule fan milestone approach notification.
  Future<void> scheduleFanMilestone(int currentFans, int nextMilestone) async {
    if (nextMilestone <= 0) return;
    final fansNeeded = nextMilestone - currentFans;
    if (fansNeeded > 500) return;
    await _schedule({
      'id': 'runcyra_fan_milestone',
      'title': 'Almost at ${_formatNum(nextMilestone)} fans!',
      'body':
          'Just ${_formatNum(fansNeeded)} more fans to unlock your next milestone reward.',
      'delaySeconds': 3600,
    });
  }

  /// Schedule sponsor renewal reminder.
  Future<void> scheduleSponsorRenewal(
    String sponsorName,
    DateTime expiryDate,
  ) async {
    final reminder = expiryDate.subtract(const Duration(days: 7));
    if (reminder.isBefore(DateTime.now())) return;
    final delay = reminder.difference(DateTime.now()).inSeconds;
    await _schedule({
      'id': 'runcyra_sponsor',
      'title': '$sponsorName contract ending soon',
      'body': 'Your sponsor wants to discuss renewal terms. Don\'t miss out.',
      'delaySeconds': delay,
    });
  }

  // ── Formatting ─────────────────────────────────────────────────────────────────
  static String _formatNum(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) {
      return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}k';
    }
    return '$n';
  }

  // ── Adaptivní Notifikační Helpers (Phase 6) ────────────────────────────────────

  /// Naplánuje ranní biometrický brief přizpůsobený cirkadiánnímu chronotypu.
  Future<void> scheduleCircadianMorningBrief(
    String chronotype,
    int delaySeconds,
  ) async {
    final bool isSerzant = notificationPersonality == 'serzant';
    final title = isSerzant
        ? 'ZÁKLADNA VOLÁ: $chronotype!'
        : 'Ranní Biometrický Brief';
    final body = isSerzant
        ? 'Běžče na start! Tvá ranní data jsou stažena. Žádné výmluvy, otevři RunCyra a ukaž bojového ducha!'
        : 'Jako $chronotype je tvé tělo ideálně nastaveno na dnešní zátěž. Otevři biometrický kokpit a naplánuj trénink.';

    await _schedule({
      'id': 'runcyra_circadian_brief',
      'title': title,
      'body': body,
      'delaySeconds': delaySeconds,
    });
  }

  /// Naplánuje únavové varování při poklesu HRV.
  Future<void> scheduleFatigueAlert(
    double hrvCoherence,
    int restHoursNeeded,
  ) async {
    final bool isSerzant = notificationPersonality == 'serzant';
    final title = isSerzant
        ? '⚠️ CNS PŘETÍŽENÍ DETEKOVÁNO!'
        : 'Biometrické Varování: Únava';
    final body = isSerzant
        ? 'HRV koherence klesla na ${hrvCoherence.toInt()}%. Okamžitě nařiď klidový režim a zapni alchymistický kotlík v Nexusu!'
        : 'Tvoje HRV stability kleslo na ${hrvCoherence.toInt()}%. Doporučujeme dnes lehkou kompenzaci a zklidňující bylinný nálev.';

    await _schedule({
      'id': 'runcyra_fatigue_alert',
      'title': title,
      'body': body,
      'delaySeconds': 10, // immediate demonstration
    });
  }

  /// Naplánuje varování před vypršením série (Streak Protection loop).
  Future<void> scheduleRpgNexusWarning(
    int hoursRemaining,
    int dailyStreak,
  ) async {
    final bool isSerzant = notificationPersonality == 'serzant';
    final title = isSerzant
        ? '⚡ RATING V OHROŽENÍ!'
        : 'Mitochondriální Jádro Slábne';
    final body = isSerzant
        ? 'Série $dailyStreak dnů vyprší za $hoursRemaining hodin! Rychle tam hoď Streak Shield, vojáku, než se rozpadne!'
        : 'Tvoje denní série $dailyStreak dnů vyprší za $hoursRemaining hodin. Vlož ochranný krystal k její záchraně.';

    await _schedule({
      'id': 'runcyra_streak_warning',
      'title': title,
      'body': body,
      'delaySeconds': 5, // immediate trigger
    });
  }

  /// Naplánuje hormonální/biologické dechové připomenutí pro běžkyně.
  Future<bool> scheduleMenstrualPhaseReminder(
    String phase,
    String warningDetail,
  ) async {
    await NotificationPreferencesService.instance.ensureLoaded();
    if (!NotificationPreferencesService.instance.cycleRemindersEnabled) {
      return false;
    }
    final bool isSerzant = notificationPersonality == 'serzant';
    final title = isSerzant
        ? '🛡️ TAKTICKÝ UPDATE CYKLU'
        : 'Optimalizace pro fázi: $phase';
    final body = isSerzant
        ? 'Aktivní fáze: $phase. $warningDetail! Uprav svalové zatížení v Rentgenovém Simulátoru!'
        : 'Tělo prochází fází: $phase. Doporučujeme $warningDetail pro zamezení orthopedického přetížení kloubů.';

    return _schedule({
      'id': 'runcyra_cycle_reminder',
      'title': title,
      'body': body,
      'delaySeconds': 15,
    });
  }

  /// Naplánuje denní tréninkové připomenutí v daný čas (výchozí čas bere z nastavení).
  /// Vrací `true`, pokud OS připomenutí přijal.
  Future<bool> scheduleTrainingReminder(
    String workoutName, [
    int? reminderHour,
    int? reminderMinute,
  ]) async {
    await NotificationPreferencesService.instance.ensureLoaded();
    if (!NotificationPreferencesService.instance.trainingRemindersEnabled) {
      return false;
    }
    final effectiveHour =
        reminderHour ?? NotificationPreferencesService.instance.reminderHour;
    final effectiveMinute =
        reminderMinute ??
        NotificationPreferencesService.instance.reminderMinute;
    final bool isSerzant = notificationPersonality == 'serzant';
    final now = DateTime.now();
    var target = DateTime(
      now.year,
      now.month,
      now.day,
      effectiveHour,
      effectiveMinute,
    );
    if (target.isBefore(now)) target = target.add(const Duration(days: 1));
    final delay = target.difference(now).inSeconds;

    final title = isSerzant
        ? '🏃 REPORT FOR TRAINING!'.tr()
        : 'Training Reminder'.tr();
    final body = isSerzant
        ? "You've got {workout} today! Lace up and hit the track!".trWith({
            'workout': workoutName,
          })
        : 'Scheduled today: {workout}. Enjoy a strong session.'.trWith({
            'workout': workoutName,
          });

    return _schedule({
      'id': 'runcyra_training_reminder',
      'title': title,
      'body': body,
      'delaySeconds': delay,
      'repeatsDaily': true,
    });
  }

  /// Okamžitě upozorní, že AI trenér přizpůsobil plán.
  /// Vrací `true`, pokud OS připomenutí přijal.
  Future<bool> notifyPlanAdapted(String reason) async {
    await NotificationPreferencesService.instance.ensureLoaded();
    if (!NotificationPreferencesService.instance.planAdaptationsEnabled) {
      return false;
    }
    final bool isSerzant = notificationPersonality == 'serzant';
    final title = isSerzant ? '⚡ PLAN REBUILT!'.tr() : 'Plan Updated'.tr();
    final body = isSerzant
        ? 'Coach updated your battle plan: {reason}. Open RunCyra to review!'
              .trWith({'reason': reason})
        : 'Your training plan was adapted: {reason}. Check the updated schedule.'
              .trWith({'reason': reason});

    return _schedule({
      'id': 'runcyra_plan_adapt',
      'title': title,
      'body': body,
      'delaySeconds': 5, // immediate trigger
    });
  }

  /// Naplánuje týdenní shrnutí na neděli 19:00.
  /// Vrací `true`, pokud OS připomenutí přijal.
  Future<bool> scheduleWeeklySummary() async {
    await NotificationPreferencesService.instance.ensureLoaded();
    if (!NotificationPreferencesService.instance.weeklySummaryEnabled) {
      return false;
    }
    final bool isSerzant = notificationPersonality == 'serzant';
    final now = DateTime.now();
    var nextSunday = now;
    while (nextSunday.weekday != DateTime.sunday) {
      nextSunday = nextSunday.add(const Duration(days: 1));
    }
    var target = DateTime(
      nextSunday.year,
      nextSunday.month,
      nextSunday.day,
      19,
      0,
    );
    if (target.isBefore(now)) target = target.add(const Duration(days: 7));
    final delay = target.difference(now).inSeconds;

    final title = isSerzant ? '📊 WEEKLY DEBRIEF!'.tr() : 'Weekly Summary'.tr();
    final body = isSerzant
        ? 'Week complete! Open RunCyra to review your report before the next push!'
              .tr()
        : 'Your week is complete. Review your performance summary and plan ahead.'
              .tr();

    return _schedule({
      'id': 'runcyra_weekly_summary',
      'title': title,
      'body': body,
      'delaySeconds': delay,
    });
  }
}
