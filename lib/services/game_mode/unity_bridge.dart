import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_unity_widget_2/flutter_unity_widget_2.dart';
import 'unity_sync_manager.dart';
export 'package:flutter_unity_widget_2/flutter_unity_widget_2.dart'
    show UnityWidgetController;

/// Global Flutter↔Unity bridge singleton.
///
/// Unity (C#) → Flutter:
///   NativeAPI.SendMessageToFlutter(json)
///   → flutter_unity_widget_2 calls UnityWidget.onUnityMessage(raw)
///   → UnityWorldScreen._onUnityMessage feeds here via [receive]
///   → [stream] broadcasts to all listeners (BridgeRouter, career screens)
///
/// Flutter → Unity:
///   [send] calls controller.postMessage("FlutterBridge","OnFlutterMessage",json)
///   → FlutterBridgeController.OnFlutterMessage dispatches via OnFlutterRawMessage
///   → CareerController routes to the right service
///
/// Screens that need to talk to Unity:
///   await UnityBridge.instance.send('start_training', {'trainingType': 'sprint_intervals'});
///
/// Screens that need to receive Unity events:
///   UnityBridge.instance.stream.listen((payload) { ... });
class UnityBridge {
  UnityBridge._();
  static final UnityBridge instance = UnityBridge._();

  // ── Controller ──────────────────────────────────────────────────────────────
  UnityWidgetController? _controller;
  bool get hasController => _controller != null;

  /// Register the active [UnityWidgetController] (called from UnityWorldScreen).
  void setController(UnityWidgetController? controller) {
    _controller = controller;
    if (controller != null) _flushPending();
  }

  // ── Incoming stream (Unity → Flutter) ──────────────────────────────────────
  final StreamController<Map<String, dynamic>> _inbound =
      StreamController<Map<String, dynamic>>.broadcast();

  /// Stream of all JSON payloads sent by Unity.
  Stream<Map<String, dynamic>> get stream => _inbound.stream;

  /// Feed a raw message from flutter_unity_widget's onUnityMessage callback.
  void receive(dynamic rawMessage) {
    try {
      final raw = rawMessage is String ? rawMessage : rawMessage.toString();
      final payload = json.decode(raw) as Map<String, dynamic>;
      _inbound.add(payload);
    } catch (e) {
      debugPrint('[UnityBridge] JSON parse error: $e  raw=$rawMessage');
    }
  }

  // ── Outgoing (Flutter → Unity) ──────────────────────────────────────────────
  static const int maxPendingQueueSize = 50;
  final List<Map<String, dynamic>> _pending = [];
  final Map<String, String> _lastSentPayloadByMethod = <String, String>{};

  /// Latest JSON/string payload sent via [postToGameObject] keyed as
  /// `'gameObject.methodName'`, retained even when Unity is detached so
  /// diagnostics and unit tests can verify outgoing contracts.
  Map<String, String> get lastSentPayloadByMethod =>
      Map<String, String>.unmodifiable(_lastSentPayloadByMethod);

  /// Messages waiting for Unity to attach. Exposed so tests can assert what
  /// the app actually sends — the payload is a contract with the C# side, and
  /// a wrong field (a price, a category) is invisible until it reaches the
  /// game.
  @visibleForTesting
  List<Map<String, dynamic>> get pendingMessages =>
      List<Map<String, dynamic>>.unmodifiable(_pending);

  @visibleForTesting
  void clearPendingMessages() {
    _pending.clear();
    _lastSentPayloadByMethod.clear();
  }

  Map<String, dynamic> _signJsonEnvelope(Map<String, dynamic> envelope) {
    final unsigned = Map<String, dynamic>.from(envelope)..remove('signature');
    final unsignedJson = json.encode(unsigned);
    return <String, dynamic>{
      ...unsigned,
      'signature': UnitySyncManager.instance.signPayload(unsignedJson),
    };
  }

  /// Send a structured message to Unity.
  /// If no controller is available yet the message is queued and flushed
  /// as soon as [setController] is called.
  Future<void> send(String type, Map<String, dynamic> payload) async {
    final signedEnvelope = _signJsonEnvelope(<String, dynamic>{
      'type': type,
      ...payload,
    });
    final jsonStr = json.encode(signedEnvelope);
    _lastSentPayloadByMethod['FlutterBridge.OnFlutterMessage'] = jsonStr;
    final controller = _controller;
    if (controller == null) {
      debugPrint('[UnityBridge] No controller — queuing: $type');
      if (_pending.length >= maxPendingQueueSize) {
        _pending.removeAt(0);
      }
      _pending.add(signedEnvelope);
      return;
    }
    _postToUnity(controller, jsonStr);
  }

  /// Synchronize the athlete's equipped slots, skin preset, blendshape weights,
  /// and active animation clip with Unity's `RunnerManager`.
  Future<void> syncWardrobeLoadout({
    required Map<String, String> equippedBySlot,
    String? skinPresetId,
    Map<String, double>? shapeKeys,
    String? activeAnimation,
  }) {
    final payload = <String, dynamic>{
      'equippedBySlot': equippedBySlot,
      'itemIds': equippedBySlot.values.toList(),
      'skinPresetId': ?skinPresetId,
      'presetId': ?skinPresetId,
      if (shapeKeys != null && shapeKeys.isNotEmpty) 'shapeKeys': shapeKeys,
      'activeAnimation': ?activeAnimation,
    };
    return postToGameObject(
      'RunnerManager',
      'UpdateWardrobeLoadout',
      json.encode(payload),
    );
  }

  /// Switch stadium atmosphere/lighting preset (`day`, `golden_hour`, `night`).
  Future<void> setStadiumLightingPreset(String presetKey) {
    return postToGameObject(
      'WorldEnvironmentManager',
      'SetLightingPreset',
      json.encode(<String, dynamic>{'preset': presetKey}),
    );
  }

  /// Trigger one of the exported skeletal athlete Actions with crossfade.
  Future<void> playAthleteAnimation(
    String actionName, {
    double crossfadeSeconds = 0.2,
  }) {
    return postToGameObject(
      'RunnerManager',
      'PlayAthleteAnimation',
      json.encode(<String, dynamic>{
        'actionName': actionName,
        'crossfadeSeconds': crossfadeSeconds,
      }),
    );
  }

  /// Move broadcast camera director to a named anchor from `stadium_gameplay.json`.
  Future<void> setCameraAnchor(String cameraName) {
    return postToGameObject(
      'CameraDirector',
      'SetCameraAnchor',
      json.encode(<String, dynamic>{'cameraName': cameraName}),
    );
  }

  /// Sync live physiological exertion & facial/muscle shape keys to Unity's `RunnerManager`.
  Future<void> setAthleteExertionState({
    required double heartRateBpm,
    required double sweatIntensity,
    Map<String, double>? shapeKeyWeights,
  }) {
    final payload = <String, dynamic>{
      'heartRateBpm': heartRateBpm,
      'sweatIntensity': sweatIntensity,
      if (shapeKeyWeights != null && shapeKeyWeights.isNotEmpty)
        'shapeKeyWeights': shapeKeyWeights,
    };
    return postToGameObject(
      'RunnerManager',
      'UpdateExertionState',
      json.encode(payload),
    );
  }

  /// Trigger a stadium broadcast camera cut, slow-motion replay speed, or commentator telemetry overlay.
  Future<void> triggerBroadcastReplay({
    required String preset,
    double slowMotionScale = 0.35,
    String? cameraRig,
  }) {
    final payload = <String, dynamic>{
      'preset': preset,
      'slowMotionScale': slowMotionScale,
      'cameraRig': ?cameraRig,
    };
    return postToGameObject(
      'BroadcastDirector',
      'TriggerBroadcastReplay',
      json.encode(payload),
    );
  }

  /// Sync field event judge white/red verdict flag, measured mark, and wind gauge reading to Unity.
  Future<void> setFieldEventJudgeSignal({
    required String discipline,
    required bool isValidAttempt,
    double? measuredMarkMeters,
    double? windMetersPerSecond,
  }) {
    final payload = <String, dynamic>{
      'discipline': discipline,
      'isValidAttempt': isValidAttempt,
      'measuredMarkMeters': ?measuredMarkMeters,
      'windMetersPerSecond': ?windMetersPerSecond,
    };
    return postToGameObject(
      'FieldEventDirector',
      'SetJudgeSignal',
      json.encode(payload),
    );
  }

  /// Sync track surface wetness, temperature, wind resistance, and season index to Unity.
  Future<void> setTrackAndWeatherState({
    required double wetness,
    required double temperatureCelsius,
    required double headwindMps,
    double airDensityKgM3 = 1.225,
    int seasonIndex = 1,
  }) {
    final payload = <String, dynamic>{
      'wetness': wetness,
      'temperatureCelsius': temperatureCelsius,
      'headwindMps': headwindMps,
      'airDensityKgM3': airDensityKgM3,
      'seasonIndex': seasonIndex,
    };
    return postToGameObject(
      'WorldEnvironmentManager',
      'SetTrackAndWeatherState',
      json.encode(payload),
    );
  }

  /// Sync live stride cadence, foot IK toggle, and surface acoustic preset to Unity.
  Future<void> configureBiomechanicsAndAudio({
    required double cadenceSpm,
    required double strideLengthMeters,
    required String surfaceType,
    bool enableFootIk = true,
  }) {
    final payload = <String, dynamic>{
      'cadenceSpm': cadenceSpm,
      'strideLengthMeters': strideLengthMeters,
      'surfaceType': surfaceType,
      'enableFootIk': enableFootIk,
    };
    return postToGameObject(
      'AthleteBiomechanicsDirector',
      'ConfigureBiomechanicsAndAudio',
      json.encode(payload),
    );
  }

  /// Sync live Wavelight pace-ribbon target speed and WR split delta to Unity's `PhotoFinishDirector`.
  Future<void> updateWavelightAndPhotoFinish({
    required double raceTimeSeconds,
    required double targetPaceMps,
    double worldRecordDeltaSeconds = 0.0,
    bool wavelightActive = true,
    String wavelightHexColor = '#00F0FF',
  }) {
    final payload = <String, dynamic>{
      'raceTimeSeconds': raceTimeSeconds,
      'targetPaceMps': targetPaceMps,
      'worldRecordDeltaSeconds': worldRecordDeltaSeconds,
      'wavelightActive': wavelightActive,
      'wavelightHexColor': wavelightHexColor,
    };
    return postToGameObject(
      'PhotoFinishDirector',
      'UpdateSplitTelemetry',
      json.encode(payload),
    );
  }

  /// Trigger a 1000fps finish-line slit-scan photo-finish capture on Unity's `PhotoFinishDirector`.
  Future<void> triggerPhotoFinishCapture({
    required int laneWinner,
    required double winningTimeSeconds,
    double thousandthsGap = 0.001,
  }) {
    final payload = <String, dynamic>{
      'laneWinner': laneWinner,
      'winningTimeSeconds': winningTimeSeconds,
      'thousandthsGap': thousandthsGap,
    };
    return postToGameObject(
      'PhotoFinishDirector',
      'TriggerPhotoFinishCapture',
      json.encode(payload),
    );
  }

  /// Sync completed simulated race outcome, wind reading, and reaction time to `CareerSessionDirector`.
  Future<void> syncCareerRaceOutcome({
    required String eventName,
    required int placement,
    required String performance,
    required double metricValue,
    double windMps = 0.0,
    double reactionTimeSeconds = 0.145,
    int prestigeDelta = 0,
    int fansDelta = 0,
  }) {
    final payload = <String, dynamic>{
      'eventName': eventName,
      'placement': placement,
      'performance': performance,
      'metricValue': metricValue,
      'windMps': windMps,
      'reactionTimeSeconds': reactionTimeSeconds,
      'prestigeDelta': prestigeDelta,
      'fansDelta': fansDelta,
    };
    return postToGameObject(
      'CareerSessionDirector',
      'SyncCareerRaceOutcome',
      json.encode(payload),
    );
  }

  /// Sync live blood lactate, VO2, core temperature, and cadence telemetry to `BiometricsDirector`.
  Future<void> updateLiveBiometrics({
    required double bloodLactateMmol,
    required double vo2MlKgMin,
    required double coreTempCelsius,
    required double strideCadenceSpm,
    required double strideLengthMeters,
    required bool isLactateThreshold,
  }) {
    final payload = <String, dynamic>{
      'bloodLactateMmol': bloodLactateMmol,
      'vo2MlKgMin': vo2MlKgMin,
      'coreTempCelsius': coreTempCelsius,
      'strideCadenceSpm': strideCadenceSpm,
      'strideLengthMeters': strideLengthMeters,
      'isLactateThreshold': isLactateThreshold,
    };
    return postToGameObject(
      'BiometricsDirector',
      'UpdateLiveBiometrics',
      json.encode(payload),
    );
  }

  /// Configure starting-block pedal angles and false-start pressure sensor arming on `StartSystemDirector`.
  Future<void> configureStartBlockSensors({
    required int lane,
    double frontPedalDeg = 42.0,
    double rearPedalDeg = 52.0,
    bool armed = true,
  }) {
    final payload = <String, dynamic>{
      'lane': lane,
      'frontPedalDeg': frontPedalDeg,
      'rearPedalDeg': rearPedalDeg,
      'armed': armed,
    };
    return postToGameObject(
      'StartSystemDirector',
      'ConfigureStartBlockSensors',
      json.encode(payload),
    );
  }

  /// Fire electronic starting gun and trigger optional false-start recall horn on `StartSystemDirector`.
  Future<void> triggerElectronicGunAndRecall({
    required bool isFalseStart,
    required double reactionTimeSeconds,
    int offendingLane = 0,
  }) {
    final payload = <String, dynamic>{
      'isFalseStart': isFalseStart,
      'reactionTimeSeconds': reactionTimeSeconds,
      'offendingLane': offendingLane,
    };
    return postToGameObject(
      'StartSystemDirector',
      'TriggerElectronicGunAndRecall',
      json.encode(payload),
    );
  }

  /// Update stadium crowd acoustics, chants, and bell-lap bell state on `CrowdAudioDirector`.
  Future<void> updateCrowdExcitementAndChants({
    required double excitement01,
    bool bellLapActive = false,
    String stadiumSection = 'HomeStraight',
  }) {
    final payload = <String, dynamic>{
      'excitement01': excitement01.clamp(0.0, 1.0).toDouble(),
      'bellLapActive': bellLapActive,
      'stadiumSection': stadiumSection,
    };
    return postToGameObject(
      'CrowdAudioDirector',
      'UpdateCrowdExcitementAndChants',
      json.encode(payload),
    );
  }

  /// Update aerial broadcast drones and stadium victory laser show intensity on `SkyShowDirector`.
  Future<void> updateAerialBroadcastAndLasers({
    required double droneTrackingSpeed,
    required double victoryLaserIntensity,
    String activeShowMode = 'RaceFollow',
  }) {
    final payload = <String, dynamic>{
      'droneTrackingSpeed': droneTrackingSpeed < 0 ? 0.0 : droneTrackingSpeed,
      'victoryLaserIntensity': victoryLaserIntensity.clamp(0.0, 1.0).toDouble(),
      'activeShowMode': activeShowMode,
    };
    return postToGameObject(
      'SkyShowDirector',
      'UpdateAerialBroadcastAndLasers',
      json.encode(payload),
    );
  }

  /// Stream relay exchange timing and field takeoff/release telemetry to `FieldTelemetryDirector`.
  Future<void> updateRelayAndFieldTelemetry({
    required double reactionWindowMs,
    required double takeoffAngleDeg,
    required double releaseVelocityMps,
    String disciplinePhase = 'Approach',
  }) {
    final payload = <String, dynamic>{
      'reactionWindowMs': reactionWindowMs < 0 ? 0.0 : reactionWindowMs,
      'takeoffAngleDeg': takeoffAngleDeg.clamp(0.0, 89.0).toDouble(),
      'releaseVelocityMps': releaseVelocityMps < 0 ? 0.0 : releaseVelocityMps,
      'disciplinePhase': disciplinePhase,
    };
    return postToGameObject(
      'FieldTelemetryDirector',
      'UpdateRelayAndFieldTelemetry',
      json.encode(payload),
    );
  }

  /// Sync live scoreboard tower header, split speed (km/h), and perimeter LED ribbon mode to `ScoreboardDirector`.
  Future<void> updateGiantScoreboardAndLedRibbon({
    required String leaderName,
    required String eventCode,
    required String liveClockText,
    required double splitSpeedKmh,
    String ribbonMode = 'LiveRace',
  }) {
    final payload = <String, dynamic>{
      'leaderName': leaderName,
      'eventCode': eventCode,
      'liveClockText': liveClockText,
      'splitSpeedKmh': splitSpeedKmh < 0 ? 0.0 : splitSpeedKmh,
      'ribbonMode': ribbonMode,
    };
    return postToGameObject(
      'ScoreboardDirector',
      'UpdateGiantScoreboardAndLedRibbon',
      json.encode(payload),
    );
  }

  /// Direct method to post a raw message to a specific Unity GameObject and method.
  Future<void> postToGameObject(
    String gameObject,
    String methodName,
    String message,
  ) async {
    var outgoingMessage = message;
    if (gameObject == 'WorldBridge' || gameObject == 'FlutterBridge') {
      final trimmed = message.trim();
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final decoded = json.decode(trimmed);
          if (decoded is Map<String, dynamic> &&
              !decoded.containsKey('signature')) {
            outgoingMessage = json.encode(_signJsonEnvelope(decoded));
          }
        } catch (_) {
          // Leave non-JSON or custom string payloads intact.
        }
      }
    }
    _lastSentPayloadByMethod['$gameObject.$methodName'] = outgoingMessage;
    final controller = _controller;
    if (controller == null) {
      debugPrint(
        '[UnityBridge] No controller — cannot post to $gameObject/$methodName',
      );
      return;
    }
    controller.postMessage(gameObject, methodName, outgoingMessage);
  }

  void _postToUnity(UnityWidgetController ctrl, String jsonStr) {
    ctrl.postMessage('FlutterBridge', 'OnFlutterMessage', jsonStr);
  }

  void _flushPending() {
    if (_pending.isEmpty || _controller == null) return;
    final msgs = List<Map<String, dynamic>>.from(_pending);
    _pending.clear();
    for (final m in msgs) {
      _postToUnity(_controller!, json.encode(m));
    }
    debugPrint('[UnityBridge] Flushed ${msgs.length} queued message(s).');
  }

  void dispose() {
    _inbound.close();
  }
}
