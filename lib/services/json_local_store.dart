import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'security/secure_storage_service.dart';

/// Shared typed JSON persistence helper for [SharedPreferences] and encrypted
/// [SecureStorageService] backends with corruption fallback, epoch-safe
/// in-memory caching, and optional isolate offload for large payloads.
class JsonLocalStore<T> {
  JsonLocalStore({
    required this.key,
    required this.fromJson,
    required this.toJson,
    required this.empty,
    this.secure = false,
    this.isolateThresholdChars = 32768,
    this.cacheInMemory = true,
  });

  final String key;
  final T Function(Object? json) fromJson;
  final Object? Function(T value) toJson;
  final T Function() empty;
  final bool secure;
  final int isolateThresholdChars;
  final bool cacheInMemory;

  T? _cachedValue;
  String? _cachedRaw;
  int _cachedEpoch = -1;
  int _localEpoch = 0;

  void clearCache() {
    _localEpoch++;
    _cachedValue = null;
    _cachedRaw = null;
    _cachedEpoch = -1;
  }

  Future<T> load() async {
    final epoch = _localEpoch;
    final storageEpoch = secure ? SecureStorageService.instance.clearEpoch : 0;
    final String? raw;
    if (secure) {
      raw = await SecureStorageService.instance.getStringMigrated(key);
    } else {
      final prefs = await SharedPreferences.getInstance();
      raw = prefs.getString(key);
    }

    if (raw == null || raw.isEmpty) {
      return empty();
    }

    if (cacheInMemory &&
        _cachedValue != null &&
        _cachedRaw == raw &&
        (!secure || _cachedEpoch == storageEpoch)) {
      return _cachedValue as T;
    }

    try {
      final decoded = raw.length >= isolateThresholdChars
          ? await compute(_decodeJsonString, raw)
          : jsonDecode(raw);
      final parsed = fromJson(decoded);
      if (cacheInMemory &&
          epoch == _localEpoch &&
          (!secure ||
              storageEpoch == SecureStorageService.instance.clearEpoch)) {
        _cachedValue = parsed;
        _cachedRaw = raw;
        _cachedEpoch = storageEpoch;
      }
      return parsed;
    } catch (_) {
      return empty();
    }
  }

  Future<void> save(T value) async {
    final epoch = _localEpoch;
    final storageEpoch = secure ? SecureStorageService.instance.clearEpoch : 0;
    final encoded = jsonEncode(toJson(value));
    if (secure) {
      await SecureStorageService.instance.putAndPurgeLegacy(
        key,
        encoded,
        expectedEpoch: storageEpoch,
      );
    } else {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, encoded);
    }
    if (cacheInMemory &&
        epoch == _localEpoch &&
        (!secure || storageEpoch == SecureStorageService.instance.clearEpoch)) {
      _cachedValue = value;
      _cachedRaw = encoded;
      _cachedEpoch = storageEpoch;
    }
  }

  Future<void> clear() async {
    clearCache();
    if (secure) {
      await SecureStorageService.instance.removeBoth(key);
    } else {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
    }
  }
}

Object? _decodeJsonString(String raw) => jsonDecode(raw);
