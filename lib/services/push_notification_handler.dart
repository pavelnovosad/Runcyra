import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'crash_reporting_service.dart';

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

  static const _channel = MethodChannel('com.runcyra.notifications');
  bool _initialised = false;
  String notificationPersonality = 'mentor'; // 'mentor' nebo 'serzant'

  void setPersonality(String personality) {
    if (personality == 'serzant' || personality == 'mentor') {
      notificationPersonality = personality;
    }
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
  };

  // ── Init ───────────────────────────────────────────────────────────────────────
  Future<void> init() async {
    if (_initialised) return;
    try {
      await _channel.invokeMethod<void>('init');
      _initialised = true;
      debugPrint('[PushNotificationHandler] Initialised');
    } on MissingPluginException {
      // flutter_local_notifications not linked — safe to ignore in dev
      debugPrint('[PushNotificationHandler] Plugin not available (dev mode)');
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
  Future<void> handleBridgeMessage(Map<String, dynamic> payload) async {
    final type = payload['type'] as String? ?? '';
    switch (type) {
      case 'notification_schedule':
        await _schedule(payload);
        break;
      case 'notification_cancel':
        await _cancel(payload['notificationId'] as String? ?? '');
        break;
      default:
        // Not a notification message — ignore
        break;
    }
  }

  // ── Schedule ───────────────────────────────────────────────────────────────────
  Future<void> _schedule(Map<String, dynamic> p) async {
    final id = p['id'] as String? ?? '';
    final title = p['title'] as String? ?? 'RunCyra';
    final body = p['body'] as String? ?? '';
    final delaySeconds = p['delaySeconds'] as int? ?? 0;
    final repeatsDaily = p['repeatsDaily'] as bool? ?? false;

    if (id.isEmpty || delaySeconds <= 0) return;

    final intId = _idMap[id] ?? id.hashCode.abs() % 10000;

    try {
      await _channel.invokeMethod<void>('schedule', {
        'id': intId,
        'stringId': id,
        'title': title,
        'body': body,
        'delaySeconds': delaySeconds,
        'repeatsDaily': repeatsDaily,
        'payload': jsonEncode({'notificationId': id}),
      });
      debugPrint('[PushNotificationHandler] Scheduled $id in ${delaySeconds}s');
    } on MissingPluginException {
      debugPrint(
        '[PushNotificationHandler] Schedule skipped — plugin not available',
      );
    } catch (e, st) {
      debugPrint('[PushNotificationHandler] Schedule error for $id: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'PushNotificationHandler schedule failed for $id',
      );
    }
  }

  // ── Cancel ─────────────────────────────────────────────────────────────────────
  Future<void> _cancel(String id) async {
    if (id.isEmpty) return;
    final intId = _idMap[id] ?? id.hashCode.abs() % 10000;
    try {
      await _channel.invokeMethod<void>('cancel', {'id': intId});
      debugPrint('[PushNotificationHandler] Cancelled $id');
    } on MissingPluginException {
      // safe to ignore
    } catch (e, st) {
      debugPrint('[PushNotificationHandler] Cancel error for $id: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'PushNotificationHandler cancel failed for $id',
      );
    }
  }

  // ── Cancel all ─────────────────────────────────────────────────────────────────
  Future<void> cancelAll() async {
    try {
      await _channel.invokeMethod<void>('cancelAll');
      debugPrint('[PushNotificationHandler] Cancelled all notifications');
    } on MissingPluginException {
      // safe to ignore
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
  Future<void> scheduleDailyChallenge() async {
    final now = DateTime.now().toUtc();
    final nextMidnight = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));
    final delay = nextMidnight.difference(now).inSeconds;
    await _schedule({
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

  /// Schedule meet reminder.
  Future<void> scheduleMeetReminder(
    String meetId,
    String meetName,
    DateTime meetDate, {
    int daysBeforeReminder = 1,
  }) async {
    final reminder = meetDate.subtract(Duration(days: daysBeforeReminder));
    if (reminder.isBefore(DateTime.now())) return;
    final delay = reminder.difference(DateTime.now()).inSeconds;
    await _schedule({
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
  Future<void> scheduleMenstrualPhaseReminder(
    String phase,
    String warningDetail,
  ) async {
    final bool isSerzant = notificationPersonality == 'serzant';
    final title = isSerzant
        ? '🛡️ TAKTICKÝ UPDATE CYKLU'
        : 'Optimalizace pro fázi: $phase';
    final body = isSerzant
        ? 'Aktivní fáze: $phase. $warningDetail! Uprav svalové zatížení v Rentgenovém Simulátoru!'
        : 'Tělo prochází fází: $phase. Doporučujeme $warningDetail pro zamezení orthopedického přetížení kloubů.';

    await _schedule({
      'id': 'runcyra_cycle_reminder',
      'title': title,
      'body': body,
      'delaySeconds': 15,
    });
  }

  /// Naplánuje denní tréninkové připomenutí v daný čas.
  Future<void> scheduleTrainingReminder(
    String workoutName,
    int reminderHour,
    int reminderMinute,
  ) async {
    final bool isSerzant = notificationPersonality == 'serzant';
    final now = DateTime.now();
    var target = DateTime(
      now.year,
      now.month,
      now.day,
      reminderHour,
      reminderMinute,
    );
    if (target.isBefore(now)) target = target.add(const Duration(days: 1));
    final delay = target.difference(now).inSeconds;

    final title = isSerzant
        ? '🏃 NÁSTUP NA TRÉNINK!'
        : 'Tréninkové Připomenutí';
    final body = isSerzant
        ? 'Dneska máš $workoutName! Žádné výmluvy, obuv se a vypadni na trať, vojáku!'
        : 'Dnes tě čeká $workoutName. Připrav se a užij si kvalitní trénink.';

    await _schedule({
      'id': 'runcyra_training_reminder',
      'title': title,
      'body': body,
      'delaySeconds': delay,
      'repeatsDaily': true,
    });
  }

  /// Okamžitě upozorní, že AI trenér přizpůsobil plán.
  Future<void> notifyPlanAdapted(String reason) async {
    final bool isSerzant = notificationPersonality == 'serzant';
    final title = isSerzant ? '⚡ PLÁN PŘEBUDOVÁN!' : 'Plán Upraven';
    final body = isSerzant
        ? 'Trenér přepsal bitevní plán: $reason. Otevři RunCyra a přijmi nové rozkazy!'
        : 'Tvůj tréninkový plán byl přizpůsoben: $reason. Podívej se na aktualizovaný rozpis.';

    await _schedule({
      'id': 'runcyra_plan_adapt',
      'title': title,
      'body': body,
      'delaySeconds': 5, // immediate trigger
    });
  }

  /// Naplánuje týdenní shrnutí na neděli 19:00.
  Future<void> scheduleWeeklySummary() async {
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

    final title = isSerzant ? '📊 TÝDENNÍ HLÁŠENÍ!' : 'Týdenní Shrnutí';
    final body = isSerzant
        ? 'Týden je za námi! Otevři RunCyra a zkontroluj svůj bojový report, než naplánuješ další ofenzívu!'
        : 'Tvůj týden je u konce. Podívej se na shrnutí výkonu a připrav se na další týden.';

    await _schedule({
      'id': 'runcyra_weekly_summary',
      'title': title,
      'body': body,
      'delaySeconds': delay,
    });
  }
}
