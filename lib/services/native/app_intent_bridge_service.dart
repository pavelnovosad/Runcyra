import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../models/training_session.dart';

enum AppIntentActionType { startRecording, openToday }

@immutable
class AppIntentAction {
  const AppIntentAction({required this.type, this.sport});

  final AppIntentActionType type;
  final ActivityType? sport;

  static AppIntentAction? tryFromMap(Map<Object?, Object?>? raw) {
    if (raw == null || raw.isEmpty) return null;
    final action = (raw['action'] as String?)?.trim();
    if (action == null || action.isEmpty) return null;

    switch (action) {
      case 'start_recording':
        final sportRaw = raw['sport'] as String?;
        final sport = (sportRaw != null && sportRaw.trim().isNotEmpty)
            ? ActivityTypeX.fromString(sportRaw)
            : ActivityType.running;
        return AppIntentAction(
          type: AppIntentActionType.startRecording,
          sport: sport,
        );
      case 'open_today':
        return const AppIntentAction(type: AppIntentActionType.openToday);
      default:
        return null;
    }
  }
}

class AppIntentBridgeService {
  AppIntentBridgeService._internal();
  static final AppIntentBridgeService instance =
      AppIntentBridgeService._internal();

  static const MethodChannel channel = MethodChannel('runcyra/app_intents');

  final StreamController<AppIntentAction> _controller =
      StreamController<AppIntentAction>.broadcast();
  bool _handlerRegistered = false;

  Stream<AppIntentAction> get actions {
    ensureListening();
    return _controller.stream;
  }

  void ensureListening() {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    channel.setMethodCallHandler(_handleMethodCall);
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    if (call.method != 'onAppIntentAction') return;
    final args = call.arguments;
    if (args is Map<Object?, Object?>) {
      final parsed = AppIntentAction.tryFromMap(args);
      if (parsed != null) {
        _controller.add(parsed);
      }
    }
  }

  Future<AppIntentAction?> consumePendingAction() async {
    ensureListening();
    try {
      final raw = await channel.invokeMapMethod<Object?, Object?>(
        'consumePendingIntent',
      );
      return AppIntentAction.tryFromMap(raw);
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('[AppIntentBridgeService] consumePendingAction error: $e');
      return null;
    }
  }

  @visibleForTesting
  void handleIncomingMapForTesting(Map<Object?, Object?> raw) {
    final parsed = AppIntentAction.tryFromMap(raw);
    if (parsed != null) {
      _controller.add(parsed);
    }
  }
}
