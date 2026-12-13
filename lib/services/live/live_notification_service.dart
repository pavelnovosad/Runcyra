import 'package:flutter/material.dart';
import '../../models/live/live_runner_state.dart';
import '../social/athlete_connection_service.dart';

/// Service managing push notification dispatch and deep linking for Live Training.
class LiveNotificationService {
  static final LiveNotificationService _instance =
      LiveNotificationService._internal();
  static LiveNotificationService get instance => _instance;

  LiveNotificationService._internal();

  /// Simulates / triggers sending a silent or standard push notification
  /// to approved followers who are granted `can_view_live_training` permission
  /// when a runner starts their live workout.
  Future<void> notifyFriendsRunStarted({
    required String runnerId,
    required String runnerName,
    required String workoutName,
    required LiveSharingPrivacy privacy,
  }) async {
    if (privacy == LiveSharingPrivacy.off) return;

    // Retrieve followers with can_view_live_training == true
    final eligibleFollowerIds = await AthleteConnectionService.instance
        .getLiveEligibleFollowerIds(runnerId);

    final title = '🏃 $runnerName právě vyběhl na trénink!';
    final body = '$workoutName • Kliknutím otevřeš živé sledování a fandění.';

    debugPrint(
      '[LiveNotificationService] PUSH SENT -> Target Followers count: ${eligibleFollowerIds.length} (IDs: $eligibleFollowerIds)',
    );
    debugPrint('[LiveNotificationService] Title: "$title", Body: "$body"');
    debugPrint(
      '[LiveNotificationService] Target Audience: ${privacy.label}, Runner ID: $runnerId',
    );

    // In a production backend setup with FCM / APNs, this sends to the specific device tokens
    // of eligible followers returned by getLiveEligibleFollowerIds.
  }

  /// Formats a deep link URL for sharing live runs.
  String createLiveDeepLink(String runnerId) {
    return 'https://runcyra.app/live/$runnerId';
  }
}
