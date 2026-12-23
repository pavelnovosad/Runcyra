import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/services/map_conquest_season_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;

void main() {
  final service = MapConquestSeasonService();
  final refDate = DateTime(2026, 12, 15, 10, 0);

  test('buildSummary matches build on empty routes', () {
    final full = service.build(
      routes: const [],
      scopeLabel: 'Training focus',
      referenceDate: refDate,
    );
    final summary = service.buildSummary(
      routes: const [],
      referenceDate: refDate,
    );
    expect(summary.conquestScore, full.conquestScore);
    expect(summary.tierLabel, full.tierLabel);
    expect(summary.nextMission, full.nextMission);
    expect(summary.resetLabel, full.resetLabel);
  });

  test('buildSummary matches build on open and closed-loop season routes', () {
    final routes = <GpsRoute>[
      GpsRoute(
        id: 'loop-1',
        points: [
          ll.LatLng(50.0800, 14.4300),
          ll.LatLng(50.0820, 14.4300),
          ll.LatLng(50.0820, 14.4330),
          ll.LatLng(50.0800, 14.4330),
          ll.LatLng(50.0800, 14.4300),
        ],
        isClosedLoop: true,
        recordedAt: DateTime(2026, 12, 10),
        activityType: 'run',
      ),
      GpsRoute(
        id: 'open-1',
        points: [ll.LatLng(50.0800, 14.4300), ll.LatLng(50.0850, 14.4350)],
        isClosedLoop: false,
        recordedAt: DateTime(2026, 12, 12),
        activityType: 'run',
      ),
      // Out-of-season route must be ignored identically by both paths
      GpsRoute(
        id: 'old-1',
        points: [ll.LatLng(50.0700, 14.4200), ll.LatLng(50.0900, 14.4500)],
        isClosedLoop: false,
        recordedAt: DateTime(2025, 1, 1),
        activityType: 'run',
      ),
    ];

    final full = service.build(
      routes: routes,
      scopeLabel: 'Training focus',
      referenceDate: refDate,
    );
    final summary = service.buildSummary(
      routes: routes,
      referenceDate: refDate,
    );

    expect(summary.conquestScore, full.conquestScore);
    expect(summary.tierLabel, full.tierLabel);
    expect(summary.nextMission, full.nextMission);
    expect(summary.resetLabel, full.resetLabel);

    final metrics = HexGridUtils.countTerritoryMetrics(routes);
    final territory = HexGridUtils.buildTerritory(routes);
    expect(metrics.capturedHexes, territory.filledCells.length);
    expect(metrics.filledAreas, territory.filledAreas.length);
  });
}
