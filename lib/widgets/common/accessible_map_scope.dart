import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;

import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import 'single_pointer_zoom_controls.dart';

/// Wraps a [FlutterMap] viewport with semantic labelling, optional keyboard
/// pan/zoom shortcuts (`Arrow` keys to pan, `+`/`-` to zoom), and a visible
/// focus ring, satisfying WCAG 2.2 SC 1.1.1, SC 2.1.1, SC 2.4.7, and SC 4.1.2
/// without stripping descendant semantics on markers or overlay controls.
class AccessibleMapScope extends StatefulWidget {
  final String label;
  final MapController? mapController;
  final Widget child;
  final double minZoom;
  final double maxZoom;

  const AccessibleMapScope({
    super.key,
    required this.label,
    required this.child,
    this.mapController,
    this.minZoom = 2.0,
    this.maxZoom = 19.0,
  });

  /// Pans a [FlutterMap] camera by normalized directional steps `(dx, dy)`
  /// where `+dy` moves north and `+dx` moves east.
  static void panMapBy(
    MapController controller, {
    required double dx,
    required double dy,
  }) {
    try {
      final camera = controller.camera;
      final stepDeg = (45.0 / math.pow(2.0, camera.zoom)).clamp(0.0005, 10.0);
      final nextLat = (camera.center.latitude + dy * stepDeg).clamp(
        -85.0,
        85.0,
      );
      var nextLon = camera.center.longitude + dx * stepDeg;
      if (nextLon > 180.0) nextLon -= 360.0;
      if (nextLon < -180.0) nextLon += 360.0;
      controller.move(ll.LatLng(nextLat, nextLon), camera.zoom);
    } catch (_) {
      // MapController may not be attached yet during initial build/tests.
    }
  }

  @override
  State<AccessibleMapScope> createState() => _AccessibleMapScopeState();
}

class _AccessibleMapScopeState extends State<AccessibleMapScope> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.mapController;
    if (controller == null) {
      return Semantics(
        container: true,
        explicitChildNodes: true,
        image: true,
        label: widget.label,
        child: widget.child,
      );
    }

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      hint: 'Use arrow keys to pan, plus or minus to zoom'.tr(context),
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) {
          if (_focused != focused) {
            setState(() => _focused = focused);
          }
        },
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.arrowUp): _MapPanIntent(0, 1),
          SingleActivator(LogicalKeyboardKey.arrowDown): _MapPanIntent(0, -1),
          SingleActivator(LogicalKeyboardKey.arrowLeft): _MapPanIntent(-1, 0),
          SingleActivator(LogicalKeyboardKey.arrowRight): _MapPanIntent(1, 0),
          SingleActivator(LogicalKeyboardKey.equal): _MapZoomIntent(1.0),
          SingleActivator(LogicalKeyboardKey.add): _MapZoomIntent(1.0),
          SingleActivator(LogicalKeyboardKey.numpadAdd): _MapZoomIntent(1.0),
          SingleActivator(LogicalKeyboardKey.minus): _MapZoomIntent(-1.0),
          SingleActivator(LogicalKeyboardKey.numpadSubtract): _MapZoomIntent(
            -1.0,
          ),
        },
        actions: <Type, Action<Intent>>{
          _MapPanIntent: CallbackAction<_MapPanIntent>(
            onInvoke: (intent) {
              AccessibleMapScope.panMapBy(
                controller,
                dx: intent.dx,
                dy: intent.dy,
              );
              return null;
            },
          ),
          _MapZoomIntent: CallbackAction<_MapZoomIntent>(
            onInvoke: (intent) {
              SinglePointerZoomControls.zoomMapBy(
                controller,
                intent.delta,
                minZoom: widget.minZoom,
                maxZoom: widget.maxZoom,
              );
              return null;
            },
          ),
        },
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: _focused
                ? Border.all(color: AppTheme.focusRingColor, width: 2.5)
                : null,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _MapPanIntent extends Intent {
  final double dx;
  final double dy;
  const _MapPanIntent(this.dx, this.dy);
}

class _MapZoomIntent extends Intent {
  final double delta;
  const _MapZoomIntent(this.delta);
}
