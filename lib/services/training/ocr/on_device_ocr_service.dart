import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Abstract on-device OCR service interface for scanning whiteboard notes,
/// training logs, and coach plans.
abstract class OnDeviceOcrService {
  /// Extracts text from an image file at [imagePath] completely offline.
  Future<String> recognizeTextFromPath(String imagePath);

  /// Disposes any underlying native recognizer resources.
  Future<void> dispose();
}

/// Offline OCR backed by native Apple Vision (`VNRecognizeTextRequest` on iOS)
/// and bundled Google ML Kit Text Recognition (on Android) over the `runcyra/ocr`
/// MethodChannel.
class NativeVisionOcrService implements OnDeviceOcrService {
  NativeVisionOcrService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'runcyra/ocr';

  final MethodChannel _channel;

  @override
  Future<String> recognizeTextFromPath(String imagePath) async {
    final file = File(imagePath);
    if (!await file.exists()) {
      throw FileSystemException('Soubor s obrázkem nebyl nalezen', imagePath);
    }

    try {
      final result = await _channel.invokeMethod<String>(
        'recognizeText',
        <String, dynamic>{'path': imagePath},
      );
      return (result ?? '').trim();
    } on MissingPluginException {
      throw Exception(
        'Offline rozpoznávání textu z fotky není na tomto zařízení dostupné; vložte text ručně.',
      );
    } on PlatformException catch (e, stack) {
      if (kDebugMode) {
        debugPrint('[NativeVisionOcrService] Platform error: $e\n$stack');
      }
      throw Exception(
        'Chyba při offline rozpoznávání textu: ${e.message ?? e.code}',
      );
    } catch (e, stack) {
      if (kDebugMode) {
        debugPrint('[NativeVisionOcrService] Unexpected error: $e\n$stack');
      }
      throw Exception('Chyba při offline rozpoznávání textu: $e');
    }
  }

  @override
  Future<void> dispose() async {}
}

/// Backwards-compatible alias retained for callers migrating from ML Kit.
typedef GoogleMlKitOcrService = NativeVisionOcrService;
