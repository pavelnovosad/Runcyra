/// Centralized map tile & API configuration for RunCyra.
///
/// Inject `MAPY_API_KEY` at build or run time via:
/// `flutter run --dart-define=MAPY_API_KEY=your_api_key`
///
/// Defaults to empty (no secret embedded in source); when unset, the map
/// automatically falls back to public OpenStreetMap / Waymarked Trails /
/// ArcGIS / OpenTopoMap tile layers.
abstract final class MapConfig {
  static const String mapyApiKey = String.fromEnvironment(
    'MAPY_API_KEY',
    defaultValue: '',
  );

  static const String userAgentPackageName = 'com.athletics.athleticsApp';

  static const String openStreetMapUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String cyclosmLiteUrl =
      'https://{s}.tile-cyclosm.openstreetmap.fr/cyclosm-lite/{z}/{x}/{y}.png';
  static const String hikingOverlayUrl =
      'https://tile.waymarkedtrails.org/hiking/{z}/{x}/{y}.png';
  static const String cyclingOverlayUrl =
      'https://tile.waymarkedtrails.org/cycling/{z}/{x}/{y}.png';
  static const String winterOverlayUrl =
      'https://tile.waymarkedtrails.org/slopes/{z}/{x}/{y}.png';
  static const String satelliteUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  static const String terrainUrl =
      'https://tile.opentopomap.org/{z}/{x}/{y}.png';

  static const List<String> cyclosmSubdomains = <String>['a', 'b', 'c'];

  static bool get hasMapyApiKey => mapyApiKey.isNotEmpty;

  static String mapyTileUrl(
    String mapset, {
    int tileSize = 256,
    String lang = 'cs',
  }) {
    if (!hasMapyApiKey) {
      if (mapset == 'aerial') return satelliteUrl;
      if (mapset == 'winter') return terrainUrl;
      return openStreetMapUrl;
    }
    return 'https://api.mapy.com/v1/maptiles/$mapset/$tileSize/{z}/{x}/{y}?apikey=$mapyApiKey&lang=$lang';
  }
}
