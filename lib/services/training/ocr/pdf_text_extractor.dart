import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// Pure Dart offline text extractor for PDF documents.
/// Extracts text from uncompressed and FlateDecode-compressed PDF content streams
/// without requiring any native plugins or external services.
class PdfTextExtractor {
  const PdfTextExtractor._();

  static final List<int> _streamMarker = ascii.encode('stream');
  static final List<int> _endStreamMarker = ascii.encode('endstream');
  static final RegExp _btRegExp = RegExp(r'BT\b(.*?)\bET', dotAll: true);
  static final RegExp _tjArrayRegExp = RegExp(r'\[(.*?)\]\s*TJ', dotAll: true);
  static final RegExp _textPiecesRegExp = RegExp(r'\((.*?)\)');
  static final RegExp _tjRegExp = RegExp(r'\((.*?)\)\s*Tj', dotAll: true);
  static final RegExp _hexRegExp = RegExp(r'<([0-9a-fA-F\s]+)>\s*Tj');
  static final RegExp _whitespaceRegExp = RegExp(r'\s+');

  /// Extracts text from the PDF file at [filePath].
  /// Throws [FormatException] if the PDF has no readable text layer (e.g. scanned raster images only).
  static Future<String> extractText(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw FileSystemException('PDF soubor nebyl nalezen', filePath);
    }

    final bytes = await file.readAsBytes();
    final text = await Isolate.run(() => extractTextFromBytes(bytes));

    if (text.trim().isEmpty) {
      throw const FormatException(
        'V PDF souboru nebyla nalezena žádná textová vrstva. '
        'Pokud se jedná o naskenovaný dokument či fotku, převeďte jej na obrázek (JPG/PNG) nebo jej vyfoťte přímo fotoaparátem.',
      );
    }

    return text;
  }

  /// Extracts textual contents from raw PDF [bytes].
  static String extractTextFromBytes(Uint8List bytes) {
    final buffer = StringBuffer();

    // 1. Find all stream ... endstream blocks in the PDF
    final streamBlocks = _findStreams(bytes);

    for (final streamBytes in streamBlocks) {
      final decoded = _tryDecompressStream(streamBytes);
      final textFromStream = _extractTextFromStreamString(decoded);
      if (textFromStream.isNotEmpty) {
        buffer.writeln(textFromStream);
      }
    }

    // 2. Also search for uncompressed BT ... ET text blocks in entire file
    if (buffer.isEmpty) {
      final fullText = latin1.decode(bytes, allowInvalid: true);
      final textFromBlocks = _extractTextFromStreamString(fullText);
      if (textFromBlocks.isNotEmpty) {
        buffer.writeln(textFromBlocks);
      }
    }

    return _cleanExtractedText(buffer.toString());
  }

  static List<Uint8List> _findStreams(Uint8List bytes) {
    final streams = <Uint8List>[];

    int index = 0;
    while (index < bytes.length) {
      final streamStart = _indexOfSublist(bytes, _streamMarker, index);
      if (streamStart == -1) break;

      // Skip past "stream" and newline (\r\n or \n)
      int contentStart = streamStart + _streamMarker.length;
      if (contentStart < bytes.length && bytes[contentStart] == 13) {
        contentStart++; // \r
      }
      if (contentStart < bytes.length && bytes[contentStart] == 10) {
        contentStart++; // \n
      }

      final streamEnd = _indexOfSublist(bytes, _endStreamMarker, contentStart);
      if (streamEnd == -1) break;

      int contentEnd = streamEnd;
      // Trim optional trailing newline before endstream
      if (contentEnd > contentStart && bytes[contentEnd - 1] == 10) {
        contentEnd--;
      }
      if (contentEnd > contentStart && bytes[contentEnd - 1] == 13) {
        contentEnd--;
      }

      if (contentEnd > contentStart) {
        streams.add(Uint8List.sublistView(bytes, contentStart, contentEnd));
      }

      index = streamEnd + _endStreamMarker.length;
    }

    return streams;
  }

  static String _tryDecompressStream(Uint8List streamBytes) {
    // Check if zlib compressed (starts with 0x78 0x9c or 0x78 0x01 or 0x78 0xda)
    try {
      final decompressed = zlib.decode(streamBytes);
      return utf8.decode(decompressed, allowMalformed: true);
    } catch (_) {
      try {
        // Try raw inflate without zlib header
        final decompressed = ZLibCodec(raw: true).decode(streamBytes);
        return latin1.decode(decompressed);
      } catch (_) {
        // Fallback: stream might be uncompressed ASCII/Latin-1
        return latin1.decode(streamBytes, allowInvalid: true);
      }
    }
  }

  static String _extractTextFromStreamString(String content) {
    final result = StringBuffer();

    // Match text blocks: BT ... ET
    final btMatches = _btRegExp.allMatches(content);

    for (final match in btMatches) {
      final block = match.group(1) ?? '';
      final blockText = _parseBtBlock(block);
      if (blockText.isNotEmpty) {
        result.writeln(blockText);
      }
    }

    return result.toString();
  }

  static String _parseBtBlock(String block) {
    final buffer = StringBuffer();

    // 1. Match TJ array syntax: [ (Text 1) 120 (Text 2) ] TJ
    for (final m in _tjArrayRegExp.allMatches(block)) {
      final inner = m.group(1) ?? '';
      final textPieces = _textPiecesRegExp.allMatches(inner);
      for (final piece in textPieces) {
        buffer.write(_unescapePdfString(piece.group(1) ?? ''));
      }
      buffer.writeln();
    }

    // 2. Match standard Tj string syntax: (Text) Tj
    for (final m in _tjRegExp.allMatches(block)) {
      buffer.writeln(_unescapePdfString(m.group(1) ?? ''));
    }

    // 3. Match hex strings: <48656c6c6f> Tj
    for (final m in _hexRegExp.allMatches(block)) {
      final hex = m.group(1)!.replaceAll(_whitespaceRegExp, '');
      final bytes = <int>[];
      for (int i = 0; i < hex.length - 1; i += 2) {
        final byte = int.tryParse(hex.substring(i, i + 2), radix: 16);
        if (byte != null) bytes.add(byte);
      }
      if (bytes.isNotEmpty) {
        buffer.writeln(utf8.decode(bytes, allowMalformed: true));
      }
    }

    return buffer.toString().trim();
  }

  static String _unescapePdfString(String input) {
    return input
        .replaceAll(r'\(', '(')
        .replaceAll(r'\)', ')')
        .replaceAll(r'\\', r'\')
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\r', '\r')
        .replaceAll(r'\t', '\t');
  }

  static int _indexOfSublist(Uint8List data, List<int> pattern, int start) {
    if (pattern.isEmpty || start >= data.length) return -1;
    final max = data.length - pattern.length;
    for (int i = start; i <= max; i++) {
      bool found = true;
      for (int j = 0; j < pattern.length; j++) {
        if (data[i + j] != pattern[j]) {
          found = false;
          break;
        }
      }
      if (found) return i;
    }
    return -1;
  }

  static String _cleanExtractedText(String text) {
    final lines = text.split('\n');
    final cleaned = <String>[];
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isNotEmpty) {
        cleaned.add(trimmed);
      }
    }
    return cleaned.join('\n');
  }
}
