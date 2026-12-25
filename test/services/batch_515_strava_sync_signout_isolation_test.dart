import 'package:athletics_app/services/sync/activity_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'ActivitySyncService.resetForSignOut bumps syncEpoch and clears shared state',
    () {
      final beforeEpoch = ActivitySyncService.syncEpoch;
      ActivitySyncService.sharedLastSyncedAt.value = DateTime(2026, 1, 1);
      ActivitySyncService.sharedLastSyncError.value = 'stale error';

      ActivitySyncService.resetForSignOut();

      expect(ActivitySyncService.syncEpoch, beforeEpoch + 1);
      expect(ActivitySyncService.sharedLastSyncedAt.value, isNull);
      expect(ActivitySyncService.sharedLastSyncError.value, isNull);
    },
  );
}
