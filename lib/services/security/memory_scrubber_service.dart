import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/**
 * ==============================================================================
 * RUNCYRA SECURE MEMORY SCRUBBER & PRIVACY SHIELD (PHASE 7)
 * ==============================================================================
 * Defends against:
 * 1. Memory Dump / Heap Inspection: Plaintext cryptographic prekeys, session tokens,
 *    and decrypted physiological records (e.g. glucose, ECG, VO2) lingering in RAM.
 * 2. OS Task-Switcher Screenshot Leaks: Automatic privacy curtain activation when
 *    the app is paused or switched away.
 */

/// Utility for securely zeroizing byte buffers in memory.
class MemoryScrubber {
  MemoryScrubber._();

  static final Random _rng = Random.secure();

  /// Performs a 3-pass sanitization wipe on the given byte buffer:
  /// Pass 1: 0x00 fill
  /// Pass 2: Cryptographic pseudo-random byte fill
  /// Pass 3: Final 0x00 zeroization
  static void wipe(Uint8List buffer) {
    if (buffer.isEmpty) return;

    // Pass 1: Zeroize
    buffer.fillRange(0, buffer.length, 0);

    // Pass 2: Random noise
    for (int i = 0; i < buffer.length; i++) {
      buffer[i] = _rng.nextInt(256);
    }

    // Pass 3: Zeroize
    buffer.fillRange(0, buffer.length, 0);
  }

  /// Wipes an integer list in memory.
  static void wipeList(List<int> bytes) {
    if (bytes.isEmpty) return;
    for (int i = 0; i < bytes.length; i++) {
      bytes[i] = 0;
    }
  }
}

/// RAII container for sensitive cryptographic material and decrypted health payloads.
/// Guarantees that buffer contents are completely destroyed upon disposal.
class SecureMemoryBlock {
  Uint8List _data;
  bool _isDisposed = false;

  SecureMemoryBlock(Uint8List data) : _data = Uint8List.fromList(data);

  /// Allocates a zero-initialized block of [length] bytes.
  factory SecureMemoryBlock.allocate(int length) {
    return SecureMemoryBlock(Uint8List(length));
  }

  /// Returns underlying buffer. Throws if already scrubbed.
  Uint8List get bytes {
    if (_isDisposed) {
      throw StateError(
        'SecureMemoryBlock has already been scrubbed and disposed.',
      );
    }
    return _data;
  }

  int get length => _data.length;
  bool get isDisposed => _isDisposed;

  /// Destroys memory contents immediately using multi-pass zeroization.
  void dispose() {
    if (!_isDisposed) {
      MemoryScrubber.wipe(_data);
      _isDisposed = true;
    }
  }

  /// Executes an operation with the secure memory block and automatically scrubs
  /// it when the callback completes, even if an exception is thrown.
  static R useAndScrub<R>(
    Uint8List source,
    R Function(Uint8List secureBuffer) callback,
  ) {
    final block = SecureMemoryBlock(source);
    try {
      return callback(block.bytes);
    } finally {
      block.dispose();
      // Also scrub original buffer if mutable
      MemoryScrubber.wipe(source);
    }
  }
}

/// Manages application multitasking privacy shielding.
class AppPrivacyGuardService with WidgetsBindingObserver {
  AppPrivacyGuardService._();
  static final AppPrivacyGuardService instance = AppPrivacyGuardService._();

  final ValueNotifier<bool> isPrivacyCurtainActive = ValueNotifier<bool>(false);
  bool _isInitialized = false;

  void initialize() {
    if (_isInitialized) return;
    WidgetsBinding.instance.addObserver(this);
    _isInitialized = true;
  }

  void dispose() {
    if (!_isInitialized) return;
    WidgetsBinding.instance.removeObserver(this);
    _isInitialized = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        // App is moving to background or multitasking switcher -> activate privacy curtain
        isPrivacyCurtainActive.value = true;
        break;
      case AppLifecycleState.resumed:
        // App returned to foreground -> remove curtain
        isPrivacyCurtainActive.value = false;
        break;
      case AppLifecycleState.detached:
        break;
    }
  }
}
