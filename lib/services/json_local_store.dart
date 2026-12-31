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
      if (epoch != _localEpoch ||
          storageEpoch != SecureStorageService.instance.clearEpoch) {
        return;
      }
      await SecureStorageService.instance.putAndPurgeLegacy(
        key,
        encoded,
        expectedEpoch: storageEpoch,
      );
    } else {
      final prefs = await SharedPreferences.getInstance();
      if (epoch != _localEpoch) return;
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

/// Shared typed JSON list persistence helper backed by `StringList` storage
/// (either [SharedPreferences] or encrypted [SecureStorageService]) with
/// per-entry corruption tolerance and epoch-safe caching.
class JsonLocalListStore<T> {
  JsonLocalListStore({
    required this.key,
    required this.fromJson,
    required this.toJson,
    this.secure = false,
    this.cacheInMemory = true,
  });

  final String key;
  final T Function(Map<String, dynamic> json) fromJson;
  final Map<String, dynamic> Function(T item) toJson;
  final bool secure;
  final bool cacheInMemory;

  List<T>? _cachedValue;
  List<String>? _cachedRaw;
  int _cachedEpoch = -1;
  int _localEpoch = 0;

  void clearCache() {
    _localEpoch++;
    _cachedValue = null;
    _cachedRaw = null;
    _cachedEpoch = -1;
  }

  Future<List<T>> load() async {
    final epoch = _localEpoch;
    final storageEpoch = secure ? SecureStorageService.instance.clearEpoch : 0;
    final List<String>? raw;
    if (secure) {
      raw = await SecureStorageService.instance.getStringListMigrated(key);
    } else {
      final prefs = await SharedPreferences.getInstance();
      raw = prefs.getStringList(key);
    }

    if (raw == null || raw.isEmpty) {
      return <T>[];
    }

    if (cacheInMemory &&
        _cachedValue != null &&
        _cachedRaw != null &&
        listEquals(_cachedRaw, raw) &&
        (!secure || _cachedEpoch == storageEpoch)) {
      return List<T>.of(_cachedValue!);
    }

    final parsed = <T>[];
    for (final entry in raw) {
      try {
        final decoded = jsonDecode(entry);
        if (decoded is Map) {
          parsed.add(fromJson(Map<String, dynamic>.from(decoded)));
        }
      } catch (_) {
        // Skip corrupt entry while keeping valid items intact.
      }
    }

    if (cacheInMemory &&
        epoch == _localEpoch &&
        (!secure || storageEpoch == SecureStorageService.instance.clearEpoch)) {
      _cachedValue = List<T>.unmodifiable(parsed);
      _cachedRaw = List<String>.unmodifiable(raw);
      _cachedEpoch = storageEpoch;
    }
    return List<T>.of(parsed);
  }

  Future<void> save(List<T> items) async {
    final epoch = _localEpoch;
    final storageEpoch = secure ? SecureStorageService.instance.clearEpoch : 0;
    final encoded = items
        .map((item) => jsonEncode(toJson(item)))
        .toList(growable: false);
    if (secure) {
      if (epoch != _localEpoch ||
          storageEpoch != SecureStorageService.instance.clearEpoch) {
        return;
      }
      await SecureStorageService.instance.putAndPurgeLegacy(
        key,
        encoded,
        expectedEpoch: storageEpoch,
      );
    } else {
      final prefs = await SharedPreferences.getInstance();
      if (epoch != _localEpoch) return;
      await prefs.setStringList(key, encoded);
    }
    if (cacheInMemory &&
        epoch == _localEpoch &&
        (!secure || storageEpoch == SecureStorageService.instance.clearEpoch)) {
      _cachedValue = List<T>.unmodifiable(items);
      _cachedRaw = List<String>.unmodifiable(encoded);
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

/// Dynamic-key JSON store backed by a shared [keyPrefix] (e.g., per-date or
/// per-user records) with centralized cache clearing.
class KeyedJsonLocalStore<T> {
  KeyedJsonLocalStore({
    required this.keyPrefix,
    required this.fromJson,
    required this.toJson,
    required this.empty,
    this.secure = false,
    this.isolateThresholdChars = 32768,
    this.cacheInMemory = true,
  });

  final String keyPrefix;
  final T Function(Object? json) fromJson;
  final Object? Function(T value) toJson;
  final T Function() empty;
  final bool secure;
  final int isolateThresholdChars;
  final bool cacheInMemory;

  final Map<String, JsonLocalStore<T>> _stores = <String, JsonLocalStore<T>>{};

  JsonLocalStore<T> _storeFor(String id) => _stores.putIfAbsent(
    id,
    () => JsonLocalStore<T>(
      key: '$keyPrefix$id',
      fromJson: fromJson,
      toJson: toJson,
      empty: empty,
      secure: secure,
      isolateThresholdChars: isolateThresholdChars,
      cacheInMemory: cacheInMemory,
    ),
  );

  void clearCache() {
    for (final store in _stores.values) {
      store.clearCache();
    }
    _stores.clear();
  }

  Future<T> load(String id) => _storeFor(id).load();
  Future<void> save(String id, T value) => _storeFor(id).save(value);
  Future<void> clear(String id) async {
    final store = _stores.remove(id);
    if (store != null) {
      await store.clear();
    } else {
      await _storeFor(id).clear();
      _stores.remove(id);
    }
  }
}

Object? _decodeJsonString(String raw) => jsonDecode(raw);
