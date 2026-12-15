import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:athletics_app/services/training/ocr/pdf_text_extractor.dart';
import 'package:athletics_app/services/training/workout_ingestion_service.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _buildSingleStreamPdf(List<int> compressedStream) {
  final header = ascii.encode(
    '%PDF-1.4\n1 0 obj\n<< /Filter /FlateDecode >>\nstream\n',
  );
  final footer = ascii.encode('\nendstream\nendobj\n%%EOF');
  return Uint8List.fromList(<int>[...header, ...compressedStream, ...footer]);
}

void main() {
  group('PdfTextExtractor & WorkoutIngestionService bounds', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('runcyra_pdf_sec_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('extracts valid FlateDecode stream cleanly', () {
      final compressed = zlib.encode(
        ascii.encode('BT (Bench Press 5x5) Tj ET'),
      );
      final pdfBytes = _buildSingleStreamPdf(compressed);
      final extracted = PdfTextExtractor.extractTextFromBytes(pdfBytes);
      expect(extracted, contains('Bench Press 5x5'));
    });

    test('aborts crafted zlib bomb stream exceeding maxStreamOutputBytes', () {
      // 3 MB of zeros compresses cleanly below maxPdfBytes yet exceeds 2 MB per-stream limit
      final zeroPayload = Uint8List(3 * 1024 * 1024);
      final bombCompressed = zlib.encode(zeroPayload);
      final pdfBytes = _buildSingleStreamPdf(bombCompressed);

      final extracted = PdfTextExtractor.extractTextFromBytes(pdfBytes);
      expect(extracted.length, lessThan(1024));
    });

    test('rejects oversized PDF bytes > maxPdfBytes', () {
      final oversized = Uint8List(PdfTextExtractor.maxPdfBytes + 1);
      expect(
        () => PdfTextExtractor.extractTextFromBytes(oversized),
        throwsA(isA<FormatException>()),
      );
    });

    test(
      'WorkoutIngestionService rejects oversized .txt file without full read',
      () async {
        final oversizedTxt = File('${tempDir.path}/huge_workout.txt');
        final raf = oversizedTxt.openSync(mode: FileMode.write);
        raf.truncateSync(WorkoutIngestionService.maxFileBytes + 1);
        raf.closeSync();

        final service = WorkoutIngestionService();
        expect(
          () => service.extractTextFromFile(oversizedTxt.path),
          throwsA(isA<FormatException>()),
        );
      },
    );
  });
}
