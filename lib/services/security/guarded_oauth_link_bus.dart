import 'dart:async';

/// Broadcasts external OAuth callback URIs only after `main.dart` has verified
/// Privacy Shield, device integrity, and Offline Mode guards.
///
/// Prevents secondary screens (such as `SettingsScreen`) from attaching
/// unguarded duplicate `app_links` listeners.
class GuardedOAuthLinkBus {
  GuardedOAuthLinkBus._();

  static final GuardedOAuthLinkBus instance = GuardedOAuthLinkBus._();

  final StreamController<Uri> _controller = StreamController<Uri>.broadcast();

  Stream<Uri> get stream => _controller.stream;

  void emit(Uri uri) {
    if (!_controller.isClosed) {
      _controller.add(uri);
    }
  }
}
