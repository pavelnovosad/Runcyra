import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../services/map/map_config.dart';

class MapTilePresets {
  static const ColorFilter _obsidianDarkTileFilter = ColorFilter.matrix(
    <double>[
      -0.82,
      0.0,
      0.0,
      0.0,
      224.0,
      0.0,
      -0.82,
      0.0,
      0.0,
      228.0,
      0.0,
      0.0,
      -0.78,
      0.0,
      236.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static Widget darkTileBuilder(
    BuildContext context,
    Widget tileWidget,
    TileImage tile,
  ) {
    return ColorFiltered(
      colorFilter: _obsidianDarkTileFilter,
      child: tileWidget,
    );
  }

  static bool get hasMapyApiKey => MapConfig.hasMapyApiKey;

  static TileLayer outdoor({bool darkMode = false}) {
    if (hasMapyApiKey) {
      return TileLayer(
        urlTemplate: MapConfig.mapyTileUrl('outdoor'),
        userAgentPackageName: MapConfig.userAgentPackageName,
        maxZoom: 18,
        tileDisplay: const TileDisplay.fadeIn(),
        tileBuilder: darkMode ? darkTileBuilder : null,
      );
    }

    return TileLayer(
      urlTemplate: MapConfig.openStreetMapUrl,
      userAgentPackageName: MapConfig.userAgentPackageName,
      maxZoom: 19,
      tileDisplay: const TileDisplay.fadeIn(),
      tileBuilder: darkMode ? darkTileBuilder : null,
    );
  }
}
