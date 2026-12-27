import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'all SinglePointerOrbitControls call sites across lib/ wire onTiltUp and onTiltDown',
    () {
      final missing = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (path == 'lib/widgets/common/single_pointer_orbit_controls.dart') {
          continue;
        }
        final text = entity.readAsStringSync();
        if (!text.contains('SinglePointerOrbitControls(')) continue;
        if (!text.contains('onTiltUp:') || !text.contains('onTiltDown:')) {
          missing.add(path);
        }
      }
      expect(
        missing,
        isEmpty,
        reason:
            'SinglePointerOrbitControls sites missing tilt callbacks:\n${missing.join('\n')}',
      );
    },
  );
}
