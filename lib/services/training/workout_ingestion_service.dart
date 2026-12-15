import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/training/exercise_models.dart';
import '../../models/training/training_plan_scan_models.dart';
import 'ocr/ocr_text_normalizer.dart';
import 'ocr/on_device_ocr_service.dart';
import 'ocr/pdf_text_extractor.dart';
import 'parsers/offline_workout_parser.dart';
import 'parsers/training_plan_parser.dart';

/// Ingestion source type chosen by the user.
enum WorkoutIngestionSource {
  camera,
  gallery,
  file,
  manualText;

  String get displayName {
    switch (this) {
      case WorkoutIngestionSource.camera:
        return 'Vyfotit fotoaparátem';
      case WorkoutIngestionSource.gallery:
        return 'Vybrat z galerie';
      case WorkoutIngestionSource.file:
        return 'Nahrát soubor (PDF / Text / Obrázek)';
      case WorkoutIngestionSource.manualText:
        return 'Zadat text ručně / ze schránky';
    }
  }
}

/// Ingestion mode (Gym vs Training Plan).
enum IngestionMode {
  gymWorkout,
  trainingPlan;

  String get displayName {
    switch (this) {
      case IngestionMode.gymWorkout:
        return 'Silový trénink (Posilovna)';
      case IngestionMode.trainingPlan:
        return 'Tréninkový plán (Kalendář)';
    }
  }
}

/// Orchestration service managing offline ingestion, OCR extraction, and parser routing.
class WorkoutIngestionService {
  static const int maxFileBytes = 25 * 1024 * 1024;

  final OnDeviceOcrService _ocrService;
  final OfflineWorkoutParser _gymParser;
  final TrainingPlanParser _planParser;
  final ImagePicker _imagePicker;

  WorkoutIngestionService({
    OnDeviceOcrService? ocrService,
    OfflineWorkoutParser? gymParser,
    TrainingPlanParser? planParser,
    ImagePicker? imagePicker,
  }) : _ocrService = ocrService ?? NativeVisionOcrService(),
       _gymParser = gymParser ?? OfflineWorkoutParser(),
       _planParser = planParser ?? TrainingPlanParser(),
       _imagePicker = imagePicker ?? ImagePicker();

  /// Picks media based on [source] and returns the local file path, or null if cancelled.
  Future<String?> pickMedia(WorkoutIngestionSource source) async {
    switch (source) {
      case WorkoutIngestionSource.camera:
        final photo = await _imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 95,
        );
        return photo?.path;

      case WorkoutIngestionSource.gallery:
        final image = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 95,
        );
        return image?.path;

      case WorkoutIngestionSource.file:
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: [
            'jpg',
            'jpeg',
            'png',
            'webp',
            'pdf',
            'txt',
            'csv',
            'tsv',
            'md',
            'json',
          ],
        );
        return result?.files.single.path;

      case WorkoutIngestionSource.manualText:
        return null;
    }
  }

  /// Extracts textual content from a local file, handling plain text, PDF streams, or OCR images.
  Future<String> extractTextFromFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw FileSystemException('Soubor nebyl nalezen', filePath);
    }
    final fileLength = await file.length();
    if (fileLength > maxFileBytes) {
      throw const FormatException(
        'File exceeds maximum supported size (25 MB).',
      );
    }

    final lowerPath = filePath.toLowerCase();

    // 1. Plain text formats (.txt, .csv, .tsv, .md, .json)
    if (lowerPath.endsWith('.txt') ||
        lowerPath.endsWith('.csv') ||
        lowerPath.endsWith('.tsv') ||
        lowerPath.endsWith('.md') ||
        lowerPath.endsWith('.json')) {
      try {
        final content = await file.readAsString();
        return OcrTextNormalizer.normalize(content);
      } catch (_) {
        // Fallback to latin1 if UTF-8 fails
        final bytes = await file.readAsBytes();
        final content = String.fromCharCodes(bytes);
        return OcrTextNormalizer.normalize(content);
      }
    }

    // 2. PDF documents (.pdf)
    if (lowerPath.endsWith('.pdf')) {
      final text = await PdfTextExtractor.extractText(filePath);
      return OcrTextNormalizer.normalize(text);
    }

    // 3. Image formats -> on-device OCR
    final rawOcr = await _ocrService.recognizeTextFromPath(filePath);
    return OcrTextNormalizer.normalize(rawOcr);
  }

  /// Ingests and parses a gym workout from an image or text file path completely offline.
  Future<ScannedGymWorkout> ingestGymWorkoutFromFile(
    String filePath, {
    String? customTitle,
    DateTime? date,
  }) async {
    final rawText = await extractTextFromFile(filePath);
    return _gymParser.parse(rawText, customTitle: customTitle, date: date);
  }

  /// Ingests and parses a gym workout directly from raw text string.
  ScannedGymWorkout ingestGymWorkoutFromText(
    String rawText, {
    String? customTitle,
    DateTime? date,
  }) {
    final normalized = OcrTextNormalizer.normalize(rawText);
    return _gymParser.parse(normalized, customTitle: customTitle, date: date);
  }

  /// Ingests and parses a multi-day training plan from an image or file path completely offline.
  Future<ScannedTrainingPlan> ingestTrainingPlanFromFile(
    String filePath, {
    PlanSpecialization specialization = PlanSpecialization.tenKmPace,
    DateTime? startDate,
    String? planTitle,
  }) async {
    final rawText = await extractTextFromFile(filePath);
    return _planParser.parse(
      rawText,
      specialization: specialization,
      startDate: startDate,
      planTitle: planTitle,
    );
  }

  /// Ingests and parses a multi-day training plan directly from raw text string.
  ScannedTrainingPlan ingestTrainingPlanFromText(
    String rawText, {
    PlanSpecialization specialization = PlanSpecialization.tenKmPace,
    DateTime? startDate,
    String? planTitle,
  }) {
    final normalized = OcrTextNormalizer.normalize(rawText);
    return _planParser.parse(
      normalized,
      specialization: specialization,
      startDate: startDate,
      planTitle: planTitle,
    );
  }

  /// Disposes OCR resources when done.
  Future<void> dispose() async {
    await _ocrService.dispose();
  }
}
