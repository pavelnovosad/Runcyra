import 'package:flutter/foundation.dart';

import 'command_deck_service.dart';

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

  void bump() {
    if (!_invalidating) {
      _invalidating = true;
      try {
        CommandDeckService.clearCache();
      } finally {
        _invalidating = false;
      }
    }
    revision.value = revision.value + 1;
  }
}
