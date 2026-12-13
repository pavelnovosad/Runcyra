import 'package:flutter/foundation.dart';

class AppRefreshService {
  AppRefreshService._();

  static final AppRefreshService instance = AppRefreshService._();

  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  void bump() {
    revision.value = revision.value + 1;
  }
}
