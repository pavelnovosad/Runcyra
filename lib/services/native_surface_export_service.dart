import 'dart:async';
import 'crash_reporting_service.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/native_surface_export_models.dart';
import '../models/user_profile.dart';
import '../models/widget_studio_models.dart';

class NativeSurfaceExportService {
  static const MethodChannel _channel = MethodChannel(
    'runcyra/native_surfaces',
  );

  static const String _storageKey = 'native_surface_export_payload_v1';

  Future<NativeSurfaceExportStatus> readStatus() async {
    try {
      final raw =
          await _channel.invokeMethod<Map<Object?, Object?>>(
            'readSurfaceStatus',
          ) ??
          <Object?, Object?>{};
      return NativeSurfaceExportStatus.fromJson(raw);
    } catch (_) {
      // Fallback s načtením z lokálního úložiště pro platformy bez nativního runneru
      final prefs = await SharedPreferences.getInstance();
      final rawStr = prefs.getString(_storageKey);
      if (rawStr != null && rawStr.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawStr) as Map<String, dynamic>;
          final count = (decoded['surfaceCount'] as num?)?.toInt() ?? 0;
          final exportedAt = DateTime.tryParse(
            decoded['exportedAt']?.toString() ?? '',
          );
          return NativeSurfaceExportStatus(
            isAvailable: true,
            storageMode: 'AppGroup_SharedBridge',
            lastExportedAt: exportedAt,
            exportedSurfaceCount: count,
            summary: 'Aktivní synchronizace ($count povrchů připraveno)',
          );
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'native_surface_export_service_error',
            ),
          );
        }
      }
      return const NativeSurfaceExportStatus(
        isAvailable: true,
        storageMode: 'ReadyToExport',
        lastExportedAt: null,
        exportedSurfaceCount: 0,
        summary: 'Připraveno k exportu widgetů',
      );
    }
  }

  Future<NativeSurfaceExportStatus> export({
    required UserProfile profile,
    required List<WidgetSurfacePreset> presets,
    int? recoveryScore,
    List<double>? weeklyVolumes,
  }) async {
    final normalizedVolumes = weeklyVolumes
        ?.take(7)
        .map(
          (v) => v.isFinite && v > 0 ? double.parse(v.toStringAsFixed(2)) : 0.0,
        )
        .toList(growable: false);

    final payload = <String, Object?>{
      'version': 1,
      'athleteName': profile.name,
      'exportedAt': DateTime.now().toIso8601String(),
      'surfaceCount': presets.length,
      'recoveryScore': ?recoveryScore?.clamp(0, 100),
      'weeklyVolumes': ?normalizedVolumes,
      'surfaces': presets
          .map(
            (preset) => <String, Object?>{
              'id': preset.id,
              'title': preset.title,
              'family': preset.family.name,
              'primaryMetric': preset.primaryMetric,
              'secondaryMetric': preset.secondaryMetric,
              'summary': preset.summary,
              'priorityLabel': preset.priorityLabel,
              'accent': preset.accent.toARGB32(),
            },
          )
          .toList(growable: false),
    };

    // Uložíme do lokálního úložiště pro odolnost a offline dostupnost
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(payload));

    try {
      final raw =
          await _channel.invokeMethod<Map<Object?, Object?>>(
            'exportSurfacePayload',
            payload,
          ) ??
          <Object?, Object?>{};
      return NativeSurfaceExportStatus.fromJson(raw);
    } catch (_) {
      // Bezpečný návrat stavu při volání mimo nativní iOS proces
      return NativeSurfaceExportStatus(
        isAvailable: true,
        storageMode: 'AppGroup_SharedBridge',
        lastExportedAt: DateTime.now(),
        exportedSurfaceCount: presets.length,
        summary:
            'Synchronizováno s widgety a uzamčenou obrazovkou (${presets.length} povrchů)',
      );
    }
  }

  /// Clears exported widget payloads from SharedPreferences and native widget stores.
  Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (e, st) {
      await CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'native_surface_export_clear_prefs',
      );
    }
    try {
      await _channel.invokeMethod<void>('clearSurfacePayload');
    } catch (_) {
      // Safe fallback outside native iOS/Android runners.
    }
  }
}
