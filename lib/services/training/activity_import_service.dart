import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:fit_tool/fit_tool.dart' as fit;
import 'package:xml/xml_events.dart';
import '../../models/training_session.dart';
import '../../models/split_data.dart';
import '../../models/user_zones.dart';
import '../preferences/unit_preferences_service.dart';
import 'split_derivation_service.dart';
import 'zone_calculation_service.dart';

/// Service for importing training activities from files (GPX, TCX)
class ActivityImportService {
  final ZoneCalculationService _zoneService = ZoneCalculationService();

  // Max file size: 50 MB — large enough for any real activity file,
  // small enough to prevent zip-bomb / DoS attacks.
  static const int _maxFileSizeBytes = 50 * 1024 * 1024;
  static const int _maxArchiveTotalBytes = 200 * 1024 * 1024;
  static const int _maxArchiveEntries = 200;
  static const Set<String> _allowedExtensions = {'gpx', 'tcx', 'fit', 'zip'};
  static const Set<String> _supportedActivityExtensions = {'gpx', 'tcx', 'fit'};
  static int _importIdSequence = 0;

  /// Safely extracts supported `.gpx`, `.tcx`, and `.fit` (including `.gz`)
  /// entries from a ZIP archive while rejecting path traversal, excessive
  /// entry counts, and oversized entries/archives (including spoofed headers
  /// and nested gzip bombs) using bounded streaming decompression.
  static List<({String fileName, String extension, List<int> bytes})>
  extractSupportedArchiveEntries(
    List<int> zipBytes, {
    int maxEntryBytes = _maxFileSizeBytes,
    int maxTotalBytes = _maxArchiveTotalBytes,
    int maxEntries = _maxArchiveEntries,
  }) {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final extracted =
        <({String fileName, String extension, List<int> bytes})>[];
    var totalBytes = 0;

    for (final file in archive.files) {
      if (!file.isFile) continue;
      final normalized = file.name.replaceAll('\\', '/');
      if (normalized.isEmpty ||
          normalized.startsWith('/') ||
          normalized.split('/').contains('..')) {
        continue;
      }
      final baseName = normalized.split('/').last;
      if (baseName.isEmpty || baseName.startsWith('._')) continue;

      final lower = baseName.toLowerCase();
      final isGzip = lower.endsWith('.gz');
      final effectiveName = isGzip
          ? baseName.substring(0, baseName.length - 3)
          : baseName;
      final dot = effectiveName.lastIndexOf('.');
      if (dot < 0 || dot == effectiveName.length - 1) continue;
      final ext = effectiveName.substring(dot + 1).toLowerCase();
      if (!_supportedActivityExtensions.contains(ext)) continue;

      if (extracted.length >= maxEntries) {
        throw FormatException(
          'Archive exceeds max entry limit ($maxEntries entries).',
        );
      }

      if (file.size > maxEntryBytes) {
        throw FormatException(
          'Archive entry $effectiveName exceeds max size ($maxEntryBytes bytes).',
        );
      }

      final remainingBudget = maxTotalBytes - totalBytes;
      final rawLimit = isGzip
          ? maxEntryBytes
          : math.min(maxEntryBytes, remainingBudget);
      final rawContent = _readEntryBytesBounded(
        file: file,
        effectiveName: effectiveName,
        maxBytes: rawLimit,
        isGzip: isGzip,
        maxEntryBytes: maxEntryBytes,
        maxTotalBytes: maxTotalBytes,
      );

      final List<int> content;
      if (isGzip) {
        final gzLimit = math.min(maxEntryBytes, remainingBudget);
        content = _decodeChunkedBounded(
          InputMemoryStream(rawContent),
          GZipCodec(),
          maxBytes: gzLimit,
          onOverflow: () => FormatException(
            gzLimit == maxEntryBytes
                ? 'Uncompressed entry $effectiveName exceeds max size ($maxEntryBytes bytes).'
                : 'Total extracted archive size exceeds limit ($maxTotalBytes bytes).',
          ),
        );
      } else {
        content = rawContent;
      }

      file.closeSync();
      totalBytes += content.length;
      if (totalBytes > maxTotalBytes) {
        throw FormatException(
          'Total extracted archive size exceeds limit ($maxTotalBytes bytes).',
        );
      }
      extracted.add((fileName: effectiveName, extension: ext, bytes: content));
    }
    return extracted;
  }

  static Uint8List _readEntryBytesBounded({
    required ArchiveFile file,
    required String effectiveName,
    required int maxBytes,
    required bool isGzip,
    required int maxEntryBytes,
    required int maxTotalBytes,
  }) {
    FormatException overflow() => FormatException(
      isGzip || maxBytes == maxEntryBytes
          ? 'Uncompressed entry $effectiveName exceeds max size ($maxEntryBytes bytes).'
          : 'Total extracted archive size exceeds limit ($maxTotalBytes bytes).',
    );

    final rawContent = file.rawContent;
    if (rawContent == null) return Uint8List(0);

    final compression = file.compression;
    if (compression == CompressionType.deflate) {
      final rawStream = rawContent.getStream(decompress: false);
      return _decodeChunkedBounded(
        rawStream,
        ZLibCodec(raw: true),
        maxBytes: maxBytes,
        onOverflow: overflow,
      );
    }
    if (compression == CompressionType.none || compression == null) {
      final rawStream = rawContent.getStream(decompress: false);
      final sink = _BoundedByteSink(maxBytes: maxBytes, onOverflow: overflow);
      while (!rawStream.isEOS) {
        final chunkLen = math.min(16 * 1024, rawStream.length);
        if (chunkLen <= 0) break;
        final chunk = rawStream.readBytes(chunkLen).toUint8List();
        if (chunk.isEmpty) break;
        sink.add(chunk);
      }
      sink.close();
      return sink.takeBytes();
    }
    // Fallback for pure-Dart methods (e.g. bzip2) whose decoders write directly
    // to OutputStream without ChunkedConversionSink.withCallback buffering.
    final out = _BoundedOutputStream(maxBytes: maxBytes, onOverflow: overflow);
    file.writeContent(out, freeMemory: true);
    return out.getBytes();
  }

  /// Inflates [input] incrementally through [codec]'s chunked decoder so
  /// [_BoundedByteSink] aborts on the very first decompressed chunk that
  /// crosses [maxBytes] rather than buffering the entire stream in memory.
  static Uint8List _decodeChunkedBounded(
    InputStream input,
    Codec<List<int>, List<int>> codec, {
    required int maxBytes,
    required FormatException Function() onOverflow,
  }) {
    final boundedSink = _BoundedByteSink(
      maxBytes: maxBytes,
      onOverflow: onOverflow,
    );
    final inSink = codec.decoder.startChunkedConversion(boundedSink);
    var overflowed = false;
    try {
      while (!input.isEOS) {
        final chunkLen = math.min(16 * 1024, input.length);
        if (chunkLen <= 0) break;
        final chunk = input.readBytes(chunkLen).toUint8List();
        if (chunk.isEmpty) break;
        inSink.add(chunk);
      }
    } on FormatException {
      overflowed = true;
      rethrow;
    } finally {
      if (!overflowed) {
        inSink.close();
      }
    }
    return boundedSink.takeBytes();
  }

  /// Generates a collision-free deterministic session ID using SHA-256 over
  /// the activity's key fields so synchronous multi-file imports in the same
  /// millisecond never overwrite each other.
  static String buildImportedSessionId(
    ParsedActivity activity, {
    int? disambiguator,
  }) {
    final seed =
        '${activity.date.toUtc().toIso8601String()}|'
        '${activity.distanceKm.toStringAsFixed(4)}|'
        '${activity.movingTime.inSeconds}|'
        '${activity.activityType.name}|'
        '${activity.name}|'
        '${disambiguator ?? 0}';
    final digest = sha256.convert(utf8.encode(seed)).toString();
    return 'imported_${digest.substring(0, 16)}';
  }

  static final List<RegExp> _runningKeywordRegexes = _compileWordRegexes(const [
    'run',
    'running',
    'jog',
    'jogging',
    'tempo',
    'interval',
    'intervals',
    'fartlek',
    'parkrun',
    'marathon',
    'behem',
    'vyklus',
  ]);

  static final List<RegExp> _cyclingKeywordRegexes = _compileWordRegexes(const [
    'bike',
    'cycling',
    'cycle',
    'cyclist',
    'ride',
    'riding',
    'bicycle',
    'mtb',
    'gravel',
    'road ride',
    'spin',
    'cycling activity',
  ]);

  static List<RegExp> _compileWordRegexes(List<String> keywords) {
    const leading = r'(^|[^a-z0-9])';
    const trailing = r'([^a-z0-9]|$)';
    return keywords
        .map((k) => RegExp('$leading${RegExp.escape(k)}$trailing'))
        .toList(growable: false);
  }

  static Future<ParsedActivity?> _parseActivityFileIsolate(
    ({String? path, List<int>? bytes, String fileName, String extension}) args,
  ) async {
    if (args.extension == 'fit') {
      final bytes = args.bytes ?? await File(args.path!).readAsBytes();
      return ActivityImportService()._parseFit(bytes, args.fileName);
    }

    final content = args.bytes != null
        ? utf8.decode(args.bytes!, allowMalformed: false)
        : await File(args.path!).readAsString();

    if (args.extension == 'gpx') {
      return ActivityImportService()._parseGpx(content, args.fileName);
    }
    if (args.extension == 'tcx') {
      return ActivityImportService()._parseTcx(content, args.fileName);
    }
    return null;
  }

  /// Pick and parse activity files (`.gpx`, `.tcx`, `.fit`, or `.zip` takeout).
  /// Validates extension and file size before parsing.
  Future<List<ParsedActivity>> pickAndParseFiles({
    void Function(int completed, int total)? onProgress,
  }) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['gpx', 'tcx', 'fit', 'zip'],
        allowMultiple: true,
      );

      if (result == null || result.files.isEmpty) return [];

      final parsedFromZips = <ParsedActivity>[];
      final workItems =
          <
            ({
              String? path,
              List<int>? bytes,
              String fileName,
              String extension,
            })
          >[];

      for (final file in result.files) {
        if (file.path == null && file.bytes == null) continue;

        // Validate extension (defence-in-depth — FilePicker already filters,
        // but the OS can lie about the type on some platforms)
        final extension = file.extension?.toLowerCase() ?? '';
        if (!_allowedExtensions.contains(extension)) {
          if (kDebugMode) {
            debugPrint('Skipping disallowed file type: ${file.name}');
          }
          continue;
        }

        // Validate file size to prevent zip-bomb / memory exhaustion
        final fileSize = file.size > 0
            ? file.size
            : (file.bytes?.length ?? await File(file.path!).length());
        final limitBytes = extension == 'zip'
            ? _maxArchiveTotalBytes
            : _maxFileSizeBytes;
        if (fileSize > limitBytes) {
          throw Exception(
            'Soubor ${file.name} je příliš velký (${(fileSize / 1024 / 1024).toStringAsFixed(1)} MB).',
          );
        }

        if (extension == 'zip') {
          final zipPath = file.path;
          final zipInlineBytes = file.bytes;
          // Extract and parse inside a single background isolate so raw
          // decompressed byte buffers never pile up on the UI isolate or
          // incur per-entry Isolate.run spawn overhead.
          final zipParsed = await Isolate.run(() async {
            final zipBytes =
                zipInlineBytes ?? await File(zipPath!).readAsBytes();
            final entries = extractSupportedArchiveEntries(zipBytes);
            final results = <ParsedActivity>[];
            for (final entry in entries) {
              final item = await _parseActivityFileIsolate((
                path: null,
                bytes: entry.bytes,
                fileName: entry.fileName,
                extension: entry.extension,
              ));
              if (item != null) results.add(item);
            }
            return results;
          });
          parsedFromZips.addAll(zipParsed);
        } else {
          workItems.add((
            path: file.path,
            bytes: file.bytes,
            fileName: file.name,
            extension: extension,
          ));
        }
      }

      final parsed = <ParsedActivity>[...parsedFromZips];
      final total = parsedFromZips.length + workItems.length;
      if (parsedFromZips.isNotEmpty) {
        onProgress?.call(parsedFromZips.length, total);
      }
      if (workItems.isNotEmpty) {
        final batchResults = await Isolate.run(() async {
          final results = <ParsedActivity>[];
          for (final args in workItems) {
            final item = await _parseActivityFileIsolate(args);
            if (item != null) results.add(item);
          }
          return results;
        });
        parsed.addAll(batchResults);
        onProgress?.call(total, total);
      }
      return parsed;
    } catch (e) {
      throw Exception('Failed to import file: $e');
    }
  }

  /// Parse GPX format with proper timestamp-based duration calculation
  /// Parses GPX content directly, without going through the file picker.
  @visibleForTesting
  ParsedActivity? parseGpxContent(String content, String fileName) =>
      _parseGpx(content, fileName);

  /// Parses TCX content directly, without going through the file picker.
  @visibleForTesting
  ParsedActivity? parseTcxContent(String content, String fileName) =>
      _parseTcx(content, fileName);

  /// Parses FIT bytes directly, without going through the file picker.
  @visibleForTesting
  Future<ParsedActivity?> parseFitBytes(List<int> bytes, String fileName) =>
      _parseFit(bytes, fileName);

  ParsedActivity? _parseGpx(String content, String fileName) {
    try {
      String? parsedName;
      String? declaredSport;
      DateTime? date;
      final List<_ImportTrackpoint> parsedTrackpoints = [];

      bool inTrkpt = false;
      double tpLat = 0.0;
      double tpLon = 0.0;
      DateTime? tpTime;
      double? tpEle;
      int? tpHr;
      int? tpPower;

      String? activeLeafTag;
      final textBuf = StringBuffer();

      for (final event in parseEvents(content)) {
        if (event is XmlStartElementEvent) {
          if (event.isSelfClosing) continue;
          final local = event.localName;
          if (local == 'trkpt') {
            inTrkpt = true;
            tpLat = 0.0;
            tpLon = 0.0;
            tpTime = null;
            tpEle = null;
            tpHr = null;
            tpPower = null;
            for (final attr in event.attributes) {
              if (attr.localName == 'lat') {
                tpLat = double.tryParse(attr.value) ?? 0.0;
              } else if (attr.localName == 'lon') {
                tpLon = double.tryParse(attr.value) ?? 0.0;
              }
            }
          } else if (inTrkpt) {
            if (local == 'time' ||
                local == 'ele' ||
                local == 'hr' ||
                local == 'power' ||
                local == 'Watts') {
              activeLeafTag = local;
              textBuf.clear();
            }
          } else {
            if ((local == 'name' && parsedName == null) ||
                (local == 'type' && declaredSport == null) ||
                (local == 'time' && date == null)) {
              activeLeafTag = local;
              textBuf.clear();
            }
          }
        } else if (event is XmlTextEvent) {
          if (activeLeafTag != null) {
            textBuf.write(event.value);
          }
        } else if (event is XmlCDATAEvent) {
          if (activeLeafTag != null) {
            textBuf.write(event.value);
          }
        } else if (event is XmlEndElementEvent) {
          final local = event.localName;
          if (local == 'trkpt') {
            if (inTrkpt && tpTime != null) {
              parsedTrackpoints.add(
                _ImportTrackpoint(
                  timestamp: tpTime,
                  lat: tpLat,
                  lon: tpLon,
                  elevation: tpEle,
                  heartRate: tpHr,
                  power: tpPower,
                ),
              );
            }
            inTrkpt = false;
            activeLeafTag = null;
            textBuf.clear();
          } else if (activeLeafTag == local) {
            final raw = textBuf.toString().trim();
            textBuf.clear();
            activeLeafTag = null;
            if (inTrkpt) {
              if (local == 'time') {
                tpTime = DateTime.tryParse(raw);
              } else if (local == 'ele') {
                tpEle = double.tryParse(raw);
              } else if (local == 'hr') {
                tpHr = int.tryParse(raw);
              } else if (local == 'power' || local == 'Watts') {
                tpPower = int.tryParse(raw);
              }
            } else {
              if (local == 'name' && parsedName == null) {
                parsedName = raw;
              } else if (local == 'type' && declaredSport == null) {
                declaredSport = raw;
              } else if (local == 'time' && date == null) {
                date = DateTime.tryParse(raw);
              }
            }
          }
        }
      }

      final name = parsedName ?? 'Imported Activity';
      date ??= DateTime.now();

      if (parsedTrackpoints.isEmpty) return null;

      // Sort by timestamp to ensure chronological order
      parsedTrackpoints.sort((a, b) => a.timestamp.compareTo(b.timestamp));

      // Remove duplicate timestamps
      final trackpointsUnique = <_ImportTrackpoint>[];
      for (final tp in parsedTrackpoints) {
        if (trackpointsUnique.isEmpty ||
            tp.timestamp != trackpointsUnique.last.timestamp) {
          trackpointsUnique.add(tp);
        }
      }
      if (trackpointsUnique.isEmpty) return null;

      // Filter GPS speed jumps (> 200 km/h)
      final List<_ImportTrackpoint> trackpoints = [];
      double? lastLat;
      double? lastLon;
      DateTime? lastTpTime;

      for (final tp in trackpointsUnique) {
        double dist = 0;
        if (lastLat != null && lastLon != null && lastTpTime != null) {
          dist = _haversineDistance(lastLat, lastLon, tp.lat, tp.lon);
          final timeDiff = tp.timestamp.difference(lastTpTime).inSeconds;
          if (timeDiff > 0) {
            final speedKmh = (dist / 1000) / (timeDiff / 3600);
            if (speedKmh > 200) {
              // Skip outlier
              continue;
            }
          }
        }
        trackpoints.add(tp);
        lastLat = tp.lat;
        lastLon = tp.lon;
        lastTpTime = tp.timestamp;
      }

      if (trackpoints.isEmpty) return null;

      final firstTimestamp = trackpoints.first.timestamp;
      final lastTimestamp = trackpoints.last.timestamp;
      final totalSeconds = lastTimestamp.difference(firstTimestamp).inSeconds;

      // Calculate cumulative distances
      final List<double> cumulativeDistances = [];
      double totalDistance = 0;
      double? lastFilterLat;
      double? lastFilterLon;
      for (final tp in trackpoints) {
        if (lastFilterLat != null && lastFilterLon != null) {
          totalDistance += _haversineDistance(
            lastFilterLat,
            lastFilterLon,
            tp.lat,
            tp.lon,
          );
        }
        cumulativeDistances.add(totalDistance / 1000); // Store in km
        lastFilterLat = tp.lat;
        lastFilterLon = tp.lon;
      }

      // Create raw series for interpolation
      final List<MapEntry<int, int>> rawHr = [];
      final List<MapEntry<int, int>> rawPower = [];
      final List<MapEntry<int, double>> rawElevation = [];
      final List<MapEntry<int, double>> rawDistance = [];

      for (int i = 0; i < trackpoints.length; i++) {
        final tp = trackpoints[i];
        final seconds = tp.timestamp.difference(firstTimestamp).inSeconds;

        if (tp.heartRate != null) {
          rawHr.add(MapEntry(seconds, tp.heartRate!));
        }
        if (tp.power != null) {
          rawPower.add(MapEntry(seconds, tp.power!));
        }
        if (tp.elevation != null) {
          rawElevation.add(MapEntry(seconds, tp.elevation!));
        }
        rawDistance.add(MapEntry(seconds, cumulativeDistances[i]));
      }

      // Interpolate per second
      List<int>? heartRatesBySecond;
      List<int>? powerBySecond;
      List<double>? elevationBySecond;
      List<double>? distanceBySecond;
      List<double>? paceBySecond;
      List<double>? speedBySecond;

      if (totalSeconds > 0 && totalSeconds <= 86400) {
        heartRatesBySecond = _interpolateIntSeries(rawHr, totalSeconds);
        powerBySecond = _interpolateIntSeries(rawPower, totalSeconds);
        elevationBySecond = _interpolateDoubleSeries(
          rawElevation,
          totalSeconds,
          isCumulative: true,
        );
        distanceBySecond = _interpolateDoubleSeries(
          rawDistance,
          totalSeconds,
          isCumulative: true,
        );

        if (distanceBySecond != null) {
          paceBySecond = List<double>.filled(totalSeconds + 1, 0.0);
          speedBySecond = List<double>.filled(totalSeconds + 1, 0.0);
          for (int i = 0; i <= totalSeconds; i++) {
            if (i < totalSeconds) {
              final d1 = distanceBySecond[i];
              final d2 = distanceBySecond[i + 1];
              final distDelta = d2 - d1;
              if (distDelta > 0.00001) {
                paceBySecond[i] = 1 / distDelta; // sec per km
                speedBySecond[i] = distDelta * 3600; // km/h
              } else if (i > 0) {
                paceBySecond[i] = paceBySecond[i - 1];
                speedBySecond[i] = speedBySecond[i - 1];
              }
            } else if (i > 0) {
              paceBySecond[i] = paceBySecond[i - 1];
              speedBySecond[i] = speedBySecond[i - 1];
            }
          }
        }
      }

      // Elevation Gain / Loss
      double elevationGain = 0;
      double totalElevationLoss = 0;
      double? minElevation;
      double? maxElevation;

      if (elevationBySecond != null && elevationBySecond.isNotEmpty) {
        minElevation = elevationBySecond.reduce(math.min);
        maxElevation = elevationBySecond.reduce(math.max);
        for (int i = 1; i < elevationBySecond.length; i++) {
          final diff = elevationBySecond[i] - elevationBySecond[i - 1];
          if (diff > 0) {
            elevationGain += diff;
          } else if (diff < -2) {
            totalElevationLoss += diff.abs();
          }
        }
      }

      // Moving Time
      Duration movingTime = Duration.zero;
      if (distanceBySecond != null && distanceBySecond.isNotEmpty) {
        int movingSeconds = 0;
        for (int i = 1; i < distanceBySecond.length; i++) {
          final distDelta = distanceBySecond[i] - distanceBySecond[i - 1];
          if (distDelta > 0.00014) {
            // > 0.5 km/h
            movingSeconds++;
          }
        }
        movingTime = Duration(seconds: movingSeconds);
      }
      if (movingTime == Duration.zero) {
        movingTime = lastTimestamp.difference(firstTimestamp);
      }

      // Calculated Duration
      Duration calculatedDuration = lastTimestamp.difference(firstTimestamp);

      // Average / Max HR
      double? avgHeartRate;
      double? maxHeartRate;
      if (heartRatesBySecond != null && heartRatesBySecond.isNotEmpty) {
        avgHeartRate =
            heartRatesBySecond.reduce((a, b) => a + b) /
            heartRatesBySecond.length;
        maxHeartRate = heartRatesBySecond
            .reduce((a, b) => a > b ? a : b)
            .toDouble();
      }

      // Average / Max Power
      int? avgPower;
      int? maxPower;
      if (powerBySecond != null && powerBySecond.isNotEmpty) {
        avgPower =
            (powerBySecond.reduce((a, b) => a + b) / powerBySecond.length)
                .round();
        maxPower = powerBySecond.reduce((a, b) => a > b ? a : b);
      }

      // Average Speed / Max Speed
      double? avgSpeed;
      double? maxSpeed;
      if (speedBySecond != null && speedBySecond.isNotEmpty) {
        avgSpeed = speedBySecond.reduce((a, b) => a + b) / speedBySecond.length;
        maxSpeed = speedBySecond.reduce(math.max);
      }

      // Activity Type Detection
      final lowerName = name.toLowerCase();
      final lowerFileName = fileName.toLowerCase();
      ActivityType activityType = _detectActivityType(
        name: lowerName,
        fileName: lowerFileName,
        avgSpeedKmh: avgSpeed,
        distanceKm: totalDistance / 1000,
        duration: calculatedDuration,
        declaredSport: declaredSport,
      );

      final distanceKm = (totalDistance / 1000).clamp(0.01, 500.0);

      // Collect LatLng route points
      final route = trackpoints
          .map((tp) => LatLng(latitude: tp.lat, longitude: tp.lon))
          .toList();

      final List<DateTime> timestamps = trackpoints
          .map((tp) => tp.timestamp)
          .toList();

      return ParsedActivity(
        name: name,
        date: date,
        distanceKm: distanceKm,
        duration: calculatedDuration,
        movingTime: movingTime,
        avgHeartRate: avgHeartRate,
        maxHeartRate: maxHeartRate,
        avgPower: avgPower,
        maxPower: maxPower,
        elevationGain: elevationGain,
        minElevation: minElevation,
        maxElevation: maxElevation,
        totalElevationLoss: totalElevationLoss,
        route: route.isNotEmpty ? route : null,
        activityType: activityType,
        timestamps: timestamps.isNotEmpty ? timestamps : null,
        heartRatesBySecond: heartRatesBySecond,
        distanceBySecond: distanceBySecond,
        elevationBySecond: elevationBySecond,
        paceBySecond: paceBySecond,
        speedBySecond: speedBySecond,
        powerBySecond: powerBySecond,
        avgSpeed: avgSpeed,
        maxSpeed: maxSpeed,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('GPX parsing error: $e');
      return null;
    }
  }

  /// Speed above which an activity is treated as cycling when the file does
  /// not say what sport it is.
  ///
  /// The gate used to be 8 km/h — a 7:30/km jog — so ordinary runs were filed
  /// as rides, which sent them to the cycling power PB path, excluded them
  /// from VO2max and pace-zone calibration, and changed how their load was
  /// computed. A marathon world record averages about 21 km/h, so anything at
  /// or above 22 km/h is a bike with a wide margin.
  static const double _cyclingSpeedThresholdKmh = 22.0;

  /// Detect activity type using multiple signals
  ActivityType _detectActivityType({
    required String name,
    required String fileName,
    required double? avgSpeedKmh,
    required double distanceKm,
    required Duration duration,
    String? declaredSport,
  }) {
    // 1. Trust the sport recorded in the file above any heuristic.
    final declared = _activityTypeFromDeclaredSport(declaredSport);
    if (declared != null) {
      return declared;
    }

    // 2. Check activity type keywords in name/file
    if (_containsCyclingKeyword(name) || _containsCyclingKeyword(fileName)) {
      return ActivityType.cycling;
    }
    if (_containsRunningKeyword(name) || _containsRunningKeyword(fileName)) {
      return ActivityType.running;
    }

    // 3. Speed-based detection, only as a last resort.
    if (avgSpeedKmh != null) {
      if (avgSpeedKmh >= _cyclingSpeedThresholdKmh) {
        return ActivityType.cycling;
      }
      return ActivityType.running;
    }

    // 4. Fallback - running for indoor/treadmill files
    if (name.contains('treadmill') || name.contains('indoor')) {
      return ActivityType.running;
    }

    // 5. Default to running (more common activity)
    return ActivityType.running;
  }

  /// Maps the sport string a file declares onto an [ActivityType].
  ///
  /// Returns null when the file said nothing useful ('generic', 'other', an
  /// empty string), so the caller falls through to the heuristics.
  ActivityType? _activityTypeFromDeclaredSport(String? declaredSport) {
    final raw = declaredSport?.trim().toLowerCase();
    if (raw == null || raw.isEmpty) return null;
    if (raw == 'generic' || raw == 'other' || raw == 'unknown') return null;

    final mapped = ActivityTypeX.fromString(raw);
    if (mapped != ActivityType.other) return mapped;

    // Formats also emit variants the shared parser does not cover.
    if (raw.contains('run')) return ActivityType.running;
    if (raw.contains('bik') || raw.contains('cycl')) {
      return ActivityType.cycling;
    }
    if (raw.contains('walk')) return ActivityType.walking;
    if (raw.contains('hik')) return ActivityType.hiking;
    if (raw.contains('swim')) return ActivityType.swimming;
    return null;
  }

  bool _containsRunningKeyword(String text) =>
      _containsAnyPattern(text, _runningKeywordRegexes);

  /// Whole-word keyword match.
  ///
  /// Substring matching mis-fires badly here: 'ride' is inside 'stride', so a
  /// file called "long stride run" was classified as a bike ride.
  bool _containsAnyPattern(String text, List<RegExp> patterns) {
    for (final pattern in patterns) {
      if (pattern.hasMatch(text)) return true;
    }
    return false;
  }

  bool _containsCyclingKeyword(String text) =>
      _containsAnyPattern(text, _cyclingKeywordRegexes);

  /// Parse TCX format with proper timestamp-based duration calculation
  ParsedActivity? _parseTcx(String content, String fileName) {
    try {
      String? parsedName;
      String? declaredSport;
      DateTime? date;

      final List<ActivitySplit> explicitSplits = [];
      final List<_ImportTrackpoint> parsedTrackpoints = [];

      int lapIndex = 1;
      bool inLap = false;
      double? lapDistMeters;
      double? lapSeconds;
      int? lapAvgHr;
      List<_ImportTrackpoint> lapTrackpoints = [];

      bool inTrackpoint = false;
      bool inAvgHr = false;
      bool inHrBpm = false;
      DateTime? tpTime;
      double? tpLat;
      double? tpLon;
      double? tpEle;
      int? tpHr;
      double? tpDist;
      int? tpPower;

      String? activeLeafTag;
      final textBuf = StringBuffer();

      for (final event in parseEvents(content)) {
        if (event is XmlStartElementEvent) {
          if (event.isSelfClosing) continue;
          final local = event.localName;
          if (local == 'Activity' && declaredSport == null) {
            for (final attr in event.attributes) {
              if (attr.localName == 'Sport') {
                declaredSport = attr.value.trim();
                break;
              }
            }
          } else if (local == 'Lap') {
            inLap = true;
            lapDistMeters = null;
            lapSeconds = null;
            lapAvgHr = null;
            lapTrackpoints = [];
          } else if (local == 'Trackpoint') {
            inTrackpoint = true;
            tpTime = null;
            tpLat = null;
            tpLon = null;
            tpEle = null;
            tpHr = null;
            tpDist = null;
            tpPower = null;
          } else if (local == 'AverageHeartRateBpm') {
            inAvgHr = true;
          } else if (local == 'HeartRateBpm') {
            inHrBpm = true;
          } else if (inTrackpoint) {
            if (local == 'Time' ||
                local == 'LatitudeDegrees' ||
                local == 'LongitudeDegrees' ||
                local == 'AltitudeMeters' ||
                local == 'DistanceMeters' ||
                (local == 'Value' && inHrBpm) ||
                local == 'power' ||
                local == 'Watts') {
              activeLeafTag = local;
              textBuf.clear();
            }
          } else if (inLap) {
            if (local == 'DistanceMeters' ||
                local == 'TotalTimeSeconds' ||
                (local == 'Value' && inAvgHr)) {
              activeLeafTag = local;
              textBuf.clear();
            }
          } else {
            if ((local == 'Name' && parsedName == null) ||
                (local == 'StartTime' && date == null)) {
              activeLeafTag = local;
              textBuf.clear();
            }
          }
        } else if (event is XmlTextEvent) {
          if (activeLeafTag != null) {
            textBuf.write(event.value);
          }
        } else if (event is XmlCDATAEvent) {
          if (activeLeafTag != null) {
            textBuf.write(event.value);
          }
        } else if (event is XmlEndElementEvent) {
          final local = event.localName;
          if (local == 'AverageHeartRateBpm') {
            inAvgHr = false;
          } else if (local == 'HeartRateBpm') {
            inHrBpm = false;
          } else if (local == 'Trackpoint') {
            if (inTrackpoint && tpTime != null) {
              final double lat = (tpLat != null && tpLon != null) ? tpLat : 0.0;
              final double lon = (tpLat != null && tpLon != null) ? tpLon : 0.0;
              final tp = _ImportTrackpoint(
                timestamp: tpTime,
                lat: lat,
                lon: lon,
                elevation: tpEle,
                heartRate: tpHr,
                power: tpPower,
                distance: tpDist,
              );
              parsedTrackpoints.add(tp);
              if (inLap) {
                lapTrackpoints.add(tp);
              }
            }
            inTrackpoint = false;
            activeLeafTag = null;
            textBuf.clear();
          } else if (local == 'Lap') {
            if (inLap) {
              final lapDistanceKm = lapDistMeters != null
                  ? lapDistMeters / 1000
                  : 0.0;
              final lapDuration = Duration(
                milliseconds: lapSeconds != null
                    ? (lapSeconds * 1000).round()
                    : 0,
              );

              int? resolvedLapAvgHr = lapAvgHr;
              if (resolvedLapAvgHr == null) {
                final hrs = lapTrackpoints
                    .map((tp) => tp.heartRate)
                    .whereType<int>()
                    .toList();
                if (hrs.isNotEmpty) {
                  resolvedLapAvgHr = (hrs.reduce((a, b) => a + b) / hrs.length)
                      .round();
                }
              }

              int? resolvedLapAvgPower;
              final powers = lapTrackpoints
                  .map((tp) => tp.power)
                  .whereType<int>()
                  .toList();
              if (powers.isNotEmpty) {
                resolvedLapAvgPower =
                    (powers.reduce((a, b) => a + b) / powers.length).round();
              }

              double? resolvedLapElevationGain;
              final elevations = lapTrackpoints
                  .map((tp) => tp.elevation)
                  .whereType<double>()
                  .toList();
              if (elevations.isNotEmpty) {
                double gain = 0;
                for (int i = 1; i < elevations.length; i++) {
                  final diff = elevations[i] - elevations[i - 1];
                  if (diff > 0) gain += diff;
                }
                resolvedLapElevationGain = gain;
              }

              final double? resolvedLapAvgSpeed =
                  lapDistanceKm > 0 && lapDuration.inSeconds > 0
                  ? (lapDistanceKm / (lapDuration.inSeconds / 3600))
                  : null;
              final double? resolvedLapAvgPace =
                  lapDistanceKm > 0 && lapDuration.inSeconds > 0
                  ? (lapDuration.inSeconds / lapDistanceKm)
                  : null;

              explicitSplits.add(
                ActivitySplit(
                  number: lapIndex,
                  distanceKm: lapDistanceKm,
                  duration: lapDuration,
                  avgPace: resolvedLapAvgPace,
                  avgSpeed: resolvedLapAvgSpeed,
                  avgHeartRate: resolvedLapAvgHr,
                  avgPower: resolvedLapAvgPower,
                  elevationGain: resolvedLapElevationGain,
                ),
              );
              lapIndex++;
            }
            inLap = false;
          } else if (activeLeafTag == local) {
            final raw = textBuf.toString().trim();
            textBuf.clear();
            activeLeafTag = null;
            if (inTrackpoint) {
              if (local == 'Time') {
                tpTime = DateTime.tryParse(raw);
              } else if (local == 'LatitudeDegrees') {
                tpLat = double.tryParse(raw);
              } else if (local == 'LongitudeDegrees') {
                tpLon = double.tryParse(raw);
              } else if (local == 'AltitudeMeters') {
                tpEle = double.tryParse(raw);
              } else if (local == 'Value' && inHrBpm) {
                tpHr = int.tryParse(raw);
              } else if (local == 'DistanceMeters') {
                tpDist = double.tryParse(raw);
              } else if (local == 'power' || local == 'Watts') {
                tpPower = int.tryParse(raw);
              }
            } else if (inLap) {
              if (local == 'DistanceMeters') {
                lapDistMeters = double.tryParse(raw);
              } else if (local == 'TotalTimeSeconds') {
                lapSeconds = double.tryParse(raw);
              } else if (local == 'Value' && inAvgHr) {
                lapAvgHr = int.tryParse(raw);
              }
            } else {
              if (local == 'Name' && parsedName == null) {
                parsedName = raw;
              } else if (local == 'StartTime' && date == null) {
                date = DateTime.tryParse(raw);
              }
            }
          }
        }
      }

      final name = parsedName ?? 'Imported Activity';
      date ??= DateTime.now();

      if (parsedTrackpoints.isEmpty) return null;

      // Sort by timestamp
      parsedTrackpoints.sort((a, b) => a.timestamp.compareTo(b.timestamp));

      // Remove duplicate timestamps
      final trackpointsUnique = <_ImportTrackpoint>[];
      for (final tp in parsedTrackpoints) {
        if (trackpointsUnique.isEmpty ||
            tp.timestamp != trackpointsUnique.last.timestamp) {
          trackpointsUnique.add(tp);
        }
      }
      if (trackpointsUnique.isEmpty) return null;

      // Filter GPS speed jumps (> 200 km/h) if GPS is available
      final List<_ImportTrackpoint> trackpoints = [];
      double? lastLat;
      double? lastLon;
      DateTime? lastTpTime;

      for (final tp in trackpointsUnique) {
        double dist = 0;
        if (tp.lat != 0.0 &&
            tp.lon != 0.0 &&
            lastLat != null &&
            lastLon != null &&
            lastLat != 0.0 &&
            lastLon != 0.0 &&
            lastTpTime != null) {
          dist = _haversineDistance(lastLat, lastLon, tp.lat, tp.lon);
          final timeDiff = tp.timestamp.difference(lastTpTime).inSeconds;
          if (timeDiff > 0) {
            final speedKmh = (dist / 1000) / (timeDiff / 3600);
            if (speedKmh > 200) {
              continue;
            }
          }
        }
        trackpoints.add(tp);
        if (tp.lat != 0.0 && tp.lon != 0.0) {
          lastLat = tp.lat;
          lastLon = tp.lon;
        }
        lastTpTime = tp.timestamp;
      }

      if (trackpoints.isEmpty) return null;

      final firstTimestamp = trackpoints.first.timestamp;
      final lastTimestamp = trackpoints.last.timestamp;
      final totalSeconds = lastTimestamp.difference(firstTimestamp).inSeconds;

      // Calculate cumulative distances
      final List<double> cumulativeDistances = [];
      double totalDistance = 0;
      double? lastFilterLat;
      double? lastFilterLon;
      for (final tp in trackpoints) {
        if (tp.distance != null) {
          totalDistance = tp.distance!;
        } else if (tp.lat != 0.0 && tp.lon != 0.0) {
          if (lastFilterLat != null && lastFilterLon != null) {
            totalDistance += _haversineDistance(
              lastFilterLat,
              lastFilterLon,
              tp.lat,
              tp.lon,
            );
          }
          lastFilterLat = tp.lat;
          lastFilterLon = tp.lon;
        }
        cumulativeDistances.add(totalDistance / 1000); // km
      }

      // Create raw series for interpolation
      final List<MapEntry<int, int>> rawHr = [];
      final List<MapEntry<int, int>> rawPower = [];
      final List<MapEntry<int, double>> rawElevation = [];
      final List<MapEntry<int, double>> rawDistance = [];

      for (int i = 0; i < trackpoints.length; i++) {
        final tp = trackpoints[i];
        final seconds = tp.timestamp.difference(firstTimestamp).inSeconds;

        if (tp.heartRate != null) {
          rawHr.add(MapEntry(seconds, tp.heartRate!));
        }
        if (tp.power != null) {
          rawPower.add(MapEntry(seconds, tp.power!));
        }
        if (tp.elevation != null) {
          rawElevation.add(MapEntry(seconds, tp.elevation!));
        }
        rawDistance.add(MapEntry(seconds, cumulativeDistances[i]));
      }

      // Interpolate per second
      List<int>? heartRatesBySecond;
      List<int>? powerBySecond;
      List<double>? elevationBySecond;
      List<double>? distanceBySecond;
      List<double>? paceBySecond;
      List<double>? speedBySecond;

      if (totalSeconds > 0 && totalSeconds <= 86400) {
        heartRatesBySecond = _interpolateIntSeries(rawHr, totalSeconds);
        powerBySecond = _interpolateIntSeries(rawPower, totalSeconds);
        elevationBySecond = _interpolateDoubleSeries(
          rawElevation,
          totalSeconds,
          isCumulative: true,
        );
        distanceBySecond = _interpolateDoubleSeries(
          rawDistance,
          totalSeconds,
          isCumulative: true,
        );

        if (distanceBySecond != null) {
          paceBySecond = List<double>.filled(totalSeconds + 1, 0.0);
          speedBySecond = List<double>.filled(totalSeconds + 1, 0.0);
          for (int i = 0; i <= totalSeconds; i++) {
            if (i < totalSeconds) {
              final d1 = distanceBySecond[i];
              final d2 = distanceBySecond[i + 1];
              final distDelta = d2 - d1;
              if (distDelta > 0.00001) {
                paceBySecond[i] = 1 / distDelta; // sec per km
                speedBySecond[i] = distDelta * 3600; // km/h
              } else if (i > 0) {
                paceBySecond[i] = paceBySecond[i - 1];
                speedBySecond[i] = speedBySecond[i - 1];
              }
            } else if (i > 0) {
              paceBySecond[i] = paceBySecond[i - 1];
              speedBySecond[i] = speedBySecond[i - 1];
            }
          }
        }
      }

      // Elevation Gain / Loss
      double elevationGain = 0;
      double totalElevationLoss = 0;
      double? minElevation;
      double? maxElevation;

      if (elevationBySecond != null && elevationBySecond.isNotEmpty) {
        minElevation = elevationBySecond.reduce(math.min);
        maxElevation = elevationBySecond.reduce(math.max);
        for (int i = 1; i < elevationBySecond.length; i++) {
          final diff = elevationBySecond[i] - elevationBySecond[i - 1];
          if (diff > 0) {
            elevationGain += diff;
          } else if (diff < -2) {
            totalElevationLoss += diff.abs();
          }
        }
      }

      // Moving Time
      Duration movingTime = Duration.zero;
      if (distanceBySecond != null && distanceBySecond.isNotEmpty) {
        int movingSeconds = 0;
        for (int i = 1; i < distanceBySecond.length; i++) {
          final distDelta = distanceBySecond[i] - distanceBySecond[i - 1];
          if (distDelta > 0.00014) {
            // > 0.5 km/h
            movingSeconds++;
          }
        }
        movingTime = Duration(seconds: movingSeconds);
      }
      if (movingTime == Duration.zero) {
        movingTime = lastTimestamp.difference(firstTimestamp);
      }

      // Calculated Duration
      Duration calculatedDuration = lastTimestamp.difference(firstTimestamp);

      // Average / Max HR
      double? avgHeartRate;
      double? maxHeartRate;
      if (heartRatesBySecond != null && heartRatesBySecond.isNotEmpty) {
        avgHeartRate =
            heartRatesBySecond.reduce((a, b) => a + b) /
            heartRatesBySecond.length;
        maxHeartRate = heartRatesBySecond
            .reduce((a, b) => a > b ? a : b)
            .toDouble();
      }

      // Average / Max Power
      int? avgPower;
      int? maxPower;
      if (powerBySecond != null && powerBySecond.isNotEmpty) {
        avgPower =
            (powerBySecond.reduce((a, b) => a + b) / powerBySecond.length)
                .round();
        maxPower = powerBySecond.reduce((a, b) => a > b ? a : b);
      }

      // Average Speed / Max Speed
      double? avgSpeed;
      double? maxSpeed;
      if (speedBySecond != null && speedBySecond.isNotEmpty) {
        avgSpeed = speedBySecond.reduce((a, b) => a + b) / speedBySecond.length;
        maxSpeed = speedBySecond.reduce(math.max);
      }

      // Activity Type Detection
      final lowerName = name.toLowerCase();
      final lowerFileName = fileName.toLowerCase();
      ActivityType activityType = _detectActivityType(
        name: lowerName,
        fileName: lowerFileName,
        avgSpeedKmh: avgSpeed,
        distanceKm: totalDistance / 1000,
        duration: calculatedDuration,
        declaredSport: declaredSport,
      );

      final distanceKm = (totalDistance / 1000).clamp(0.01, 500.0);

      // Collect LatLng route points
      final route = trackpoints
          .where((tp) => tp.lat != 0.0 && tp.lon != 0.0)
          .map((tp) => LatLng(latitude: tp.lat, longitude: tp.lon))
          .toList();

      final List<DateTime> timestamps = trackpoints
          .map((tp) => tp.timestamp)
          .toList();

      return ParsedActivity(
        name: name,
        date: date,
        distanceKm: distanceKm,
        duration: calculatedDuration,
        movingTime: movingTime,
        avgHeartRate: avgHeartRate,
        maxHeartRate: maxHeartRate,
        avgPower: avgPower,
        maxPower: maxPower,
        elevationGain: elevationGain,
        minElevation: minElevation,
        maxElevation: maxElevation,
        totalElevationLoss: totalElevationLoss,
        route: route.isNotEmpty ? route : null,
        activityType: activityType,
        timestamps: timestamps.isNotEmpty ? timestamps : null,
        heartRatesBySecond: heartRatesBySecond,
        distanceBySecond: distanceBySecond,
        elevationBySecond: elevationBySecond,
        paceBySecond: paceBySecond,
        speedBySecond: speedBySecond,
        powerBySecond: powerBySecond,
        avgSpeed: avgSpeed,
        maxSpeed: maxSpeed,
        splits: explicitSplits.isNotEmpty ? explicitSplits : null,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('TCX parsing error: $e');
      return null;
    }
  }

  /// Parse FIT format using fit_tool package
  Future<ParsedActivity?> _parseFit(List<int> bytes, String fileName) async {
    try {
      final fitFile = fit.FitFile.fromBytes(Uint8List.fromList(bytes));

      DateTime date = DateTime.now();

      final points = <LatLng>[];
      final timestamps = <DateTime>[];
      final heartRates = <int>[];
      final elevations = <double>[];
      final cumulativeDistances = <double>[];
      final powerSeries = <int>[];
      final speedSeries = <double>[];
      final paceSeries = <double>[];
      final tymeMinuteVolumeSeries = <double>[];
      final tymeBreathRateSeries = <double>[];
      final tymeTidalVolumeSeries = <double>[];
      final lapDetails = <ActivitySplit>[];
      final developerFieldNames = <String, String>{};

      /// Sport declared by the device in the FIT session message.
      String? declaredSport;

      // Raw (elapsed second, value) pairs.
      //
      // FIT record messages are not one per second — Garmin's smart recording
      // spaces them out, and a record that omits a field shifts every later
      // index. Everything downstream (splits, race analysis, VO2max windows,
      // decoupling) treats a stream index as an elapsed second, so the series
      // are resampled onto a per-second grid before they leave this parser.
      final rawDistance = <MapEntry<int, double>>[];
      final rawHeartRate = <MapEntry<int, int>>[];
      final rawElevation = <MapEntry<int, double>>[];
      final rawSpeed = <MapEntry<int, double>>[];
      final rawPower = <MapEntry<int, int>>[];
      final rawTymeMinuteVolume = <MapEntry<int, double>>[];
      final rawTymeBreathRate = <MapEntry<int, double>>[];
      final rawTymeTidalVolume = <MapEntry<int, double>>[];
      DateTime? firstRecordTimestamp;

      double totalDistance = 0;
      double elevationGain = 0;
      double totalElevationLoss = 0;
      double? minElevation;
      double? maxElevation;
      double? lastElevation;

      // First pass: metadata from Session/FileId
      for (final record in fitFile.records) {
        final message = record.message;
        if (message is fit.FileIdMessage) {
          if (message.timeCreated != null) {
            date = DateTime.fromMillisecondsSinceEpoch(message.timeCreated!);
          }
        } else if (message is fit.SessionMessage) {
          declaredSport ??= message.sport?.name;
          if (message.startTime != null) {
            date = DateTime.fromMillisecondsSinceEpoch(message.startTime!);
          }
          if (message.totalDistance != null) {
            totalDistance = message.totalDistance!;
          }
          if (message.totalAscent != null) {
            elevationGain = message.totalAscent!.toDouble();
          }
          if (message.totalDescent != null) {
            totalElevationLoss = message.totalDescent!.toDouble();
          }
        } else if (message is fit.LapMessage) {
          lapDetails.add(
            ActivitySplit(
              number: lapDetails.length + 1,
              distanceKm: (message.totalDistance ?? 0) / 1000,
              duration: Duration(seconds: message.totalTimerTime?.toInt() ?? 0),
              avgPace: (message.avgSpeed ?? 0) > 0
                  ? (1 / (message.avgSpeed! / 1000))
                  : 0,
              avgSpeed: (message.avgSpeed ?? 0) * 3.6,
              avgHeartRate: message.avgHeartRate,
              avgPower: message.avgPower,
              elevationGain: message.totalAscent?.toDouble(),
            ),
          );
        } else if (message is fit.FieldDescriptionMessage) {
          final developerDataIndex = message.developerDataIndex;
          final fieldDefinitionNumber = message.fieldDefinitionNumber;
          final fieldName = message.fieldName?.trim();
          if (developerDataIndex != null &&
              fieldDefinitionNumber != null &&
              fieldName != null &&
              fieldName.isNotEmpty) {
            developerFieldNames['$developerDataIndex:$fieldDefinitionNumber'] =
                fieldName;
          }
        }
      }

      // Second pass: time-series from Records
      for (final record in fitFile.records) {
        final message = record.message;
        if (message is fit.RecordMessage) {
          final recordTimestamp = message.timestamp == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(message.timestamp!);
          firstRecordTimestamp ??= recordTimestamp;
          final recordSecond =
              recordTimestamp == null || firstRecordTimestamp == null
              ? null
              : recordTimestamp.difference(firstRecordTimestamp).inSeconds;

          // GPS Position
          if (message.positionLat != null && message.positionLong != null) {
            // Convert semicircles to degrees
            const double semiToDeg = 180.0 / 2147483648.0; // 2^31
            final lat = message.positionLat! * semiToDeg;
            final lon = message.positionLong! * semiToDeg;

            // Basic sanity check for coordinates
            if (lat.abs() <= 90 && lon.abs() <= 180) {
              points.add(LatLng(latitude: lat, longitude: lon));
            }
          }

          // Timestamp
          if (message.timestamp != null) {
            timestamps.add(
              DateTime.fromMillisecondsSinceEpoch(message.timestamp!),
            );
          }

          // Distance
          if (message.distance != null) {
            cumulativeDistances.add(message.distance! / 1000);
            if (recordSecond != null) {
              rawDistance.add(MapEntry(recordSecond, message.distance! / 1000));
            }
            if (message.distance! > totalDistance) {
              totalDistance = message.distance!;
            }
          } else if (cumulativeDistances.isNotEmpty) {
            cumulativeDistances.add(cumulativeDistances.last);
          }

          // Heart Rate
          if (message.heartRate != null) {
            heartRates.add(message.heartRate!);
            if (recordSecond != null) {
              rawHeartRate.add(MapEntry(recordSecond, message.heartRate!));
            }
          } else if (heartRates.isNotEmpty) {
            heartRates.add(heartRates.last);
          }

          // Elevation
          final altitude = message.enhancedAltitude ?? message.altitude;
          if (altitude != null) {
            elevations.add(altitude);
            if (recordSecond != null) {
              rawElevation.add(MapEntry(recordSecond, altitude));
            }
            minElevation ??= altitude;
            maxElevation ??= altitude;
            if (altitude < minElevation) minElevation = altitude;
            if (altitude > maxElevation) maxElevation = altitude;

            if (lastElevation != null) {
              final diff = altitude - lastElevation;
              if (diff > 0) {
                // If elevationGain was not in session, accumulate it
                if (elevationGain == 0) elevationGain += diff;
              } else if (diff < -2) {
                if (totalElevationLoss == 0) totalElevationLoss += diff.abs();
              }
            }
            lastElevation = altitude;
          } else if (elevations.isNotEmpty) {
            elevations.add(elevations.last);
          }

          // Speed & Pace
          final speedMs = message.enhancedSpeed ?? message.speed;
          if (speedMs != null) {
            speedSeries.add(speedMs * 3.6); // km/h
            if (recordSecond != null) {
              rawSpeed.add(MapEntry(recordSecond, speedMs * 3.6));
            }
            if (speedMs > 0.5) {
              paceSeries.add(1000 / speedMs); // seconds per km
            } else if (paceSeries.isNotEmpty) {
              paceSeries.add(paceSeries.last);
            } else {
              paceSeries.add(0.0);
            }
          } else if (speedSeries.isNotEmpty) {
            speedSeries.add(speedSeries.last);
            paceSeries.add(paceSeries.last);
          }

          // Power
          if (message.power != null) {
            powerSeries.add(message.power!);
            if (recordSecond != null) {
              rawPower.add(MapEntry(recordSecond, message.power!));
            }
          } else if (powerSeries.isNotEmpty) {
            powerSeries.add(powerSeries.last);
          }

          final tymeMinuteVolume = _extractDeveloperMetric(
            message,
            developerFieldNames,
            'tyme_minute_volume',
          );
          if (tymeMinuteVolume != null) {
            tymeMinuteVolumeSeries.add(tymeMinuteVolume);
            if (recordSecond != null) {
              rawTymeMinuteVolume.add(MapEntry(recordSecond, tymeMinuteVolume));
            }
          } else if (tymeMinuteVolumeSeries.isNotEmpty) {
            tymeMinuteVolumeSeries.add(tymeMinuteVolumeSeries.last);
          }

          final tymeBreathRate = _extractDeveloperMetric(
            message,
            developerFieldNames,
            'tyme_breath_rate',
          );
          if (tymeBreathRate != null) {
            tymeBreathRateSeries.add(tymeBreathRate);
            if (recordSecond != null) {
              rawTymeBreathRate.add(MapEntry(recordSecond, tymeBreathRate));
            }
          } else if (tymeBreathRateSeries.isNotEmpty) {
            tymeBreathRateSeries.add(tymeBreathRateSeries.last);
          }

          final tymeTidalVolume = _extractDeveloperMetric(
            message,
            developerFieldNames,
            'tyme_tidal_volume',
          );
          if (tymeTidalVolume != null) {
            tymeTidalVolumeSeries.add(tymeTidalVolume);
            if (recordSecond != null) {
              rawTymeTidalVolume.add(MapEntry(recordSecond, tymeTidalVolume));
            }
          } else if (tymeTidalVolumeSeries.isNotEmpty) {
            tymeTidalVolumeSeries.add(tymeTidalVolumeSeries.last);
          }
        }
      }

      // Post-processing
      Duration duration = Duration.zero;
      if (timestamps.isNotEmpty) {
        duration = timestamps.last.difference(timestamps.first);
      }

      // Resample onto a per-second grid so a stream index is an elapsed
      // second. Falls back to the raw record series when the file carries no
      // usable timestamps or claims an implausible duration.
      final totalSeconds = duration.inSeconds;
      final canResample = totalSeconds > 0 && totalSeconds <= 86400;

      final distancePerSecond = canResample
          ? _interpolateDoubleSeries(
              rawDistance,
              totalSeconds,
              isCumulative: true,
            )
          : null;
      final heartRatePerSecond = canResample
          ? _interpolateIntSeries(rawHeartRate, totalSeconds)
          : null;
      final elevationPerSecond = canResample
          ? _interpolateDoubleSeries(
              rawElevation,
              totalSeconds,
              isCumulative: true,
            )
          : null;
      final speedPerSecond = canResample
          ? _interpolateDoubleSeries(rawSpeed, totalSeconds)
          : null;
      final powerPerSecond = canResample
          ? _interpolateIntSeries(rawPower, totalSeconds)
          : null;
      final tymeMinuteVolumePerSecond = canResample
          ? _interpolateDoubleSeries(rawTymeMinuteVolume, totalSeconds)
          : null;
      final tymeBreathRatePerSecond = canResample
          ? _interpolateDoubleSeries(rawTymeBreathRate, totalSeconds)
          : null;
      final tymeTidalVolumePerSecond = canResample
          ? _interpolateDoubleSeries(rawTymeTidalVolume, totalSeconds)
          : null;

      // Pace follows from the resampled speed rather than being interpolated
      // on its own — interpolating seconds-per-km across a stop produces
      // nonsense, interpolating speed does not.
      final pacePerSecond = speedPerSecond == null
          ? null
          : _paceFromSpeedSeries(speedPerSecond);

      // Map to return object
      return ParsedActivity(
        name: fileName, // Use file name as activity name
        date: date,
        distanceKm: totalDistance / 1000,
        duration: duration,
        avgHeartRate: heartRates.isNotEmpty
            ? heartRates.reduce((a, b) => a + b) / heartRates.length
            : null,
        maxHeartRate: heartRates.isNotEmpty
            ? heartRates.reduce((a, b) => a > b ? a : b).toDouble()
            : null,
        elevationGain: elevationGain,
        minElevation: minElevation,
        maxElevation: maxElevation,
        totalElevationLoss: totalElevationLoss,
        route: points.isNotEmpty ? points : null,
        activityType: _detectActivityType(
          name: fileName,
          fileName: fileName,
          avgSpeedKmh: totalDistance > 0 && duration.inSeconds > 0
              ? (totalDistance / 1000) / (duration.inSeconds / 3600)
              : null,
          distanceKm: totalDistance / 1000,
          duration: duration,
          declaredSport: declaredSport,
        ),
        timestamps: timestamps,
        heartRatesBySecond:
            heartRatePerSecond ?? (heartRates.isNotEmpty ? heartRates : null),
        distanceBySecond:
            distancePerSecond ??
            (cumulativeDistances.isNotEmpty ? cumulativeDistances : null),
        elevationBySecond:
            elevationPerSecond ?? (elevations.isNotEmpty ? elevations : null),
        paceBySecond:
            pacePerSecond ?? (paceSeries.isNotEmpty ? paceSeries : null),
        speedBySecond:
            speedPerSecond ?? (speedSeries.isNotEmpty ? speedSeries : null),
        powerBySecond:
            powerPerSecond ?? (powerSeries.isNotEmpty ? powerSeries : null),
        tymeMinuteVolumeBySecond:
            tymeMinuteVolumePerSecond ??
            (tymeMinuteVolumeSeries.isNotEmpty ? tymeMinuteVolumeSeries : null),
        tymeBreathRateBySecond:
            tymeBreathRatePerSecond ??
            (tymeBreathRateSeries.isNotEmpty ? tymeBreathRateSeries : null),
        tymeTidalVolumeBySecond:
            tymeTidalVolumePerSecond ??
            (tymeTidalVolumeSeries.isNotEmpty ? tymeTidalVolumeSeries : null),
        splits: lapDetails.isNotEmpty ? lapDetails : null,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('FIT parsing error: $e');
      return null;
    }
  }

  /// Seconds-per-km derived from a per-second speed series (km/h).
  ///
  /// Non-moving samples become 0, which the zone calculations skip.
  List<double> _paceFromSpeedSeries(List<double> speedKmh) {
    return <double>[
      for (final speed in speedKmh)
        speed > 0.5 && speed.isFinite ? 3600 / speed : 0.0,
    ];
  }

  /// Calculate distance between two points using Haversine formula
  double _haversineDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const R = 6371000; // Earth's radius in meters
    final dLat = math.sin((lat2 - lat1) * math.pi / 360);
    final dLon = math.sin((lon2 - lon1) * math.pi / 360);
    final a =
        dLat * dLat +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            dLon *
            dLon;
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return R * c;
  }

  /// Convert ParsedActivity to TrainingSession
  TrainingSession parsedToSession(
    ParsedActivity activity, {
    required int heartRateZone,
    required int paceZone,
    required int perceivedExertion,
    UserZoneConfig? zoneConfig,
    String? notes,
    String? equipmentId,
  }) {
    // Calculate duration
    Duration duration = activity.duration;

    // Estimate zones if possible
    int estimatedPaceZone = paceZone;
    double? estimatedBestPace;
    if (activity.distanceKm > 0 && activity.movingTime.inSeconds > 0) {
      final paceSecondsPerKm =
          activity.movingTime.inSeconds / activity.distanceKm;
      estimatedPaceZone = zoneConfig != null
          ? _zoneService.getZoneForPace(paceSecondsPerKm, zoneConfig)
          : _paceToZone(paceSecondsPerKm);
      if (activity.paceBySecond != null) {
        final validPaces = activity.paceBySecond!
            .where((p) => p > 0 && p < 3600)
            .toList();
        if (validPaces.isNotEmpty) {
          estimatedBestPace = validPaces.reduce((a, b) => a < b ? a : b);
        }
      }
    }

    int estimatedHrZone = heartRateZone;
    if (activity.avgHeartRate != null) {
      estimatedHrZone = zoneConfig != null
          ? _zoneService.getZoneForHR(
              activity.avgHeartRate!.round(),
              zoneConfig,
            )
          : _hrToZone(activity.avgHeartRate!);
    }

    // Convert splits to SplitsData for TrainingSession
    List<ActivitySplit>? resolvedSplits = activity.splits;

    SplitsData? splitsData;
    if (resolvedSplits != null) {
      final kmSplits = SplitsData.create(
        splits: resolvedSplits
            .map(
              (s) => Split(
                number: s.number,
                distance: s.distanceKm,
                time: s.duration,
                paceSecondsPerKm: s.avgPace,
                avgSpeed: s.avgSpeed,
                avgHeartRate: s.avgHeartRate?.toDouble(),
                avgPower: s.avgPower,
                elevationChange: s.elevationGain,
              ),
            )
            .toList(),
        unit: SplitUnit.km,
        totalTime: duration,
        totalDistance: activity.distanceKm,
      );
      if (UnitPreferencesService.instance.isImperial) {
        final derived =
            activity.distanceBySecond != null &&
                activity.distanceBySecond!.isNotEmpty
            ? const SplitDerivationService().derive(
                TrainingSession(
                  id: 'imported_split_preview',
                  dateTime: activity.date,
                  distance: activity.distanceKm,
                  duration: duration,
                  movingTime: activity.movingTime,
                  heartRateZone: estimatedHrZone,
                  paceZone: estimatedPaceZone,
                  perceivedExertion: perceivedExertion,
                  heartRateBySecond: activity.heartRatesBySecond
                      ?.map((e) => e.toDouble())
                      .toList(),
                  powerBySecond: activity.powerBySecond
                      ?.map((e) => e.toDouble())
                      .toList(),
                  elevationBySecond: activity.elevationBySecond,
                  distanceBySecond: activity.distanceBySecond,
                ),
                isImperial: true,
              )
            : null;
        splitsData =
            derived ?? SplitDerivationService.convertKmSplitsToMiles(kmSplits);
      } else {
        splitsData = kmSplits;
      }
    }

    return TrainingSession(
      id: buildImportedSessionId(activity, disambiguator: _importIdSequence++),
      dateTime: activity.date,
      distance: activity.distanceKm,
      duration: duration,
      movingTime: activity.movingTime,
      heartRateZone: estimatedHrZone,
      paceZone: estimatedPaceZone,
      perceivedExertion: perceivedExertion,
      notes: notes ?? activity.name,
      route: activity.route,
      averageHeartRate: activity.avgHeartRate,
      maxHeartRate: activity.maxHeartRate,
      averagePace: activity.distanceKm > 0
          ? (activity.movingTime.inSeconds / 60.0) / activity.distanceKm
          : null,
      bestPace: estimatedBestPace,
      elevationGain: activity.elevationGain,
      minElevation: activity.minElevation,
      maxElevation: activity.maxElevation,
      totalElevationLoss: activity.totalElevationLoss,
      activityType: activity.activityType,
      equipmentId: equipmentId,
      heartRateBySecond: activity.heartRatesBySecond
          ?.map((e) => e.toDouble())
          .toList(),
      paceBySecond: activity.paceBySecond,
      speedBySecond: activity.speedBySecond,
      powerBySecond: activity.powerBySecond?.map((e) => e.toDouble()).toList(),
      tymeMinuteVolumeBySecond: activity.tymeMinuteVolumeBySecond,
      tymeBreathRateBySecond: activity.tymeBreathRateBySecond,
      tymeTidalVolumeBySecond: activity.tymeTidalVolumeBySecond,
      elevationBySecond: activity.elevationBySecond,
      distanceBySecond: activity.distanceBySecond,
      avgSpeed:
          activity.avgSpeed ??
          (activity.distanceKm > 0 && activity.duration.inSeconds > 0
              ? (activity.distanceKm / (activity.duration.inSeconds / 3600))
              : null),
      maxSpeed: activity.maxSpeed,
      avgPower: activity.avgPower,
      maxPower: activity.maxPower,
      splitsData: splitsData,
    );
  }

  int _paceToZone(double secondsPerKm) {
    // Faster pace = higher zone
    if (secondsPerKm < 180) return 5; // < 3:00/km
    if (secondsPerKm < 240) return 4; // < 4:00/km
    if (secondsPerKm < 300) return 3; // < 5:00/km
    if (secondsPerKm < 360) return 2; // < 6:00/km
    return 1;
  }

  int _hrToZone(double avgHr) {
    // Assuming max HR of 190
    const maxHr = 190;
    final percentage = avgHr / maxHr;
    if (percentage >= 0.9) return 5;
    if (percentage >= 0.8) return 4;
    if (percentage >= 0.7) return 3;
    if (percentage >= 0.6) return 2;
    return 1;
  }

  double? _extractDeveloperMetric(
    fit.RecordMessage message,
    Map<String, String> developerFieldNames,
    String targetName,
  ) {
    for (final field in message.developerFields) {
      final mappedName =
          developerFieldNames['${field.developerDataIndex}:${field.id}'] ??
          field.name;
      if (mappedName.trim().toLowerCase() != targetName) continue;

      final value = field.getValue();
      if (value is num) {
        return value.toDouble();
      }
    }
    return null;
  }

  /// Longest gap between two samples that is still treated as continuous.
  ///
  /// A watch that auto-pauses stops emitting records entirely, so a straight
  /// line between the samples either side of the pause invents motion that
  /// never happened — distance climbing while the athlete stood still, speed
  /// and heart rate drifting smoothly across a stop.
  ///
  /// Set well above a smart-recording cadence (which spaces records out to
  /// tens of seconds during steady efforts and must still be bridged) and
  /// below the length of a real stop.
  static const int _maxInterpolationGapSeconds = 60;

  /// Interpolates a sparse series onto a per-second grid.
  ///
  /// Inside a gap longer than [_maxInterpolationGapSeconds] nothing is
  /// invented: cumulative series (distance, elevation) hold their last value,
  /// rate series (speed, power, heart rate) read zero, which every consumer
  /// already treats as "not moving".
  List<double>? _interpolateDoubleSeries(
    List<MapEntry<int, double>> rawSeries,
    int totalSeconds, {
    bool isCumulative = false,
  }) {
    if (rawSeries.isEmpty) return null;
    final result = List<double>.filled(totalSeconds + 1, 0.0);
    if (rawSeries.length == 1) {
      final val = rawSeries.first.value;
      result.fillRange(0, totalSeconds + 1, val);
      return result;
    }

    rawSeries.sort((a, b) => a.key.compareTo(b.key));

    int pointer = 0;
    for (int t = 0; t <= totalSeconds; t++) {
      if (t <= rawSeries.first.key) {
        result[t] = rawSeries.first.value;
        continue;
      }
      if (t >= rawSeries.last.key) {
        result[t] = rawSeries.last.value;
        continue;
      }

      while (pointer < rawSeries.length - 1 &&
          rawSeries[pointer + 1].key <= t) {
        pointer++;
      }

      final entryA = rawSeries[pointer];
      final entryB = rawSeries[pointer + 1];
      final tA = entryA.key;
      final tB = entryB.key;
      final valA = entryA.value;
      final valB = entryB.value;

      if (tB == tA) {
        result[t] = valA;
      } else if (tB - tA > _maxInterpolationGapSeconds) {
        result[t] = isCumulative ? valA : 0.0;
      } else {
        final fraction = (t - tA) / (tB - tA);
        result[t] = valA + fraction * (valB - valA);
      }
    }
    return result;
  }

  /// Integer variant of [_interpolateDoubleSeries]; same gap rule.
  List<int>? _interpolateIntSeries(
    List<MapEntry<int, int>> rawSeries,
    int totalSeconds, {
    bool isCumulative = false,
  }) {
    if (rawSeries.isEmpty) return null;
    final result = List<int>.filled(totalSeconds + 1, 0);
    if (rawSeries.length == 1) {
      final val = rawSeries.first.value;
      result.fillRange(0, totalSeconds + 1, val);
      return result;
    }

    rawSeries.sort((a, b) => a.key.compareTo(b.key));

    int pointer = 0;
    for (int t = 0; t <= totalSeconds; t++) {
      if (t <= rawSeries.first.key) {
        result[t] = rawSeries.first.value;
        continue;
      }
      if (t >= rawSeries.last.key) {
        result[t] = rawSeries.last.value;
        continue;
      }

      while (pointer < rawSeries.length - 1 &&
          rawSeries[pointer + 1].key <= t) {
        pointer++;
      }

      final entryA = rawSeries[pointer];
      final entryB = rawSeries[pointer + 1];
      final tA = entryA.key;
      final tB = entryB.key;
      final valA = entryA.value;
      final valB = entryB.value;

      if (tB == tA) {
        result[t] = valA;
      } else if (tB - tA > _maxInterpolationGapSeconds) {
        result[t] = isCumulative ? valA : 0;
      } else {
        final fraction = (t - tA) / (tB - tA);
        result[t] = (valA + fraction * (valB - valA)).round();
      }
    }
    return result;
  }
}

/// Represents a parsed activity from a file
class ParsedActivity {
  final String name;
  final DateTime date;
  final double distanceKm;
  final Duration duration;
  final Duration movingTime; // NEW: excludes stopped periods
  final double? avgHeartRate;
  final double? maxHeartRate;
  final double? elevationGain;
  final double? minElevation; // NEW
  final double? maxElevation; // NEW
  final double? totalElevationLoss; // NEW
  final List<LatLng>? route;
  final ActivityType activityType;
  final bool requiresManualEntry; // For unsupported formats like FIT
  final List<DateTime>? timestamps; // For time-series graphs
  // Time-series data for graphs
  final List<int>? heartRatesBySecond;
  final List<double>? paceBySecond;
  final List<double>? speedBySecond; // NEW: km/h per second (cycling)
  final List<double>? elevationBySecond;
  final List<double>? distanceBySecond; // cumulative distance at each second
  final List<int>? powerBySecond; // NEW: watts per second
  final List<double>? tymeMinuteVolumeBySecond; // Tymewear minute volume
  final List<double>? tymeBreathRateBySecond; // Tymewear breath rate
  final List<double>? tymeTidalVolumeBySecond; // Tymewear tidal volume
  final double? avgSpeed; // NEW: average speed km/h
  final double? maxSpeed; // NEW: max speed km/h
  final int? avgPower; // NEW: average watts
  final int? maxPower; // NEW: max watts
  final List<ActivitySplit>? splits; // NEW: laps

  ParsedActivity({
    required this.name,
    required this.date,
    required this.distanceKm,
    required this.duration,
    Duration? movingTime,
    this.avgHeartRate,
    this.maxHeartRate,
    this.elevationGain,
    this.minElevation,
    this.maxElevation,
    this.totalElevationLoss,
    this.route,
    required this.activityType,
    this.requiresManualEntry = false,
    this.timestamps,
    this.heartRatesBySecond,
    this.paceBySecond,
    this.speedBySecond,
    this.elevationBySecond,
    this.distanceBySecond,
    this.powerBySecond,
    this.tymeMinuteVolumeBySecond,
    this.tymeBreathRateBySecond,
    this.tymeTidalVolumeBySecond,
    this.avgSpeed,
    this.maxSpeed,
    this.avgPower,
    this.maxPower,
    this.splits,
  }) : movingTime = movingTime ?? duration;
}

class ActivitySplit {
  final int number;
  final double distanceKm;
  final Duration duration;
  final double? avgPace; // seconds per km
  final double? avgSpeed; // km/h
  final int? avgHeartRate;
  final int? avgPower;
  final double? elevationGain;

  ActivitySplit({
    required this.number,
    required this.distanceKm,
    required this.duration,
    this.avgPace,
    this.avgSpeed,
    this.avgHeartRate,
    this.avgPower,
    this.elevationGain,
  });
}

class _BoundedOutputStream extends OutputStream {
  _BoundedOutputStream({required this.maxBytes, required this.onOverflow})
    : super(byteOrder: ByteOrder.littleEndian);

  final int maxBytes;
  final FormatException Function() onOverflow;
  final BytesBuilder _builder = BytesBuilder(copy: false);
  int _length = 0;

  @override
  int get length => _length;

  void _checkBudget(int incomingLength) {
    if (incomingLength < 0 || incomingLength > maxBytes - _length) {
      throw onOverflow();
    }
  }

  @override
  void clear() {
    _builder.clear();
    _length = 0;
  }

  @override
  void flush() {}

  @override
  void writeByte(int value) {
    _checkBudget(1);
    _builder.addByte(value);
    _length += 1;
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    final len = length ?? bytes.length;
    if (len <= 0) return;
    _checkBudget(len);
    if (len == bytes.length) {
      _builder.add(bytes);
    } else {
      _builder.add(bytes.sublist(0, len));
    }
    _length += len;
  }

  @override
  void writeStream(InputStream stream) {
    while (!stream.isEOS) {
      final chunkLen = math.min(64 * 1024, stream.length);
      if (chunkLen <= 0) break;
      final chunk = stream.readBytes(chunkLen).toUint8List();
      if (chunk.isEmpty) break;
      writeBytes(chunk);
    }
  }

  @override
  Uint8List subset(int start, [int? end]) {
    final bytes = _builder.toBytes();
    final effectiveEnd = end ?? bytes.length;
    return Uint8List.sublistView(bytes, start, effectiveEnd);
  }
}

/// Incremental [ByteConversionSinkBase] enforcing [maxBytes] on every chunk
/// emitted by `dart:io` chunked zlib/gzip decoders (bypassing `archive` 4.0.9's
/// `ChunkedConversionSink.withCallback` full-output buffering).
class _BoundedByteSink extends ByteConversionSinkBase {
  _BoundedByteSink({required this.maxBytes, required this.onOverflow});

  final int maxBytes;
  final FormatException Function() onOverflow;
  final BytesBuilder _builder = BytesBuilder(copy: false);
  int _length = 0;

  @override
  void add(List<int> chunk) {
    if (chunk.isEmpty) return;
    if (chunk.length > maxBytes - _length) {
      throw onOverflow();
    }
    _builder.add(chunk);
    _length += chunk.length;
  }

  @override
  void addSlice(List<int> chunk, int start, int end, bool isLast) {
    final len = end - start;
    if (len <= 0) return;
    if (len > maxBytes - _length) {
      throw onOverflow();
    }
    _builder.add(
      start == 0 && end == chunk.length ? chunk : chunk.sublist(start, end),
    );
    _length += len;
  }

  @override
  void close() {}

  Uint8List takeBytes() => _builder.takeBytes();
}

class _ImportTrackpoint {
  final DateTime timestamp;
  final double lat;
  final double lon;
  final double? elevation;
  final int? heartRate;
  final int? power;
  final double? distance; // in meters

  _ImportTrackpoint({
    required this.timestamp,
    required this.lat,
    required this.lon,
    this.elevation,
    this.heartRate,
    this.power,
    this.distance,
  });
}
