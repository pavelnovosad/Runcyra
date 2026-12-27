import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../localization/app_strings.dart';
import 'accessible_map_scope.dart';

/// Standalone collapsible single-pointer directional pan overlay for
/// interactive [FlutterMap] viewports (WCAG 2.2 SC 2.5.7 Level AA).
///
/// Renders a compact `"Pan map"` toggle by default so map visibility stays
/// unobstructed, and expands into a 4-way N/S/E/W button pad that calls
/// [AccessibleMapScope.panMapBy].
class MapDirectionalPanOverlay extends StatefulWidget {
  final MapController mapController;
  final VoidCallback? onBeforePan;
  final bool darkMode;
  final double step;

  const MapDirectionalPanOverlay({
    super.key,
    required this.mapController,
    this.onBeforePan,
    this.darkMode = true,
    this.step = 1.0,
  });

  @override
  State<MapDirectionalPanOverlay> createState() =>
      _MapDirectionalPanOverlayState();
}

class _MapDirectionalPanOverlayState extends State<MapDirectionalPanOverlay> {
  bool _expanded = false;

  void _pan(double dx, double dy) {
    widget.onBeforePan?.call();
    AccessibleMapScope.panMapBy(widget.mapController, dx: dx, dy: dy);
  }

  Widget _dirButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    required Color fg,
    required Color bg,
    required Color border,
  }) {
    return SizedBox(
      width: 44,
      height: 44,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: border),
        ),
        child: IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          tooltip: tooltip,
          icon: Icon(icon, size: 18, color: fg),
          onPressed: onPressed,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.darkMode
        ? const Color(0xE0141820)
        : const Color(0xEBFFFFFF);
    final fg = widget.darkMode ? Colors.white : const Color(0xFF1C1C1E);
    final border = widget.darkMode
        ? Colors.white.withValues(alpha: 0.22)
        : Colors.black.withValues(alpha: 0.16);

    if (!_expanded) {
      return Semantics(
        button: true,
        label: 'Pan map'.tr(context),
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: border),
          ),
          child: IconButton(
            tooltip: 'Pan map'.tr(context),
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: Icon(Icons.open_with_rounded, size: 18, color: fg),
            onPressed: () => setState(() => _expanded = true),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _dirButton(
            icon: Icons.keyboard_arrow_up_rounded,
            tooltip: 'Pan north'.tr(context),
            onPressed: () => _pan(0, widget.step),
            fg: fg,
            bg: Colors.transparent,
            border: border,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dirButton(
                icon: Icons.keyboard_arrow_left_rounded,
                tooltip: 'Pan west'.tr(context),
                onPressed: () => _pan(-widget.step, 0),
                fg: fg,
                bg: Colors.transparent,
                border: border,
              ),
              const SizedBox(width: 4),
              _dirButton(
                icon: Icons.close_rounded,
                tooltip: 'Close pan controls'.tr(context),
                onPressed: () => setState(() => _expanded = false),
                fg: fg,
                bg: Colors.transparent,
                border: border,
              ),
              const SizedBox(width: 4),
              _dirButton(
                icon: Icons.keyboard_arrow_right_rounded,
                tooltip: 'Pan east'.tr(context),
                onPressed: () => _pan(widget.step, 0),
                fg: fg,
                bg: Colors.transparent,
                border: border,
              ),
            ],
          ),
          const SizedBox(height: 4),
          _dirButton(
            icon: Icons.keyboard_arrow_down_rounded,
            tooltip: 'Pan south'.tr(context),
            onPressed: () => _pan(0, -widget.step),
            fg: fg,
            bg: Colors.transparent,
            border: border,
          ),
        ],
      ),
    );
  }
}
