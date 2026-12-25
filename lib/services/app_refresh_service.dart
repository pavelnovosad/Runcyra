import 'package:flutter/foundation.dart';

import 'command_deck_service.dart';

/// Domains whose leaf caches should be invalidated on a refresh bump.
///
/// Passing `null`, an empty set, or [RefreshDomain.all] wipes every leaf cache
/// (used for account switches, full restores, and sign-out).
enum RefreshDomain {
  training,
  nutrition,
  sleep,
  wellness,
  athletics,
  settings,
  all,
}

class AppRefreshService {
  AppRefreshService._();

  static final AppRefreshService instance = AppRefreshService._();

  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final ValueNotifier<int> accountEpoch = ValueNotifier<int>(0);
  bool _invalidating = false;

  void resetAccountSession() {
    accountEpoch.value = accountEpoch.value + 1;
    bump();
  }

  void bump({Set<RefreshDomain>? domains}) {
    if (!_invalidating) {
      _invalidating = true;
      try {
        CommandDeckService.clearCache(domains: domains);
      } finally {
        _invalidating = false;
      }
    }
    revision.value = revision.value + 1;
  }
}
