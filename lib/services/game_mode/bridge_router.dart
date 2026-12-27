import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../screens/game_mode/offline_progress_screen.dart';
import '../../screens/game_mode/race_result_screen.dart';
import '../../screens/game_mode/season_end_screen.dart';
import '../../screens/game_mode/achievements_screen.dart';
import '../../screens/game_mode/meet_lobby_screen.dart';
import '../../widgets/cyra/cyra_route_title.dart';
import '../push_notification_handler.dart';
import 'unity_bridge.dart';

/// Centralised Unity → Flutter bridge message router.
///
/// Attach once in main.dart (root widget initState) via [attach].
/// Dispose with [detach] when the app is closing.
///
/// Messages arrive via [UnityBridge.instance.stream] which is fed by
/// [UnityWorldScreen._onUnityMessage] → [UnityBridge.instance.receive].
///
/// Handled message types:
///   state_update        → calls [onStateUpdate]
///   race_finish         → pushes RaceResultScreen
///   week_advance        → calls [onWeekAdvance]
///   offline_progress    → pushes OfflineProgressScreen
///   season_complete     → pushes SeasonEndScreen
///   achievement         → pushes AchievementsScreen
///   achievements        → pushes AchievementsScreen (full gallery)
///   push_notification   → delegates to PushNotificationHandler
///   training_result     → calls [onTrainingResult]
///   meet_update         → calls [onMeetUpdate]
///   meet_lobby          → pushes MeetLobbyScreen
class BridgeRouter {
  BridgeRouter({
    required this.navigatorKey,
    this.onStateUpdate,
    this.onWeekAdvance,
    this.onTrainingResult,
    this.onMeetUpdate,
  });

  final GlobalKey<NavigatorState> navigatorKey;

  /// Called with the decoded payload map on `state_update`.
  final void Function(Map<String, dynamic> payload)? onStateUpdate;

  /// Called with the decoded payload map on `week_advance`.
  final void Function(Map<String, dynamic> payload)? onWeekAdvance;

  /// Called with the decoded payload map on `training_result`.
  final void Function(Map<String, dynamic> payload)? onTrainingResult;

  /// Called with the decoded payload map on `meet_update`.
  final void Function(Map<String, dynamic> payload)? onMeetUpdate;

  StreamSubscription<Map<String, dynamic>>? _sub;
  bool _attached = false;

  // ── Lifecycle ──────────────────────────────────────────────────────────────
  void attach() {
    if (_attached) return;
    _attached = true;
    _sub = UnityBridge.instance.stream.listen(_handle);
  }

  void detach() {
    if (!_attached) return;
    _attached = false;
    _sub?.cancel();
    _sub = null;
  }

  // ── Handler ────────────────────────────────────────────────────────────────
  void _handle(Map<String, dynamic> payload) {
    final type = payload['type'] as String? ?? '';
    debugPrint('[BridgeRouter] ← $type');

    switch (type) {
      case 'state_update':
        onStateUpdate?.call(payload);

      // ── Race finish — two naming variants ────────────────────────────────────
      case 'race_finish':
        _pushRaceResult(payload);

      // StadiumRaceController sends 'race_finished' with legacy field names;
      // normalise to the expected schema before pushing RaceResultScreen.
      case 'race_finished':
        _pushRaceResult(_normaliseRaceFinished(payload));

      case 'week_advance':
        onWeekAdvance?.call(payload);

      case 'offline_progress':
        _pushOfflineProgress(payload);

      // Unity sends 'season_end'; keep 'season_complete' as alias.
      case 'season_end':
      case 'season_complete':
        _pushSeasonEnd(payload);

      case 'achievement':
        _pushAchievements(payload);

      case 'achievements':
        _pushAchievements(payload);

      case 'push_notification':
        PushNotificationHandler.instance.handleBridgeMessage(payload);

      // Unity CareerController sends 'training_complete';
      // 'training_result' kept as legacy alias.
      case 'training_complete':
      case 'training_result':
        onTrainingResult?.call(payload);

      case 'meet_update':
        onMeetUpdate?.call(payload);

      case 'meet_lobby':
        _pushMeetLobby(payload);

      // screen-specific data responses — the screens subscribe directly;
      // BridgeRouter just passes to onStateUpdate so other listeners can react.
      case 'calendar_data':
      case 'stats_data':
      case 'rivals_data':
      case 'achievements_data':
      case 'challenges_data':
      case 'coach_advice':
      case 'race_debrief':
      case 'facility_upgraded':
      case 'shop_result':
      case 'shop_state':
      case 'career_phase':
      case 'challenge_claimed':
      case 'sponsor_signed':
        onStateUpdate?.call(payload);

      // Sponsor contract expired — forward as a state hint so listeners can refresh
      // Sponsor contract expired — forward as a state hint so listeners can refresh
      // Zone actions (gym, recovery, museum, etc.) are followed immediately by
      // a state_update from ReloadAndBroadcastState — forward here for consistency.
      case 'zone_action':
        onStateUpdate?.call(payload);

      // Race countdown — sent when the starting sequence begins.
      // Forwarded to onStateUpdate so listeners (e.g. an in-game overlay) can react.
      case 'race_countdown':
        onStateUpdate?.call(payload);

      case 'career_narrative':
        // Career narrative beats are forwarded to general state listeners
        // (e.g., CareerHubScreen may show a story card overlay).
        onStateUpdate?.call(payload);

      case 'sponsor_expired':
        onStateUpdate?.call(payload);

      case 'relay_race_update':
        onStateUpdate?.call(payload);

      case 'combined_event_update':
        onStateUpdate?.call(payload);

      default:
        debugPrint('[BridgeRouter] Unhandled type: $type');
    }
  }

  // ── Navigation helpers ─────────────────────────────────────────────────────
  NavigatorState? get _nav => navigatorKey.currentState;

  void _pushRaceResult(Map<String, dynamic> payload) async {
    final data = RaceResultData.fromBridgePayload(payload);

    // Save photo finish to SharedPreferences for shareable athlete cards
    if (payload['photoFinishBase64'] != null &&
        (payload['photoFinishBase64'] as String).isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'latest_photo_finish_base64',
          payload['photoFinishBase64'] as String,
        );
        debugPrint(
          '[BridgeRouter] Saved latest photo finish to SharedPreferences',
        );
      } catch (e) {
        debugPrint('[BridgeRouter] Failed to save photo finish: $e');
      }
    }

    _nav?.push(
      cyraPageRoute<void>(
        routeName: '/race_result_screen',
        title: 'Race Results',
        builder: (_) => RaceResultScreen(result: data),
      ),
    );
  }

  void _pushOfflineProgress(Map<String, dynamic> payload) {
    final data = OfflineProgressData.fromBridge(payload);
    _nav?.push(
      cyraPageRoute<void>(
        routeName: '/offline_progress_screen',
        title: 'Offline Progress',
        fullscreenDialog: true,
        builder: (_) => OfflineProgressScreen(data: data),
      ),
    );
  }

  void _pushSeasonEnd(Map<String, dynamic> payload) {
    final data = SeasonEndData.fromBridge(payload);
    _nav?.push(
      cyraPageRoute<void>(
        routeName: '/season_end_screen',
        title: 'Season Summary',
        fullscreenDialog: true,
        builder: (_) => SeasonEndScreen(data: data),
      ),
    );
  }

  void _pushAchievements(Map<String, dynamic> payload) {
    final data = AchievementsData.fromBridge(payload);
    _nav?.push(
      cyraPageRoute<void>(
        routeName: '/achievements_screen',
        title: 'Achievements',
        builder: (_) => AchievementsScreen(data: data),
      ),
    );
  }

  void _pushMeetLobby(Map<String, dynamic> payload) {
    final data = MeetLobbyData.fromBridge(payload);
    _nav?.push(
      cyraPageRoute<void>(
        routeName: '/meet_lobby_screen',
        title: 'Meet Lobby',
        fullscreenDialog: true,
        builder: (_) => MeetLobbyScreen(data: data),
      ),
    );
  }

  // ── Field normalisation ────────────────────────────────────────────────────
  /// Converts the legacy `race_finished` payload from [StadiumRaceController]
  /// to the canonical `race_finish` schema expected by [RaceResultData.fromBridgePayload].
  ///
  /// Legacy fields:    time, reaction, personalBest (bool), wind, fans, coins
  /// Canonical fields: finishTime, reactionTime, isPB (bool), windSpeed, fansGained, coinsGained
  Map<String, dynamic> _normaliseRaceFinished(Map<String, dynamic> p) {
    // `personalBest` arrives as a bool from the new dictionary payload;
    // `isPB` is the canonical key name in the normalised schema.
    final bool isPB = p['isPB'] as bool? ?? p['personalBest'] as bool? ?? false;

    // `rankingPoints` comes directly now; fall back to legacy `seasonScore`.
    final int rankPts =
        (p['rankingPoints'] as num?)?.toInt() ??
        (p['seasonScore'] as num?)?.toInt() ??
        0;

    // `meetTier` may be absent from legacy payloads — derive from activeMeetId heuristic.
    String meetTier = p['meetTier'] as String? ?? 'local';

    return {
      'type': 'race_finish',
      'discipline':
          p['discipline'] as String? ?? p['event'] as String? ?? '100m',
      'finishTime':
          (p['finishTime'] as num?)?.toDouble() ??
          (p['time'] as num?)?.toDouble() ??
          0.0,
      'reactionTime':
          (p['reactionTime'] as num?)?.toDouble() ??
          (p['reaction'] as num?)?.toDouble() ??
          0.15,
      'peakSpeed': (p['peakSpeed'] as num?)?.toDouble() ?? 10.0,
      'windSpeed':
          (p['windSpeed'] as num?)?.toDouble() ??
          (p['wind'] as num?)?.toDouble() ??
          0.0,
      'windLegal': p['windLegal'] as bool? ?? true,
      'place': (p['place'] as num?)?.toInt() ?? 1,
      'numRunners': (p['numRunners'] as num?)?.toInt() ?? 8,
      'meetTier': meetTier,
      'isPB': isPB,
      'isWR': p['isWR'] as bool? ?? false,
      'improvement': (p['improvement'] as num?)?.toDouble() ?? 0.0,
      'xpGained': (p['xpGained'] as num?)?.toInt() ?? 0,
      'fansGained':
          (p['fansGained'] as num?)?.toInt() ??
          (p['fans'] as num?)?.toInt() ??
          0,
      'coinsGained':
          (p['coinsGained'] as num?)?.toInt() ??
          (p['coins'] as num?)?.toInt() ??
          0,
      'viralMoment': p['viralMoment'] as bool? ?? false,
      'viralReason': p['viralReason'] as String? ?? '',
      'nationalRank': (p['nationalRank'] as num?)?.toInt() ?? 999,
      'worldRank': (p['worldRank'] as num?)?.toInt() ?? 9999,
      'rankingPoints': rankPts,
      'coachTip': p['coachTip'] as String? ?? '',
      'splits': p['splits'] as List<dynamic>? ?? const [],
      'splitLabels': p['splitLabels'] as List<dynamic>? ?? const [],
      'statLevelUps': p['statLevelUps'] as List<dynamic>? ?? const [],
      'photoFinishBase64': p['photoFinishBase64'] as String? ?? '',
      'photoFinishLocalPath': p['photoFinishLocalPath'] as String? ?? '',
      'athleteMudSplatter':
          (p['athleteMudSplatter'] as num?)?.toDouble() ?? 0.0,
      'bloodLactateMmolL': (p['bloodLactateMmolL'] as num?)?.toDouble() ?? 1.2,
      'intracellularPh': (p['intracellularPh'] as num?)?.toDouble() ?? 7.35,
      'draftingSavingsWatts':
          (p['draftingSavingsWatts'] as num?)?.toDouble() ?? 0.0,
      'draftingTimeSavedSec':
          (p['draftingTimeSavedSec'] as num?)?.toDouble() ?? 0.0,
      'startingBlockImpulseNs':
          (p['startingBlockImpulseNs'] as num?)?.toDouble() ?? 0.0,
      'startingBlockReactionMs':
          (p['startingBlockReactionMs'] as num?)?.toDouble() ?? 0.0,
      'startingBlockGrade': p['startingBlockGrade'] as String? ?? '',
      'steeplechaseWaterJumpClearances':
          (p['steeplechaseWaterJumpClearances'] as num?)?.toInt() ?? 0,
    };
  }

  // ── Send helper (Flutter → Unity) ──────────────────────────────────────────
  /// Send a message to Unity via UnityBridge.
  static Future<void> send(String type, Map<String, dynamic> payload) async {
    await UnityBridge.instance.send(type, payload);
  }
}
