import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/services/training/ocr/on_device_ocr_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(NativeVisionOcrService.channelName);
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('runcyra_ocr_test_');
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('NativeVisionOcrService', () {
    test('throws FileSystemException when image file does not exist', () async {
      final service = NativeVisionOcrService();
      await expectLater(
        () => service.recognizeTextFromPath('${tempDir.path}/missing.jpg'),
        throwsA(isA<FileSystemException>()),
      );
    });

    test(
      'invokes runcyra/ocr channel and returns recognized Czech text',
      () async {
        final sampleFile = File('${tempDir.path}/plan.jpg');
        await sampleFile.writeAsBytes(const <int>[0xFF, 0xD8, 0xFF, 0xD9]);

        String? capturedPath;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              expect(call.method, 'recognizeText');
              final args = Map<String, dynamic>.from(call.arguments as Map);
              capturedPath = args['path'] as String?;
              return 'Po: 10 km lehký běh\nSt: 6x 1000 m tempo 3:50\n';
            });

        final service = NativeVisionOcrService();
        final recognized = await service.recognizeTextFromPath(sampleFile.path);
        expect(capturedPath, sampleFile.path);
        expect(recognized, 'Po: 10 km lehký běh\nSt: 6x 1000 m tempo 3:50');
        await service.dispose();
      },
    );

    test(
      'wraps MissingPluginException and PlatformException into Czech errors',
      () async {
        final sampleFile = File('${tempDir.path}/note.png');
        await sampleFile.writeAsBytes(const <int>[1, 2, 3]);

        final service = NativeVisionOcrService();

        // Unhandled channel throws MissingPluginException
        await expectLater(
          () => service.recognizeTextFromPath(sampleFile.path),
          throwsA(
            predicate<Object>(
              (e) => e.toString().contains('vložte text ručně'),
            ),
          ),
        );

        // PlatformException surfaces clear localized reason
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              throw PlatformException(
                code: 'invalid_image',
                message: 'Poškozený obrázek',
              );
            });

        await expectLater(
          () => service.recognizeTextFromPath(sampleFile.path),
          throwsA(
            predicate<Object>(
              (e) => e.toString().contains('Poškozený obrázek'),
            ),
          ),
        );
      },
    );
  });
}
