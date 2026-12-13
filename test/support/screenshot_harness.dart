import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders real screenshots of app screens from widget tests.
///
/// The default test font is Ahem, which draws every glyph as a filled box —
/// useless for eyeballing a design. This loads a real system font first, so the
/// output is something a human can actually review.
class ScreenshotHarness {
  ScreenshotHarness._();

  /// Set with `--dart-define=SCREENSHOTS=true`. Screenshot tests are skipped
  /// otherwise so the normal suite stays fast and writes nothing.
  static const bool enabled = bool.fromEnvironment('SCREENSHOTS');

  static const String outputDirectory = 'build/screenshots';

  /// Font files tried in order; the first one present wins.
  static const List<String> _fontCandidates = <String>[
    '/System/Library/Fonts/Supplemental/Arial.ttf',
    '/System/Library/Fonts/Supplemental/Verdana.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    'C:/Windows/Fonts/arial.ttf',
  ];

  /// Families a Flutter app is likely to resolve to by default.
  static const List<String> _families = <String>[
    'Roboto',
    'Arial',
    '.SF UI Text',
  ];

  static bool _fontsLoaded = false;

  static Future<void> loadFonts() async {
    if (_fontsLoaded) return;
    final String path = _fontCandidates.firstWhere(
      (String candidate) => File(candidate).existsSync(),
      orElse: () => '',
    );
    if (path.isEmpty) return;

    final ByteData data = ByteData.sublistView(File(path).readAsBytesSync());
    for (final String family in _families) {
      final FontLoader loader = FontLoader(family)
        ..addFont(Future<ByteData>.value(data));
      await loader.load();
    }
    _fontsLoaded = true;
  }

  /// Pumps [child] at [size] and writes `<name>.png`.
  ///
  /// [settle] receives the tester so a screen with its own async load can be
  /// advanced however it needs; the default pumps a second of frames.
  static Future<void> capture(
    WidgetTester tester, {
    required String name,
    required Widget child,
    Size size = const Size(430, 932),
    double pixelRatio = 2.0,
    Future<void> Function(WidgetTester tester)? settle,
  }) async {
    await loadFonts();

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final GlobalKey boundaryKey = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: boundaryKey, child: child));

    if (settle != null) {
      await settle(tester);
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
    }

    final RenderRepaintBoundary boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;

    // Rasterizaci i kódování PNG dělá engine mimo falešný čas testu. Bez
    // `runAsync` se na ně čeká uvnitř zóny, která je nikdy nedoručí — snímek
    // se sice uloží, ale test visí až do timeoutu.
    final ByteData? bytes = await tester.runAsync<ByteData?>(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      return data;
    });

    // Strom se musí složit ještě uvnitř testu, jinak zůstanou běžet tikající
    // animace a periodické časovače obrazovky.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));

    if (bytes == null) return;

    final Directory dir = Directory(outputDirectory);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
  }
}
